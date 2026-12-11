import 'package:flutter_test/flutter_test.dart';
import 'package:lexicon_editor/lexicon_document.dart';
import 'package:lexicon_editor/lexicon_file_service.dart';
import 'package:lexicon_editor/main.dart';
import 'package:material_ui/material_ui.dart';

class _FakeLexiconFileService implements LexiconFileService {
  _FakeLexiconFileService({this.fileToOpen, this.savedDestination});

  OpenedLexiconFile? fileToOpen;
  String? savedDestination;
  String? lastSavedContent;
  String? lastSuggestedName;
  String? lastSaveInitialDirectory;

  @override
  Future<OpenedLexiconFile?> openLexiconFile({String? initialDirectory}) async {
    return fileToOpen;
  }

  @override
  Future<String?> saveLexiconFile({
    required String content,
    required String suggestedName,
    String? initialDirectory,
  }) async {
    lastSavedContent = content;
    lastSuggestedName = suggestedName;
    lastSaveInitialDirectory = initialDirectory;
    return savedDestination;
  }
}

void main() {
  const sampleLexiconJson = '''
{
  "version": 1,
  "entries": [
    {
      "id": "loc_limsa_lominsa",
      "answer": "利姆萨罗敏萨",
      "clue": "位于拉诺西亚的海洋都市",
      "category": "regions_locations",
      "difficulty": "easy"
    },
    {
      "id": "loc_gridania",
      "answer": "格里达尼亚",
      "clue": "黑衣森林的森之都",
      "category": "regions_locations",
      "difficulty": "medium"
    }
  ]
}''';

  testWidgets('configures zh-Hans-CN locale and renders empty state', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      LexiconEditorApp(fileService: _FakeLexiconFileService()),
    );

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.locale, appLocaleZhCn);
    expect(app.supportedLocales, contains(appLocaleZhCn));

    expect(find.text('词库编辑器'), findsOneWidget);
    expect(find.text('尚未打开词库文件'), findsOneWidget);
    expect(find.text('打开文件'), findsOneWidget);
  });

  testWidgets('opens, edits, deletes, and saves lexicon entries', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fakeService = _FakeLexiconFileService(
      fileToOpen: const OpenedLexiconFile(
        name: 'lexicon.json',
        path: r'C:\ffxiv\assets\lexicon.json',
        content: sampleLexiconJson,
      ),
      savedDestination: r'C:\ffxiv\assets\lexicon_edited.json',
    );

    await tester.pumpWidget(LexiconEditorApp(fileService: fakeService));

    await tester.tap(find.text('打开文件'));
    await tester.pumpAndSettle();

    // Non-editable ID and category are displayed, while only answer and clue
    // use editable TextFields (2 entries * 2 editable fields = 4 TextFields).
    expect(find.text('loc_limsa_lominsa'), findsOneWidget);
    expect(find.text('loc_gridania'), findsOneWidget);
    expect(find.text('地区与地点'), findsNWidgets(2));
    expect(find.byType(TextField), findsNWidgets(4));

    // Edit the first entry's answer and clue.
    await tester.enterText(find.byType(TextField).at(0), '海之都');
    await tester.enterText(find.byType(TextField).at(1), '拉诺西亚的自由海港');
    await tester.pump();

    // Switch the first entry's difficulty from easy to hard via segmented button.
    final firstSegmented = find
        .byType(SegmentedButton<LexiconDifficulty>)
        .first;
    await tester.tap(
      find.descendant(of: firstSegmented, matching: find.text('困难')),
    );
    await tester.pump();

    // Delete the second entry.
    await tester.tap(find.byIcon(Icons.delete_outline).at(1));
    await tester.pumpAndSettle();
    expect(find.text('loc_gridania'), findsNothing);
    expect(find.byType(TextField), findsNWidgets(2));

    // Save the modified lexicon.
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(fakeService.lastSuggestedName, 'lexicon.json');
    expect(fakeService.lastSaveInitialDirectory, r'C:\ffxiv\assets');
    expect(fakeService.lastSavedContent, isNotNull);

    final savedDoc = LexiconDocument.decodeJson(fakeService.lastSavedContent!);
    expect(savedDoc.version, 1);
    expect(savedDoc.entries, hasLength(1));
    expect(savedDoc.entries.single.id, 'loc_limsa_lominsa');
    expect(savedDoc.entries.single.answer, '海之都');
    expect(savedDoc.entries.single.clue, '拉诺西亚的自由海港');
    expect(savedDoc.entries.single.category, 'regions_locations');
    expect(savedDoc.entries.single.difficulty, LexiconDifficulty.hard);
  });

  testWidgets('supports undo after deleting an entry', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final initialDoc = LexiconDocument.decodeJson(sampleLexiconJson);
    await tester.pumpWidget(
      LexiconEditorApp(
        fileService: _FakeLexiconFileService(),
        initialDocument: initialDoc,
      ),
    );

    await tester.tap(find.byIcon(Icons.delete_outline).first);
    await tester.pumpAndSettle();
    expect(find.text('loc_limsa_lominsa'), findsNothing);

    await tester.tap(find.text('撤销'));
    await tester.pumpAndSettle();
    expect(find.text('loc_limsa_lominsa'), findsOneWidget);
  });

  testWidgets('shows error snackbar when opening malformed JSON', (
    WidgetTester tester,
  ) async {
    final fakeService = _FakeLexiconFileService(
      fileToOpen: const OpenedLexiconFile(
        name: 'broken.json',
        content: '{not valid json',
      ),
    );

    await tester.pumpWidget(LexiconEditorApp(fileService: fakeService));

    await tester.tap(find.text('打开文件'));
    await tester.pumpAndSettle();

    expect(find.textContaining('词库文件格式无效'), findsOneWidget);
    expect(find.text('尚未打开词库文件'), findsOneWidget);
  });
}
