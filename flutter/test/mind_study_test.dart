import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifesolver/mind/services/mind_local_cache.dart';
import 'package:lifesolver/auth/models/app_user.dart';
import 'package:lifesolver/auth/models/auth_state.dart';
import 'package:lifesolver/auth/providers/auth_provider.dart';
import 'package:lifesolver/finance/theme/finance_theme.dart';
import 'package:lifesolver/mind/canvas/paper_pattern_painter.dart';
import 'package:lifesolver/mind/canvas/saber_color_utils.dart';
import 'package:lifesolver/mind/canvas/shape_detector.dart';
import 'package:lifesolver/mind/canvas/study_canvas_history.dart';
import 'package:lifesolver/mind/models/flashcard.dart';
import 'package:lifesolver/mind/models/mcq_item.dart';
import 'package:lifesolver/mind/models/mind_enums.dart';
import 'package:lifesolver/mind/models/note_folder.dart';
import 'package:lifesolver/mind/models/note_item.dart';
import 'package:lifesolver/mind/models/study_canvas_models.dart';
import 'package:lifesolver/mind/screens/keep_note_editor_screen.dart';
import 'package:lifesolver/mind/screens/mind_screen.dart';
import 'package:lifesolver/mind/screens/study_canvas_screen.dart';
import 'package:lifesolver/mind/services/mind_api_service.dart';
import 'package:lifesolver/mind/providers/mind_providers.dart';
import 'package:lifesolver/mind/widgets/flashcards_view.dart';
import 'package:lifesolver/mind/widgets/important_hub_view.dart';
import 'package:lifesolver/mind/widgets/mcq_vault_view.dart';
import 'package:lifesolver/mind/widgets/note_masonry_card.dart';

class _FakeAuthNotifier extends AuthNotifier {
  @override
  Future<AuthState> build() async => const AuthState(
        status: AuthStatus.authenticated,
        user: AppUser(
          id: 'usr_test_01',
          name: 'Adnan',
          email: 'adnan@orbit.dev',
          isVerified: true,
        ),
        onboardingSeen: true,
      );
}

class _FakeMindApiService extends MindApiService {
  _FakeMindApiService({this.emptyFlashcards = false});

  final bool emptyFlashcards;

