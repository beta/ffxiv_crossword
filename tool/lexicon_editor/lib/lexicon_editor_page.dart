/// Main screen for viewing and editing `ffxiv_crossword` lexicon files.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'lexicon_document.dart';
import 'lexicon_file_service.dart';

/// Column layout metrics shared between the sticky header and each table row.
class _TableColumnMetrics {
  static const double idWidth = 210;
  static const double answerWidth = 180;
  static const double minClueWidth = 320;
  static const double categoryWidth = 150;
  static const double difficultyWidth = 216;
  static const double actionWidth = 68;
  static const double horizontalPadding = 12;

  static const double minTableWidth =
      idWidth +
      answerWidth +
      minClueWidth +
      categoryWidth +
      difficultyWidth +
      actionWidth +
      horizontalPadding * 2;
}

class _EditableEntryRow {
  _EditableEntryRow({required this.rowKey, required this.entry});

  /// Stable identity used as a widget key even if a file contains duplicate IDs.
  final int rowKey;
  LexiconEntry entry;
}

/// Interactive table editor for `assets/lexicon.json`.
class LexiconEditorPage extends StatefulWidget {
  const LexiconEditorPage({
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
  State<LexiconEditorPage> createState() => _LexiconEditorPageState();
}

class _LexiconEditorPageState extends State<LexiconEditorPage> {
  final ScrollController _verticalController = ScrollController();
  final ScrollController _horizontalController = ScrollController();

  int _nextRowKey = 1;
  int? _documentVersion;
  List<_EditableEntryRow> _rows = <_EditableEntryRow>[];
  String? _currentFileName;
  String? _currentFilePath;
  bool _hasUnsavedChanges = false;
  bool _isBusy = false;

  bool get _hasDocument => _documentVersion != null;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialDocument;
    if (initial != null) {
      _loadDocument(
        initial,
        fileName: widget.initialFileName ?? 'lexicon.json',
        filePath: widget.initialFilePath,
      );
    }
  }

  @override
  void dispose() {
    _verticalController.dispose();
    _horizontalController.dispose();
    super.dispose();
  }

  void _loadDocument(
    LexiconDocument document, {
    required String fileName,
    String? filePath,
  }) {
    _documentVersion = document.version;
    _rows = document.entries
        .map((entry) => _EditableEntryRow(rowKey: _nextRowKey++, entry: entry))
        .toList();
    _currentFileName = fileName;
    _currentFilePath = filePath;
    _hasUnsavedChanges = false;
  }

  Future<void> _handleOpenFile() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      final opened = await widget.fileService.openLexiconFile(
        initialDirectory: parentDirectoryOf(_currentFilePath),
      );
      if (opened == null || !mounted) {
        return;
      }

      final document = LexiconDocument.decodeJson(opened.content);
      setState(() {
        _loadDocument(document, fileName: opened.name, filePath: opened.path);
      });
      if (_verticalController.hasClients) {
        _verticalController.jumpTo(0);
      }
      _showSnackBar('已打开 ${opened.name}（共 ${document.entries.length} 条）');
    } on FormatException catch (error) {
      if (mounted) {
        _showSnackBar('词库文件格式无效：${error.message}', isError: true);
      }
    } catch (error) {
      if (mounted) {
        _showSnackBar('打开文件失败：$error', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _handleSaveFile() async {
    final version = _documentVersion;
    if (_isBusy || version == null) return;

    setState(() => _isBusy = true);
    try {
      final document = LexiconDocument(
        version: version,
        entries: _rows.map((row) => row.entry).toList(growable: false),
      );
      final encoded = document.encodeJson(pretty: true);
      final savedLocation = await widget.fileService.saveLexiconFile(
        content: encoded,
        suggestedName: _currentFileName ?? 'lexicon.json',
        initialDirectory: parentDirectoryOf(_currentFilePath),
      );
      if (savedLocation == null || !mounted) {
        return;
      }

      setState(() {
        _hasUnsavedChanges = false;
        _currentFilePath = savedLocation;
        final extractedName = _fileNameOf(savedLocation);
        if (extractedName.isNotEmpty) {
          _currentFileName = extractedName;
        }
      });
      _showSnackBar('已保存到 $savedLocation');
    } catch (error) {
      if (mounted) {
        _showSnackBar('保存文件失败：$error', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  void _updateRowText(int rowKey, {String? answer, String? clue}) {
    final index = _rows.indexWhere((row) => row.rowKey == rowKey);
    if (index == -1) return;
    _rows[index].entry = _rows[index].entry.copyWith(
      answer: answer,
      clue: clue,
    );
    if (!_hasUnsavedChanges) {
      setState(() => _hasUnsavedChanges = true);
    }
  }

  void _updateRowDifficulty(int rowKey, LexiconDifficulty difficulty) {
    final index = _rows.indexWhere((row) => row.rowKey == rowKey);
    if (index == -1) return;
    if (_rows[index].entry.difficulty == difficulty) return;
    setState(() {
      _rows[index].entry = _rows[index].entry.copyWith(difficulty: difficulty);
      _hasUnsavedChanges = true;
    });
  }

  void _deleteRow(int rowKey) {
    final index = _rows.indexWhere((row) => row.rowKey == rowKey);
    if (index == -1) return;
    final removed = _rows[index];
    setState(() {
      _rows.removeAt(index);
      _hasUnsavedChanges = true;
    });

    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text('已删除词条「${removed.entry.answer}」(${removed.entry.id})'),
        action: SnackBarAction(
          label: '撤销',
          onPressed: () {
            if (!mounted) return;
            setState(() {
              final insertIndex = math.min(index, _rows.length);
              _rows.insert(insertIndex, removed);
              _hasUnsavedChanges = true;
            });
          },
        ),
      ),
    );
  }

  void _showSnackBar(String message, {bool isError = false}) {
    final messenger = ScaffoldMessenger.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: isError
              ? TextStyle(color: colorScheme.onErrorContainer)
              : null,
        ),
        backgroundColor: isError ? colorScheme.errorContainer : null,
      ),
    );
  }

  String _fileNameOf(String path) {
    final lastSlash = path.lastIndexOf('/');
    final lastBackslash = path.lastIndexOf(r'\');
    final index = lastSlash > lastBackslash ? lastSlash : lastBackslash;
    return index == -1 ? path : path.substring(index + 1);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: <Widget>[
            const Text('词库编辑器'),
            if (_hasDocument) ...<Widget>[
              const SizedBox(width: 12),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${_currentFileName ?? 'lexicon.json'}'
                    '${_hasUnsavedChanges ? ' *' : ''} · ${_rows.length} 条',
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: <Widget>[
          FilledButton.tonalIcon(
            onPressed: _isBusy ? null : _handleOpenFile,
            icon: const Icon(Icons.folder_open),
            label: const Text('打开文件'),
          ),
          const SizedBox(width: 10),
          FilledButton.icon(
            onPressed: (_isBusy || !_hasDocument) ? null : _handleSaveFile,
            icon: const Icon(Icons.save),
            label: const Text('保存'),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: _hasDocument ? _buildTableBody(context) : _buildEmptyState(context),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.table_chart_outlined,
                size: 56,
                color: colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text('尚未打开词库文件', style: textTheme.headlineSmall),
              const SizedBox(height: 8),
              Text(
                '点击下方按钮选择 ffxiv_crossword 的 lexicon.json 文件，以表格形式查看和编辑词条。',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _isBusy ? null : _handleOpenFile,
                icon: const Icon(Icons.folder_open),
                label: const Text('打开 lexicon.json'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTableBody(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final tableWidth = math.max(
          constraints.maxWidth,
          _TableColumnMetrics.minTableWidth,
        );

        return Scrollbar(
          controller: _horizontalController,
          thumbVisibility: tableWidth > constraints.maxWidth,
          child: SingleChildScrollView(
            controller: _horizontalController,
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: tableWidth,
              height: constraints.maxHeight,
              child: Column(
                children: <Widget>[
                  _LexiconTableHeader(colorScheme: colorScheme),
                  const Divider(height: 1),
                  Expanded(
                    child: _rows.isEmpty
                        ? Center(
                            child: Text(
                              '当前词库没有词条',
                              style: Theme.of(context).textTheme.bodyLarge
                                  ?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          )
                        : Scrollbar(
                            controller: _verticalController,
                            thumbVisibility: true,
                            child: ListView.separated(
                              controller: _verticalController,
                              itemCount: _rows.length,
                              separatorBuilder: (_, _) =>
                                  const Divider(height: 1),
                              itemBuilder: (BuildContext context, int index) {
                                final row = _rows[index];
                                return _LexiconEntryTableRow(
                                  key: ValueKey<int>(row.rowKey),
                                  entry: row.entry,
                                  isAlternate: index.isOdd,
                                  onAnswerChanged: (String value) =>
                                      _updateRowText(row.rowKey, answer: value),
                                  onClueChanged: (String value) =>
                                      _updateRowText(row.rowKey, clue: value),
                                  onDifficultyChanged:
                                      (LexiconDifficulty difficulty) =>
                                          _updateRowDifficulty(
                                            row.rowKey,
                                            difficulty,
                                          ),
                                  onDelete: () => _deleteRow(row.rowKey),
                                );
                              },
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LexiconTableHeader extends StatelessWidget {
  const _LexiconTableHeader({required this.colorScheme});

  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
    final headerStyle = Theme.of(context).textTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.w600,
      color: colorScheme.onSurfaceVariant,
    );

    return Container(
      color: colorScheme.surfaceContainerLow,
      padding: const EdgeInsets.symmetric(
        horizontal: _TableColumnMetrics.horizontalPadding,
        vertical: 12,
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: _TableColumnMetrics.idWidth,
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text('ID', style: headerStyle),
            ),
          ),
          SizedBox(
            width: _TableColumnMetrics.answerWidth,
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text('词条', style: headerStyle),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text('线索', style: headerStyle),
            ),
          ),
          SizedBox(
            width: _TableColumnMetrics.categoryWidth,
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text('分类', style: headerStyle),
            ),
          ),
          SizedBox(
            width: _TableColumnMetrics.difficultyWidth,
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text('难度', style: headerStyle),
            ),
          ),
          SizedBox(
            width: _TableColumnMetrics.actionWidth,
            child: Center(child: Text('删除', style: headerStyle)),
          ),
        ],
      ),
    );
  }
}

class _LexiconEntryTableRow extends StatefulWidget {
  const _LexiconEntryTableRow({
    super.key,
    required this.entry,
    required this.isAlternate,
    required this.onAnswerChanged,
    required this.onClueChanged,
    required this.onDifficultyChanged,
    required this.onDelete,
  });

  final LexiconEntry entry;
  final bool isAlternate;
  final ValueChanged<String> onAnswerChanged;
  final ValueChanged<String> onClueChanged;
  final ValueChanged<LexiconDifficulty> onDifficultyChanged;
  final VoidCallback onDelete;

  @override
  State<_LexiconEntryTableRow> createState() => _LexiconEntryTableRowState();
}

class _LexiconEntryTableRowState extends State<_LexiconEntryTableRow> {
  late final TextEditingController _answerController;
  late final TextEditingController _clueController;

  @override
  void initState() {
    super.initState();
    _answerController = TextEditingController(text: widget.entry.answer);
    _clueController = TextEditingController(text: widget.entry.clue);
  }

  @override
  void didUpdateWidget(covariant _LexiconEntryTableRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.entry.answer != _answerController.text) {
      _answerController.text = widget.entry.answer;
    }
    if (widget.entry.clue != _clueController.text) {
      _clueController.text = widget.entry.clue;
    }
  }

  @override
  void dispose() {
    _answerController.dispose();
    _clueController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final categoryName = categoryDisplayLabel(widget.entry.category);

    const inputDecoration = InputDecoration(
      isDense: true,
      border: OutlineInputBorder(),
      contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
    );

    return Container(
      color: widget.isAlternate
          ? colorScheme.surfaceContainerLowest
          : colorScheme.surface,
      padding: const EdgeInsets.symmetric(
        horizontal: _TableColumnMetrics.horizontalPadding,
        vertical: 8,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          SizedBox(
            width: _TableColumnMetrics.idWidth,
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Tooltip(
                message: widget.entry.id,
                child: SelectableText(
                  widget.entry.id,
                  maxLines: 1,
                  style: textTheme.bodyMedium?.copyWith(
                    fontFamily: 'monospace',
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: _TableColumnMetrics.answerWidth,
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: TextField(
                controller: _answerController,
                decoration: inputDecoration,
                onChanged: widget.onAnswerChanged,
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: TextField(
                controller: _clueController,
                minLines: 1,
                maxLines: 3,
                decoration: inputDecoration,
                onChanged: widget.onClueChanged,
              ),
            ),
          ),
          SizedBox(
            width: _TableColumnMetrics.categoryWidth,
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Tooltip(
                message: widget.entry.category,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      categoryName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSecondaryContainer,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: _TableColumnMetrics.difficultyWidth,
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: SegmentedButton<LexiconDifficulty>(
                showSelectedIcon: false,
                multiSelectionEnabled: false,
                emptySelectionAllowed: false,
                style: ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const WidgetStatePropertyAll<EdgeInsets>(
                    EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  ),
                ),
                segments: const <ButtonSegment<LexiconDifficulty>>[
                  ButtonSegment<LexiconDifficulty>(
                    value: LexiconDifficulty.easy,
                    label: Text('简单'),
                  ),
                  ButtonSegment<LexiconDifficulty>(
                    value: LexiconDifficulty.medium,
                    label: Text('中等'),
                  ),
                  ButtonSegment<LexiconDifficulty>(
                    value: LexiconDifficulty.hard,
                    label: Text('困难'),
                  ),
                ],
                selected: <LexiconDifficulty>{widget.entry.difficulty},
                onSelectionChanged: (Set<LexiconDifficulty> selection) {
                  if (selection.isNotEmpty) {
                    widget.onDifficultyChanged(selection.first);
                  }
                },
              ),
            ),
          ),
          SizedBox(
            width: _TableColumnMetrics.actionWidth,
            child: Center(
              child: IconButton(
                onPressed: widget.onDelete,
                tooltip: '删除词条',
                icon: Icon(Icons.delete_outline, color: colorScheme.error),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
