import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';

import 'floating_canvas_sheet.dart';
import 'mind_tool_icons.dart';

const List<int> kMarkerColors = [
  0xFF06B6D4,
  0xFF8B5CF6,
  0xFFF59E0B,
  0xFF10B981,
  0xFFF43F5E,
  0xFF3B82F6,
];

/// Unlimited Multi-Canvas Marks & Rounded Note Markers bar for Flutter.
/// Attach to ANY PDF/Study Canvas page, Note editor, MCQ, or CQ view.
/// Supports 150-200+ saved canvases & rounded note marks per scope, persisted offline.
class MultiCanvasMarkersBar extends StatefulWidget {
  const MultiCanvasMarkersBar({
    super.key,
    required this.scopeKey,
    this.label = 'Marks',
    this.dark = true,
    this.onOpenCanvas,
  });

  final String scopeKey;
  final String label;
  final bool dark;
  final void Function(String canvasId, String title)? onOpenCanvas;

  @override
  State<MultiCanvasMarkersBar> createState() => _MultiCanvasMarkersBarState();
}

class _MultiCanvasMarkersBarState extends State<MultiCanvasMarkersBar> {
  List<Map<String, dynamic>> _canvasMarks = [];
  List<Map<String, dynamic>> _noteMarks = [];
  String? _openCanvasId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant MultiCanvasMarkersBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scopeKey != widget.scopeKey) _load();
  }

  Future<File> _file() async {
    final dir = await getApplicationDocumentsDirectory();
    final safe = widget.scopeKey.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return File('${dir.path}/ls_markers_$safe.json');
  }

  Future<void> _load() async {
    try {
      final f = await _file();
      if (!await f.exists()) {
        if (mounted) {
          setState(() {
            _canvasMarks = [];
            _noteMarks = [];
          });
        }
        return;
      }
      final raw = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _canvasMarks = ((raw['canvasMarks'] as List?) ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        _noteMarks = ((raw['noteMarks'] as List?) ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      });
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final f = await _file();
      await f.writeAsString(jsonEncode({
        'canvasMarks': _canvasMarks,
        'noteMarks': _noteMarks,
      }));
    } catch (_) {}
  }

  void _addCanvasMark() {
    final num = _canvasMarks.length + 1;
    final id = 'cv_${DateTime.now().millisecondsSinceEpoch}';
    final mark = <String, dynamic>{
      'id': id,
      'title': 'Canvas #$num',
      'color': kMarkerColors[(num - 1) % kMarkerColors.length],
    };
    setState(() {
      _canvasMarks = [..._canvasMarks, mark];
      _openCanvasId = id;
    });
    _save();
    if (widget.onOpenCanvas != null) {
      widget.onOpenCanvas!(id, mark['title'] as String);
    } else {
      _openCanvasModal(mark);
    }
  }

  void _openCanvasModal(Map<String, dynamic> mark) {
    final id = mark['id'].toString();
    final title = mark['title']?.toString() ?? 'Saved Canvas';
    if (widget.onOpenCanvas != null) {
      widget.onOpenCanvas!(id, title);
      return;
    }
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close Canvas',
      barrierColor: Colors.black54,
      pageBuilder: (ctx, _, __) => Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            FloatingCanvasOverlay(
              storageKey: '${widget.scopeKey}_$id',
              title: title,
              onClose: () => Navigator.of(ctx).pop(),
            ),
          ],
        ),
      ),
    );
  }

  void _addNoteMark() {
    final num = _noteMarks.length + 1;
    final mark = <String, dynamic>{
      'id': 'nt_${DateTime.now().millisecondsSinceEpoch}',
      'title': 'Note #$num',
      'content': '',
      'color': kMarkerColors[(num + 1) % kMarkerColors.length],
    };
    setState(() => _noteMarks = [..._noteMarks, mark]);
    _save();
    _openNotePopup(mark);
  }

  Future<void> _openNotePopup(Map<String, dynamic> mark) async {
    final titleCtrl = TextEditingController(text: mark['title']?.toString() ?? '');
    final bodyCtrl = TextEditingController(text: mark['content']?.toString() ?? '');
    int colorVal = (mark['color'] as num?)?.toInt() ?? kMarkerColors.first;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF101423),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            14,
            18,
            MediaQuery.viewInsetsOf(ctx).bottom + 18,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Color(colorVal),
                      shape: BoxShape.circle,
                    ),
                    child: const Text(
                      'N',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: titleCtrl,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        hintText: 'Note title',
                        hintStyle: TextStyle(color: Colors.white38),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.trash2, size: 17, color: Color(0xFFF43F5E)),
                    onPressed: () {
                      setState(() => _noteMarks.removeWhere((m) => m['id'] == mark['id']));
                      _save();
                      Navigator.of(ctx).pop();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: kMarkerColors.map((cv) {
                  return GestureDetector(
                    onTap: () => setSheet(() => colorVal = cv),
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: Color(cv),
                        shape: BoxShape.circle,
                        border: colorVal == cv ? Border.all(color: Colors.white, width: 2.2) : null,
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: bodyCtrl,
                maxLines: 5,
                autofocus: true,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Write your pinned note for this marker...',
                  hintStyle: const TextStyle(color: Colors.white38),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.06),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    setState(() {
                      _noteMarks = _noteMarks.map((m) {
                        if (m['id'] != mark['id']) return m;
                        return {
                          ...m,
                          'title': titleCtrl.text.trim().isEmpty ? 'Note' : titleCtrl.text.trim(),
                          'content': bodyCtrl.text,
                          'color': colorVal,
                        };
                      }).toList();
                    });
                    _save();
                    Navigator.of(ctx).pop();
                  },
                  child: const Text('Save Note Mark'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAllMarksSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0F1320),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.72),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Saved Marks (${_canvasMarks.length} Canvas · ${_noteMarks.length} Notes)',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _addCanvasMark();
                        },
                        icon: const Icon(LucideIcons.plus, size: 15),
                        label: const Text('New Canvas'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _addNoteMark();
                        },
                        icon: const Icon(LucideIcons.stickyNote, size: 15),
                        label: const Text('New Note'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final cm in _canvasMarks)
                        ListTile(
                          dense: true,
                          leading: CircleAvatar(
                            radius: 13,
                            backgroundColor: Color((cm['color'] as num?)?.toInt() ?? 0xFF06B6D4),
                            child: const MindToolIcon(kind: 'pen', size: 13, color: Colors.white, active: true),
                          ),
                          title: Text(cm['title']?.toString() ?? 'Canvas', style: const TextStyle(color: Colors.white, fontSize: 13)),
                          trailing: IconButton(
                            icon: const Icon(LucideIcons.trash2, size: 15, color: Colors.white54),
                            onPressed: () {
                              setState(() => _canvasMarks.removeWhere((x) => x['id'] == cm['id']));
                              _save();
                              Navigator.of(ctx).pop();
                            },
                          ),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            _openCanvasModal(cm);
                          },
                        ),
                      for (final nm in _noteMarks)
                        ListTile(
                          dense: true,
                          leading: CircleAvatar(
                            radius: 13,
                            backgroundColor: Color((nm['color'] as num?)?.toInt() ?? 0xFFF59E0B),
                            child: const Text('N', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                          ),
                          title: Text(nm['title']?.toString() ?? 'Note', style: const TextStyle(color: Colors.white, fontSize: 13)),
                          subtitle: (nm['content']?.toString().isNotEmpty ?? false)
                              ? Text(
                                  nm['content'].toString(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white54, fontSize: 11),
                                )
                              : null,
                          trailing: IconButton(
                            icon: const Icon(LucideIcons.trash2, size: 15, color: Colors.white54),
                            onPressed: () {
                              setState(() => _noteMarks.removeWhere((x) => x['id'] == nm['id']));
                              _save();
                              Navigator.of(ctx).pop();
                            },
                          ),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            _openNotePopup(nm);
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = _canvasMarks.length + _noteMarks.length;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: widget.dark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: widget.dark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.label.toUpperCase(),
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
                color: widget.dark ? Colors.white54 : Colors.black54,
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: _addCanvasMark,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF06B6D4).withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0xFF06B6D4).withValues(alpha: 0.45)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    MindToolIcon(kind: 'pen', size: 12, color: Color(0xFF22D3EE)),
                    SizedBox(width: 4),
                    Text('+ Canvas', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF22D3EE))),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 6),
            InkWell(
              onTap: _addNoteMark,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.45)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.stickyNote, size: 12, color: Color(0xFFFBBF24)),
                    SizedBox(width: 4),
                    Text('+ Note', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFFFBBF24))),
                  ],
                ),
              ),
            ),
            for (int i = 0; i < _canvasMarks.length && i < 4; i++) ...[
              const SizedBox(width: 5),
              GestureDetector(
                onTap: () => _openCanvasModal(_canvasMarks[i]),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                  decoration: BoxDecoration(
                    color: Color((_canvasMarks[i]['color'] as num?)?.toInt() ?? 0xFF06B6D4).withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Color((_canvasMarks[i]['color'] as num?)?.toInt() ?? 0xFF06B6D4),
                      width: _openCanvasId == _canvasMarks[i]['id'] ? 1.8 : 1.0,
                    ),
                  ),
                  child: Text(
                    'C${i + 1}',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Color((_canvasMarks[i]['color'] as num?)?.toInt() ?? 0xFF06B6D4),
                    ),
                  ),
                ),
              ),
            ],
            for (int i = 0; i < _noteMarks.length && i < 4; i++) ...[
              const SizedBox(width: 5),
              GestureDetector(
                onTap: () => _openNotePopup(_noteMarks[i]),
                child: Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Color((_noteMarks[i]['color'] as num?)?.toInt() ?? 0xFFF59E0B),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    'N${i + 1}',
                    style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                ),
              ),
            ],
            if (total > 0) ...[
              const SizedBox(width: 6),
              InkWell(
                onTap: _showAllMarksSheet,
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'All ($total)',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: widget.dark ? Colors.white : Colors.black87,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
