import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'mind_file_importer.dart';

/// Holds files received from Android "Open with" (`ACTION_VIEW`) or Share
/// (`ACTION_SEND` / `ACTION_SEND_MULTIPLE`) intents, waiting to be imported
/// automatically into Mind Mode.
final incomingSharedFilesProvider =
    StateProvider<List<MindImportFileEntry>>((ref) => const []);

class IncomingIntentService {
  IncomingIntentService._();

  static const MethodChannel _channel = MethodChannel('app.lifesolver/intents');
  static bool _initialized = false;

  static void init({
    required void Function(List<MindImportFileEntry> files) onFilesReceived,
  }) {
    if (kIsWeb || _initialized) return;
    _initialized = true;

    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onSharedFiles') {
        final parsed = _parseList(call.arguments);
        if (parsed.isNotEmpty) {
          onFilesReceived(parsed);
        }
      }
    });

    // Check cold-start intent files
    _channel.invokeMethod<List<dynamic>>('getInitialSharedFiles').then((raw) {
      final parsed = _parseList(raw);
      if (parsed.isNotEmpty) {
        onFilesReceived(parsed);
      }
    }).catchError((_) {});
  }

  static List<MindImportFileEntry> _parseList(dynamic raw) {
    if (raw is! List) return const [];
    final out = <MindImportFileEntry>[];
    for (final item in raw) {
      if (item is Map) {
        final name = item['name']?.toString() ?? 'Shared File';
        final path = item['path']?.toString();
        final mime = item['mimeType']?.toString();
        if (path != null && path.isNotEmpty) {
          out.add(
            MindImportFileEntry(
              name: name,
              path: path,
              mimeType: mime,
            ),
          );
        }
      }
    }
    return out;
  }
}
