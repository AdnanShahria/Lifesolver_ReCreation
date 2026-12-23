import 'dart:convert';
import 'dart:ui';

import 'package:perfect_freehand/perfect_freehand.dart';

import 'mind_enums.dart';

/// A single sampled stroke point with optional stylus pressure.
class StudyPoint {
  const StudyPoint(this.x, this.y, [this.pressure]);

  final double x;
  final double y;
  final double? pressure;

  PointVector toPointVector() => PointVector(x, y, pressure);
  Offset toOffset() => Offset(x, y);

  Map<String, dynamic> toJson() => {
        'x': double.parse(x.toStringAsFixed(2)),
        'y': double.parse(y.toStringAsFixed(2)),
        if (pressure != null) 'p': double.parse(pressure!.toStringAsFixed(3)),
      };

  factory StudyPoint.fromJson(Map<String, dynamic> json) {
    return StudyPoint(
      mindParseDouble(json['x']),
      mindParseDouble(json['y']),
      json['p'] == null ? null : mindParseDouble(json['p']),
    );
  }
}

/// Vector stroke model supporting Ballpoint, Pencil, Smart Highlighter,
/// Shape Snap (line/rect/circle/triangle/arrow), and ephemeral Laser Pointer.
class StudyStroke {
  StudyStroke({
    required this.id,
    required this.toolId,
    required this.colorValue,
    required this.size,
    required this.points,
    this.pressureEnabled = true,
    this.smoothing = 0.55,
    this.streamline = 0.55,
    this.thinning = 0.45,
    this.shapeType,
    this.shapeRect,
    this.shapeCenter,
    this.shapeRadius,
    this.layer,
  });

  final String id;
  final StudyToolType toolId;
  int colorValue;
  double size;
  final List<StudyPoint> points;
  final bool pressureEnabled;
  final double smoothing;
  final double streamline;
  final double thinning;

  /// Optional recognized geometric shape: `'line' | 'rect' | 'circle' | 'polygon'`
  final String? shapeType;
  final Rect? shapeRect;
  final Offset? shapeCenter;
  final double? shapeRadius;

  /// Optional writing layer: `'pdf'` (PDF/image annotation) | `'canvas'` (free canvas).
  /// Null preserves backward compatibility with existing notes.
  final String? layer;

  Color get color => Color(colorValue);

  List<Offset>? _cachedPolygon;
  Path? _cachedPath;

  void invalidateCache() {
    _cachedPolygon = null;
    _cachedPath = null;
  }

  void addPoint(StudyPoint point) {
    points.add(point);
    invalidateCache();
  }

  void shift(Offset delta) {
    if (delta == Offset.zero) return;
    for (int i = 0; i < points.length; i++) {
      final p = points[i];
      points[i] = StudyPoint(p.x + delta.dx, p.y + delta.dy, p.pressure);
    }
    invalidateCache();
  }

  StudyStroke shiftedCopy(Offset delta, {required String newId}) {
    return StudyStroke(
      id: newId,
      toolId: toolId,
      colorValue: colorValue,
      size: size,
      points: points
          .map((p) => StudyPoint(p.x + delta.dx, p.y + delta.dy, p.pressure))
          .toList(),
      pressureEnabled: pressureEnabled,
      smoothing: smoothing,
      streamline: streamline,
      thinning: thinning,
      shapeType: shapeType,
      shapeRect: shapeRect?.shift(delta),
      shapeCenter: shapeCenter == null ? null : shapeCenter! + delta,
      shapeRadius: shapeRadius,
      layer: layer,
    );
  }

  List<Offset> getPolygon({bool isComplete = true}) {
    if (_cachedPolygon != null && isComplete) return _cachedPolygon!;
    final options = StrokeOptions(
      size: size,
      thinning: pressureEnabled ? thinning : 0.0,
      smoothing: smoothing,
      streamline: streamline,
      simulatePressure: pressureEnabled && points.every((p) => p.pressure == null),
      isComplete: isComplete,
    );
    final poly = getStroke(
      points.map((p) => p.toPointVector()).toList(),
      options: options,
    );
    if (isComplete) {
      _cachedPolygon = poly;
    }
    return poly;
  }

  Path getPath({bool isComplete = true}) {
    if (_cachedPath != null && isComplete) return _cachedPath!;
    final poly = getPolygon(isComplete: isComplete);
    final path = _polygonToSmoothPath(poly);
    if (isComplete) {
      _cachedPath = path;
    }
    return path;
  }

