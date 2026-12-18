import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifesolver/finance/theme/finance_theme.dart';
import 'package:lifesolver/mind/canvas/paper_pattern_painter.dart';
import 'package:lifesolver/mind/canvas/saber_color_utils.dart';
import 'package:lifesolver/mind/canvas/shape_detector.dart';
import 'package:lifesolver/mind/canvas/study_canvas_history.dart';
import 'package:lifesolver/mind/models/flashcard.dart';
import 'package:lifesolver/mind/models/mind_enums.dart';
import 'package:lifesolver/mind/models/note_folder.dart';
import 'package:lifesolver/mind/models/note_item.dart';
import 'package:lifesolver/mind/models/study_canvas_models.dart';
import 'package:lifesolver/mind/screens/keep_note_editor_screen.dart';
import 'package:lifesolver/mind/screens/mind_screen.dart';
import 'package:lifesolver/mind/screens/study_canvas_screen.dart';
import 'package:lifesolver/mind/services/mind_api_service.dart';
import 'package:lifesolver/mind/providers/mind_providers.dart';
import 'package:lifesolver/mind/widgets/note_masonry_card.dart';

class _FakeMindApiService extends MindApiService {
  @override
  Future<MindNotesBundle> getNotes({
    MindView view = MindView.all,
    String? folderId,
    String? search,
    String? tag,
  }) async {
    return MindNotesBundle(
      notes: [
        const NoteItem(
          id: 'n1',
          title: 'Cornell Calculus',
          noteType: NoteType.studyCanvas,
          paperPattern: PaperPattern.cornell,
          studySubject: 'MATH 101',
          isPinned: true,
          color: MindNoteColor.violet,
        ),
        const NoteItem(
          id: 'n2',
          title: 'Keep Checklist',
          noteType: NoteType.checklist,
          checklist: [
            ChecklistItem(id: 'c1', text: 'Practice proofs', checked: false),
          ],
          color: MindNoteColor.cyan,
        ),
      ],
      counts: const MindCounts(all: 2, notes: 1, study: 1, pinned: 1, dueFlashcards: 1),
    );
  }

  @override
  Future<List<NoteFolder>> getFolders() async => const [
        NoteFolder(id: 'f1', name: 'University', noteCount: 2),
      ];

  @override
  Future<List<FlashcardItem>> getFlashcards({
    bool dueOnly = false,
    String? deckName,
    String? noteId,
  }) async =>
      const [
        FlashcardItem(
          id: 'fc1',
          front: 'Derivative of sin(x)?',
          back: 'cos(x)',
          deckName: 'MATH 101',
          nextReviewDate: '2026-01-01',
          isDue: true,
        ),
      ];
}

