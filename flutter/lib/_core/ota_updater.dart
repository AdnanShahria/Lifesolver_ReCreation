import 'dart:io' show Directory, File, Platform;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'env.dart';

class InstalledAppInfo {
  const InstalledAppInfo({
    required this.version,
    required this.build,
    this.updatesDir,
    this.abi = 'arm64-v8a',
    this.certSha256,
  });

  final String version;
  final int build;
  final String? updatesDir;
  final String abi;
  final String? certSha256;

  /// Normalizes Flutter `--split-per-abi` versionCode offsets (e.g. 2007 -> 7)
  /// so comparing against `version.json`'s base build number is always accurate.
  int get normalizedBuild => build >= 1000 ? (build % 1000) : build;

  String get displayLabel => '$version ($normalizedBuild)';
}

/// Checks `/api/system/app-version` (backed by Cloudflare R2 `releases/version.json`)
/// and automates downloading + launching the Android APK installer when a newer build is available.
/// Detects ABI & signing-key conflicts before launching the Android package installer.
class OtaUpdater {
  OtaUpdater._();

  static const MethodChannel _channel = MethodChannel('app.lifesolver/updater');
  static const int fallbackBuildNumber = int.fromEnvironment(
    'APP_BUILD_NUMBER',
    defaultValue: 10,
  );
  static const String fallbackVersion = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: '3.2.2',
  );
  static DateTime? _lastAutoCheckAt;
  static bool _isCheckInFlight = false;
  static const Duration _autoCheckCooldown = Duration(minutes: 15);

  static Future<InstalledAppInfo> getInstalledInfo() async {
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final raw = await _channel.invokeMapMethod<String, dynamic>('getAppInfo');
        if (raw != null) {
          final version = raw['version']?.toString().trim();
          final build = (raw['build'] as num?)?.toInt();
          final updatesDir = raw['updatesDir']?.toString();
          final abi = raw['abi']?.toString().trim();
          final certSha256 = raw['certSha256']?.toString().trim().toLowerCase();
          return InstalledAppInfo(
            version: (version != null && version.isNotEmpty) ? version : fallbackVersion,
            build: build ?? fallbackBuildNumber,
            updatesDir: updatesDir,
            abi: (abi != null && abi.isNotEmpty) ? abi : 'arm64-v8a',
            certSha256: (certSha256 != null && certSha256.isNotEmpty) ? certSha256 : null,
          );
        }
      } catch (_) {}
    }
    return const InstalledAppInfo(
      version: fallbackVersion,
      build: fallbackBuildNumber,
    );
  }

  static int _compareVersions(String a, String b) {
    final pa = a.split('.').map((s) => int.tryParse(s.trim()) ?? 0).toList();
    final pb = b.split('.').map((s) => int.tryParse(s.trim()) ?? 0).toList();
    final len = pa.length > pb.length ? pa.length : pb.length;
    for (int i = 0; i < len; i++) {
      final va = i < pa.length ? pa[i] : 0;
      final vb = i < pb.length ? pb[i] : 0;
      if (va != vb) return va.compareTo(vb);
    }
    return 0;
  }

  static bool isUpdateAvailable({
    required InstalledAppInfo local,
    required String remoteVersion,
    required int remoteBuild,
  }) {
    final cmp = _compareVersions(remoteVersion, local.version);
    if (cmp > 0) return true;
    if (cmp < 0) return false;
    final normRemote = remoteBuild >= 1000 ? (remoteBuild % 1000) : remoteBuild;
    return normRemote > local.normalizedBuild;
  }

  static String _withAbiQuery(String url, String abi) {
    if (url.contains('abi=')) return url;
    final sep = url.contains('?') ? '&' : '?';
    final safeAbi = abi.toLowerCase().contains('v7') ? 'armeabi-v7a' : 'arm64-v8a';
    return '$url${sep}abi=$safeAbi';
  }

  static Future<void> checkForUpdate(
    BuildContext context, {
    bool manual = false,
  }) async {
    if (_isCheckInFlight) return;
    if (!manual && _lastAutoCheckAt != null) {
      if (DateTime.now().difference(_lastAutoCheckAt!) < _autoCheckCooldown) {
        return;
      }
    }

    _isCheckInFlight = true;
    try {
      final local = await getInstalledInfo();
      final dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 6),
          receiveTimeout: const Duration(seconds: 8),
        ),
      );
      final res = await dio.get<Map<String, dynamic>>(
        '${Env.apiBaseUrl}/api/system/app-version',
        queryParameters: {'_ts': DateTime.now().millisecondsSinceEpoch},
        options: Options(headers: {'Cache-Control': 'no-cache'}),
      );
      final data = res.data?['data'] as Map<String, dynamic>?;
      if (data == null || !context.mounted) {
        if (manual && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not fetch update metadata.')),
          );
        }
        return;
      }

      _lastAutoCheckAt = DateTime.now();

      final remoteBuild = (data['build'] as num?)?.toInt() ?? 1;
      final remoteVersion = (data['version'] as String?) ?? local.version;
      final baseDownloadUrl = (data['downloadUrl'] as String?) ??
          '${Env.apiBaseUrl}/api/system/download-apk';
      final downloadUrl = _withAbiQuery(baseDownloadUrl, local.abi);
      final remoteCertSha256 =
          (data['certSha256'] as String?)?.trim().toLowerCase().replaceAll(':', '');
      final localCertSha256 =
          local.certSha256?.trim().toLowerCase().replaceAll(':', '');
      final notes = (data['releaseNotes'] as String?) ??
          'A new LifeSolver update is available.';

      final signatureMismatch = remoteCertSha256 != null &&
          remoteCertSha256.isNotEmpty &&
          localCertSha256 != null &&
          localCertSha256.isNotEmpty &&
          remoteCertSha256 != localCertSha256;

      if (!isUpdateAvailable(
        local: local,
        remoteVersion: remoteVersion,
        remoteBuild: remoteBuild,
      )) {
        if (manual && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('You are on the latest version (v${local.displayLabel}).'),
            ),
          );
        }
        return;
      }

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dlgCtx) => _UpdateAvailableDialog(
          local: local,
          remoteVersion: remoteVersion,
          remoteBuild: remoteBuild >= 1000 ? (remoteBuild % 1000) : remoteBuild,
          downloadUrl: downloadUrl,
          notes: notes,
          signatureMismatch: signatureMismatch,
          hostContext: context,
        ),
      );
    } catch (_) {
      if (manual && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to check for updates. Check your connection.'),
          ),
        );
      }
    } finally {
      _isCheckInFlight = false;
    }
  }
}

