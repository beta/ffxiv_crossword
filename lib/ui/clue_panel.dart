/// Clue list panel for Across and Down entries with auto-scroll and
/// submit-only status indicators.
library;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/game_session.dart';
import '../domain/models.dart';
import 'crossword_controller.dart';
import 'ffxiv_theme.dart';
import 'ui_labels.dart';

/// Returns the deterministic widget key for a clue list tile.
Key clueItemKey(PlacedEntry entry) =>
    Key('clue_item_${entry.direction.key}_${entry.number}');

/// Widget key for the collapse/expand toggle button in tabbed [CluePanel] mode.
const Key cluePanelToggleButtonKey = Key('clue_panel_toggle_button');

/// Displays Across and Down clue lists in either a side-by-side/stacked split
/// layout (wide desktop/web) or a tabbed layout (narrow windows).
class CluePanel extends StatefulWidget {
  const CluePanel({
    super.key,
    required this.controller,
    required this.onSelectEntry,
    required this.useTabs,
    this.isCollapsed = false,
    this.onToggleCollapsed,
  });

  final CrosswordController controller;
  final ValueChanged<PlacedEntry> onSelectEntry;

  /// When true, renders a TabBar switching between Across and Down lists.
  /// When false, renders both sections simultaneously in a vertical split.
  final bool useTabs;

  /// When true in tabbed mode, minimizes the panel to only the tab header row.
  final bool isCollapsed;

  /// Callback invoked when the user toggles the collapsed state in tabbed mode.
  final VoidCallback? onToggleCollapsed;

  @override
  State<CluePanel> createState() => _CluePanelState();
}