  static Path _polygonToSmoothPath(List<Offset> poly) {
    final path = Path();
    if (poly.isEmpty) return path;
    if (poly.length == 1) {
      path.addOval(Rect.fromCircle(center: poly.first, radius: 1.5));
      return path;
    }
    path.moveTo(poly.first.dx, poly.first.dy);
    for (int i = 1; i < poly.length - 1; i++) {
      final p0 = poly[i];
      final p1 = poly[i + 1];
      final mid = Offset((p0.dx + p1.dx) / 2, (p0.dy + p1.dy) / 2);
      path.quadraticBezierTo(p0.dx, p0.dy, mid.dx, mid.dy);
    }
    path.lineTo(poly.last.dx, poly.last.dy);
    path.close();
    return path;
  }

  Rect getBounds() {
    if (shapeType == 'rect' && shapeRect != null) return shapeRect!;
    if (shapeType == 'circle' && shapeCenter != null && shapeRadius != null) {
      return Rect.fromCircle(center: shapeCenter!, radius: shapeRadius!);
    }
    if (points.isEmpty) return Rect.zero;
    double minX = points.first.x;
    double maxX = points.first.x;
    double minY = points.first.y;
    double maxY = points.first.y;
    for (final p in points) {
      if (p.x < minX) minX = p.x;
      if (p.x > maxX) maxX = p.x;
      if (p.y < minY) minY = p.y;
      if (p.y > maxY) maxY = p.y;
    }
    return Rect.fromLTRB(minX - size, minY - size, maxX + size, maxY + size);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'tool': toolId.id,
        'color': colorValue,
        'size': size,
        'pe': pressureEnabled,
        'sm': smoothing,
        'st': streamline,
        'th': thinning,
        if (shapeType != null) 'shapeType': shapeType,
        if (shapeRect != null)
          'shapeRect': [
            shapeRect!.left,
            shapeRect!.top,
            shapeRect!.width,
            shapeRect!.height,
          ],
        if (shapeCenter != null) 'shapeCenter': [shapeCenter!.dx, shapeCenter!.dy],
        if (shapeRadius != null) 'shapeRadius': shapeRadius,
        if (layer != null && layer!.isNotEmpty) 'layer': layer,
        'points': points.map((p) => p.toJson()).toList(),
      };

  factory StudyStroke.fromJson(Map<String, dynamic> json) {
    final rawPoints = json['points'] as List<dynamic>? ?? const [];
    Rect? rect;
    if (json['shapeRect'] is List && (json['shapeRect'] as List).length == 4) {
      final r = (json['shapeRect'] as List).map((e) => mindParseDouble(e)).toList();
      rect = Rect.fromLTWH(r[0], r[1], r[2], r[3]);
    }
    Offset? center;
    if (json['shapeCenter'] is List && (json['shapeCenter'] as List).length == 2) {
      final c = (json['shapeCenter'] as List).map((e) => mindParseDouble(e)).toList();
      center = Offset(c[0], c[1]);
    }

    return StudyStroke(
      id: json['id']?.toString() ?? '',
      toolId: StudyToolType.fromId(json['tool']),
      colorValue: mindParseInt(json['color'], fallback: 0xFF0F172A),
      size: mindParseDouble(json['size'], fallback: 4.0),
      pressureEnabled: mindParseBool(json['pe'], fallback: true),
      smoothing: mindParseDouble(json['sm'], fallback: 0.55),
      streamline: mindParseDouble(json['st'], fallback: 0.55),
      thinning: mindParseDouble(json['th'], fallback: 0.45),
      shapeType: json['shapeType']?.toString(),
      shapeRect: rect,
      shapeCenter: center,
      shapeRadius: json['shapeRadius'] == null
          ? null
          : mindParseDouble(json['shapeRadius']),
      layer: json['layer']?.toString(),
      points: rawPoints
          .whereType<Map>()
          .map((m) => StudyPoint.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
    );
  }
}

/// Movable typed annotation card placed directly on a study canvas page.
class StudyTextBox {
  StudyTextBox({
    required this.id,
    required this.x,
    required this.y,
    this.width = 280,
    required this.text,
    this.fontSize = 15,
    this.colorValue = 0xFF0F172A,
    this.isBold = false,
  });

  final String id;
  double x;
  double y;
  double width;
  String text;
  double fontSize;
  int colorValue;
  bool isBold;

