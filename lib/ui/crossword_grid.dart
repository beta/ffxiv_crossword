/// Interactive crossword grid widget with desktop/web keyboard navigation and
/// Chinese IME input support.
library;

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/game_session.dart';
import '../domain/models.dart';
import 'crossword_controller.dart';
import 'ffxiv_theme.dart';

/// Key for the hidden IME-capable [TextField] used by tests and focus wiring.
const Key crosswordTextInputKey = Key('crossword_text_input');

/// Returns the deterministic widget key for playable or blocked cell
/// `(row, col)`.
Key crosswordCellKey(int row, int col) => Key('crossword_cell_${row}_$col');

/// Renders the 2D crossword grid and captures keyboard + Chinese IME input.
class CrosswordGrid extends StatefulWidget {
  const CrosswordGrid({
    super.key,
    required this.controller,
    required this.inputFocusNode,
    this.enableDirectInput = true,
    this.onCellTap,
  });

  final CrosswordController controller;

  /// Focus node attached to the grid's hidden IME-capable text field so outer
  /// controls (such as clue clicks) can return keyboard focus to the board.
  final FocusNode inputFocusNode;

  /// Whether direct keyboard and hidden-field IME input is enabled on the grid.
  /// Disabled on mobile platforms where input is routed through an explicit
  /// entry text box instead.
  final bool enableDirectInput;

  /// Optional callback invoked after a playable cell is tapped and selected.
  final ValueChanged<GridPoint>? onCellTap;

  @override
  State<CrosswordGrid> createState() => _CrosswordGridState();
}

class _CrosswordGridState extends State<CrosswordGrid> {
  final TextEditingController _textController = TextEditingController();
  bool _isResettingText = false;

  @override
  void initState() {
    super.initState();
    if (widget.enableDirectInput) {
      widget.inputFocusNode.onKeyEvent = _handleKeyEvent;
    }
    _textController.addListener(_handleTextChange);
  }

  @override
  void didUpdateWidget(covariant CrosswordGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.inputFocusNode != widget.inputFocusNode ||
        oldWidget.enableDirectInput != widget.enableDirectInput) {
      oldWidget.inputFocusNode.onKeyEvent = null;
      widget.inputFocusNode.onKeyEvent = widget.enableDirectInput
          ? _handleKeyEvent
          : null;
    }
  }

  @override
  void dispose() {
    widget.inputFocusNode.onKeyEvent = null;
    _textController.removeListener(_handleTextChange);
    _textController.dispose();
    super.dispose();
  }

  bool get _isImeComposing {
    final composing = _textController.value.composing;
    return composing.isValid && !composing.isCollapsed;
  }

  void _handleTextChange() {
    if (_isResettingText) return;

    final value = _textController.value;
    if (value.composing.isValid && !value.composing.isCollapsed) {
      final preview = value.composing.textInside(value.text);
      widget.controller.setComposingText(preview);
      return;
    }

    if (value.text.isEmpty) {
      if (widget.controller.composingText.isNotEmpty) {
        widget.controller.setComposingText('');
      }
      return;
    }

    final committed = value.text;
    _isResettingText = true;
    _textController.value = TextEditingValue.empty;
    _isResettingText = false;

    widget.controller.inputText(committed);
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    // Allow the OS IME to process navigation/selection keys while composing.
    if (_isImeComposing) {
      return KeyEventResult.ignored;
    }

    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    final key = event.logicalKey;
    final controller = widget.controller;

    if (key == LogicalKeyboardKey.arrowLeft) {
      controller.moveByArrow(Direction.across, -1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      controller.moveByArrow(Direction.across, 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      controller.moveByArrow(Direction.down, -1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      controller.moveByArrow(Direction.down, 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.tab) {
      final reverse = HardwareKeyboard.instance.isShiftPressed;
      controller.moveToNextEntry(reverse: reverse);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.space) {
      if (event is KeyDownEvent) {
        controller.toggleDirection();
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.backspace) {
      controller.handleBackspace();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.delete) {
      controller.handleDelete();
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  void _onCellTapped(GridPoint point) {
    widget.controller.selectCell(point);
    if (widget.enableDirectInput) {
      widget.inputFocusNode.requestFocus();
    }
    widget.onCellTap?.call(point);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final puzzle = widget.controller.puzzle;
        final activeEntry = widget.controller.activeEntry;
        final activeCells = activeEntry == null
            ? const <GridPoint>{}
            : activeEntry.cells.toSet();
        final selected = widget.controller.selectedCell;
        final submission = widget.controller.session.lastSubmission;

        return LayoutBuilder(
          builder: (context, constraints) {
            const outerPadding = 12.0;
            const borderWidth = 2.0;
            final availWidth = math.max(
              0.0,
              constraints.maxWidth - outerPadding * 2 - borderWidth * 2,
            );
            final availHeight = math.max(
              0.0,
              constraints.maxHeight - outerPadding * 2 - borderWidth * 2,
            );

            final widthFit = puzzle.width > 0
                ? availWidth / puzzle.width
                : 36.0;
            final heightFit = puzzle.height > 0
                ? availHeight / puzzle.height
                : 36.0;
            final cellSize = math.min(widthFit, heightFit).clamp(28.0, 48.0);

            final gridWidth = cellSize * puzzle.width;
            final gridHeight = cellSize * puzzle.height;

            final colors = FfxivCrosswordColors.of(context);

            final board = Container(
              width: gridWidth + borderWidth * 2,
              height: gridHeight + borderWidth * 2,
              decoration: BoxDecoration(
                color: colors.boardBackdrop,
                border: Border.all(
                  color: colors.boardBorder,
                  width: borderWidth,
                ),
                borderRadius: BorderRadius.circular(6),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Stack(
                children: <Widget>[
                  if (widget.enableDirectInput)
                    // Anchor the invisible TextField to the active cell so
                    // desktop/web OS IME candidate popups appear near the cursor.
                    Positioned(
                      left: selected.col * cellSize,
                      top: selected.row * cellSize,
                      width: cellSize,
                      height: cellSize,
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: 0.0,
                          child: TextField(
                            key: crosswordTextInputKey,
                            controller: _textController,
                            focusNode: widget.inputFocusNode,
                            autofocus: true,
                            readOnly: widget.controller.isLocked,
                            autocorrect: false,
                            enableSuggestions: false,
                            enableInteractiveSelection: false,
                            showCursor: false,
                            maxLines: 1,
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              isCollapsed: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                      ),
                    ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: List<Widget>.generate(puzzle.height, (row) {
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List<Widget>.generate(puzzle.width, (col) {
                          final point = GridPoint(row, col);
                          final isPlayable = puzzle.isPlayablePoint(point);
                          if (!isPlayable) {
                            return SizedBox(
                              key: crosswordCellKey(row, col),
                              width: cellSize,
                              height: cellSize,
                            );
                          }

                          final isSelected = point == selected;
                          final isHighlighted = activeCells.contains(point);
                          final value = widget.controller.session.inputAt(
                            point,
                          );
                          final clueNumber = puzzle.clueNumbers[point];
                          final evaluation = submission?.cellResults[point];
                          final composing = isSelected
                              ? widget.controller.composingText
                              : '';

                          return _CrosswordCellTile(
                            key: crosswordCellKey(row, col),
                            size: cellSize,
                            clueNumber: clueNumber,
                            value: value,
                            composingText: composing,
                            isSelected: isSelected,
                            isHighlighted: isHighlighted,
                            activeDirection: widget.controller.activeDirection,
                            evaluation: evaluation,
                            onTap: () => _onCellTapped(point),
                          );
                        }),
                      );
                    }),
                  ),
                ],
              ),
            );

            final needsScroll =
                gridWidth + outerPadding * 2 + borderWidth * 2 >
                    constraints.maxWidth ||
                gridHeight + outerPadding * 2 + borderWidth * 2 >
                    constraints.maxHeight;

            if (!needsScroll) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(outerPadding),
                  child: board,
                ),
              );
            }

            return SingleChildScrollView(
              padding: const EdgeInsets.all(outerPadding),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: board,
              ),
            );
          },
        );
      },
    );
  }
}

