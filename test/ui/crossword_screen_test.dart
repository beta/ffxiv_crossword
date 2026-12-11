import 'package:ffxiv_crossword/domain/models.dart';
import 'package:ffxiv_crossword/main.dart';
import 'package:ffxiv_crossword/ui/clue_panel.dart';
import 'package:ffxiv_crossword/ui/crossword_grid.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/test_fixtures.dart';

void main() {
  Future<void> pumpDesktopApp(
    WidgetTester tester, {
    required CrosswordPuzzle puzzle,
    CrosswordPuzzle Function(GameMode mode, {int? seed})? puzzleLoader,
    Size surfaceSize = const Size(1280, 800),
  }) async {
    tester.view.physicalSize = surfaceSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      FfxivCrosswordApp(initialPuzzle: puzzle, puzzleLoader: puzzleLoader),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'supports tapping cells and committing multi-char Chinese IME text',
    (tester) async {
      final puzzle = buildValidTestPuzzle(mode: GameMode.raids);
      await pumpDesktopApp(tester, puzzle: puzzle);

      final firstEntry = puzzle.acrossEntries.first;

      // Initial focus is on (0, 0) in Across direction; simulate an OS Chinese
      // IME committing three Hanzi characters at once.
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '光之战',
          selection: TextSelection.collapsed(offset: 3),
        ),
      );
      await tester.pump();

      expect(
        find.descendant(
          of: find.byKey(crosswordCellKey(0, 0)),
          matching: find.text('光'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(crosswordCellKey(0, 1)),
          matching: find.text('之'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(crosswordCellKey(0, 2)),
          matching: find.text('战'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('已填 3 /'), findsOneWidget);

      // Tapping a different intersection cell selects it; tapping it again
      // toggles to Down direction.
      await tester.tap(find.byKey(crosswordCellKey(0, 0)));
      await tester.pump();
      await tester.tap(find.byKey(crosswordCellKey(0, 0)));
      await tester.pump();
      expect(
        find.descendant(
          of: find.byKey(const Key('active_clue_banner')),
          matching: find.text('1 纵向'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(crosswordCellKey(0, 0)));
      await tester.pump();

      // Verify submit-only invariant (D-012): no submission banner before submit.
      expect(find.byKey(const Key('submission_banner')), findsNothing);

      // Active clue banner reflects first across entry.
      expect(
        find.descendant(
          of: find.byKey(const Key('active_clue_banner')),
          matching: find.textContaining(firstEntry.clue),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'supports desktop keyboard navigation: arrows, Space, Tab, Shift+Tab, Backspace',
    (tester) async {
      final puzzle = buildValidTestPuzzle(mode: GameMode.raids);
      await pumpDesktopApp(tester, puzzle: puzzle);

      final bannerFinder = find.byKey(const Key('active_clue_banner'));
      final firstAcross = puzzle.acrossEntries.first;
      final secondAcross = puzzle.acrossEntries[1];
      final firstDown = puzzle.downEntries.first;

      // Initial selection is 1 Across at (0, 0).
      expect(
        find.descendant(
          of: bannerFinder,
          matching: find.text('${firstAcross.number} 横向'),
        ),
        findsOneWidget,
      );

      // Space toggles direction to 1 Down at intersection (0, 0).
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(
        find.descendant(
          of: bannerFinder,
          matching: find.text('${firstDown.number} 纵向'),
        ),
        findsOneWidget,
      );

      // Space toggles back to 1 Across.
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(
        find.descendant(
          of: bannerFinder,
          matching: find.text('${firstAcross.number} 横向'),
        ),
        findsOneWidget,
      );

      // Tab advances to the second Across entry.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(
        find.descendant(
          of: bannerFinder,
          matching: find.textContaining(secondAcross.clue),
        ),
        findsOneWidget,
      );

      // Shift+Tab returns to the first Across entry.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(
        find.descendant(
          of: bannerFinder,
          matching: find.textContaining(firstAcross.clue),
        ),
        findsOneWidget,
      );

      // ArrowDown moves from (0, 0) to (1, 0), switching active entry to 1 Down.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(
        find.descendant(
          of: bannerFinder,
          matching: find.text('${firstDown.number} 纵向'),
        ),
        findsOneWidget,
      );

      // Type a character into (1, 0) then press Backspace to clear it.
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '晓',
          selection: TextSelection.collapsed(offset: 1),
        ),
      );
      await tester.pump();
      expect(
        find.descendant(
          of: find.byKey(crosswordCellKey(1, 0)),
          matching: find.text('晓'),
        ),
        findsOneWidget,
      );

      // Cursor advanced to (2, 0), which is empty; Backspace steps back to (1, 0)
      // and clears it.
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      expect(
        find.descendant(
          of: find.byKey(crosswordCellKey(1, 0)),
          matching: find.text('晓'),
        ),
        findsNothing,
      );
    },
  );

  testWidgets('does not intercept Space while IME composition is active', (
    tester,
  ) async {
    final puzzle = buildValidTestPuzzle(mode: GameMode.raids);
    await pumpDesktopApp(tester, puzzle: puzzle);

    final bannerFinder = find.byKey(const Key('active_clue_banner'));
    expect(
      find.descendant(of: bannerFinder, matching: find.text('1 横向')),
      findsOneWidget,
    );

    // Simulate active Pinyin IME composition ("guang").
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'guang',
        selection: TextSelection.collapsed(offset: 5),
        composing: TextRange(start: 0, end: 5),
      ),
    );
    await tester.pump();

    // Composing preview renders in the active cell.
    expect(
      find.descendant(
        of: find.byKey(crosswordCellKey(0, 0)),
        matching: find.text('guang'),
      ),
      findsOneWidget,
    );

    // Pressing Space while composing must NOT toggle direction.
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(
      find.descendant(of: bannerFinder, matching: find.text('1 横向')),
      findsOneWidget,
    );

    // Committing the composed Hanzi clears composing and writes '光'.
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '光',
        selection: TextSelection.collapsed(offset: 1),
      ),
    );
    await tester.pump();
    expect(
      find.descendant(
        of: find.byKey(crosswordCellKey(0, 0)),
        matching: find.text('光'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('selecting a clue jumps focus to that entry', (tester) async {
    final puzzle = buildValidTestPuzzle(mode: GameMode.raids);
    await pumpDesktopApp(tester, puzzle: puzzle);

    final downTarget = puzzle.downEntries[1];
    await tester.tap(find.byKey(clueItemKey(downTarget)));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('active_clue_banner')),
        matching: find.textContaining(downTarget.clue),
      ),
      findsOneWidget,
    );
  });

  testWidgets('evaluates only on explicit submission and detects full solve', (
    tester,
  ) async {
    final puzzle = buildValidTestPuzzle(mode: GameMode.raids);
    await pumpDesktopApp(tester, puzzle: puzzle);

    // Submit empty grid -> shows 0 correct entries.
    await tester.tap(find.byKey(const Key('submit_button')));
    await tester.pump();
    expect(find.byKey(const Key('submission_banner')), findsOneWidget);
    expect(find.textContaining('词条正确 0 / 20'), findsOneWidget);

    // Fill every across entry with its exact solution via IME commits (covering
    // all intersection cells) and then fill every down entry to complete all cells.
    for (final entry in puzzle.acrossEntries) {
      await tester.tap(find.byKey(crosswordCellKey(entry.row, entry.col)));
      await tester.pump();
      final bannerText = find.descendant(
        of: find.byKey(const Key('active_clue_banner')),
        matching: find.text('${entry.number} 横向'),
      );
      if (bannerText.evaluate().isEmpty) {
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();
      }
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: entry.answer,
          selection: TextSelection.collapsed(offset: entry.answer.length),
        ),
      );
      await tester.pump();
    }
    for (final entry in puzzle.downEntries) {
      await tester.tap(find.byKey(crosswordCellKey(entry.row, entry.col)));
      await tester.pump();
      // Ensure Down direction at start cell before typing full entry.
      final bannerText = find.descendant(
        of: find.byKey(const Key('active_clue_banner')),
        matching: find.text('${entry.number} 纵向'),
      );
      if (bannerText.evaluate().isEmpty) {
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();
      }
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: entry.answer,
          selection: TextSelection.collapsed(offset: entry.answer.length),
        ),
      );
      await tester.pump();
    }

    // Editing cleared the previous submission banner.
    expect(find.byKey(const Key('submission_banner')), findsNothing);

    // Explicit submission now reports solved!
    await tester.tap(find.byKey(const Key('submit_button')));
    await tester.pump();
    expect(find.byKey(const Key('submission_banner')), findsOneWidget);
    expect(find.textContaining('挑战成功'), findsOneWidget);
  });

  testWidgets('switches game modes and clears board after confirmation', (
    tester,
  ) async {
    final dailyPuzzle = buildValidTestPuzzle(
      mode: GameMode.dailyRoulette,
      date: '2026-12-11',
    );
    var generatedCount = 0;

    await pumpDesktopApp(
      tester,
      puzzle: dailyPuzzle,
      puzzleLoader: (mode, {int? seed}) {
        generatedCount++;
        return buildValidTestPuzzle(mode: mode);
      },
    );

    // Daily Roulette hides the "换一题" random regeneration button.
    expect(find.byKey(const Key('new_puzzle_button')), findsNothing);
    expect(find.text('日随 · 2026-12-11'), findsOneWidget);

    // Switch mode to Savage (零式).
    await tester.tap(find.byKey(const Key('mode_selector_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('零式'));
    await tester.pumpAndSettle();

    expect(find.text('零式'), findsOneWidget);
    expect(find.byKey(const Key('new_puzzle_button')), findsOneWidget);
    expect(generatedCount, 1);

    // Request a new random puzzle.
    await tester.tap(find.byKey(const Key('new_puzzle_button')));
    await tester.pumpAndSettle();
    expect(generatedCount, 2);

    // Fill a character and clear all via confirmation dialog.
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '光',
        selection: TextSelection.collapsed(offset: 1),
      ),
    );
    await tester.pump();
    expect(find.textContaining('已填 1 /'), findsOneWidget);

    await tester.tap(find.byKey(const Key('clear_all_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认清空'));
    await tester.pumpAndSettle();

    expect(find.textContaining('已填 0 /'), findsOneWidget);
  });

  testWidgets('renders compact tabbed layout cleanly on narrow viewports', (
    tester,
  ) async {
    final puzzle = buildValidTestPuzzle(mode: GameMode.trials);
    await pumpDesktopApp(
      tester,
      puzzle: puzzle,
      surfaceSize: const Size(700, 720),
    );

    expect(find.byType(TabBar), findsOneWidget);
    expect(find.text('横向 (10)'), findsOneWidget);
    expect(find.text('纵向 (10)'), findsOneWidget);
  });
}