  Map<String, dynamic> toJson() => {
        'id': id,
        'x': x,
        'y': y,
        'width': width,
        'text': text,
        'fontSize': fontSize,
        'color': colorValue,
        'isBold': isBold,
      };

  factory StudyTextBox.fromJson(Map<String, dynamic> json) {
    return StudyTextBox(
      id: json['id']?.toString() ?? '',
      x: mindParseDouble(json['x'], fallback: 40),
      y: mindParseDouble(json['y'], fallback: 40),
      width: mindParseDouble(json['width'], fallback: 280),
      text: json['text']?.toString() ?? '',
      fontSize: mindParseDouble(json['fontSize'], fallback: 15),
      colorValue: mindParseInt(json['color'], fallback: 0xFF0F172A),
      isBold: mindParseBool(json['isBold']),
    );
  }
}

/// Image embedded on a study page (URL or base64 data URI) so students can annotate
/// diagrams, textbook screenshots, or lecture slides directly with ink & highlighter.
class StudyImageBox {
  StudyImageBox({
    required this.id,
    required this.urlOrBase64,
    required this.x,
    required this.y,
    this.width = 360,
    this.height = 240,
  });

  final String id;
  String urlOrBase64;
  double x;
  double y;
  double width;
  double height;

  Rect get rect => Rect.fromLTWH(x, y, width, height);

  Map<String, dynamic> toJson() => {
        'id': id,
        'src': urlOrBase64,
        'dataUrl': urlOrBase64,
        'x': x,
        'y': y,
        'width': width,
        'height': height,
      };

  factory StudyImageBox.fromJson(Map<String, dynamic> json) {
    final srcVal = json['src']?.toString().trim() ?? '';
    final dataUrlVal = json['dataUrl']?.toString().trim() ?? '';
    return StudyImageBox(
      id: json['id']?.toString() ?? '',
      urlOrBase64: srcVal.isNotEmpty ? srcVal : dataUrlVal,
      x: mindParseDouble(json['x'], fallback: 60),
      y: mindParseDouble(json['y'], fallback: 80),
      width: mindParseDouble(json['width'], fallback: 360),
      height: mindParseDouble(json['height'], fallback: 240),
    );
  }
}

/// Pinned margin comment / sticky annotation attached to a Study Canvas page.
class StudyCommentPin {
  const StudyCommentPin({
    required this.id,
    required this.x,
    required this.y,
    required this.text,
    this.colorValue = 0xFFF59E0B,
    this.resolved = false,
    this.createdAt,
  });

  final String id;
  final double x;
  final double y;
  final String text;
  final int colorValue;
  final bool resolved;
  final String? createdAt;

  Color get color => Color(colorValue);

  StudyCommentPin copyWith({
    String? id,
    double? x,
    double? y,
    String? text,
    int? colorValue,
    bool? resolved,
    String? createdAt,
  }) {
    return StudyCommentPin(
      id: id ?? this.id,
      x: x ?? this.x,
      y: y ?? this.y,
      text: text ?? this.text,
      colorValue: colorValue ?? this.colorValue,
      resolved: resolved ?? this.resolved,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'x': x,
        'y': y,
        'text': text,
        'color': colorValue,
        'resolved': resolved,
        if (createdAt != null) 'createdAt': createdAt,
      };

  factory StudyCommentPin.fromJson(Map<String, dynamic> json) {
    return StudyCommentPin(
      id: json['id']?.toString() ?? '',
      x: mindParseDouble(json['x'], fallback: 60),
      y: mindParseDouble(json['y'], fallback: 60),
      text: json['text']?.toString() ?? '',
      colorValue: mindParseInt(json['color'], fallback: 0xFFF59E0B),
      resolved: mindParseBool(json['resolved']),
      createdAt: json['createdAt']?.toString(),
    );
  }
}

/// Clickable saved Canvas Marker pinned at an exact coordinate on any PDF/Study page.
/// Supports unlimited (150-200+) independent canvases linked directly to page positions.
class StudyCanvasPin {
  const StudyCanvasPin({
    required this.id,
    required this.x,
    required this.y,
    required this.title,
    this.colorValue = 0xFF06B6D4,
    this.createdAt,
  });

  final String id;
  final double x;
  final double y;
  final String title;
  final int colorValue;
  final String? createdAt;

  Color get color => Color(colorValue);

