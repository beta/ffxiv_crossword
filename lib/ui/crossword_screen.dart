/// Main playable crossword screen with FFXIV theming, mode selection,
/// active clue bar, responsive grid/clue layout, and submit-only evaluation
/// feedback.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/daily_progress_repository.dart';
import '../data/puzzle_repository.dart';
import '../domain/game_session.dart';
import '../domain/models.dart';
import 'clue_panel.dart';
import 'crossword_controller.dart';
import 'crossword_grid.dart';
import 'ffxiv_theme.dart';
import 'ui_labels.dart';

/// Responsive breakpoint separating wide desktop split layout from compact
/// stacked layout.
const double _wideLayoutBreakpoint = 900.0;

/// Widget keys for the mobile bottom dock and fixed-length entry input bar
/// shown on mobile platforms.
const Key mobileBottomDockKey = Key('mobile_bottom_dock');
const Key mobileEntryInputBarKey = Key('mobile_entry_input_bar');
const Key mobileEntryTextInputKey = Key('mobile_entry_text_input');
const Key mobileEntryApplyButtonKey = Key('mobile_entry_apply_button');
const Key mobileEntryCloseButtonKey = Key('mobile_entry_close_button');

/// Returns true when [platform] represents a mobile OS (Android or iOS),
/// including mobile web browsers where Flutter maps the browser's user agent
/// to [TargetPlatform.android] or [TargetPlatform.iOS].
bool isMobileTargetPlatform(TargetPlatform platform) =>
    platform == TargetPlatform.android || platform == TargetPlatform.iOS;

final Uri _githubRepoUri = Uri.parse('https://github.com/beta/ffxiv_crossword');

/// Primary interactive crossword game screen.
class CrosswordScreen extends StatefulWidget {
  const CrosswordScreen({
    super.key,
    this.initialPuzzle,
    this.initialMode = GameMode.dailyRoulette,
    this.repository,
    this.dailyProgressRepository,
    this.puzzleLoader,
    this.themeMode = ThemeMode.light,
    this.onToggleTheme,
    this.onLaunchUrl,
  });

  /// Optional pre-loaded puzzle (useful for tests or deep links).
  final CrosswordPuzzle? initialPuzzle;

  /// Initial mode loaded when [initialPuzzle] is omitted.
  final GameMode initialMode;

  /// Optional bundled asset repository. Defaults to a new [PuzzleRepository].
  final PuzzleRepository? repository;

  /// Optional persistence store for Daily Roulette completion & streak history.
  final DailyProgressRepository? dailyProgressRepository;

  /// Optional callback override for loading or generating puzzles when
  /// switching modes or requesting a new random puzzle.
  final PuzzleLoader? puzzleLoader;

  /// Current active light/dark theme mode.
  final ThemeMode themeMode;

  /// Callback invoked when the user toggles light/dark theme in the AppBar.
  final VoidCallback? onToggleTheme;

  /// Optional external URL launcher override (defaults to `url_launcher`).
  final Future<bool> Function(Uri url)? onLaunchUrl;

  @override
  State<CrosswordScreen> createState() => _CrosswordScreenState();
}

class _CrosswordScreenState extends State<CrosswordScreen> {
  late final PuzzleRepository _repository;
  late final DailyProgressRepository _dailyProgress;
  CrosswordController? _controller;
  final FocusNode _inputFocusNode = FocusNode(debugLabel: 'CrosswordGridInput');
  final TextEditingController _mobileTextController = TextEditingController();
  final FocusNode _mobileInputFocusNode = FocusNode(
    debugLabel: 'MobileEntryInput',
  );
  final Stopwatch _elapsedStopwatch = Stopwatch();

  Object? _loadError;
  bool _isLoading = false;
  bool _isMobileInputVisible = false;
  bool _isCluePanelCollapsed = false;
  int _loadRequestId = 0;

  bool get _isMobilePlatform =>
      isMobileTargetPlatform(Theme.of(context).platform);

  bool _shouldRestoreCompletedDaily(CrosswordPuzzle puzzle) =>
      puzzle.mode.isDaily && _dailyProgress.isTodayCompleted;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? PuzzleRepository();
    _dailyProgress =
        widget.dailyProgressRepository ??
        DailyProgressRepository(clock: _repository.now);

    final initial = widget.initialPuzzle;
    if (initial != null) {
      final restored = _shouldRestoreCompletedDaily(initial);
      _controller = CrosswordController(initial, restoredSolved: restored);
      _isCluePanelCollapsed = restored;
      if (!restored) {
        _elapsedStopwatch.start();
      }
    } else if (widget.puzzleLoader == null && _repository.isLoaded) {
      final puzzle = _repository.loadPuzzleSync(widget.initialMode);
      final restored = _shouldRestoreCompletedDaily(puzzle);
      _controller = CrosswordController(puzzle, restoredSolved: restored);
      _isCluePanelCollapsed = restored;
      if (!restored) {
        _elapsedStopwatch.start();
      }
    } else {
      _loadModePuzzle(widget.initialMode);
    }

