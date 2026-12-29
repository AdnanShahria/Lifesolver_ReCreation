import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';

/// Draggable Glassmorphic Floating Study Note + JSON MCQ/Flashcards Overlay
/// for Android & Tablet Study Canvas (matching Web Floating Sticky Notes + PageStudyItemsPanel).
class FloatingStudyNoteOverlay extends StatefulWidget {
  const FloatingStudyNoteOverlay({
    super.key,
    required this.noteId,
    required this.pageNumber,
    required this.onClose,
  });

  final String noteId;
  final int pageNumber;
  final VoidCallback onClose;

  @override
  State<FloatingStudyNoteOverlay> createState() => _FloatingStudyNoteOverlayState();
}

class _FloatingStudyNoteOverlayState extends State<FloatingStudyNoteOverlay> {
  static const _mcqTemplate = '''[
  {
    "question": "",
    "options": ["", "", "", ""],
    "correctIndex": 0,
    "explanation": ""
  }
]''';

  static const _cardTemplate = '''[
  {
    "front": "",
    "back": ""
  }
]''';

  static Offset? _lastPos;
  static Size? _lastWinSize;
  static bool _layoutLoadedFromDisk = false;

  Offset _pos = _lastPos ?? const Offset(18, 92);
  Size? _winSize = _lastWinSize;
  bool _userMoved = false;
  bool _userResized = false;
  String _tab = 'notes'; // 'notes' | 'mcq' | 'cards'
  bool _showJson = false;

  final _noteDraftCtrl = TextEditingController();
  final _jsonCtrl = TextEditingController();

  List<Map<String, dynamic>> _stickyNotes = [];
  List<Map<String, dynamic>> _mcqs = [];
  List<Map<String, dynamic>> _cards = [];
  final Map<String, int> _selectedAnswers = {};
  final Set<String> _flippedCards = {};

  @override
  void initState() {
    super.initState();
    if (_lastPos != null) _pos = _lastPos!;
    if (_lastWinSize != null) _winSize = _lastWinSize;
    if (!_layoutLoadedFromDisk) {
      _loadLayout();
    }
    _load();
  }

