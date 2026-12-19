import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../_core/env.dart';
import '../models/study_canvas_models.dart';
import '../services/mind_local_cache.dart';
import 'paper_pattern_painter.dart';
import 'study_canvas_painter.dart';

const ColorFilter _kDarkPaperInvertFilter = ColorFilter.matrix(<double>[
  -1, 0, 0, 0, 255,
  0, -1, 0, 0, 255,
  0, 0, -1, 0, 255,
  0, 0, 0, 1, 0,
]);

/// Renders a crisp miniature preview of a Study Canvas notebook's first page
/// for masonry & list cards, supporting local thumbnails, PDF backgrounds,
/// remote `/cdn/` URLs, and inline data URIs.
class StudyCanvasThumbnail extends StatefulWidget {
  const StudyCanvasThumbnail({
    super.key,
    required this.document,
    required this.invert,
    required this.accentColor,
    this.height = 148,
    this.noteId,
    this.thumbnailUrl,
  });

  final StudyDocument document;
  final bool invert;
  final Color accentColor;
  final double height;
  final String? noteId;
  final String? thumbnailUrl;

  @override
  State<StudyCanvasThumbnail> createState() => _StudyCanvasThumbnailState();
}

class _StudyCanvasThumbnailState extends State<StudyCanvasThumbnail> {
  File? _localThumbFile;
  Uint8List? _memoryBytes;
  String? _networkUrl;
  String? _resolvedKey;

  @override
  void initState() {
    super.initState();
    _resolvePreview();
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

  Future<void> _resolvePreview() async {
    final key = _computeKey();
    _resolvedKey = key;

    // 1. Check cached local thumbnail file first (fastest, works offline)
    final noteId = widget.noteId;
    if (noteId != null && noteId.isNotEmpty) {
      final file = await MindLocalCache.loadThumbnailFile(noteId);
      if (mounted && _resolvedKey == key && file != null) {
        setState(() {
          _localThumbFile = file;
          _memoryBytes = null;
          _networkUrl = null;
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

    for (final raw in candidates) {
      if (raw.isEmpty) continue;
      if (raw.startsWith(MindLocalCache.localMediaPrefix)) {
        final mediaId = raw.substring(MindLocalCache.localMediaPrefix.length);
        final resolved = await MindLocalCache.loadMedia(mediaId);
        if (!mounted || _resolvedKey != key) return;
        if (resolved != null && resolved.startsWith('data:')) {
          final bytes = _decodeDataUri(resolved);
          if (bytes != null) {
            setState(() {
              _localThumbFile = null;
              _memoryBytes = bytes;
              _networkUrl = null;
            });
            return;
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
          });
          return;
        }
        continue;
      }
      if (raw.startsWith('http://') ||
          raw.startsWith('https://') ||
          raw.startsWith('/cdn/')) {
        final fullUrl =
            raw.startsWith('/cdn/') ? '${Env.apiBaseUrl}$raw' : raw;
        if (mounted && _resolvedKey == key) {
          setState(() {
            _localThumbFile = null;
            _memoryBytes = null;
            _networkUrl = fullUrl;
          });
          return;
        }
      }
    }

    if (mounted && _resolvedKey == key) {
      setState(() {
        _localThumbFile = null;
        _memoryBytes = null;
        _networkUrl = null;
      });
    }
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

  @override
  Widget build(BuildContext context) {
    final page = widget.document.pages.first;
    final hasImage =
        _localThumbFile != null || _memoryBytes != null || _networkUrl != null;

    Widget? bgImage;
    if (_localThumbFile != null) {
      bgImage = Image.file(
        _localThumbFile!,
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      );
    } else if (_memoryBytes != null) {
      bgImage = Image.memory(
        _memoryBytes!,
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      );
    } else if (_networkUrl != null) {
      bgImage = Image.network(
        _networkUrl!,
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      );
    }

    if (bgImage != null && widget.invert) {
      bgImage = ColorFiltered(
        colorFilter: _kDarkPaperInvertFilter,
        child: bgImage,
      );
    }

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
