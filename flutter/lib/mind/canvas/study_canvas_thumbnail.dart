import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../_core/env.dart';
import '../models/mind_enums.dart';
import '../models/study_canvas_models.dart';
import '../services/mind_api_service.dart';
import '../services/mind_local_cache.dart';
import 'paper_pattern_painter.dart';
import 'study_canvas_painter.dart';

const ColorFilter _kDarkPaperInvertFilter = ColorFilter.matrix(<double>[
  -1, 0, 0, 0, 255,
  0, -1, 0, 0, 255,
  0, 0, -1, 0, 255,
  0, 0, 0, 1, 0,
]);

/// Global session cache & version notifier for Mind PDF/Canvas thumbnails.
class MindThumbnailRegistry {
  MindThumbnailRegistry._();

  static final ValueNotifier<int> version = ValueNotifier<int>(0);
  static final Set<String> hydratedAttempted = <String>{};
  static final Map<String, Uint8List> memoryBytes = <String, Uint8List>{};
  static final Map<String, String> resolvedUrls = <String, String>{};

  static void notifyUpdated({String? noteId, Uint8List? bytes, String? url}) {
    if (noteId != null && bytes != null && bytes.isNotEmpty) {
      memoryBytes[noteId] = bytes;
    }
    if (noteId != null && url != null && url.isNotEmpty) {
      resolvedUrls[noteId] = url;
    }
    version.value++;
  }
}

/// Renders a crisp miniature preview of a Study Canvas notebook's first page
/// for masonry & list cards, supporting local thumbnails, PDF backgrounds,
/// remote `/cdn/` URLs, inline data URIs, local draft fallback, lazy server
/// hydration, and a clean PDF document placeholder (never empty lined paper).
class StudyCanvasThumbnail extends StatefulWidget {
  const StudyCanvasThumbnail({
    super.key,
    required this.document,
    required this.invert,
    required this.accentColor,
    this.height = 148,
    this.noteId,
    this.thumbnailUrl,
    this.isPdf = false,
    this.pageCount,
    this.title,
  });

  final StudyDocument document;
  final bool invert;
  final Color accentColor;
  final double height;
  final String? noteId;
  final String? thumbnailUrl;
  final bool isPdf;
  final int? pageCount;
  final String? title;

  @override
  State<StudyCanvasThumbnail> createState() => _StudyCanvasThumbnailState();
}

class _StudyCanvasThumbnailState extends State<StudyCanvasThumbnail> {
  File? _localThumbFile;
  Uint8List? _memoryBytes;
  String? _networkUrl;
  bool _networkFailed = false;
  String? _resolvedKey;
  int _lastRegistryVersion = -1;

  bool get _looksLikePdf =>
      widget.isPdf ||
      (widget.document.sourcePdfUrl?.trim().isNotEmpty ?? false) ||
      (widget.document.sourcePdfName?.trim().isNotEmpty ?? false);

  @override
  void initState() {
    super.initState();
    _lastRegistryVersion = MindThumbnailRegistry.version.value;
    MindThumbnailRegistry.version.addListener(_onRegistryUpdated);
    _resolvePreview();
  }

  @override
  void dispose() {
    MindThumbnailRegistry.version.removeListener(_onRegistryUpdated);
    super.dispose();
  }

  void _onRegistryUpdated() {
    if (!mounted) return;
    if (MindThumbnailRegistry.version.value != _lastRegistryVersion) {
      _lastRegistryVersion = MindThumbnailRegistry.version.value;
      _resolvePreview(force: true);
    }
  }

  @override
  void didUpdateWidget(covariant StudyCanvasThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextKey = _computeKey();
    if (nextKey != _resolvedKey) {
      _resolvePreview();
    }
  }

  String _computeKey() {
    final firstImg = widget.document.pages.isNotEmpty &&
            widget.document.pages.first.images.isNotEmpty
        ? widget.document.pages.first.images.first.urlOrBase64
        : '';
    return '${widget.noteId ?? ''}|${widget.thumbnailUrl ?? ''}|${widget.document.thumbnailUrl ?? ''}|${firstImg.length}:${firstImg.startsWith('local://') ? firstImg : (firstImg.length > 32 ? firstImg.substring(0, 32) : firstImg)}';
  }