class _CluePanelState extends State<CluePanel>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final ScrollController _acrossScrollController = ScrollController();
  final ScrollController _downScrollController = ScrollController();
  final Map<PlacedEntry, GlobalKey> _itemKeys = <PlacedEntry, GlobalKey>{};

  CrosswordPuzzle? _lastPuzzle;
  int _lastSelectionVersion = -1;
  PlacedEntry? _pendingTabScrollEntry;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(_onTabChanged);
    widget.controller.addListener(_onControllerChanged);
    _lastPuzzle = widget.controller.puzzle;
  }

  @override
  void didUpdateWidget(covariant CluePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _itemKeys.clear();
      _lastPuzzle = widget.controller.puzzle;
      _lastSelectionVersion = -1;
      _pendingTabScrollEntry = null;
    }
    if (oldWidget.isCollapsed && !widget.isCollapsed && widget.useTabs) {
      final activeEntry = widget.controller.activeEntry;
      if (activeEntry != null) {
        _scheduleScrollToEntries(<PlacedEntry>[activeEntry]);
      }
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _acrossScrollController.dispose();
    _downScrollController.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (_tabController.indexIsChanging) return;
    final pending = _pendingTabScrollEntry;
    if (pending == null) return;
    _pendingTabScrollEntry = null;
    _scheduleScrollToEntries(<PlacedEntry>[pending]);
  }

  void _onControllerChanged() {
    final puzzle = widget.controller.puzzle;
    if (puzzle != _lastPuzzle) {
      _lastPuzzle = puzzle;
      _itemKeys.clear();
      _pendingTabScrollEntry = null;
    }

    final selectionVersion = widget.controller.selectionVersion;
    if (selectionVersion == _lastSelectionVersion) return;
    _lastSelectionVersion = selectionVersion;

    final selected = widget.controller.selectedCell;
    final acrossEntry = puzzle.entryAt(selected, Direction.across);
    final downEntry = puzzle.entryAt(selected, Direction.down);
    final activeEntry = widget.controller.activeEntry;

    if (widget.useTabs) {
      if (activeEntry == null) return;
      final targetTab = activeEntry.direction == Direction.across ? 0 : 1;
      if (_tabController.index != targetTab) {
        _pendingTabScrollEntry = activeEntry;
        _tabController.animateTo(targetTab);
      } else {
        _scheduleScrollToEntries(<PlacedEntry>[activeEntry]);
      }
      return;
    }

    // In split view both Across and Down lists are visible simultaneously, so
    // scroll each list whose entry covers the selected cell.
    final targets = <PlacedEntry>[?acrossEntry, ?downEntry];
    if (targets.isNotEmpty) {
      _scheduleScrollToEntries(targets);
    }
  }

  void _scheduleScrollToEntries(List<PlacedEntry> entries) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      for (final entry in entries) {
        _ensureEntryVisible(entry);
      }
    });
  }

  void _ensureEntryVisible(PlacedEntry entry) {
    final itemContext = _itemKeys[entry]?.currentContext;
    if (itemContext == null) return;

    final renderObject = itemContext.findRenderObject();
    final scrollable = Scrollable.maybeOf(itemContext);
    if (renderObject == null || scrollable == null) return;

    final viewport = RenderAbstractViewport.maybeOf(renderObject);
    if (viewport != null && scrollable.position.hasPixels) {
      final currentOffset = scrollable.position.pixels;
      final revealTop = viewport.getOffsetToReveal(renderObject, 0.0).offset;
      final revealBottom = viewport.getOffsetToReveal(renderObject, 1.0).offset;
      if (currentOffset >= revealBottom && currentOffset <= revealTop) {
        return;
      }
    }

    Scrollable.ensureVisible(
      itemContext,
      alignment: 0.3,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
    );
  }

  GlobalKey _keyFor(PlacedEntry entry) =>
      _itemKeys.putIfAbsent(entry, GlobalKey.new);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final puzzle = widget.controller.puzzle;
        final activeEntry = widget.controller.activeEntry;

        if (widget.useTabs) {
          final scheme = Theme.of(context).colorScheme;
          return Column(
            mainAxisSize: widget.isCollapsed
                ? MainAxisSize.min
                : MainAxisSize.max,
            children: <Widget>[
              Container(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  border: widget.isCollapsed
                      ? null
                      : Border(
                          bottom: BorderSide(color: scheme.outlineVariant),
                        ),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: TabBar(
                        controller: _tabController,
                        dividerColor: Colors.transparent,
                        onTap: (_) {
                          if (widget.isCollapsed) {
                            widget.onToggleCollapsed?.call();
                          }
                        },
                        tabs: <Widget>[
                          Tab(
                            height: 40,
                            text:
                                '${directionLabel(Direction.across)} (${puzzle.acrossEntries.length})',
                          ),
                          Tab(
                            height: 40,
                            text:
                                '${directionLabel(Direction.down)} (${puzzle.downEntries.length})',
                          ),
                        ],
                      ),
                    ),
                    if (widget.onToggleCollapsed != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: IconButton(
                          key: cluePanelToggleButtonKey,
                          tooltip: widget.isCollapsed ? '展开线索面板' : '隐藏线索面板',
                          onPressed: widget.onToggleCollapsed,
                          icon: Icon(
                            widget.isCollapsed
                                ? Icons.keyboard_arrow_up
                                : Icons.keyboard_arrow_down,
                            size: 20,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                  ],
                ),
              ),
              if (!widget.isCollapsed)
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: <Widget>[
                      _buildClueList(
                        puzzle.acrossEntries,
                        activeEntry,
                        _acrossScrollController,
                      ),
                      _buildClueList(
                        puzzle.downEntries,
                        activeEntry,
                        _downScrollController,
                      ),
                    ],
                  ),
                ),
            ],
          );
        }

        return Column(
          children: <Widget>[
            Expanded(
              child: _ClueSection(
                title:
                    '${directionLabel(Direction.across)} (${puzzle.acrossEntries.length})',
                child: _buildClueList(
                  puzzle.acrossEntries,
                  activeEntry,
                  _acrossScrollController,
                ),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _ClueSection(
                title:
                    '${directionLabel(Direction.down)} (${puzzle.downEntries.length})',
                child: _buildClueList(
                  puzzle.downEntries,
                  activeEntry,
                  _downScrollController,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // Eagerly builds all 10 entries in a Column inside SingleChildScrollView so
  // off-screen clues always retain a mounted RenderObject for ensureVisible.
  Widget _buildClueList(
    List<PlacedEntry> entries,
    PlacedEntry? activeEntry,
    ScrollController scrollController,
  ) {
    return SingleChildScrollView(
      controller: scrollController,
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: entries
            .map((entry) {
              final isActive = entry == activeEntry;
              final isFilled = widget.controller.session
                  .entryInputs(entry)
                  .every((ch) => ch != null && ch.isNotEmpty);
              final evaluation = widget.controller.evaluationForEntry(entry);

              return _ClueRow(
                key: _keyFor(entry),
                tileKey: clueItemKey(entry),
                entry: entry,
                isActive: isActive,
                isFilled: isFilled,
                evaluation: evaluation,
                onTap: () => widget.onSelectEntry(entry),
              );
            })
            .toList(growable: false),
      ),
    );
  }
}

class _ClueSection extends StatelessWidget {
  const _ClueSection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = FfxivCrosswordColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          color: scheme.surfaceContainerLow,
          child: Row(
            children: <Widget>[
              Icon(Icons.diamond_outlined, size: 14, color: colors.goldAccent),
              const SizedBox(width: 6),
              Text(
                title,
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(child: child),
      ],
    );
  }
}

class _ClueRow extends StatelessWidget {
  const _ClueRow({
    super.key,
    required this.tileKey,
    required this.entry,
    required this.isActive,
    required this.isFilled,
    required this.evaluation,
    required this.onTap,
  });

  final Key tileKey;
  final PlacedEntry entry;
  final bool isActive;
  final bool isFilled;
  final EntryEvaluation? evaluation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = FfxivCrosswordColors.of(context);

    Widget? trailing;
    if (evaluation != null) {
      trailing = Icon(
        evaluation!.isCorrect
            ? Icons.check_circle_outline
            : Icons.cancel_outlined,
        size: 18,
        color: evaluation!.isCorrect
            ? colors.difficultyEasy
            : colors.cellIncorrectFg,
      );
    } else if (isFilled) {
      trailing = Icon(
        Icons.done,
        size: 16,
        color: colors.goldAccent.withValues(alpha: 0.85),
      );
    }

    return InkWell(
      key: tileKey,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: isActive
              ? colors.cellHighlighted.withValues(alpha: 0.72)
              : null,
          border: Border(
            left: BorderSide(
              color: isActive ? colors.goldAccent : Colors.transparent,
              width: 3,
            ),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: 28,
              child: Text(
                '${entry.number}.',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: isActive
                      ? colors.aetheryteAccent
                      : scheme.onSurfaceVariant,
                ),
              ),
            ),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: <InlineSpan>[
                    TextSpan(text: entry.clue),
                    TextSpan(
                      text: ' (${entry.length} 字)',
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.35,
                  color: isFilled && !isActive && evaluation == null
                      ? scheme.onSurfaceVariant
                      : scheme.onSurface,
                ),
              ),
            ),
            const SizedBox(width: 8),
            _ClueDifficultyTag(
              label: difficultyLabel(entry.difficulty),
              color: colors.colorForDifficulty(entry.difficulty),
            ),
            if (trailing != null) ...<Widget>[
              const SizedBox(width: 6),
              trailing,
            ],
          ],
        ),
      ),
    );
  }
}

class _ClueDifficultyTag extends StatelessWidget {
  const _ClueDifficultyTag({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 1),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          height: 1.15,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