void main() {
  group('Mind Models & Defensive Parsing', () {
    test('NoteItem parses Keep checklist, tags, and boolean flags', () {
      final item = NoteItem.fromJson({
        'id': 'n-1',
        'title': 'Exam Prep',
        'content': 'Chapter 5 review',
        'noteType': 'checklist',
        'checklist': [
          {'id': 'c1', 'text': 'Derive Taylor series', 'checked': 1},
          {'id': 'c2', 'text': 'Solve 10 integrals', 'checked': false},
        ],
        'tags': '["math", "midterm"]',
        'isPinned': 1,
        'isFavorite': 'true',
        'color': 'violet',
      });

      expect(item.noteType, NoteType.checklist);
      expect(item.checklist.length, 2);
      expect(item.checklist.first.checked, isTrue);
      expect(item.checklist.last.checked, isFalse);
      expect(item.tags, ['math', 'midterm']);
      expect(item.isPinned, isTrue);
      expect(item.isFavorite, isTrue);
      expect(item.color, MindNoteColor.violet);
    });

    test('StudyDocument round-trips multi-page strokes and text boxes', () {
      final stroke = StudyStroke(
        id: 's1',
        toolId: StudyToolType.fountainPen,
        colorValue: 0xFF7C3AED,
        size: 4.5,
        points: [
          const StudyPoint(10, 20, 0.5),
          const StudyPoint(50, 80, 0.8),
          const StudyPoint(90, 120, 0.6),
        ],
      );
      final doc = StudyDocument(
        pages: [
          StudyPage(
            id: 'p1',
            paperPattern: PaperPattern.cornell,
            strokes: [stroke],
            textBoxes: [
              StudyTextBox(id: 'tb1', x: 40, y: 60, text: 'Key Theorem'),
            ],
          ),
        ],
      );

      final parsed = StudyDocument.fromDynamic(doc.toJsonString());
      expect(parsed.pages.length, 1);
      expect(parsed.pages.first.paperPattern, PaperPattern.cornell);
      expect(parsed.pages.first.strokes.length, 1);
      expect(parsed.pages.first.strokes.first.points.length, 3);
      expect(parsed.pages.first.textBoxes.first.text, 'Key Theorem');
    });

    test('NoteFolder & MindCounts parse cleanly', () {
      final folder = NoteFolder.fromJson({
        'id': 'f-1',
        'name': 'Physics',
        'parentFolderId': 'f-root',
        'isCollapsed': 1,
        'noteCount': 7,
      });
      expect(folder.parentFolderId, 'f-root');
      expect(folder.isCollapsed, isTrue);
      expect(folder.noteCount, 7);

      final counts = MindCounts.fromJson({
        'all': 5,
        'study': 2,
        'dueFlashcards': 3,
      });
      expect(counts.countForView(MindView.all), 5);
      expect(counts.countForView(MindView.study), 2);
      expect(counts.countForView(MindView.flashcards), 3);
    });

    test('FlashcardItem parses due state', () {
      final card = FlashcardItem.fromJson({
        'id': 'fc-1',
        'front': 'What is F=ma?',
        'back': 'Newton second law',
        'nextReviewDate': '2020-01-01',
      });
      expect(card.isDue, isTrue);
    });
  });

  group('Saber Reverse-Engineered Canvas Engine', () {
    test('HSL Lightness inversion turns black ink white and preserves yellow hue', () {
      final invertedBlack = const Color(0xFF000000).withSaberInversion(true);
      expect(invertedBlack.toARGB32(), 0xFFFFFFFF);

      final yellow = const Color(0xFFFACC15);
      final invertedYellow = yellow.withSaberInversion(true);
      // Hue should remain in the yellow range (red & green high, blue low)
      expect(invertedYellow.r, greaterThan(0.5));
      expect(invertedYellow.g, greaterThan(0.4));
      expect(invertedYellow.b, lessThan(0.4));
    });

    test('StudyShapeDetector snaps near-horizontal stroke to crisp horizontal line', () {
      final points = [
        for (int i = 0; i < 12; i++) StudyPoint(20.0 + i * 20.0, 100.0 + (i % 2) * 2.0),
      ];
      final detected = StudyShapeDetector.detect(points);
      expect(detected, isNotNull);
      expect(detected!.shapeType, 'line');
      expect((detected.points.first.y - detected.points.last.y).abs(), lessThan(1.0));
    });

    test('StudyCanvasHistory supports undo/redo and accidental stroke removal', () {
      final history = StudyCanvasHistory();
      final s1 = StudyStroke(
        id: 's1',
        toolId: StudyToolType.ballpointPen,
        colorValue: 0xFF000000,
        size: 3.0,
        points: [const StudyPoint(0, 0), const StudyPoint(10, 10)],
      );
      history.record(AddStrokesHistory(0, [s1]));
      expect(history.canUndo, isTrue);

      final undone = history.popUndo();
      expect(undone, isA<AddStrokesHistory>());
      expect(history.canRedo, isTrue);

      final redone = history.popRedo();
      expect(redone, isA<AddStrokesHistory>());

      final cancelled = history.popAccidentalSingleStroke(0);
      expect(cancelled?.id, 's1');
      expect(history.canUndo, isFalse);
    });
  });

  group('Mind Widgets Render Smoke Tests', () {
    testWidgets('NoteMasonryCard renders both Keep & Study Canvas cards', (tester) async {
      final studyNote = NoteItem(
        id: 'study-1',
        title: 'Organic Chemistry',
        noteType: NoteType.studyCanvas,
        paperPattern: PaperPattern.cornell,
        studySubject: 'CHEM 201',
        tags: const ['exam'],
        isPinned: true,
        color: MindNoteColor.violet,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: FinanceTheme.build(Brightness.dark),
          home: Scaffold(
            body: NoteMasonryCard(
              note: studyNote,
              isSelected: false,
              smartInvert: true,
              onTap: () {},
              onLongPress: () {},
            ),
          ),
        ),
      );

      expect(find.text('Organic Chemistry'), findsOneWidget);
      expect(find.text('CHEM 201'), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);
    });

    testWidgets('StudyCanvasScreen & KeepNoteEditorScreen build cleanly', (tester) async {
      final note = NoteItem(
        id: 'n-canvas',
        title: 'Linear Algebra',
        noteType: NoteType.studyCanvas,
        paperPattern: PaperPattern.grid,
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: FinanceTheme.build(Brightness.dark),
            home: StudyCanvasScreen(initialNote: note),
          ),
        ),
      );
      expect(find.text('1/1'), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);

      final keepNote = NoteItem(
        id: 'n-keep',
        title: 'Lecture Reminders',
        content: 'Read chapter 3',
        noteType: NoteType.note,
      );
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: FinanceTheme.build(Brightness.dark),
            home: KeepNoteEditorScreen(initialNote: keepNote),
          ),
        ),
      );
      expect(find.text('Study Canvas'), findsOneWidget);
    });

    testWidgets('MindScreen renders Google Keep + Saber Study Hub', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mindApiServiceProvider.overrideWithValue(_FakeMindApiService()),
          ],
          child: MaterialApp(
            theme: FinanceTheme.build(Brightness.dark),
            home: const MindScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Study'), findsWidgets);
      expect(find.text('Notes'), findsWidgets);
    });

    test('PaperPatternPainter repaints when pattern changes', () {
      const p1 = PaperPatternPainter(
        invert: false,
        backgroundColor: Colors.white,
        pattern: PaperPattern.cornell,
      );
      const p2 = PaperPatternPainter(
        invert: false,
        backgroundColor: Colors.white,
        pattern: PaperPattern.grid,
      );
      expect(p2.shouldRepaint(p1), isTrue);
    });
  });
}