  Map<String, dynamic> toJson() => {
        'id': id,
        'x': x,
        'y': y,
        'title': title,
        'color': colorValue,
        if (createdAt != null) 'createdAt': createdAt,
      };

  factory StudyCanvasPin.fromJson(Map<String, dynamic> json) => StudyCanvasPin(
        id: json['id']?.toString() ?? '',
        x: mindParseDouble(json['x'], fallback: 60),
        y: mindParseDouble(json['y'], fallback: 60),
        title: json['title']?.toString() ?? 'Saved Canvas',
        colorValue: mindParseInt(json['color'], fallback: 0xFF06B6D4),
        createdAt: json['createdAt']?.toString(),
      );
}

/// Single page inside a multi-page Study Notebook (default A4 aspect 1000 x 1414).
class StudyPage {
  StudyPage({
    required this.id,
    this.width = 1000,
    this.height = 1414,
    this.paperPattern = PaperPattern.lined,
    this.paperColorValue = 0xFFFFFFFF,
    List<StudyStroke>? strokes,
    List<StudyTextBox>? textBoxes,
    List<StudyImageBox>? images,
    List<StudyCommentPin>? comments,
    List<StudyCanvasPin>? canvasPins,
    this.isBookmarked = false,
    this.pdfPageNumber,
    this.outlineTitle,
  })  : strokes = strokes ?? [],
        textBoxes = textBoxes ?? [],
        images = images ?? [],
        comments = comments ?? [],
        canvasPins = canvasPins ?? [];

  final String id;
  final double width;
  double height;
  PaperPattern paperPattern;
  int paperColorValue;
  final List<StudyStroke> strokes;
  final List<StudyTextBox> textBoxes;
  final List<StudyImageBox> images;
  final List<StudyCommentPin> comments;
  final List<StudyCanvasPin> canvasPins;
  bool isBookmarked;
  int? pdfPageNumber;
  String? outlineTitle;

  Size get size => Size(width, height);
  Color get paperColor => Color(paperColorValue);

  Map<String, dynamic> toJson() => {
        'id': id,
        'width': width,
        'height': height,
        'paperPattern': paperPattern.apiValue,
        'paperColor': '#${paperColorValue.toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
        'strokes': strokes.map((s) => s.toJson()).toList(),
        'textBoxes': textBoxes.map((t) => t.toJson()).toList(),
        'images': images.map((img) => img.toJson()).toList(),
        if (comments.isNotEmpty)
          'comments': comments.map((c) => c.toJson()).toList(),
        if (canvasPins.isNotEmpty)
          'canvasPins': canvasPins.map((c) => c.toJson()).toList(),
        if (isBookmarked) 'isBookmarked': true,
        if (pdfPageNumber != null) 'pdfPageNumber': pdfPageNumber,
        if (outlineTitle != null && outlineTitle!.isNotEmpty)
          'outlineTitle': outlineTitle,
      };

