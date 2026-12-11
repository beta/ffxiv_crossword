/// Main playable crossword screen with mode selection, active clue bar,
/// responsive grid/clue layout, and submit-only evaluation banner.
library;

import 'package:material_ui/material_ui.dart';

import '../domain/game_session.dart';
import '../domain/models.dart';
import 'clue_panel.dart';
import 'crossword_controller.dart';
import 'crossword_grid.dart';
import 'sample_puzzle_source.dart';
import 'ui_labels.dart';

/// Responsive breakpoint separating wide desktop split layout from compact
/// stacked layout.
const double _wideLayoutBreakpoint = 900.0;

/// Primary interactive crossword game screen.
class CrosswordScreen extends StatefulWidget {
  const CrosswordScreen({
    super.key,
    this.initialPuzzle,
    this.initialMode = GameMode.dailyRoulette,
    this.puzzleLoader,
  });

  /// Optional pre-loaded puzzle (useful for tests or deep links).
  final CrosswordPuzzle? initialPuzzle;

  /// Initial mode loaded when [initialPuzzle] is omitted.
  final GameMode initialMode;

  /// Callback used to load or generate puzzles when switching modes or
  /// requesting a new random puzzle. Defaults to [SamplePuzzleSource].
  final PuzzleLoader? puzzleLoader;

  @override
  State<CrosswordScreen> createState() => _CrosswordScreenState();
}

class _CrosswordScreenState extends State<CrosswordScreen> {
  late final PuzzleLoader _puzzleLoader;
  late final CrosswordController _controller;
  final FocusNode _inputFocusNode = FocusNode(debugLabel: 'CrosswordGridInput');

  @override
  void initState() {
    super.initState();
    _puzzleLoader = widget.puzzleLoader ?? SamplePuzzleSource().load;
    final initial = widget.initialPuzzle ?? _puzzleLoader(widget.initialMode);
    _controller = CrosswordController(initial);
  }