class _UpdateAvailableDialog extends StatefulWidget {
  const _UpdateAvailableDialog({
    required this.local,
    required this.remoteVersion,
    required this.remoteBuild,
    required this.downloadUrl,
    required this.notes,
    required this.signatureMismatch,
    required this.hostContext,
  });

  final InstalledAppInfo local;
  final String remoteVersion;
  final int remoteBuild;
  final String downloadUrl;
  final String notes;
  final bool signatureMismatch;
  final BuildContext hostContext;

  @override
  State<_UpdateAvailableDialog> createState() => _UpdateAvailableDialogState();
}

class _UpdateAvailableDialogState extends State<_UpdateAvailableDialog> {
  bool _downloading = false;
  double? _progress;
  String? _statusMsg;
  String? _downloadedPath;
  bool _installConflict = false;
  CancelToken? _cancelToken;

  @override
  void initState() {
    super.initState();
    _installConflict = widget.signatureMismatch;
  }

  @override
  void dispose() {
    _cancelToken?.cancel();
    super.dispose();
  }

  Future<void> _cleanOldUpdates() async {
    try {
      final dirPath = widget.local.updatesDir;
      if (dirPath == null) return;
      final dir = Directory(dirPath);
      if (!dir.existsSync()) return;
      for (final entity in dir.listSync()) {
        if (entity is File && entity.path.endsWith('.apk')) {
          final target =
              'lifesolver-${widget.remoteVersion}-${widget.remoteBuild}.apk';
          if (!entity.path.endsWith(target)) {
            entity.deleteSync();
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _downloadAndInstall() async {
    if (!kIsWeb && Platform.isAndroid && widget.local.updatesDir != null) {
      if (_downloadedPath != null) {
        final existingFile = File(_downloadedPath!);
        if (existingFile.existsSync() && existingFile.lengthSync() > 1024 * 1024) {
          await _triggerInstall(_downloadedPath!);
          return;
        }
      }

      await _cleanOldUpdates();

      setState(() {
        _downloading = true;
        _progress = 0.0;
        _statusMsg = 'Downloading LifeSolver v${widget.remoteVersion}...';
      });

      final cancelToken = CancelToken();
      _cancelToken = cancelToken;
      final savePath =
          '${widget.local.updatesDir}/lifesolver-${widget.remoteVersion}-${widget.remoteBuild}.apk';

      try {
        final dio = Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(minutes: 5),
          ),
        );
        await dio.download(
          widget.downloadUrl,
          savePath,
          cancelToken: cancelToken,
          queryParameters: {'_ts': DateTime.now().millisecondsSinceEpoch},
          options: Options(headers: {'Cache-Control': 'no-cache'}),
          onReceiveProgress: (received, total) {
            if (!mounted) return;
            setState(() {
              _progress = total > 0 ? (received / total).clamp(0.0, 1.0) : null;
            });
          },
        );
        final downloadedFile = File(savePath);
        if (!downloadedFile.existsSync() || downloadedFile.lengthSync() < 1024 * 1024) {
          if (downloadedFile.existsSync()) downloadedFile.deleteSync();
          throw StateError('Downloaded APK was incomplete or invalid.');
        }

        // Verify downloaded APK signature against installed app before invoking Android installer
        try {
          final check = await OtaUpdater._channel.invokeMapMethod<String, dynamic>(
            'checkApkConflict',
            {'filePath': savePath},
          );
          if (check != null && check['signatureMismatch'] == true) {
            if (!mounted) return;
            setState(() {
              _downloading = false;
              _progress = 1.0;
              _downloadedPath = savePath;
              _installConflict = true;
              _statusMsg =
                  'This update uses a different signing key than your installed app (that causes "package already exists"). Save it or open in Browser, uninstall the old app once, then install v${widget.remoteVersion}.';
            });
            return;
          }
          if (check != null && check['versionConflict'] == true) {
            if (!mounted) return;
            setState(() {
              _downloading = false;
              _progress = 1.0;
              _downloadedPath = savePath;
              _installConflict = true;
              _statusMsg =
                  'Installed versionCode (${check['installedCode']}) is >= downloaded APK (${check['apkCode']}). Uninstall the old app once or download the matching ABI APK from Browser.';
            });
            return;
          }
        } catch (_) {}

        if (!mounted) return;
        setState(() {
          _downloading = false;
          _progress = 1.0;
          _downloadedPath = savePath;
          _statusMsg = 'Download complete. Launching installer...';
        });
        await _triggerInstall(savePath);
      } catch (e) {
        if (cancelToken.isCancelled) return;
        if (!mounted) return;
        setState(() {
          _downloading = false;
          _progress = null;
          _statusMsg = 'In-app download failed. You can open the link in your browser.';
        });
      }
      return;
    }

    await _openInBrowser();
  }

  Future<void> _triggerInstall(String path) async {
    try {
      final res = await OtaUpdater._channel.invokeMethod<String>(
        'installApk',
        {'filePath': path},
      );
      if (!mounted) return;
      if (res == 'needs_permission') {
        setState(() {
          _statusMsg =
              'Allow "Install unknown apps" for LifeSolver, then tap Install Now again.';
        });
      } else if (res == 'started') {
        Navigator.of(context).pop();
      }
    } catch (_) {
      await _openInBrowser();
    }
  }

  Future<void> _uninstallOldAndHint() async {
    if (!kIsWeb && Platform.isAndroid) {
      // Open download in browser first so user still has the installer ready after uninstall
      try {
        await OtaUpdater._channel.invokeMethod<bool>(
          'openUrl',
          {'url': widget.downloadUrl},
        );
      } catch (_) {}
      try {
        await OtaUpdater._channel.invokeMethod<bool>('uninstallSelf');
      } catch (_) {}
    }
  }

  Future<void> _openInBrowser() async {
    if (!kIsWeb && Platform.isAndroid) {
      try {
        await OtaUpdater._channel.invokeMethod<bool>(
          'openUrl',
          {'url': widget.downloadUrl},
        );
        if (mounted) Navigator.of(context).pop();
        return;
      } catch (_) {}
    }

    await Clipboard.setData(ClipboardData(text: widget.downloadUrl));
    if (mounted) {
      Navigator.of(context).pop();
    }
    if (widget.hostContext.mounted) {
      ScaffoldMessenger.of(widget.hostContext).showSnackBar(
        const SnackBar(
          content: Text('APK download link copied! Open in browser to install.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pctText = _progress != null
        ? '${(_progress! * 100).round()}%'
        : null;

    return AlertDialog(
      title: Text('Update Available (v${widget.remoteVersion})'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Installed: v${widget.local.displayLabel}  →  New: v${widget.remoteVersion} (${widget.remoteBuild})',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              'Device ABI: ${widget.local.abi}',
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            Text(widget.notes),
            if (_installConflict) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.amber.withValues(alpha: 0.45)),
                ),
                child: const Text(
                  'Signing key / package conflict detected. To avoid Android\'s "this package already exists" error, tap "Download & Uninstall" once — after uninstalling, open the downloaded APK to install cleanly. Future updates will install directly without uninstalling.',
                  style: TextStyle(fontSize: 11.5),
                ),
              ),
            ],
            if (_downloading || _statusMsg != null) ...[
              const SizedBox(height: 14),
              if (_downloading) ...[
                LinearProgressIndicator(value: _progress),
                const SizedBox(height: 6),
              ],
              if (_statusMsg != null)
                Text(
                  pctText != null && _downloading
                      ? '${_statusMsg!} ($pctText)'
                      : _statusMsg!,
                  style: const TextStyle(fontSize: 12),
                ),
            ],
            const SizedBox(height: 10),
            SelectableText(
              widget.downloadUrl,
              style: const TextStyle(fontSize: 11, color: Colors.blue),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            _cancelToken?.cancel();
            Navigator.of(context).pop();
          },
          child: Text(_downloading ? 'Cancel' : 'Later'),
        ),
        if (!_downloading)
          TextButton(
            onPressed: _openInBrowser,
            child: const Text('Browser'),
          ),
        if (!_downloading && _installConflict)
          FilledButton(
            onPressed: _uninstallOldAndHint,
            child: const Text('Download & Uninstall'),
          )
        else
          FilledButton(
            onPressed: _downloading ? null : _downloadAndInstall,
            child: Text(
              _downloading
                  ? 'Downloading...'
                  : (_downloadedPath != null ? 'Install Now' : 'Update Now'),
            ),
          ),
      ],
    );
  }
}
