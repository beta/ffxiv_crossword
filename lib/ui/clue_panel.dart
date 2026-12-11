/// Clue list panel for Across and Down entries with auto-scroll and
/// submit-only status indicators.
library;

import 'package:material_ui/material_ui.dart';

import '../domain/game_session.dart';
import '../domain/models.dart';
import 'crossword_controller.dart';
import 'ui_labels.dart';

/// Returns the deterministic widget key for a clue list tile.
Key clueItemKey(PlacedEntry entry) =>
    Key('clue_item_${entry.direction.key}_${entry.number}');

/// Displays Across and Down clue lists in either a side-by-side/stacked split
/// layout (wide desktop/web) or a tabbed layout (narrow windows).
class CluePanel extends StatefulWidget {
  const CluePanel({
    super.key,
    required this.controller,
    required this.onSelectEntry,
    required this.useTabs,
  });

  final CrosswordController controller;
  final ValueChanged<PlacedEntry> onSelectEntry;

  /// When true, renders a TabBar switching between Across and Down lists.
  /// When false, renders both sections simultaneously in a vertical split.
  final bool useTabs;

  @override
  State<CluePanel> createState() => _CluePanelState();
}

class _CluePanelState extends State<CluePanel>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final Map<PlacedEntry, GlobalKey> _itemKeys = <PlacedEntry, GlobalKey>{};
  PlacedEntry? _lastScrolledEntry;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant CluePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _itemKeys.clear();
      _lastScrolledEntry = null;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _tabController.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    final active = widget.controller.activeEntry;
    if (active == null || active == _lastScrolledEntry) return;
    _lastScrolledEntry = active;

    if (widget.useTabs) {
      final targetTab = active.direction == Direction.across ? 0 : 1;
      if (_tabController.index != targetTab) {
        _tabController.animateTo(targetTab);
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final itemContext = _itemKeys[active]?.currentContext;
      if (itemContext != null) {
        Scrollable.ensureVisible(
          itemContext,
          duration: const Duration(milliseconds: 160),
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      }
    });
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
          return Column(
            children: <Widget>[
              TabBar(
                controller: _tabController,
                tabs: <Widget>[
                  Tab(
                    text:
                        '${directionLabel(Direction.across)} (${puzzle.acrossEntries.length})',
                  ),
                  Tab(
                    text:
                        '${directionLabel(Direction.down)} (${puzzle.downEntries.length})',
                  ),
                ],
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: <Widget>[
                    _buildClueList(puzzle.acrossEntries, activeEntry),
                    _buildClueList(puzzle.downEntries, activeEntry),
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
                child: _buildClueList(puzzle.acrossEntries, activeEntry),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _ClueSection(
                title:
                    '${directionLabel(Direction.down)} (${puzzle.downEntries.length})',
                child: _buildClueList(puzzle.downEntries, activeEntry),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildClueList(List<PlacedEntry> entries, PlacedEntry? activeEntry) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 4),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final entry = entries[index];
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
      },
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          color: scheme.surfaceContainerLow,
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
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

    Widget? trailing;
    if (evaluation != null) {
      trailing = Icon(
        evaluation!.isCorrect
            ? Icons.check_circle_outline
            : Icons.cancel_outlined,
        size: 18,
        color: evaluation!.isCorrect ? const Color(0xFF1B873F) : scheme.error,
      );
    } else if (isFilled) {
      trailing = Icon(
        Icons.done,
        size: 16,
        color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
      );
    }

    return InkWell(
      key: tileKey,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: isActive
              ? scheme.primaryContainer.withValues(alpha: 0.55)
              : null,
          border: Border(
            left: BorderSide(
              color: isActive ? scheme.primary : Colors.transparent,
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
                  color: isActive ? scheme.primary : scheme.onSurfaceVariant,
                ),
              ),
            ),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: <InlineSpan>[
                    TextSpan(text: entry.clue),
                    TextSpan(
                      text: ' (${entry.length}字)',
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
            if (trailing != null) ...<Widget>[
              const SizedBox(width: 8),
              trailing,
            ],
          ],
        ),
      ),
    );
  }
}