  @override
  void dispose() {
    _controller.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  void _requestGridFocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _inputFocusNode.requestFocus();
      }
    });
  }

  void _selectMode(GameMode mode) {
    if (mode == _controller.puzzle.mode) return;
    final nextPuzzle = _puzzleLoader(mode);
    _controller.loadPuzzle(nextPuzzle);
    _requestGridFocus();
  }

  void _generateNewRandomPuzzle() {
    final mode = _controller.puzzle.mode;
    if (mode.isDaily) return;
    final nextPuzzle = _puzzleLoader(mode);
    _controller.loadPuzzle(nextPuzzle);
    _requestGridFocus();
  }

  Future<void> _confirmClearAll() async {
    if (_controller.session.filledCellCount == 0 &&
        !_controller.session.isSubmitted) {
      _requestGridFocus();
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清空当前作答？'),
        content: const Text('所有已填入的格子内容将被清除，此操作无法撤销。'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('确认清空'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      _controller.clearAll();
    }
    _requestGridFocus();
  }

  void _submitAnswers() {
    _controller.submit();
    _requestGridFocus();
  }

  void _onSelectClueEntry(PlacedEntry entry) {
    _controller.selectEntry(entry);
    _inputFocusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final puzzle = _controller.puzzle;
        final session = _controller.session;
        final modeLabel = gameModeLabel(puzzle.mode);
        final modeSubtitle = puzzle.mode.isDaily && puzzle.date != null
            ? '$modeLabel · ${puzzle.date}'
            : modeLabel;

        final screenWidth = MediaQuery.sizeOf(context).width;
        final isCompactBar = screenWidth < 760;

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: Row(
              children: <Widget>[
                const Text(
                  appTitleZh,
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Chip(
                    label: Text(modeSubtitle, overflow: TextOverflow.ellipsis),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
            actions: <Widget>[
              if (!isCompactBar)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      '已填 ${session.filledCellCount} / ${session.totalPlayableCellCount} 格',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                ),
              PopupMenuButton<GameMode>(
                key: const Key('mode_selector_button'),
                tooltip: '切换模式',
                onSelected: _selectMode,
                itemBuilder: (context) => GameMode.values
                    .map(
                      (mode) => PopupMenuItem<GameMode>(
                        value: mode,
                        child: Row(
                          children: <Widget>[
                            SizedBox(
                              width: 22,
                              child: mode == puzzle.mode
                                  ? const Icon(Icons.check, size: 18)
                                  : null,
                            ),
                            Expanded(child: Text(gameModeLabel(mode))),
                            const SizedBox(width: 12),
                            Text(
                              gameModeRatioLabel(mode),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(growable: false),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(Icons.tune, size: 18),
                      if (!isCompactBar) ...<Widget>[
                        const SizedBox(width: 4),
                        const Text('切换模式'),
                      ],
                    ],
                  ),
                ),
              ),
              if (!puzzle.mode.isDaily)
                isCompactBar
                    ? IconButton(
                        key: const Key('new_puzzle_button'),
                        tooltip: '换一题',
                        onPressed: _generateNewRandomPuzzle,
                        icon: const Icon(Icons.refresh),
                      )
                    : TextButton.icon(
                        key: const Key('new_puzzle_button'),
                        onPressed: _generateNewRandomPuzzle,
                        icon: const Icon(Icons.refresh, size: 18),
                        label: const Text('换一题'),
                      ),
              isCompactBar
                  ? IconButton(
                      key: const Key('clear_all_button'),
                      tooltip: '清空',
                      onPressed: _confirmClearAll,
                      icon: const Icon(Icons.delete_outline),
                    )
                  : TextButton.icon(
                      key: const Key('clear_all_button'),
                      onPressed: _confirmClearAll,
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: const Text('清空'),
                    ),
              const SizedBox(width: 4),
              FilledButton.icon(
                key: const Key('submit_button'),
                onPressed: _submitAnswers,
                icon: const Icon(Icons.check, size: 18),
                label: Text(isCompactBar ? '提交' : '提交答案'),
              ),
              const SizedBox(width: 12),
            ],
          ),
          body: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= _wideLayoutBreakpoint;
              final showShortcutsFooter = constraints.maxHeight >= 520;

              final boardSection = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _ActiveClueBanner(
                    controller: _controller,
                    onPrevious: () {
                      _controller.moveToNextEntry(reverse: true);
                      _inputFocusNode.requestFocus();
                    },
                    onNext: () {
                      _controller.moveToNextEntry();
                      _inputFocusNode.requestFocus();
                    },
                    onToggleDirection: () {
                      _controller.toggleDirection();
                      _inputFocusNode.requestFocus();
                    },
                  ),
                  if (session.lastSubmission != null)
                    _SubmissionBanner(result: session.lastSubmission!),
                  Expanded(
                    child: CrosswordGrid(
                      controller: _controller,
                      inputFocusNode: _inputFocusNode,
                    ),
                  ),
                  if (showShortcutsFooter) const _ShortcutHintsBar(),
                ],
              );

              if (isWide) {
                final clueWidth = (constraints.maxWidth * 0.34).clamp(
                  330.0,
                  430.0,
                );
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(child: boardSection),
                    const VerticalDivider(width: 1),
                    SizedBox(
                      width: clueWidth,
                      child: CluePanel(
                        controller: _controller,
                        onSelectEntry: _onSelectClueEntry,
                        useTabs: false,
                      ),
                    ),
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(flex: 3, child: boardSection),
                  const Divider(height: 1),
                  Expanded(
                    flex: 2,
                    child: CluePanel(
                      controller: _controller,
                      onSelectEntry: _onSelectClueEntry,
                      useTabs: true,
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _ActiveClueBanner extends StatelessWidget {
  const _ActiveClueBanner({
    required this.controller,
    required this.onPrevious,
    required this.onNext,
    required this.onToggleDirection,
  });

  final CrosswordController controller;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onToggleDirection;

  @override
  Widget build(BuildContext context) {
    final entry = controller.activeEntry;
    final scheme = Theme.of(context).colorScheme;
    final canToggle =
        controller.puzzle.entryAt(
          controller.selectedCell,
          controller.activeDirection.opposite,
        ) !=
        null;

    return Container(
      key: const Key('active_clue_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(
        children: <Widget>[
          IconButton(
            tooltip: '上一条词条 (Shift+Tab)',
            onPressed: onPrevious,
            icon: const Icon(Icons.chevron_left),
            visualDensity: VisualDensity.compact,
          ),
          const SizedBox(width: 6),
          if (entry != null)
            Expanded(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${entry.number} ${directionLabel(entry.direction)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                  Text(
                    '${entry.clue}（${entry.length}字）',
                    style: Theme.of(context).textTheme.bodyLarge
                        ?.copyWith(fontWeight: FontWeight.w500),
                  ),
                  Text(
                    '${categoryLabel(entry.category)} · ${difficultyLabel(entry.difficulty)}',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            )
          else
            const Expanded(child: SizedBox.shrink()),
          const SizedBox(width: 6),
          OutlinedButton(
            key: const Key('toggle_direction_button'),
            onPressed: canToggle ? onToggleDirection : null,
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            ),
            child: Text(
              canToggle
                  ? '切换${directionLabel(controller.activeDirection.opposite)}'
                  : directionLabel(controller.activeDirection),
            ),
          ),
          IconButton(
            tooltip: '下一条词条 (Tab)',
            onPressed: onNext,
            icon: const Icon(Icons.chevron_right),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

class _SubmissionBanner extends StatelessWidget {
  const _SubmissionBanner({required this.result});

  final SubmissionResult result;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final solved = result.isSolved;

    final background = solved
        ? (isDark ? const Color(0xFF1A4326) : const Color(0xFFDDF5E2))
        : scheme.secondaryContainer;
    final foreground = solved
        ? (isDark ? const Color(0xFFC8F7D1) : const Color(0xFF14532D))
        : scheme.onSecondaryContainer;

    final message = solved
        ? '挑战成功！全部 ${result.totalEntryCount} 个词条（共 ${result.totalCellCount} 格）完全正确。'
        : '已提交：词条正确 ${result.correctEntryCount} / ${result.totalEntryCount}，'
              '格子正确 ${result.correctCellCount} / ${result.totalCellCount}。'
              '修改任意格子即可继续作答。';

    return Container(
      key: const Key('submission_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: background,
      child: Row(
        children: <Widget>[
          Icon(
            solved ? Icons.emoji_events_outlined : Icons.fact_check_outlined,
            color: foreground,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: foreground, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShortcutHintsBar extends StatelessWidget {
  const _ShortcutHintsBar();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Text(
        '快捷键：方向键移动 · 空格切换横/纵 · Tab / Shift+Tab 切换词条 · Backspace 删除 · 支持中文输入法连续输入',
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: scheme.onSurfaceVariant),
        textAlign: TextAlign.center,
      ),
    );
  }
}
