import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Note format types supported by Mind.
enum NoteType {
  note('note', 'Quick Note'),
  checklist('checklist', 'Checklist'),
  studyCanvas('study_canvas', 'Study Canvas');

  const NoteType(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static NoteType fromApi(dynamic raw) {
    final v = raw?.toString().trim().toLowerCase();
    for (final t in NoteType.values) {
      if (t.apiValue == v) return t;
    }
    return NoteType.note;
  }
}

/// Top-level views inside Mind.
enum MindView {
  all('all', 'All'),
  notes('notes', 'Notes'),
  study('study', 'Study'),
  flashcards('flashcards', 'Cards'),
  mcq('mcq', 'MCQ'),
  important('important', 'Important'),
  pinned('pinned', 'Pinned'),
  archived('archived', 'Archive'),
  trash('trash', 'Trash');

  const MindView(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

/// Layout style for notes list.
enum MindLayoutMode {
  grid('grid', 'Grid'),
  list('list', 'List');

  const MindLayoutMode(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

/// Paper templates ported & expanded from Saber's `CanvasBackgroundPattern`.
enum PaperPattern {
  none('none', 'Blank', LucideIcons.file),
  lined('lined', 'Ruled', LucideIcons.alignJustify),
  college('college', 'College', LucideIcons.notebookText),
  grid('grid', 'Grid', LucideIcons.grid3x3),
  dots('dots', 'Dot Grid', LucideIcons.grip),
  cornell('cornell', 'Cornell', LucideIcons.columns2),
  staffs('staffs', 'Staffs', LucideIcons.music);

  const PaperPattern(this.apiValue, this.label, this.icon);
  final String apiValue;
  final String label;
  final IconData icon;

  static PaperPattern fromApi(dynamic raw) {
    final v = raw?.toString().trim().toLowerCase();
    for (final p in PaperPattern.values) {
      if (p.apiValue == v) return p;
    }
    return PaperPattern.none;
  }
}

/// Drawing & annotation tools ported from Saber.
enum StudyToolType {
  ballpointPen('ballpoint_pen', 'Pen', LucideIcons.pen),
  pencil('pencil', 'Pencil', LucideIcons.pencil),
  highlighter('highlighter', 'Highlight', LucideIcons.highlighter),
  shapePen('shape_pen', 'Shape', LucideIcons.shapes),
  laserPointer('laser_pointer', 'Laser', LucideIcons.wand2),
  eraser('eraser', 'Eraser', LucideIcons.eraser),
  lasso('lasso', 'Lasso', LucideIcons.lasso),
  textBox('text_box', 'Text', LucideIcons.type),
  comment('comment', 'Comment', LucideIcons.messageSquarePlus),
  pan('pan', 'Pan', LucideIcons.hand);

  const StudyToolType(this.id, this.label, this.icon);
  final String id;
  final String label;
  final IconData icon;

  static StudyToolType fromId(dynamic raw) {
    final v = raw?.toString().trim().toLowerCase();
    if (v == 'fountain_pen') return StudyToolType.ballpointPen;
    for (final t in StudyToolType.values) {
      if (t.id == v) return t;
    }
    return StudyToolType.ballpointPen;
  }
}

/// Google Keep-inspired adaptive card accent colors tailored to CyberNoir / Snow Slate.
enum MindNoteColor {
  defaultColor('default', 'Default', null, null),
  violet('violet', 'Violet', Color(0xFF7C3AED), Color(0xFF8B5CF6)),
  cyan('cyan', 'Cyan', Color(0xFF0891B2), Color(0xFF22D3EE)),
  emerald('emerald', 'Emerald', Color(0xFF059669), Color(0xFF34D399)),
  amber('amber', 'Amber', Color(0xFFD97706), Color(0xFFFBBF24)),
  rose('rose', 'Rose', Color(0xFFE11D48), Color(0xFFFB7185)),
  indigo('indigo', 'Indigo', Color(0xFF4F46E5), Color(0xFF818CF8)),
  teal('teal', 'Teal', Color(0xFF0D9488), Color(0xFF2DD4BF));

  const MindNoteColor(this.key, this.label, this.lightAccent, this.darkAccent);
  final String key;
  final String label;
  final Color? lightAccent;
  final Color? darkAccent;

  static MindNoteColor fromKey(dynamic raw) {
    final v = raw?.toString().trim().toLowerCase();
    for (final c in MindNoteColor.values) {
      if (c.key == v) return c;
    }
    return MindNoteColor.defaultColor;
  }

  Color? accentFor(bool isDark) => isDark ? darkAccent : lightAccent;
}

bool mindParseBool(dynamic value, {bool fallback = false}) {
  if (value == null) return fallback;
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final s = value.trim().toLowerCase();
    if (s == 'true' || s == '1') return true;
    if (s == 'false' || s == '0' || s.isEmpty) return false;
  }
  return fallback;
}

int mindParseInt(dynamic value, {int fallback = 0}) {
  if (value == null) return fallback;
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? fallback;
  return fallback;
}

double mindParseDouble(dynamic value, {double fallback = 0.0}) {
  if (value == null) return fallback;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim()) ?? fallback;
  return fallback;
}
