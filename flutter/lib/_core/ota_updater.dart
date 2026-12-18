import 'dart:io' show File, Platform;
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
  });

  final String version;
  final int build;
  final String? updatesDir;

  String get displayLabel => '$version ($build)';
}

/// Checks `/api/system/app-version` (backed by Cloudflare R2 `releases/version.json`)
/// and automates downloading + launching the Android APK installer when a newer build is available.
class OtaUpdater {
  OtaUpdater._();

  static const MethodChannel _channel = MethodChannel('app.lifesolver/updater');
  static const int fallbackBuildNumber = int.fromEnvironment(
    'APP_BUILD_NUMBER',
    defaultValue: 2,
  );
  static const String fallbackVersion = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: '3.2.1',
  );
  static bool _checkedThisSession = false;

  static Future<InstalledAppInfo> getInstalledInfo() async {
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final raw = await _channel.invokeMapMethod<String, dynamic>('getAppInfo');
        if (raw != null) {
          final version = raw['version']?.toString().trim();
          final build = (raw['build'] as num?)?.toInt();
          final updatesDir = raw['updatesDir']?.toString();
          return InstalledAppInfo(
            version: (version != null && version.isNotEmpty) ? version : fallbackVersion,
            build: build ?? fallbackBuildNumber,
            updatesDir: updatesDir,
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
    return remoteBuild > local.build;
  }

  static Future<void> checkForUpdate(
    BuildContext context, {
    bool manual = false,
  }) async {
    if (!manual && _checkedThisSession) return;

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

      // Mark checked only after a valid server response so transient offline launches retry later
      _checkedThisSession = true;

      final remoteBuild = (data['build'] as num?)?.toInt() ?? 1;
      final remoteVersion = (data['version'] as String?) ?? local.version;
      final downloadUrl = (data['downloadUrl'] as String?) ??
          '${Env.apiBaseUrl}/api/system/download-apk';
      final notes = (data['releaseNotes'] as String?) ??
          'A new LifeSolver update is available.';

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
          remoteBuild: remoteBuild,
          downloadUrl: downloadUrl,
          notes: notes,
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
    required this.hostContext,
  });

  final InstalledAppInfo local;
  final String remoteVersion;
  final int remoteBuild;
  final String downloadUrl;
  final String notes;
  final BuildContext hostContext;

  @override
  State<_UpdateAvailableDialog> createState() => _UpdateAvailableDialogState();
}

class _UpdateAvailableDialogState extends State<_UpdateAvailableDialog> {
  bool _downloading = false;
  double? _progress;
  String? _statusMsg;
  String? _downloadedPath;
  CancelToken? _cancelToken;

  @override
  void dispose() {
    _cancelToken?.cancel();
    super.dispose();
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
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Installed: v${widget.local.displayLabel}  →  New: v${widget.remoteVersion} (${widget.remoteBuild})',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(widget.notes),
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