    if (!_dailyProgress.isLoaded) {
      _loadDailyProgress();
    }
  }

  Future<void> _loadDailyProgress() async {
    await _dailyProgress.ensureLoaded();
    if (!mounted) return;
    final controller = _controller;
    if (controller != null &&
        _shouldRestoreCompletedDaily(controller.puzzle) &&
        !controller.isLocked) {
      controller.restoreSolved();
      _elapsedStopwatch.stop();
      _isMobileInputVisible = false;
      _isCluePanelCollapsed = true;
    }
    setState(() {});
  }

  @override
  void dispose() {
    _elapsedStopwatch.stop();
    _controller?.dispose();
    _inputFocusNode.dispose();
    _mobileTextController.dispose();
    _mobileInputFocusNode.dispose();
    super.dispose();
  }

  void _requestGridFocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_isMobilePlatform) {
        _inputFocusNode.requestFocus();
      }
    });
  }

  void _syncMobileInputToActiveEntry() {
    final entry = _controller?.activeEntry;
    if (entry == null) return;
    final prefix = _controller!.entryInputPrefix(entry);
    _mobileTextController.value = TextEditingValue(
      text: prefix,
      selection: TextSelection.collapsed(offset: prefix.length),
    );
  }

  void _handleMobileCellTap(GridPoint _) {
    final controller = _controller;
    if (controller == null ||
        controller.isLocked ||
        controller.activeEntry == null) {
      return;
    }
    _syncMobileInputToActiveEntry();
    if (!_isMobileInputVisible) {
      setState(() {
        _isMobileInputVisible = true;
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _isMobileInputVisible) {
        _mobileInputFocusNode.requestFocus();
      }
    });
  }

  void _applyMobileInput() {
    final controller = _controller;
    if (controller == null || controller.isLocked) return;
    controller.setActiveEntryText(_mobileTextController.text);
    _closeMobileInput();
  }

  void _closeMobileInput() {
    _mobileInputFocusNode.unfocus();
    _mobileTextController.clear();
    if (_isMobileInputVisible) {
      setState(() {
        _isMobileInputVisible = false;
      });
    }
  }

  void _toggleCluePanelCollapsed() {
    setState(() {
      _isCluePanelCollapsed = !_isCluePanelCollapsed;
    });
    _requestGridFocus();
  }

  void _applyLoadedPuzzle(CrosswordPuzzle puzzle) {
    final restored = _shouldRestoreCompletedDaily(puzzle);
    final existing = _controller;
    if (existing == null) {
      _controller = CrosswordController(puzzle, restoredSolved: restored);
    } else {
      existing.loadPuzzle(puzzle, restoredSolved: restored);
    }
    _elapsedStopwatch.reset();
    if (!restored) {
      _elapsedStopwatch.start();
    }
    _loadError = null;
    _isLoading = false;
    _isMobileInputVisible = false;
    _isCluePanelCollapsed = restored;
    _mobileTextController.clear();
    _mobileInputFocusNode.unfocus();
    setState(() {});
    _requestGridFocus();
  }

  void _loadModePuzzle(GameMode mode) {
    final requestId = ++_loadRequestId;

    FutureOr<CrosswordPuzzle> result;
    try {
      final customLoader = widget.puzzleLoader;
      if (customLoader != null) {
        result = customLoader(mode);
      } else if (_repository.isLoaded) {
        result = _repository.loadPuzzleSync(mode);
      } else {
        result = _repository.loadPuzzle(mode);
      }
    } catch (error) {
      setState(() {
        _loadError = error;
        _isLoading = false;
      });
      return;
    }

    if (result is CrosswordPuzzle) {
      _applyLoadedPuzzle(result);
      return;
    }

    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    result
        .then((puzzle) {
          if (!mounted || requestId != _loadRequestId) return;
          _applyLoadedPuzzle(puzzle);
        })
        .catchError((Object error) {
          if (!mounted || requestId != _loadRequestId) return;
          setState(() {
            _loadError = error;
            _isLoading = false;
          });
        });
  }

  Future<bool> _confirmDiscardProgress({
    required String title,
    required String content,
    required String confirmLabel,
  }) async {
    final controller = _controller;
    if (controller == null ||
        controller.session.filledCellCount == 0 ||
        controller.isLocked) {
      return true;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('discard_progress_dialog'),
        title: Text(title),
        content: Text(content),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> _selectMode(GameMode mode) async {
    final controller = _controller;
    if (controller == null) return;
    if (mode == controller.puzzle.mode) {
      _requestGridFocus();
      return;
    }

    final targetLabel = mode.isDaily
        ? gameModeLabel(mode)
        : '随机盘面 · ${gameModeLabel(mode)}';
    final confirmed = await _confirmDiscardProgress(
      title: '切换盘面？',
      content: '当前盘面已有作答内容，切换至「$targetLabel」后当前进度将会丢失，确定继续吗？',
      confirmLabel: '确认切换',
    );
    if (!mounted) return;
    if (confirmed) {
      _loadModePuzzle(mode);
    } else {
      _requestGridFocus();
    }
  }

  Future<void> _generateNewRandomPuzzle({bool confirmIfDirty = true}) async {
    final controller = _controller;
    if (controller == null) return;
    final mode = controller.puzzle.mode;
    if (mode.isDaily) return;

    if (confirmIfDirty) {
      final confirmed = await _confirmDiscardProgress(
        title: '更换题目？',
        content: '当前盘面已有作答内容，换一题后当前进度将会丢失，确定继续吗？',
        confirmLabel: '确认换题',
      );
      if (!mounted) return;
      if (!confirmed) {
        _requestGridFocus();
        return;
      }
    }

    _loadModePuzzle(mode);
  }

  Future<void> _confirmClearAll() async {
    final controller = _controller;
    if (controller == null || controller.isLocked) return;

    if (controller.session.filledCellCount == 0 &&
        !controller.session.isSubmitted) {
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
      controller.clearAll();
      _closeMobileInput();
      _elapsedStopwatch
        ..reset()
        ..start();
    }
    _requestGridFocus();
  }

  Future<void> _submitAnswers() async {
    final controller = _controller;
    if (controller == null || controller.isLocked) return;

    _closeMobileInput();
    final result = controller.submit();
    if (result.isSolved) {
      _elapsedStopwatch.stop();
      _isCluePanelCollapsed = true;
      if (controller.puzzle.mode.isDaily) {
        controller.lockInput();
        await _dailyProgress.markTodayCompleted();
        if (!mounted) return;
      }
      setState(() {});
      await _showDutyCompleteDialog(controller.puzzle, result);
      return;
    }
    _requestGridFocus();
  }

  Future<void> _showDutyCompleteDialog(
    CrosswordPuzzle puzzle,
    SubmissionResult result,
  ) async {
    final colors = FfxivCrosswordColors.of(context);
    final elapsedText = _formatElapsed(_elapsedStopwatch.elapsed);
    final modeTitle = puzzle.mode.isDaily && puzzle.date != null
        ? '${gameModeLabel(puzzle.mode)} · ${puzzle.date}'
        : gameModeLabel(puzzle.mode);

    final playAgain = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('duty_complete_dialog'),
        title: Row(
          children: <Widget>[
            Icon(Icons.workspace_premium, color: colors.goldAccent, size: 26),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                '任务完成！',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'DUTY COMPLETE',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: colors.goldAccent,
                letterSpacing: 1.6,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            _StatRow(label: '挑战模式', value: modeTitle),
            const SizedBox(height: 6),
            _StatRow(
              label: '答对词条',
              value: '${result.correctEntryCount} / ${result.totalEntryCount}',
            ),
            const SizedBox(height: 6),
            _StatRow(
              label: '答对格子',
              value: '${result.correctCellCount} / ${result.totalCellCount}',
            ),
            const SizedBox(height: 6),
            _StatRow(label: '本次用时', value: elapsedText),
            if (puzzle.mode.isDaily) ...<Widget>[
              const SizedBox(height: 6),
              _StatRow(
                label: '连续日随',
                value: '${_dailyProgress.currentStreak} 天',
              ),
            ],
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('查看盘面'),
          ),
          if (!puzzle.mode.isDaily)
            FilledButton.icon(
              onPressed: () => Navigator.of(context).pop(true),
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('再来一局'),
            ),
        ],
      ),
    );

    if (!mounted) return;
    if (playAgain == true) {
      _generateNewRandomPuzzle(confirmIfDirty: false);
    } else {
      _requestGridFocus();
    }
  }

  Future<void> _openGithubRepo() async {
    final launcher = widget.onLaunchUrl;
    if (launcher != null) {
      await launcher(_githubRepoUri);
    } else {
      await launchUrl(_githubRepoUri, mode: LaunchMode.externalApplication);
    }
    _requestGridFocus();
  }

  Future<void> _showHelpDialog() async {
    final colors = FfxivCrosswordColors.of(context);
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('help_dialog'),
        title: Row(
          children: <Widget>[
            Icon(Icons.auto_awesome, color: colors.goldAccent, size: 22),
            const SizedBox(width: 8),
            const Text('帮助与关于'),
          ],
        ),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: SelectionArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text(
                    '• 每盘包含 20 个官方简体中文 FFXIV 词条（10 横向、10 纵向），所有词条均已去除标点与空格。',
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '• 本游戏采用「仅提交核验」规则：作答过程中不提供单格实时提示或揭晓功能，点击「提交答案」后统一结算。',
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '• 键盘操作：方向键移动格子，空格键在交叉格切换横/纵向，Tab / Shift+Tab 切换词条，Backspace / Delete 清除文字。',
                  ),
                  const SizedBox(height: 8),
                  const Text('• 支持中文输入法直接连续输入整词，字符会自动沿当前词条方向依次填入。'),
                  const Divider(height: 24),
                  Text(
                    '词库说明与反馈',
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  const Text('• 词库与盘面生成均由 AI 完成，目前仍在持续修改和补充中，可能存在疏漏或偏差。'),
                  const SizedBox(height: 8),
                  const Text(
                    '• 感谢最终幻想 XIV 中文维基（ff14.huijiwiki.com）提供的中文资料参考，相关词库内容遵循 CC BY-NC-SA 3.0 协议。',
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '• 如发现问题或有任何意见反馈，欢迎在 GitHub 提交 Issue，或发送邮件至 beta.kuang@gmail.com。',
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: <Widget>[
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('明白了'),
          ),
        ],
      ),
    );
    _requestGridFocus();
  }

  void _onSelectClueEntry(PlacedEntry entry) {
    _controller?.selectEntry(entry);
    if (_isMobilePlatform) {
      if (_isMobileInputVisible) {
        _syncMobileInputToActiveEntry();
      }
    } else {
      _inputFocusNode.requestFocus();
    }
  }

  static String _formatElapsed(Duration duration) {
    final totalSeconds = duration.inSeconds;
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      return _buildPlaceholderScaffold(context);
    }

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final puzzle = controller.puzzle;
        final session = controller.session;
        final colors = FfxivCrosswordColors.of(context);
        final progress = session.totalPlayableCellCount > 0
            ? session.filledCellCount / session.totalPlayableCellCount
            : 0.0;

        final screenWidth = MediaQuery.sizeOf(context).width;
        final isCompactBar = screenWidth < 760;

        final modeSplitControl = _ModeSplitControl(
          currentMode: puzzle.mode,
          dailyDate: puzzle.date,
          isDailyCompletedToday: _dailyProgress.isTodayCompleted,
          isCompact: isCompactBar,
          colors: colors,
          onSelectDaily: () => _selectMode(GameMode.dailyRoulette),
          onSelectRandomMode: _selectMode,
        );

        final refreshButton = !puzzle.mode.isDaily
            ? IconButton(
                key: const Key('new_puzzle_button'),
                tooltip: '换一题',
                onPressed: _generateNewRandomPuzzle,
                icon: const Icon(Icons.refresh, size: 20),
                visualDensity: VisualDensity.compact,
              )
            : null;

        final secondaryActions = _buildSecondaryActions(
          puzzle: puzzle,
          isLocked: controller.isLocked,
        );

        final progressBar = LinearProgressIndicator(
          value: _isLoading ? null : progress,
          minHeight: 3,
          backgroundColor: Theme.of(context).colorScheme.outlineVariant,
          valueColor: AlwaysStoppedAnimation<Color>(
            session.isComplete ? colors.goldAccent : colors.aetheryteAccent,
          ),
        );

        final titleIconSize = isCompactBar ? 16.0 : 20.0;
        final titleFontSize = isCompactBar ? 16.0 : null;

        return Scaffold(
          appBar: AppBar(
            titleSpacing: isCompactBar ? 10 : 14,
            title: Row(
              children: <Widget>[
                Icon(
                  Icons.auto_awesome,
                  key: const Key('app_title_icon'),
                  size: titleIconSize,
                  color: colors.goldAccent,
                ),
                SizedBox(width: isCompactBar ? 6 : 8),
                Text(
                  appTitleZh,
                  key: const Key('app_title_text'),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: titleFontSize,
                  ),
                ),
                SizedBox(width: isCompactBar ? 8 : 12),
                Flexible(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        modeSplitControl,
                        if (refreshButton != null) ...<Widget>[
                          const SizedBox(width: 4),
                          refreshButton,
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
            actions: isCompactBar
                ? null
                : <Widget>[...secondaryActions, const SizedBox(width: 12)],
            bottom: isCompactBar
                ? PreferredSize(
                    preferredSize: const Size.fromHeight(49),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Divider(height: 1),
                        SizedBox(
                          key: const Key('compact_actions_bar'),
                          height: 45,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: secondaryActions,
                              ),
                            ),
                          ),
                        ),
                        progressBar,
                      ],
                    ),
                  )
                : PreferredSize(
                    preferredSize: const Size.fromHeight(3),
                    child: progressBar,
                  ),
          ),
          body: LayoutBuilder(
            builder: (context, constraints) {
              final isMobile = _isMobilePlatform;
              final isWide = constraints.maxWidth >= _wideLayoutBreakpoint;
              final showShortcutsFooter =
                  !isMobile && !isCompactBar && constraints.maxHeight >= 520;
              final activeEntry = controller.activeEntry;
              final showMobileInput =
                  isMobile &&
                  _isMobileInputVisible &&
                  !controller.isLocked &&
                  activeEntry != null;

              final activeClueBanner = _ActiveClueBanner(
                controller: controller,
                isCompact: isCompactBar,
                isBottomDocked: isMobile,
                onPrevious: () {
                  controller.moveToNextEntry(reverse: true);
                  if (isMobile) {
                    if (_isMobileInputVisible) {
                      _syncMobileInputToActiveEntry();
                    }
                  } else {
                    _inputFocusNode.requestFocus();
                  }
                },
                onNext: () {
                  controller.moveToNextEntry();
                  if (isMobile) {
                    if (_isMobileInputVisible) {
                      _syncMobileInputToActiveEntry();
                    }
                  } else {
                    _inputFocusNode.requestFocus();
                  }
                },
                onToggleDirection: () {
                  controller.toggleDirection();
                  if (isMobile) {
                    if (_isMobileInputVisible) {
                      _syncMobileInputToActiveEntry();
                    }
                  } else {
                    _inputFocusNode.requestFocus();
                  }
                },
              );

              final boardSection = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (!isMobile) activeClueBanner,
                  if (session.lastSubmission != null)
                    _SubmissionBanner(
                      result: session.lastSubmission!,
                      isDaily: puzzle.mode.isDaily,
                    ),
                  Expanded(
                    child: CrosswordGrid(
                      controller: controller,
                      inputFocusNode: _inputFocusNode,
                      enableDirectInput: !isMobile,
                      onCellTap: isMobile ? _handleMobileCellTap : null,
                    ),
                  ),
                  if (showShortcutsFooter) const _ShortcutHintsBar(),
                ],
              );

              final Widget mainContent;
              if (isWide) {
                final clueWidth = (constraints.maxWidth * 0.34).clamp(
                  330.0,
                  430.0,
                );
                mainContent = Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(child: boardSection),
                    const VerticalDivider(width: 1),
                    SizedBox(
                      width: clueWidth,
                      child: CluePanel(
                        controller: controller,
                        onSelectEntry: _onSelectClueEntry,
                        useTabs: false,
                      ),
                    ),
                  ],
                );
              } else {
                // Temporarily hide the stacked clue panel while the mobile
                // input bar is open so the grid retains maximum height above
                // the floating input bar and soft keyboard.
                final showCluePanel = !showMobileInput;
                final cluePanelExpanded =
                    showCluePanel && !_isCluePanelCollapsed;
                mainContent = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(
                      flex: cluePanelExpanded ? 3 : 1,
                      child: boardSection,
                    ),
                    if (showCluePanel) ...<Widget>[
                      const Divider(height: 1),
                      // Keep a stable Flexible wrapper so CluePanel preserves
                      // its TabController index and scroll positions when
                      // toggling between collapsed and expanded states.
                      Flexible(
                        flex: _isCluePanelCollapsed ? 0 : 2,
                        fit: _isCluePanelCollapsed
                            ? FlexFit.loose
                            : FlexFit.tight,
                        child: CluePanel(
                          controller: controller,
                          onSelectEntry: _onSelectClueEntry,
                          useTabs: true,
                          isCollapsed: _isCluePanelCollapsed,
                          onToggleCollapsed: _toggleCluePanelCollapsed,
                        ),
                      ),
                    ],
                  ],
                );
              }

              if (!isMobile) {
                return mainContent;
              }

              final scheme = Theme.of(context).colorScheme;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(child: mainContent),
                  Material(
                    key: mobileBottomDockKey,
                    color: showMobileInput
                        ? scheme.surfaceContainerLowest
                        : scheme.surfaceContainerLow,
                    child: SafeArea(
                      top: false,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          activeClueBanner,
                          if (showMobileInput)
                            _MobileEntryInputBar(
                              entry: activeEntry,
                              textController: _mobileTextController,
                              focusNode: _mobileInputFocusNode,
                              onApply: _applyMobileInput,
                              onClose: _closeMobileInput,
                            ),
                        ],
                      ),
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

  List<Widget> _buildSecondaryActions({
    required CrosswordPuzzle puzzle,
    required bool isLocked,
  }) {
    return <Widget>[
      if (puzzle.mode.isDaily) ...<Widget>[
        _DailyStreakBadge(
          streak: _dailyProgress.currentStreak,
          isCompletedToday: _dailyProgress.isTodayCompleted,
        ),
        const SizedBox(width: 6),
      ],
      if (widget.onToggleTheme != null)
        IconButton(
          key: const Key('theme_toggle_button'),
          tooltip: widget.themeMode == ThemeMode.dark ? '切换浅色模式' : '切换深色模式',
          onPressed: () {
            widget.onToggleTheme?.call();
            _requestGridFocus();
          },
          icon: Icon(
            widget.themeMode == ThemeMode.dark
                ? Icons.light_mode_outlined
                : Icons.dark_mode_outlined,
            size: 20,
          ),
        ),
      IconButton(
        key: const Key('github_button'),
        tooltip: 'GitHub',
        onPressed: _openGithubRepo,
        icon: const _GithubIcon(size: 19),
      ),
      IconButton(
        key: const Key('help_button'),
        tooltip: '帮助与关于',
        onPressed: _showHelpDialog,
        icon: const Icon(Icons.help_outline, size: 20),
      ),
      const SizedBox(
        key: Key('actions_divider'),
        height: 20,
        child: VerticalDivider(width: 12, thickness: 1),
      ),
      IconButton(
        key: const Key('clear_all_button'),
        tooltip: '清空',
        onPressed: isLocked ? null : _confirmClearAll,
        icon: const Icon(Icons.delete_outline, size: 20),
      ),
      const SizedBox(width: 4),
      IconButton.filled(
        key: const Key('submit_button'),
        tooltip: isLocked ? '今日日随已完成' : '提交答案',
        onPressed: isLocked ? null : _submitAnswers,
        icon: const Icon(Icons.check, size: 20),
      ),
    ];
  }

  Widget _buildPlaceholderScaffold(BuildContext context) {
    final colors = FfxivCrosswordColors.of(context);
    final error = _loadError;
    final isCompactBar = MediaQuery.sizeOf(context).width < 760;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: isCompactBar ? 10 : 14,
        title: Row(
          children: <Widget>[
            Icon(
              Icons.auto_awesome,
              key: const Key('app_title_icon'),
              size: isCompactBar ? 16.0 : 20.0,
              color: colors.goldAccent,
            ),
            SizedBox(width: isCompactBar ? 6 : 8),
            Text(
              appTitleZh,
              key: const Key('app_title_text'),
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: isCompactBar ? 16.0 : null,
              ),
            ),
          ],
        ),
      ),
      body: Center(
        child: error == null
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  CircularProgressIndicator(color: colors.goldAccent),
                  const SizedBox(height: 16),
                  const Text('正在加载艾欧泽亚词库...'),
                ],
              )
            : Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.error_outline,
                      size: 40,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      '词库资源加载失败',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '$error',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => _loadModePuzzle(widget.initialMode),
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('重试加载'),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _DailyStreakBadge extends StatelessWidget {
  const _DailyStreakBadge({
    required this.streak,
    required this.isCompletedToday,
  });

  final int streak;
  final bool isCompletedToday;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = FfxivCrosswordColors.of(context);
    final hasStreak = streak > 0;
    final accent = hasStreak ? colors.goldAccent : scheme.onSurfaceVariant;
    final background = hasStreak
        ? colors.goldAccent.withValues(alpha: 0.14)
        : scheme.surfaceContainerLowest;
    final borderColor = hasStreak
        ? colors.goldAccent.withValues(alpha: 0.5)
        : scheme.outlineVariant;
    final tooltip = isCompletedToday
        ? '连续完成日随 $streak 天（今日已完成）'
        : '连续完成日随 $streak 天';

    return Tooltip(
      message: tooltip,
      child: Container(
        key: const Key('daily_streak_badge'),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.local_fire_department_rounded, size: 16, color: accent),
            const SizedBox(width: 4),
            Text(
              '连续 $streak 天',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: hasStreak ? scheme.onSurface : scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeSplitControl extends StatelessWidget {
  const _ModeSplitControl({
    required this.currentMode,
    required this.dailyDate,
    required this.isDailyCompletedToday,
    required this.isCompact,
    required this.colors,
    required this.onSelectDaily,
    required this.onSelectRandomMode,
  });

  final GameMode currentMode;
  final String? dailyDate;
  final bool isDailyCompletedToday;
  final bool isCompact;
  final FfxivCrosswordColors colors;
  final VoidCallback onSelectDaily;
  final ValueChanged<GameMode> onSelectRandomMode;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDaily = currentMode.isDaily;
    final dailyLabel = isDaily && dailyDate != null
        ? '${gameModeLabel(GameMode.dailyRoulette)} · $dailyDate'
        : gameModeLabel(GameMode.dailyRoulette);
    final randomPrefix = isCompact ? '随机' : '随机盘面';
    final randomLabel = isDaily
        ? randomPrefix
        : '$randomPrefix · ${gameModeLabel(currentMode)}';

    final activeTextStyle = Theme.of(context).textTheme.labelLarge?.copyWith(
      fontWeight: FontWeight.w700,
      color: scheme.onPrimaryContainer,
    );
    final inactiveTextStyle = Theme.of(context).textTheme.labelLarge
        ?.copyWith(fontWeight: FontWeight.w500, color: scheme.onSurfaceVariant);

    return Material(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9),
        side: BorderSide(color: colors.goldAccent.withValues(alpha: 0.55)),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            InkWell(
              key: const Key('daily_mode_button'),
              onTap: onSelectDaily,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 6,
                ),
                color: isDaily ? scheme.primaryContainer : Colors.transparent,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (isDailyCompletedToday)
                      Icon(
                        Icons.check_circle,
                        key: const Key('daily_completed_icon'),
                        size: 14,
                        color: colors.difficultyEasy,
                      )
                    else
                      _ModeColorDot(
                        color: isDaily
                            ? colors.goldAccent
                            : scheme.onSurfaceVariant.withValues(alpha: 0.45),
                      ),
                    const SizedBox(width: 6),
                    Text(
                      dailyLabel,
                      style: isDaily ? activeTextStyle : inactiveTextStyle,
                    ),
                  ],
                ),
              ),
            ),
            VerticalDivider(
              width: 1,
              thickness: 1,
              color: colors.goldAccent.withValues(alpha: 0.4),
            ),
            PopupMenuButton<GameMode>(
              key: const Key('random_mode_selector_button'),
              tooltip: '选择随机盘面难度',
              onSelected: onSelectRandomMode,
              itemBuilder: (context) => GameMode.randomModes
                  .map(
                    (mode) => PopupMenuItem<GameMode>(
                      value: mode,
                      child: Row(
                        children: <Widget>[
                          SizedBox(
                            width: 22,
                            child: mode == currentMode
                                ? Icon(
                                    Icons.check,
                                    size: 18,
                                    color: colors.goldAccent,
                                  )
                                : _ModeColorDot(
                                    color: colors.colorForMode(mode),
                                  ),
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
              child: Container(
                padding: const EdgeInsets.fromLTRB(11, 6, 7, 6),
                color: !isDaily ? scheme.primaryContainer : Colors.transparent,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (!isDaily) ...<Widget>[
                      _ModeColorDot(color: colors.colorForMode(currentMode)),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      randomLabel,
                      style: !isDaily ? activeTextStyle : inactiveTextStyle,
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.arrow_drop_down,
                      size: 18,
                      color: !isDaily
                          ? scheme.onPrimaryContainer
                          : scheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeColorDot extends StatelessWidget {
  const _ModeColorDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(width: 24),
        Text(
          value,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _ActiveClueBanner extends StatelessWidget {
  const _ActiveClueBanner({
    required this.controller,
    required this.isCompact,
    this.isBottomDocked = false,
    required this.onPrevious,
    required this.onNext,
    required this.onToggleDirection,
  });

  final CrosswordController controller;
  final bool isCompact;
  final bool isBottomDocked;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onToggleDirection;

  @override
  Widget build(BuildContext context) {
    final entry = controller.activeEntry;
    final scheme = Theme.of(context).colorScheme;
    final colors = FfxivCrosswordColors.of(context);
    final canToggle =
        controller.puzzle.entryAt(
          controller.selectedCell,
          controller.activeDirection.opposite,
        ) !=
        null;

    final clueFontSize = isCompact ? 13.5 : 15.5;
    final badgeFontSize = isCompact ? 11.5 : 13.0;
    final difficultyFontSize = isCompact ? 10.5 : 11.5;

    return Container(
      key: const Key('active_clue_banner'),
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 10 : 14,
        vertical: isCompact ? 8 : 10,
      ),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: isBottomDocked
            ? Border(top: BorderSide(color: scheme.outlineVariant))
            : Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          IconButton(
            key: const Key('previous_clue_button'),
            tooltip: '上一条词条 (Shift+Tab)',
            onPressed: onPrevious,
            icon: const Icon(Icons.chevron_left),
            visualDensity: VisualDensity.compact,
          ),
          const SizedBox(width: 4),
          if (entry != null)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: isCompact ? 5.5 : 4.0),
                child: Text.rich(
                  key: const Key('active_clue_rich_text'),
                  TextSpan(
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontSize: clueFontSize,
                      height: 1.45,
                      fontWeight: FontWeight.w500,
                    ),
                    children: <InlineSpan>[
                      WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Container(
                            key: const Key('active_clue_number_badge'),
                            padding: EdgeInsets.symmetric(
                              horizontal: isCompact ? 6 : 8,
                              vertical: isCompact ? 1.5 : 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.primaryContainer,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: colors.aetheryteAccent.withValues(
                                  alpha: 0.35,
                                ),
                              ),
                            ),
                            child: Text(
                              '${entry.number} ${directionLabel(entry.direction)}',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: badgeFontSize,
                                height: 1.15,
                                color: scheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                        ),
                      ),
                      TextSpan(text: '${entry.clue}（${entry.length} 字）'),
                      WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: _MetaPill(
                            label: difficultyLabel(entry.difficulty),
                            color: colors.colorForDifficulty(entry.difficulty),
                            fontSize: difficultyFontSize,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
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
            key: const Key('next_clue_button'),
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

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.label,
    required this.color,
    this.fontSize = 11.5,
  });

  final String label;
  final Color color;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: fontSize,
          height: 1.15,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _MobileEntryInputBar extends StatelessWidget {
  const _MobileEntryInputBar({
    required this.entry,
    required this.textController,
    required this.focusNode,
    required this.onApply,
    required this.onClose,
  });

  final PlacedEntry entry;
  final TextEditingController textController;
  final FocusNode focusNode;
  final VoidCallback onApply;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = FfxivCrosswordColors.of(context);

    return Container(
      key: mobileEntryInputBarKey,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: textController,
              builder: (context, value, _) {
                final charCount = value.text.characters.length;
                return TextField(
                  key: mobileEntryTextInputKey,
                  controller: textController,
                  focusNode: focusNode,
                  maxLength: entry.length,
                  // Allow CJK IME composition (e.g. Pinyin) to exceed the
                  // final character limit until the Hanzi are committed.
                  maxLengthEnforcement:
                      MaxLengthEnforcement.truncateAfterCompositionEnds,
                  buildCounter: (
                    _, {
                    required currentLength,
                    required isFocused,
                    required maxLength,
                  }) => null,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => onApply(),
                  autocorrect: false,
                  maxLines: 1,
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: scheme.surface,
                    hintText: '输入 ${entry.length} 字答案',
                    suffixText: '$charCount/${entry.length} 字',
                    suffixStyle: Theme.of(context).textTheme.labelMedium
                        ?.copyWith(
                          color: charCount == entry.length
                              ? colors.aetheryteAccent
                              : scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 9,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            key: mobileEntryApplyButtonKey,
            onPressed: onApply,
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            child: const Text('填入'),
          ),
          const SizedBox(width: 2),
          IconButton(
            key: mobileEntryCloseButtonKey,
            tooltip: '收起输入',
            onPressed: onClose,
            icon: const Icon(Icons.close, size: 20),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

class _SubmissionBanner extends StatelessWidget {
  const _SubmissionBanner({required this.result, required this.isDaily});

  final SubmissionResult result;
  final bool isDaily;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = FfxivCrosswordColors.of(context);
    final solved = result.isSolved;

    final background = solved
        ? colors.solvedBannerBg
        : scheme.secondaryContainer;
    final foreground = solved
        ? colors.solvedBannerFg
        : scheme.onSecondaryContainer;

    final message = solved
        ? isDaily
              ? '今日日随已完成！全部 ${result.totalEntryCount} 个词条（共 ${result.totalCellCount} 格）完全正确。'
              : '挑战成功！全部 ${result.totalEntryCount} 个词条（共 ${result.totalCellCount} 格）完全正确。'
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
      key: const Key('shortcut_hints_bar'),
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

class _GithubIcon extends StatelessWidget {
  const _GithubIcon({this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) {
    final color =
        IconTheme.of(context).color ?? Theme.of(context).colorScheme.onSurface;
    return CustomPaint(
      size: Size.square(size),
      painter: _GithubIconPainter(color: color),
    );
  }
}

class _GithubIconPainter extends CustomPainter {
  const _GithubIconPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    // Standard 24x24 GitHub Octocat mark path.
    final path = Path()
      ..moveTo(12, 0.297)
      ..cubicTo(5.37, 0.297, 0, 5.67, 0, 12.297)
      ..relativeCubicTo(0, 5.303, 3.438, 9.8, 8.205, 11.385)
      ..relativeCubicTo(0.6, 0.113, 0.82, -0.258, 0.82, -0.577)
      ..relativeCubicTo(0, -0.285, -0.01, -1.04, -0.015, -2.04)
      ..relativeCubicTo(-3.338, 0.724, -4.042, -1.61, -4.042, -1.61)
      ..cubicTo(4.422, 18.07, 3.633, 17.7, 3.633, 17.7)
      ..relativeCubicTo(-1.087, -0.744, 0.084, -0.729, 0.084, -0.729)
      ..relativeCubicTo(1.205, 0.084, 1.838, 1.236, 1.838, 1.236)
      ..relativeCubicTo(1.07, 1.835, 2.809, 1.305, 3.495, 0.998)
      ..relativeCubicTo(0.108, -0.776, 0.417, -1.305, 0.76, -1.605)
      ..relativeCubicTo(-2.665, -0.3, -5.466, -1.332, -5.466, -5.93)
      ..relativeCubicTo(0, -1.31, 0.465, -2.38, 1.235, -3.22)
      ..relativeCubicTo(-0.135, -0.303, -0.54, -1.523, 0.105, -3.176)
      ..relativeCubicTo(0, 0, 1.005, -0.322, 3.3, 1.23)
      ..relativeCubicTo(0.96, -0.267, 1.98, -0.399, 3, -0.405)
      ..relativeCubicTo(1.02, 0.006, 2.04, 0.138, 3, 0.405)
      ..relativeCubicTo(2.28, -1.552, 3.285, -1.23, 3.285, -1.23)
      ..relativeCubicTo(0.645, 1.653, 0.24, 2.873, 0.12, 3.176)
      ..relativeCubicTo(0.765, 0.84, 1.23, 1.91, 1.23, 3.22)
      ..relativeCubicTo(0, 4.61, -2.805, 5.625, -5.475, 5.92)
      ..relativeCubicTo(0.42, 0.36, 0.81, 1.096, 0.81, 2.22)
      ..relativeCubicTo(0, 1.606, -0.015, 2.896, -0.015, 3.286)
      ..relativeCubicTo(0, 0.315, 0.21, 0.69, 0.825, 0.57)
      ..cubicTo(20.565, 22.092, 24, 17.592, 24, 12.297)
      ..relativeCubicTo(0, -6.627, -5.373, -12, -12, -12)
      ..close();

    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GithubIconPainter oldDelegate) =>
      oldDelegate.color != color;
}