  @override
  void didUpdateWidget(covariant FloatingStudyNoteOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.noteId != widget.noteId) {
      _load();
    }
  }

  Future<File> _layoutFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/ls_float_note_layout.json');
  }

  Future<void> _loadLayout() async {
    _layoutLoadedFromDisk = true;
    try {
      final f = await _layoutFile();
      if (!await f.exists()) return;
      final data = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      final x = (data['x'] as num?)?.toDouble();
      final y = (data['y'] as num?)?.toDouble();
      final w = (data['w'] as num?)?.toDouble();
      final h = (data['h'] as num?)?.toDouble();
      if (!mounted) return;
      setState(() {
        if (!_userMoved && x != null && y != null && x.isFinite && y.isFinite) {
          final loadedPos = Offset(x, y);
          _pos = loadedPos;
          _lastPos = loadedPos;
        }
        if (!_userResized &&
            w != null &&
            h != null &&
            w.isFinite &&
            h.isFinite &&
            w >= 220 &&
            h >= 200) {
          final loadedSize = Size(w, h);
          _winSize = loadedSize;
          _lastWinSize = loadedSize;
        }
      });
    } catch (_) {}
  }

  Future<void> _saveLayout() async {
    try {
      final f = await _layoutFile();
      await f.writeAsString(jsonEncode({
        'x': _pos.dx,
        'y': _pos.dy,
        if (_winSize != null) 'w': _winSize!.width,
        if (_winSize != null) 'h': _winSize!.height,
      }));
    } catch (_) {}
  }

  Offset _clampPos(Offset pos, double parentW, double parentH, double w, double h) {
    final maxX = (parentW - w - 8).clamp(8.0, double.infinity);
    final maxY = (parentH - h - 8).clamp(8.0, double.infinity);
    return Offset(
      pos.dx.clamp(8.0, maxX),
      pos.dy.clamp(8.0, maxY),
    );
  }

  @override
  void dispose() {
    _noteDraftCtrl.dispose();
    _jsonCtrl.dispose();
    super.dispose();
  }

  Future<File> _file() async {
    final dir = await getApplicationDocumentsDirectory();
    final safe = widget.noteId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return File('${dir.path}/ls_float_note_$safe.json');
  }

  Future<void> _load() async {
    try {
      final f = await _file();
      if (!await f.exists()) return;
      final data = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _stickyNotes = ((data['stickyNotes'] as List?) ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        _mcqs = ((data['mcqs'] as List?) ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        _cards = ((data['cards'] as List?) ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      });
    } catch (_) {}
  }

  Future<void> _persist() async {
    try {
      final f = await _file();
      await f.writeAsString(jsonEncode({
        'stickyNotes': _stickyNotes,
        'mcqs': _mcqs,
        'cards': _cards,
      }));
    } catch (_) {}
  }

  void _addSticky() {
    final text = _noteDraftCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _stickyNotes = [
        {
          'id': 'sn_${DateTime.now().millisecondsSinceEpoch}',
          'text': text,
          'pageNumber': widget.pageNumber,
          'pinned': false,
        },
        ..._stickyNotes,
      ];
      _noteDraftCtrl.clear();
    });
    _persist();
  }

  void _importJson() {
    try {
      final decoded = jsonDecode(_jsonCtrl.text.trim());
      final list = decoded is List ? decoded : [decoded];
      int count = 0;
      if (_tab == 'mcq') {
        final added = <Map<String, dynamic>>[];
        for (final item in list) {
          if (item is Map && item['question'] is String && item['options'] is List) {
            final qText = item['question'].toString().trim();
            if (qText.isEmpty) continue;
            added.add({
              'id': 'm_${DateTime.now().millisecondsSinceEpoch}_$count',
              'question': qText,
              'options': (item['options'] as List).map((e) => e.toString()).toList(),
              'answerIndex': ((item['correctIndex'] ?? item['answerIndex']) as num?)?.toInt() ?? 0,
              'explanation': item['explanation']?.toString(),
              'pageNumber': (item['pageNumber'] as num?)?.toInt() ?? widget.pageNumber,
            });
            count++;
          }
        }
        if (added.isNotEmpty) {
          setState(() {
            _mcqs = [...added, ..._mcqs];
            _jsonCtrl.clear();
            _showJson = false;
          });
          _persist();
        }
      } else {
        final added = <Map<String, dynamic>>[];
        for (final item in list) {
          if (item is Map && item['front'] is String && item['back'] is String) {
            final front = item['front'].toString().trim();
            final back = item['back'].toString().trim();
            if (front.isEmpty && back.isEmpty) continue;
            added.add({
              'id': 'c_${DateTime.now().millisecondsSinceEpoch}_$count',
              'front': front,
              'back': back,
              'pageNumber': (item['pageNumber'] as num?)?.toInt() ?? widget.pageNumber,
            });
            count++;
          }
        }
        if (added.isNotEmpty) {
          setState(() {
            _cards = [...added, ..._cards];
            _jsonCtrl.clear();
            _showJson = false;
          });
          _persist();
        }
      }
      if (count == 0 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No valid items found in JSON')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invalid JSON format')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pageMcqs = _mcqs.where((m) => m['pageNumber'] == widget.pageNumber).toList();
    final pageCards = _cards.where((c) => c['pageNumber'] == widget.pageNumber).toList();

    return Positioned.fill(
      child: LayoutBuilder(
        builder: (parentCtx, parentBox) {
          final parentW = parentBox.maxWidth.isFinite
              ? parentBox.maxWidth
              : MediaQuery.sizeOf(context).width;
          final parentH = parentBox.maxHeight.isFinite
              ? parentBox.maxHeight
              : MediaQuery.sizeOf(context).height;
          final defaultW = (parentW - 36).clamp(270.0, 380.0);
          final defaultH = (parentH * 0.56).clamp(320.0, 480.0);
          final maxW = (parentW - 16).clamp(220.0, double.infinity);
          final maxH = (parentH - 24).clamp(200.0, double.infinity);
          final width = (_winSize?.width ?? defaultW).clamp(220.0, maxW);
          final height = (_winSize?.height ?? defaultH).clamp(200.0, maxH);
          final clamped = _clampPos(_pos, parentW, parentH, width, height);

          return Stack(
            children: [
              Positioned(
                left: clamped.dx,
                top: clamped.dy,
                width: width,
                height: height,
                child: Stack(
                  children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xD90F172A),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                    boxShadow: const [
                      BoxShadow(color: Color(0x66000000), blurRadius: 32, offset: Offset(0, 14)),
                    ],
                  ),
                  child: Column(
                    children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanUpdate: (d) => setState(() {
                    _userMoved = true;
                    final next = _clampPos(_pos + d.delta, parentW, parentH, width, height);
                    _pos = next;
                    _lastPos = next;
                  }),
                  onPanEnd: (_) => _saveLayout(),
                  onPanCancel: _saveLayout,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      border: Border(
                        bottom: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(LucideIcons.gripHorizontal, size: 15, color: Colors.white.withValues(alpha: 0.65)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Study Note · Page ${widget.pageNumber}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white),
                          ),
                        ),
                        InkWell(
                          onTap: widget.onClose,
                          child: Icon(LucideIcons.x, size: 15, color: Colors.white.withValues(alpha: 0.85)),
                        ),
                      ],
                    ),
                  ),
                ),

                // Tabs
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    children: [
                      _TabChip(
                        label: 'Notes (${_stickyNotes.length})',
                        active: _tab == 'notes',
                        onTap: () => setState(() {
                          _tab = 'notes';
                          _showJson = false;
                        }),
                      ),
                      const SizedBox(width: 4),
                      _TabChip(
                        label: 'MCQ (${pageMcqs.length})',
                        active: _tab == 'mcq',
                        onTap: () => setState(() => _tab = 'mcq'),
                      ),
                      const SizedBox(width: 4),
                      _TabChip(
                        label: 'Cards (${pageCards.length})',
                        active: _tab == 'cards',
                        onTap: () => setState(() => _tab = 'cards'),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                    children: [
                      if (_tab == 'notes') ...[
                        TextField(
                          controller: _noteDraftCtrl,
                          maxLines: 2,
                          style: const TextStyle(color: Colors.white, fontSize: 12),
                          decoration: InputDecoration(
                            hintText: 'Add a quick sticky note...',
                            hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 12),
                            filled: true,
                            fillColor: Colors.white.withValues(alpha: 0.06),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                          ),
                        ),
                        const SizedBox(height: 6),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _addSticky,
                            icon: const Icon(LucideIcons.plus, size: 14),
                            label: const Text('Add Note', style: TextStyle(fontSize: 12)),
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (final n in _stickyNotes)
                          Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.amber.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    n['text']?.toString() ?? '',
                                    style: const TextStyle(color: Colors.white, fontSize: 12),
                                  ),
                                ),
                                InkWell(
                                  onTap: () {
                                    setState(() => _stickyNotes.removeWhere((e) => e['id'] == n['id']));
                                    _persist();
                                  },
                                  child: const Icon(LucideIcons.trash2, size: 14, color: Colors.white70),
                                ),
                              ],
                            ),
                          ),
                      ] else ...[
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () {
                              setState(() {
                                _showJson = !_showJson;
                                if (_jsonCtrl.text.trim().isEmpty) {
                                  _jsonCtrl.text = _tab == 'mcq' ? _mcqTemplate : _cardTemplate;
                                }
                              });
                            },
                            icon: const Icon(LucideIcons.code, size: 13),
                            label: const Text('+ JSON', style: TextStyle(fontSize: 11)),
                          ),
                        ),
                        if (_showJson) ...[
                          TextField(
                            controller: _jsonCtrl,
                            maxLines: 5,
                            style: const TextStyle(color: Color(0xFF67E8F9), fontSize: 11, fontFamily: 'monospace'),
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: Colors.black.withValues(alpha: 0.35),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                            ),
                          ),
                          const SizedBox(height: 6),
                          FilledButton(
                            onPressed: _importJson,
                            child: Text('Import to Page ${widget.pageNumber}', style: const TextStyle(fontSize: 12)),
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (_tab == 'mcq')
                          for (final m in pageMcqs)
                            Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.07),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(m['question']?.toString() ?? '', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                                  const SizedBox(height: 6),
                                  for (int i = 0; i < ((m['options'] as List?)?.length ?? 0); i++)
                                    InkWell(
                                      onTap: () => setState(() => _selectedAnswers[m['id'].toString()] = i),
                                      child: Container(
                                        width: double.infinity,
                                        margin: const EdgeInsets.only(bottom: 4),
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: _selectedAnswers[m['id'].toString()] == null
                                              ? Colors.white.withValues(alpha: 0.05)
                                              : i == m['answerIndex']
                                                  ? const Color(0xFF10B981).withValues(alpha: 0.25)
                                                  : _selectedAnswers[m['id'].toString()] == i
                                                      ? Colors.redAccent.withValues(alpha: 0.25)
                                                      : Colors.white.withValues(alpha: 0.03),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text((m['options'] as List)[i].toString(), style: const TextStyle(color: Colors.white, fontSize: 11)),
                                      ),
                                    ),
                                ],
                              ),
                            )
                        else
                          for (final fc in pageCards)
                            GestureDetector(
                              onTap: () => setState(() {
                                final id = fc['id'].toString();
                                if (!_flippedCards.remove(id)) _flippedCards.add(id);
                              }),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: _flippedCards.contains(fc['id'].toString())
                                      ? Colors.cyan.withValues(alpha: 0.2)
                                      : Colors.white.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                                ),
                                child: Text(
                                  _flippedCards.contains(fc['id'].toString())
                                      ? fc['back']?.toString() ?? ''
                                      : fc['front']?.toString() ?? '',
                                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
          // Right-edge resize handle (X axis)
          Positioned(
            right: 0,
            top: 48,
            bottom: 24,
            width: 10,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanUpdate: (d) => setState(() {
                _userResized = true;
                final next = Size((width + d.delta.dx).clamp(220.0, maxW), height);
                _winSize = next;
                _lastWinSize = next;
              }),
              onPanEnd: (_) => _saveLayout(),
              onPanCancel: _saveLayout,
            ),
          ),
          // Bottom-edge resize handle (Y axis)
          Positioned(
            left: 24,
            right: 24,
            bottom: 0,
            height: 10,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanUpdate: (d) => setState(() {
                _userResized = true;
                final next = Size(width, (height + d.delta.dy).clamp(200.0, maxH));
                _winSize = next;
                _lastWinSize = next;
              }),
              onPanEnd: (_) => _saveLayout(),
              onPanCancel: _saveLayout,
            ),
          ),
          // Bottom-right resize grip (X & Y axes)
          Positioned(
            right: 0,
            bottom: 0,
            width: 28,
            height: 28,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanUpdate: (d) => setState(() {
                _userResized = true;
                final next = Size(
                  (width + d.delta.dx).clamp(220.0, maxW),
                  (height + d.delta.dy).clamp(200.0, maxH),
                );
                _winSize = next;
                _lastWinSize = next;
              }),
              onPanEnd: (_) => _saveLayout(),
              onPanCancel: _saveLayout,
              child: const Align(
                alignment: Alignment.bottomRight,
                child: Padding(
                  padding: EdgeInsets.all(6),
                  child: Icon(
                    LucideIcons.moveDiagonal2,
                    size: 13,
                    color: Colors.white54,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
            ],
          );
        },
      ),
    );
  }
}

class _TabChip extends StatelessWidget {
  const _TabChip({required this.label, required this.active, required this.onTap});
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? const Color(0xFF22D3EE).withValues(alpha: 0.24) : Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: active ? const Color(0xFF67E8F9) : Colors.white70,
            ),
          ),
        ),
      ),
    );
  }
}