class _CrosswordCellTile extends StatelessWidget {
  const _CrosswordCellTile({
    super.key,
    required this.size,
    required this.clueNumber,
    required this.value,
    required this.composingText,
    required this.isSelected,
    required this.isHighlighted,
    required this.activeDirection,
    required this.evaluation,
    required this.onTap,
  });

  final double size;
  final int? clueNumber;
  final String? value;
  final String composingText;
  final bool isSelected;
  final bool isHighlighted;
  final Direction activeDirection;
  final CellEvaluation? evaluation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = FfxivCrosswordColors.of(context);

    Color background;
    Color textColor = scheme.onSurface;

    if (evaluation != null) {
      switch (evaluation!) {
        case CellEvaluation.correct:
          background = colors.cellCorrectBg;
          textColor = colors.cellCorrectFg;
        case CellEvaluation.incorrect:
          background = colors.cellIncorrectBg;
          textColor = colors.cellIncorrectFg;
        case CellEvaluation.empty:
          background = colors.cellEmptyBg;
          textColor = colors.cellEmptyFg;
      }
    } else if (isSelected) {
      background = colors.cellSelected;
      textColor = colors.cellSelectedText;
    } else if (isHighlighted) {
      background = colors.cellHighlighted;
    } else {
      background = colors.cellBackground;
    }

    final border = isSelected
        ? Border.all(color: colors.cellSelectedBorder, width: 2.2)
        : Border.all(color: colors.cellBorder, width: 0.75);

    final showComposing = composingText.isNotEmpty;
    final displayText = showComposing ? composingText : (value ?? '');
    final numberFontSize = (size * 0.23).clamp(7.5, 11.0);
    final charFontSize = showComposing
        ? (size * 0.34).clamp(10.0, 15.0)
        : (size * 0.50).clamp(13.0, 22.0);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: background, border: border),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Center(
                child: Text(
                  displayText,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  style: TextStyle(
                    fontSize: charFontSize,
                    height: 1.05,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                    decoration: showComposing
                        ? TextDecoration.underline
                        : TextDecoration.none,
                  ),
                ),
              ),
              if (clueNumber != null)
                Positioned(
                  left: 2,
                  top: 1,
                  child: IgnorePointer(
                    child: Text(
                      '$clueNumber',
                      style: TextStyle(
                        fontSize: numberFontSize,
                        height: 1.0,
                        fontWeight: FontWeight.w600,
                        color: isSelected
                            ? colors.cellSelectedText.withValues(alpha: 0.85)
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              if (isSelected)
                Positioned(
                  right: activeDirection == Direction.across ? 1 : 0,
                  bottom: activeDirection == Direction.down ? 1 : 0,
                  top: activeDirection == Direction.across ? 0 : null,
                  left: activeDirection == Direction.down ? 0 : null,
                  child: IgnorePointer(
                    child: Align(
                      alignment: activeDirection == Direction.across
                          ? Alignment.centerRight
                          : Alignment.bottomCenter,
                      child: Container(
                        key: const Key('cell_direction_indicator'),
                        width: activeDirection == Direction.across ? 2.5 : 8,
                        height: activeDirection == Direction.across ? 8 : 2.5,
                        decoration: BoxDecoration(
                          color: colors.goldAccent,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