  @override
  Future<MindNotesBundle> getNotes({
    MindView view = MindView.all,
    String? folderId,
    String? search,
    String? tag,
    String? studySubject,
  }) async {
    return MindNotesBundle(
      notes: [
        const NoteItem(
          id: 'n1',
          title: 'Cornell Calculus',
          noteType: NoteType.studyCanvas,
          paperPattern: PaperPattern.cornell,
          studySubject: 'Mathematics',
          isPinned: true,
          isImportant: true,
          markedSnippet: 'Spectral Theorem: A = QΛQᵀ',
          aiSummary: 'Real symmetric matrices are orthogonally diagonalizable.',
          color: MindNoteColor.violet,
        ),
        const NoteItem(
          id: 'n2',
          title: 'Keep Checklist',
          noteType: NoteType.checklist,
          checklist: [
            ChecklistItem(id: 'c1', text: 'Practice proofs', checked: false),
          ],
          isImportant: true,
          color: MindNoteColor.cyan,
        ),
      ],
      counts: const MindCounts(
        all: 2,
        notes: 1,
        study: 1,
        pinned: 1,
        important: 3,
        importantNotes: 2,
        importantMcqs: 1,
        mcqs: 1,
        dueFlashcards: 1,
      ),
      subjects: const ['Mathematics'],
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
      emptyFlashcards
          ? const []
          : const [
              FlashcardItem(
                id: 'fc1',
                front: 'Derivative of sin(x)?',
                back: 'cos(x)',
                deckName: 'MATH 101',
                nextReviewDate: '2026-01-01',
                isDue: true,
              ),
            ];

  @override
  Future<McqVaultBundle> getMcqs({
    String? partName,
    String? subject,
    String? folderId,
    String? tag,
    String? difficulty,
    String? division,
    bool importantOnly = false,
    String? search,
  }) async =>
      const McqVaultBundle(
        mcqs: [
          McqItem(
            id: 'mcq-1',
            partName: 'Part 1: Linear Algebra',
            subject: 'Mathematics',
            question: 'Which property holds for every real symmetric matrix?',
            options: [
              'All eigenvalues are real',
              'Determinant is always 1',
              'Inverse never exists',
              'Trace must be zero',
            ],
            correctIndex: 0,
            explanation: 'By the Spectral Theorem, real symmetric matrices have real eigenvalues.',
            isImportant: true,
          ),
        ],
        parts: ['Part 1: Linear Algebra'],
        stats: McqStats(total: 1, important: 1, accuracyPct: 100),
      );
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
        toolId: StudyToolType.ballpointPen,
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

    testWidgets('MindScreen renders Google Keep + Saber Study Hub and + menu', (tester) async {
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

      // Tap unified + button in bottom action dock
      await tester.tap(find.byTooltip('Create Note, Checklist, or Study Notebook'));
      await tester.pumpAndSettle();
      expect(find.text('Create in Mind'), findsOneWidget);
      expect(find.text('Quick Note'), findsWidgets);
      expect(find.text('Checklist'), findsWidgets);
      expect(find.text('Study Notebook'), findsOneWidget);

      // Open Study Notebook modal and verify Subject presets
      await tester.tap(find.text('Study Notebook'));
      await tester.pumpAndSettle();
      expect(find.text('New Study Notebook'), findsOneWidget);
      expect(find.text('Mathematics'), findsWidgets);
      expect(find.text('Cornell'), findsOneWidget);
    });

    testWidgets('MindScreen fills Tablet Landscape (1280x800) & Tablet Portrait (768x1024)', (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.devicePixelRatio = 1.0;

      // Tablet Landscape
      tester.view.physicalSize = const Size(1280, 800);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authProvider.overrideWith(_FakeAuthNotifier.new),
            mindApiServiceProvider.overrideWithValue(_FakeMindApiService()),
          ],
          child: MaterialApp(
            theme: FinanceTheme.build(Brightness.dark),
            home: const MindScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('University'), findsWidgets);
      expect(find.text('Cornell Calculus'), findsWidgets);

      // Tablet Portrait
      tester.view.physicalSize = const Size(768, 1024);
      await tester.pumpAndSettle();
      expect(find.text('Cornell Calculus'), findsWidgets);
    });

    testWidgets('FlashcardsView empty state shows Obsidian Showcase with zero dummy cards', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authProvider.overrideWith(_FakeAuthNotifier.new),
            mindApiServiceProvider.overrideWithValue(
              _FakeMindApiService(emptyFlashcards: true),
            ),
          ],
          child: MaterialApp(
            theme: FinanceTheme.build(Brightness.dark),
            home: const Scaffold(body: FlashcardsView()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Create First Card'), findsOneWidget);
    });

    testWidgets('McqVaultView & ImportantHubView render cleanly', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authProvider.overrideWith(_FakeAuthNotifier.new),
            mindApiServiceProvider.overrideWithValue(_FakeMindApiService()),
          ],
          child: MaterialApp(
            theme: FinanceTheme.build(Brightness.dark),
            home: const Scaffold(body: McqVaultView()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Import JSON'), findsOneWidget);
      expect(find.text('Part 1: Linear Algebra'), findsOneWidget);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authProvider.overrideWith(_FakeAuthNotifier.new),
            mindApiServiceProvider.overrideWithValue(_FakeMindApiService()),
          ],
          child: MaterialApp(
            theme: FinanceTheme.build(Brightness.dark),
            home: const Scaffold(body: ImportantHubView()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Cornell Calculus'), findsWidgets);
    });

    testWidgets('StudyCanvasScreen wide tablet edge dock & palm rejection build cleanly', (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(1280, 800);

      final note = NoteItem(
        id: 'n-tablet-canvas',
        title: 'Spectral Theorem Notes',
        noteType: NoteType.studyCanvas,
        paperPattern: PaperPattern.cornell,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mindApiServiceProvider.overrideWithValue(_FakeMindApiService()),
          ],
          child: MaterialApp(
            theme: FinanceTheme.build(Brightness.dark),
            home: StudyCanvasScreen(initialNote: note),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('1/1'), findsOneWidget);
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

    test('MindLocalCache.dehydrateCanvasForCloud uploads inline media to R2 URL and falls back to local:// when offline', () async {
      final largeBase64 = base64Encode(Uint8List.fromList(List.filled(2048, 42)));
      final dataUri = 'data:image/png;base64,$largeBase64';
      final canvas = <String, dynamic>{
        'version': 1,
        'activePageIndex': 0,
        'pages': [
          {
            'id': 'p1',
            'width': 1000,
            'height': 1414,
            'strokes': <dynamic>[],
            'textBoxes': <dynamic>[],
            'images': [
              {
                'id': 'img-1',
                'src': dataUri,
                'x': 0,
                'y': 0,
                'width': 1000,
                'height': 1414,
              },
            ],
          },
        ],
      };

      final uploaded = await MindLocalCache.dehydrateCanvasForCloud(
        canvas,
        maxBytes: 100,
        uploadMedia: (bytes, filename, mimeType) async {
          expect(bytes.length, 2048);
          expect(filename, 'img-1.png');
          expect(mimeType, 'image/png');
          return 'https://lifesolver.orbitsaas.cloud/cdn/mind/u1/img-1.png';
        },
      );
      expect(uploaded.slimmed, isTrue);
      expect(
        uploaded.uploadedUrls['img-1'],
        'https://lifesolver.orbitsaas.cloud/cdn/mind/u1/img-1.png',
      );
      expect(
        uploaded.payload['pages'][0]['images'][0]['src'],
        'https://lifesolver.orbitsaas.cloud/cdn/mind/u1/img-1.png',
      );

      final offlineFallback = await MindLocalCache.dehydrateCanvasForCloud(
        canvas,
        maxBytes: 100,
        uploadMedia: (_, __, ___) async => null,
      );
      expect(offlineFallback.slimmed, isTrue);
      expect(offlineFallback.uploadedUrls, isEmpty);
      expect(
        offlineFallback.payload['pages'][0]['images'][0]['src'],
        'local://img-1',
      );
    });
  });
}
