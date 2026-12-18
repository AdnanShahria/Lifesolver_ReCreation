import 'dart:ui';

import '../models/study_canvas_models.dart';

/// Atomic Undo/Redo history entries modeled after Saber's `EditorHistory`.
sealed class StudyHistoryEntry {
  const StudyHistoryEntry();
}

class AddStrokesHistory extends StudyHistoryEntry {
  const AddStrokesHistory(this.pageIndex, this.strokes);
  final int pageIndex;
  final List<StudyStroke> strokes;
}

class EraseStrokesHistory extends StudyHistoryEntry {
  const EraseStrokesHistory(this.pageIndex, this.strokes);
  final int pageIndex;
  final List<StudyStroke> strokes;
}

class MoveStrokesHistory extends StudyHistoryEntry {
  const MoveStrokesHistory(this.pageIndex, this.strokeIds, this.delta);
  final int pageIndex;
  final List<String> strokeIds;
  final Offset delta;
}

class RecolorStrokesHistory extends StudyHistoryEntry {
  const RecolorStrokesHistory(this.pageIndex, this.previousColors, this.newColor);
  final int pageIndex;
  final Map<String, int> previousColors;
  final int newColor;
}

class AddTextBoxHistory extends StudyHistoryEntry {
  const AddTextBoxHistory(this.pageIndex, this.box);
  final int pageIndex;
  final StudyTextBox box;
}

class DeleteTextBoxHistory extends StudyHistoryEntry {
  const DeleteTextBoxHistory(this.pageIndex, this.box);
  final int pageIndex;
  final StudyTextBox box;
}

class StudyCanvasHistory {
  static const int maxEntries = 100;

  final List<StudyHistoryEntry> _undoStack = [];
  final List<StudyHistoryEntry> _redoStack = [];

  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;

  void record(StudyHistoryEntry entry) {
    _undoStack.add(entry);
    if (_undoStack.length > maxEntries) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
  }

  /// Removes the most recent single-stroke addition when two-finger zoom/pan
  /// cancels an accidental palm touch (Saber pattern).
  StudyStroke? popAccidentalSingleStroke(int pageIndex) {
    if (_undoStack.isEmpty) return null;
    final last = _undoStack.last;
    if (last is AddStrokesHistory &&
        last.pageIndex == pageIndex &&
        last.strokes.length == 1) {
      _undoStack.removeLast();
      return last.strokes.first;
    }
    return null;
  }

  StudyHistoryEntry? popUndo() {
    if (_undoStack.isEmpty) return null;
    final entry = _undoStack.removeLast();
    _redoStack.add(entry);
    return entry;
  }

  StudyHistoryEntry? popRedo() {
    if (_redoStack.isEmpty) return null;
    final entry = _redoStack.removeLast();
    _undoStack.add(entry);
    return entry;
  }
}
