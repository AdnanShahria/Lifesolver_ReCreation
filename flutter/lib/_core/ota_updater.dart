import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'env.dart';

/// Checks `/api/system/app-version` (backed by Cloudflare R2 `releases/version.json`)
/// and prompts the user when a newer APK build is available.
class OtaUpdater {
  OtaUpdater._();

  static const int currentBuildNumber = 1;
  static const String currentVersion = '3.2.0';
  static bool _checkedThisSession = false;

  static Future<void> checkForUpdate(BuildContext context) async {
    if (_checkedThisSession) return;
    _checkedThisSession = true;

    try {
      final dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
        ),
      );
      final res = await dio.get<Map<String, dynamic>>(
        '${Env.apiBaseUrl}/api/system/app-version',
      );
      final data = res.data?['data'] as Map<String, dynamic>?;
      if (data == null || !context.mounted) return;

      final remoteBuild = (data['build'] as num?)?.toInt() ?? 1;
      final remoteVersion = (data['version'] as String?) ?? currentVersion;
      final downloadUrl = (data['downloadUrl'] as String?) ??
          '${Env.apiBaseUrl}/api/system/download-apk';
      final notes = (data['releaseNotes'] as String?) ??
          'A new LifeSolver update is available.';

      if (remoteBuild <= currentBuildNumber) return;

      await showDialog<void>(
        context: context,
        builder: (dlgCtx) => AlertDialog(
          title: Text('Update Available (v$remoteVersion)'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(notes),
              const SizedBox(height: 12),
              SelectableText(
                downloadUrl,
                style: const TextStyle(fontSize: 12, color: Colors.blue),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dlgCtx).pop(),
              child: const Text('Later'),
            ),
            FilledButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: downloadUrl));
                if (dlgCtx.mounted) {
                  Navigator.of(dlgCtx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'APK download link copied! Open in browser to install.',
                      ),
                    ),
                  );
                }
              },
              child: const Text('Copy Download Link'),
            ),
          ],
        ),
      );
    } catch (_) {
      // Silent fail on network/offline startup
    }
  }
}
