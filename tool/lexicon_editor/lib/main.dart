import 'package:material_ui/material_ui.dart';

import 'lexicon_document.dart';
import 'lexicon_editor_page.dart';
import 'lexicon_file_service.dart';

/// Default Simplified Chinese locale (`zh-Hans-CN`) used so platform text
/// shaping (especially on Windows) selects Simplified Chinese glyphs instead of
/// Japanese or Traditional variants.
const Locale appLocaleZhCn = Locale.fromSubtags(
  languageCode: 'zh',
  scriptCode: 'Hans',
  countryCode: 'CN',
);

void main() {
  runApp(const LexiconEditorApp());
}

/// Root widget for the FFXIV Crossword lexicon editor tool.
class LexiconEditorApp extends StatelessWidget {
  const LexiconEditorApp({
    super.key,
    this.fileService = const FileSelectorLexiconFileService(),
    this.initialDocument,
    this.initialFileName,
    this.initialFilePath,
  });

  final LexiconFileService fileService;
  final LexiconDocument? initialDocument;
  final String? initialFileName;
  final String? initialFilePath;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '词库编辑器',
      locale: appLocaleZhCn,
      supportedLocales: const <Locale>[appLocaleZhCn],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF335C99)),
        useMaterial3: true,
      ),
      home: LexiconEditorPage(
        fileService: fileService,
        initialDocument: initialDocument,
        initialFileName: initialFileName,
        initialFilePath: initialFilePath,
      ),
    );
  }
}