  static String _resolveHttpUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.startsWith('/cdn/')) {
      return '${Env.apiBaseUrl}$trimmed';
    }
    if (trimmed.startsWith('http://10.0.2.2:') &&
        !Env.apiBaseUrl.contains('10.0.2.2')) {
      final pathIdx = trimmed.indexOf('/cdn/');
      if (pathIdx >= 0) {
        return '${Env.apiBaseUrl}${trimmed.substring(pathIdx)}';
      }
    }
    return trimmed;
  }

  Future<void> _resolvePreview({bool force = false}) async {
    final key = _computeKey();
    if (!force && key == _resolvedKey && (_localThumbFile != null || _memoryBytes != null || (_networkUrl != null && !_networkFailed))) {
      return;
    }
    _resolvedKey = key;

    final noteId = widget.noteId;

    // 0. Check in-memory registry first (instant)
    if (noteId != null && noteId.isNotEmpty) {
      final mem = MindThumbnailRegistry.memoryBytes[noteId];
      if (mem != null && mem.isNotEmpty) {
        if (mounted && _resolvedKey == key) {
          setState(() {
            _localThumbFile = null;
            _memoryBytes = mem;
            _networkUrl = null;
            _networkFailed = false;
          });
        }
        return;
      }
      final cachedUrl = MindThumbnailRegistry.resolvedUrls[noteId];
      if (cachedUrl != null && cachedUrl.isNotEmpty) {
        if (mounted && _resolvedKey == key) {
          setState(() {
            _localThumbFile = null;
            _memoryBytes = null;
            _networkUrl = _resolveHttpUrl(cachedUrl);
            _networkFailed = false;
          });
        }
        return;
      }
    }

    // 1. Check cached local thumbnail file (fastest, works offline)
    if (noteId != null && noteId.isNotEmpty) {
      final file = await MindLocalCache.loadThumbnailFile(noteId);
      if (mounted && _resolvedKey == key && file != null) {
        setState(() {
          _localThumbFile = file;
          _memoryBytes = null;
          _networkUrl = null;
          _networkFailed = false;
        });
        return;
      }
    }

    // 2. Check explicit thumbnailUrl or first page image
    final candidates = <String>[
      if (widget.thumbnailUrl != null && widget.thumbnailUrl!.trim().isNotEmpty)
        widget.thumbnailUrl!.trim(),
      if (widget.document.thumbnailUrl != null &&
          widget.document.thumbnailUrl!.trim().isNotEmpty)
        widget.document.thumbnailUrl!.trim(),
      if (widget.document.pages.isNotEmpty &&
          widget.document.pages.first.images.isNotEmpty)
        widget.document.pages.first.images.first.urlOrBase64.trim(),
    ];

    if (await _applyCandidates(candidates, key)) return;

    // 3. Fallback to local draft page 0 image if noteId exists
    if (noteId != null && noteId.isNotEmpty) {
      try {
        final draft = await MindLocalCache.loadDraft(noteId: noteId);
        if (draft != null && draft['canvasData'] is Map) {
          final canvasMap = Map<String, dynamic>.from(draft['canvasData'] as Map);
          final draftCandidates = _extractPreviewCandidates(canvasMap);
          if (await _applyCandidates(draftCandidates, key)) return;
        }
      } catch (_) {}
    }

    // 4. Lazy server hydration once per noteId for existing deferred PDFs/canvases
    if (noteId != null &&
        noteId.isNotEmpty &&
        !noteId.startsWith('offline_') &&
        !MindThumbnailRegistry.hydratedAttempted.contains(noteId) &&
        _looksLikePdf) {
      MindThumbnailRegistry.hydratedAttempted.add(noteId);
      try {
        final fullNote = await MindApiService().getNote(noteId);
        if (fullNote.canvasData != null) {
          final remoteCandidates = _extractPreviewCandidates(fullNote.canvasData!);
          if (remoteCandidates.isNotEmpty) {
            final applied = await _applyCandidates(remoteCandidates, key);
            if (applied && _memoryBytes != null && _memoryBytes!.isNotEmpty) {
              MindThumbnailRegistry.memoryBytes[noteId] = _memoryBytes!;
              await MindLocalCache.saveThumbnail(noteId, _memoryBytes!);
            } else if (applied && _networkUrl != null) {
              MindThumbnailRegistry.resolvedUrls[noteId] = _networkUrl!;
            }
            if (applied) return;
          }
        }
      } catch (_) {}
    }

    if (mounted && _resolvedKey == key) {
      setState(() {
        _localThumbFile = null;
        _memoryBytes = null;
        _networkUrl = null;
        _networkFailed = false;
      });
    }
  }

  List<String> _extractPreviewCandidates(Map<String, dynamic> canvasMap) {
    final out = <String>[];
    final thumb = canvasMap['thumbnailUrl']?.toString().trim();
    if (thumb != null && thumb.isNotEmpty) out.add(thumb);
    final pages = canvasMap['pages'];
    if (pages is List && pages.isNotEmpty && pages.first is Map) {
      final firstPage = Map<String, dynamic>.from(pages.first as Map);
      final images = firstPage['images'];
      if (images is List && images.isNotEmpty && images.first is Map) {
        final firstImg = Map<String, dynamic>.from(images.first as Map);
        final src = (firstImg['src'] ?? firstImg['dataUrl'] ?? firstImg['urlOrBase64'])
            ?.toString()
            .trim();
        if (src != null && src.isNotEmpty) out.add(src);
      }
    }
    return out;
  }

  Future<bool> _applyCandidates(List<String> candidates, String key) async {
    for (final raw in candidates) {
      if (raw.isEmpty) continue;
      if (raw.startsWith(MindLocalCache.localMediaPrefix)) {
        final mediaId = raw.substring(MindLocalCache.localMediaPrefix.length);
        final resolved = await MindLocalCache.loadMedia(mediaId);
        if (!mounted || _resolvedKey != key) return false;
        if (resolved != null && resolved.startsWith('data:')) {
          final bytes = _decodeDataUri(resolved);
          if (bytes != null) {
            setState(() {
              _localThumbFile = null;
              _memoryBytes = bytes;
              _networkUrl = null;
              _networkFailed = false;
            });
            return true;
          }
        }
        continue;
      }
      if (raw.startsWith('data:')) {
        final bytes = _decodeDataUri(raw);
        if (bytes != null && mounted && _resolvedKey == key) {
          setState(() {
            _localThumbFile = null;
            _memoryBytes = bytes;
            _networkUrl = null;
            _networkFailed = false;
          });
          return true;
        }
        continue;
      }
      if (raw.startsWith('http://') ||
          raw.startsWith('https://') ||
          raw.startsWith('/cdn/')) {
        final fullUrl = _resolveHttpUrl(raw);
        if (mounted && _resolvedKey == key) {
          setState(() {
            _localThumbFile = null;
            _memoryBytes = null;
            _networkUrl = fullUrl;
            _networkFailed = false;
          });
          return true;
        }
      }
    }
    return false;
  }

  static Uint8List? _decodeDataUri(String dataUri) {
    final commaIdx = dataUri.indexOf(',');
    if (commaIdx <= 5) return null;
    try {
      final bytes = base64Decode(dataUri.substring(commaIdx + 1));
      return bytes.isEmpty ? null : bytes;
    } catch (_) {
      return null;
    }
  }

  Widget _buildPdfPlaceholder() {
    final dark = widget.invert;
    final pages = widget.pageCount ?? widget.document.pages.length;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xFF1A1426), Color(0xFF111524)]
              : const [Color(0xFFFFF1F2), Color(0xFFF8FAFC)],
        ),
        border: Border.all(
          color: dark
              ? const Color(0xFFFB7185).withValues(alpha: 0.24)
              : const Color(0xFFE11D48).withValues(alpha: 0.16),
        ),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFFE11D48).withValues(alpha: dark ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: const Color(0xFFFB7185).withValues(alpha: 0.4),
                  ),
                ),
                child: const Icon(
                  LucideIcons.fileText,
                  size: 18,
                  color: Color(0xFFFB7185),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PDF Document',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                        color: dark ? const Color(0xFFFDA4AF) : const Color(0xFFBE123C),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      pages > 0 ? '$pages ${pages == 1 ? 'page' : 'pages'}' : 'Tap to view',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            height: 4,
            width: double.infinity,
            decoration: BoxDecoration(
              color: (dark ? Colors.white : Colors.black).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            height: 4,
            width: 110,
            decoration: BoxDecoration(
              color: (dark ? Colors.white : Colors.black).withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final page = widget.document.pages.first;
    final hasImage = (_localThumbFile != null ||
            _memoryBytes != null ||
            (_networkUrl != null && !_networkFailed));

    Widget? bgImage;
    if (_localThumbFile != null) {
      bgImage = Image.file(
        _localThumbFile!,
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        errorBuilder: (_, __, ___) => _buildPdfPlaceholder(),
      );
    } else if (_memoryBytes != null) {
      bgImage = Image.memory(
        _memoryBytes!,
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => _buildPdfPlaceholder(),
      );
    } else if (_networkUrl != null && !_networkFailed) {
      bgImage = Image.network(
        _networkUrl!,
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        errorBuilder: (_, __, ___) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && !_networkFailed) {
              setState(() => _networkFailed = true);
            }
          });
          return _buildPdfPlaceholder();
        },
      );
    }

    if (bgImage != null && widget.invert) {
      bgImage = ColorFiltered(
        colorFilter: _kDarkPaperInvertFilter,
        child: bgImage,
      );
    }

    final showPdfFallback =
        !hasImage && (_looksLikePdf || page.paperPattern == PaperPattern.none);

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasImage && bgImage != null)
              ColoredBox(
                color: widget.invert ? const Color(0xFF0F172A) : Colors.white,
                child: bgImage,
              )
            else if (showPdfFallback)
              _buildPdfPlaceholder()
            else
              FittedBox(
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: page.width,
                  height: page.height * 0.65,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: PaperPatternPainter(
                            invert: widget.invert,
                            backgroundColor: page.paperColor,
                            pattern: page.paperPattern,
                            preview: true,
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: CustomPaint(
                          painter: StudyCanvasPainter(
                            invert: widget.invert,
                            strokes: page.strokes,
                            laserStrokes: const [],
                            currentStroke: null,
                            detectedShapePreview: null,
                            lassoPath: null,
                            selectedStrokeIds: const {},
                            accentColor: widget.accentColor,
                            pageIndex: 0,
                            totalPages: widget.document.pages.length,
                            showPageIndicator: false,
                          ),
                        ),
                      ),
                      for (final box in page.textBoxes.take(4))
                        Positioned(
                          left: box.x,
                          top: box.y,
                          width: box.width,
                          child: Text(
                            box.text,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: box.fontSize,
                              fontWeight:
                                  box.isBold ? FontWeight.w700 : FontWeight.w500,
                              color: widget.invert
                                  ? Colors.white.withValues(alpha: 0.90)
                                  : Color(box.colorValue),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