  factory StudyPage.fromJson(Map<String, dynamic> json) {
    final rawColor = json['paperColor'];
    int colorVal = 0xFFFFFFFF;
    if (rawColor is int) {
      colorVal = rawColor;
    } else if (rawColor is String && rawColor.trim().isNotEmpty) {
      final hex = rawColor.trim().replaceFirst('#', '');
      if (hex.length == 6) {
        colorVal = int.tryParse('FF$hex', radix: 16) ?? 0xFFFFFFFF;
      } else if (hex.length == 8) {
        colorVal = int.tryParse(hex, radix: 16) ?? 0xFFFFFFFF;
      }
    }

    final rawStrokes = json['strokes'] as List<dynamic>? ?? const [];
    final rawBoxes = json['textBoxes'] as List<dynamic>? ?? const [];
    final rawImages = json['images'] as List<dynamic>? ?? const [];
    final rawComments = json['comments'] as List<dynamic>? ?? const [];
    final rawCanvasPins = json['canvasPins'] as List<dynamic>? ?? const [];
    final rawOutline = json['outlineTitle']?.toString().trim();

    return StudyPage(
      id: json['id']?.toString() ?? '',
      width: mindParseDouble(json['width'], fallback: 1000),
      height: mindParseDouble(json['height'], fallback: 1414),
      paperPattern: PaperPattern.fromApi(json['paperPattern']),
      paperColorValue: colorVal,
      strokes: rawStrokes
          .whereType<Map>()
          .map((m) => StudyStroke.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
      textBoxes: rawBoxes
          .whereType<Map>()
          .map((m) => StudyTextBox.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
      images: rawImages
          .whereType<Map>()
          .map((m) => StudyImageBox.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
      comments: rawComments
          .whereType<Map>()
          .map((m) => StudyCommentPin.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
      canvasPins: rawCanvasPins
          .whereType<Map>()
          .map((m) => StudyCanvasPin.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
      isBookmarked: mindParseBool(json['isBookmarked']),
      pdfPageNumber: json['pdfPageNumber'] == null
          ? null
          : mindParseInt(json['pdfPageNumber']),
      outlineTitle: (rawOutline != null && rawOutline.isNotEmpty) ? rawOutline : null,
    );
  }
}

/// Complete multi-page study document stored in `notes.canvas_json`.
class StudyDocument {
  StudyDocument({
    this.version = 1,
    this.activePageIndex = 0,
    required this.pages,
    this.darkPaper = false,
    this.sourcePdfName,
    this.sourcePdfUrl,
    this.thumbnailUrl,
  });

  final int version;
  int activePageIndex;
  final List<StudyPage> pages;
  bool darkPaper;
  String? sourcePdfName;
  String? sourcePdfUrl;
  String? thumbnailUrl;

  factory StudyDocument.empty({PaperPattern pattern = PaperPattern.lined}) {
    return StudyDocument(
      version: 1,
      activePageIndex: 0,
      pages: [
        StudyPage(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          paperPattern: pattern,
        ),
      ],
    );
  }

  Map<String, dynamic> toJson() => {
        'version': version,
        'activePageIndex': activePageIndex,
        'pages': pages.map((p) => p.toJson()).toList(),
        if (darkPaper) 'darkPaper': true,
        if (sourcePdfName != null && sourcePdfName!.isNotEmpty)
          'sourcePdfName': sourcePdfName,
        if (sourcePdfUrl != null && sourcePdfUrl!.isNotEmpty)
          'sourcePdfUrl': sourcePdfUrl,
        if (thumbnailUrl != null && thumbnailUrl!.isNotEmpty)
          'thumbnailUrl': thumbnailUrl,
      };

  String toJsonString() => jsonEncode(toJson());

  factory StudyDocument.fromDynamic(
    dynamic raw, {
    PaperPattern fallbackPattern = PaperPattern.lined,
  }) {
    if (raw == null) {
      return StudyDocument.empty(pattern: fallbackPattern);
    }
    Map<String, dynamic>? map;
    if (raw is Map) {
      map = Map<String, dynamic>.from(raw);
    } else if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          map = Map<String, dynamic>.from(decoded);
        }
      } catch (_) {}
    }

    if (map == null) {
      return StudyDocument.empty(pattern: fallbackPattern);
    }

    final rawPages = map['pages'] as List<dynamic>? ?? const [];
    final pages = rawPages
        .whereType<Map>()
        .map((m) => StudyPage.fromJson(Map<String, dynamic>.from(m)))
        .toList();

    final darkPaper = mindParseBool(map['darkPaper']);
    final rawPdfName = map['sourcePdfName']?.toString().trim();
    final rawPdfUrl = map['sourcePdfUrl']?.toString().trim();
    final rawThumbUrl = map['thumbnailUrl']?.toString().trim();
    final pdfName = (rawPdfName != null && rawPdfName.isNotEmpty) ? rawPdfName : null;
    final pdfUrl = (rawPdfUrl != null && rawPdfUrl.isNotEmpty) ? rawPdfUrl : null;
    final thumbUrl = (rawThumbUrl != null && rawThumbUrl.isNotEmpty) ? rawThumbUrl : null;

    if (pages.isEmpty) {
      return StudyDocument(
        version: mindParseInt(map['version'], fallback: 1),
        activePageIndex: 0,
        pages: [
          StudyPage(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            paperPattern: fallbackPattern,
          ),
        ],
        darkPaper: darkPaper,
        sourcePdfName: pdfName,
        sourcePdfUrl: pdfUrl,
        thumbnailUrl: thumbUrl,
      );
    }

    final idx = mindParseInt(map['activePageIndex'])
        .clamp(0, pages.length - 1);

    return StudyDocument(
      version: mindParseInt(map['version'], fallback: 1),
      activePageIndex: idx,
      pages: pages,
      darkPaper: darkPaper,
      sourcePdfName: pdfName,
      sourcePdfUrl: pdfUrl,
      thumbnailUrl: thumbUrl,
    );
  }
}
