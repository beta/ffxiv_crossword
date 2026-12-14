import 'package:ffxiv_crossword/data/daily_progress_repository.dart';
import 'package:ffxiv_crossword/data/puzzle_repository.dart';
import 'package:ffxiv_crossword/domain/models.dart';
import 'package:ffxiv_crossword/main.dart';
import 'package:ffxiv_crossword/ui/clue_panel.dart';
import 'package:ffxiv_crossword/ui/crossword_grid.dart';
import 'package:ffxiv_crossword/ui/crossword_screen.dart';
import 'package:ffxiv_crossword/ui/ui_labels.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/test_fixtures.dart';

void main() {
  Future<void> pumpDesktopApp(
    WidgetTester tester, {
    required CrosswordPuzzle puzzle,
    DailyProgressRepository? dailyProgressRepository,
    CrosswordPuzzle Function(GameMode mode, {int? seed})? puzzleLoader,
    Future<bool> Function(Uri url)? onLaunchUrl,
    Size surfaceSize = const Size(1280, 800),
  }) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    tester.view.physicalSize = surfaceSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      FfxivCrosswordApp(
        initialPuzzle: puzzle,
        dailyProgressRepository: dailyProgressRepository,
        puzzleLoader: puzzleLoader,
        onLaunchUrl: onLaunchUrl,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pumpMobileApp(
    WidgetTester tester, {
    required CrosswordPuzzle puzzle,
    TargetPlatform platform = TargetPlatform.android,
    DailyProgressRepository? dailyProgressRepository,
    Size surfaceSize = const Size(390, 844),
  }) async {
    debugDefaultTargetPlatformOverride = platform;
    tester.view.physicalSize = surfaceSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      FfxivCrosswordApp(
        initialPuzzle: puzzle,
        dailyProgressRepository: dailyProgressRepository,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> fillAllAnswers(
    WidgetTester tester,
    CrosswordPuzzle puzzle,
  ) async {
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
      expect(find.textContaining('已填 '), findsNothing);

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

    // Explicit submission now reports solved and opens Duty Complete dialog!
    await tester.tap(find.byKey(const Key('submit_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('submission_banner')), findsOneWidget);
    expect(find.textContaining('挑战成功'), findsOneWidget);
    expect(find.byKey(const Key('duty_complete_dialog')), findsOneWidget);
    expect(find.text('任务完成！'), findsOneWidget);

    await tester.tap(find.text('查看盘面'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('duty_complete_dialog')), findsNothing);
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
        return buildValidTestPuzzle(
          mode: mode,
          date: mode.isDaily ? '2026-12-11' : null,
        );
      },
    );

    // Daily Roulette hides the "换一题" random regeneration button.
    expect(find.byKey(const Key('new_puzzle_button')), findsNothing);
    expect(find.text('日随 · 2026-12-11'), findsOneWidget);
    expect(find.text('随机盘面'), findsOneWidget);

    // Open random mode dropdown: lists all 5 random difficulties.
    await tester.tap(find.byKey(const Key('random_mode_selector_button')));
    await tester.pumpAndSettle();
    for (final mode in GameMode.randomModes) {
      expect(find.text(gameModeLabel(mode)), findsOneWidget);
    }
    expect(find.text('日随'), findsNothing);

    // Switch mode to Savage (零式).
    await tester.tap(find.text('零式'));
    await tester.pumpAndSettle();

    expect(find.text('随机盘面 · 零式'), findsOneWidget);
    expect(find.text('日随'), findsOneWidget);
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
    expect(
      find.descendant(
        of: find.byKey(crosswordCellKey(0, 0)),
        matching: find.text('光'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('clear_all_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认清空'));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(crosswordCellKey(0, 0)),
        matching: find.text('光'),
      ),
      findsNothing,
    );

    // Click Daily tab to return to today's Daily Roulette.
    await tester.tap(find.byKey(const Key('daily_mode_button')));
    await tester.pumpAndSettle();
    expect(find.text('日随 · 2026-12-11'), findsOneWidget);
    expect(find.byKey(const Key('new_puzzle_button')), findsNothing);
    expect(generatedCount, 3);
  });

  testWidgets(
    'keeps mode controls and refresh on row 1, puts remaining icon actions on row 2 in narrow viewports',
    (tester) async {
      final puzzle = buildValidTestPuzzle(mode: GameMode.trials);
      await pumpDesktopApp(
        tester,
        puzzle: puzzle,
        surfaceSize: const Size(700, 720),
      );

      expect(find.byType(TabBar), findsOneWidget);
      expect(find.text('横向 (10)'), findsOneWidget);
      expect(find.text('纵向 (10)'), findsOneWidget);
      expect(find.textContaining('已填 '), findsNothing);

      // Compact width abbreviates "随机盘面" to "随机" and scales down the
      // AppBar title text and icon.
      expect(find.text('随机 · 讨伐歼灭战'), findsOneWidget);
      expect(find.textContaining('随机盘面'), findsNothing);
      final compactTitleIcon = tester.widget<Icon>(
        find.byKey(const Key('app_title_icon')),
      );
      expect(compactTitleIcon.size, 16.0);
      final compactTitleText = tester.widget<Text>(
        find.byKey(const Key('app_title_text')),
      );
      expect(compactTitleText.style?.fontSize, 16.0);

      // Compact width hides the keyboard shortcuts footer below the board.
      expect(find.byKey(const Key('shortcut_hints_bar')), findsNothing);

      // Compact clue banner uses smaller clue and badge font sizes.
      final compactRichText = tester.widget<Text>(
        find.byKey(const Key('active_clue_rich_text')),
      );
      expect(compactRichText.textSpan?.style?.fontSize, 13.5);
      final compactBadgeText = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const Key('active_clue_number_badge')),
          matching: find.byType(Text),
        ),
      );
      expect(compactBadgeText.style?.fontSize, 11.5);

      // Prev/next buttons stay pinned to the top of the clue banner.
      final bannerRect = tester.getRect(
        find.byKey(const Key('active_clue_banner')),
      );
      final prevRect = tester.getRect(
        find.byKey(const Key('previous_clue_button')),
      );
      final nextRect = tester.getRect(
        find.byKey(const Key('next_clue_button')),
      );
      expect(prevRect.top - bannerRect.top, closeTo(8.0, 2.0));
      expect(nextRect.top - bannerRect.top, closeTo(8.0, 2.0));

      // Refresh, clear, and submit are icon-only buttons without text labels.
      expect(find.text('换一题'), findsNothing);
      expect(find.text('清空'), findsNothing);
      expect(find.text('提交答案'), findsNothing);
      expect(find.byTooltip('换一题'), findsOneWidget);
      expect(find.byTooltip('清空'), findsOneWidget);
      expect(find.byTooltip('提交答案'), findsOneWidget);

      // Refresh button appears directly to the right of the random mode button.
      final randomRect = tester.getRect(
        find.byKey(const Key('random_mode_selector_button')),
      );
      final refreshRect = tester.getRect(
        find.byKey(const Key('new_puzzle_button')),
      );
      expect(refreshRect.left, greaterThanOrEqualTo(randomRect.right));
      expect((refreshRect.center.dy - randomRect.center.dy).abs(), lessThan(8));

      // Row 2 holds remaining actions, NOT daily/random/refresh.
      final compactBar = find.byKey(const Key('compact_actions_bar'));
      expect(compactBar, findsOneWidget);
      expect(
        find.descendant(
          of: compactBar,
          matching: find.byKey(const Key('daily_mode_button')),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: compactBar,
          matching: find.byKey(const Key('random_mode_selector_button')),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: compactBar,
          matching: find.byKey(const Key('new_puzzle_button')),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: compactBar,
          matching: find.byKey(const Key('clear_all_button')),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: compactBar,
          matching: find.byKey(const Key('submit_button')),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'tapping a grid cell scrolls corresponding across and down clues into view',
    (tester) async {
      final puzzle = buildValidTestPuzzle(mode: GameMode.raids);
      // Short height forces both 10-item clue lists to overflow and scroll.
      await pumpDesktopApp(
        tester,
        puzzle: puzzle,
        surfaceSize: const Size(1280, 520),
      );

      final lastAcross = puzzle.acrossEntries.last;
      final lastDown = puzzle.downEntries.last;
      final firstAcross = puzzle.acrossEntries.first;

      // Scroll down to the last Across clue by tapping its cell on the board.
      await tester.tap(
        find.byKey(crosswordCellKey(lastAcross.row, lastAcross.col)),
      );
      await tester.pumpAndSettle();

      final panelRect = tester.getRect(find.byType(CluePanel));
      final lastAcrossRect = tester.getRect(
        find.byKey(clueItemKey(lastAcross)),
      );
      expect(lastAcrossRect.top, greaterThanOrEqualTo(panelRect.top));
      expect(lastAcrossRect.bottom, lessThanOrEqualTo(panelRect.bottom));

      // Tap a cell in the last Down entry and confirm it scrolls into view too.
      await tester.tap(
        find.byKey(crosswordCellKey(lastDown.row, lastDown.col)),
      );
      await tester.pumpAndSettle();

      final lastDownRect = tester.getRect(find.byKey(clueItemKey(lastDown)));
      expect(lastDownRect.top, greaterThanOrEqualTo(panelRect.top));
      expect(lastDownRect.bottom, lessThanOrEqualTo(panelRect.bottom));

      // Tap back on the first Across entry to confirm upward scrolling works.
      await tester.tap(
        find.byKey(crosswordCellKey(firstAcross.row, firstAcross.col)),
      );
      await tester.pumpAndSettle();

      final firstAcrossRect = tester.getRect(
        find.byKey(clueItemKey(firstAcross)),
      );
      expect(firstAcrossRect.top, greaterThanOrEqualTo(panelRect.top));
      expect(firstAcrossRect.bottom, lessThanOrEqualTo(panelRect.bottom));
    },
  );

  testWidgets(
    'shows difficulty in clue list, hides category in banner, and toggles light/dark themes',
    (tester) async {
      final puzzle = buildValidTestPuzzle(mode: GameMode.raids);
      await pumpDesktopApp(tester, puzzle: puzzle);

      // Wide layout keeps a single-row AppBar without the compact second row
      // and renders the full-size title icon, heading, and shortcuts footer.
      expect(find.byKey(const Key('compact_actions_bar')), findsNothing);
      expect(find.byKey(const Key('shortcut_hints_bar')), findsOneWidget);
      final wideTitleIcon = tester.widget<Icon>(
        find.byKey(const Key('app_title_icon')),
      );
      expect(wideTitleIcon.size, 20.0);
      final wideTitleText = tester.widget<Text>(
        find.byKey(const Key('app_title_text')),
      );
      expect(wideTitleText.style?.fontSize, isNull);

      // Active clue banner shows difficulty but omits the category tag.
      final firstEntry = puzzle.acrossEntries.first;
      final bannerFinder = find.byKey(const Key('active_clue_banner'));
      expect(
        find.descendant(
          of: bannerFinder,
          matching: find.text(difficultyLabel(firstEntry.difficulty)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: bannerFinder,
          matching: find.text(categoryLabel(firstEntry.category)),
        ),
        findsNothing,
      );

      // Clue list items display their difficulty badge.
      expect(
        find.descendant(
          of: find.byKey(clueItemKey(firstEntry)),
          matching: find.text(difficultyLabel(firstEntry.difficulty)),
        ),
        findsOneWidget,
      );

      final initialTheme = Theme.of(tester.element(find.byType(CrosswordGrid)));
      expect(initialTheme.brightness, Brightness.light);
      expect(find.byTooltip('切换深色模式'), findsOneWidget);

      await tester.tap(find.byKey(const Key('theme_toggle_button')));
      await tester.pumpAndSettle();

      final toggledTheme = Theme.of(tester.element(find.byType(CrosswordGrid)));
      expect(toggledTheme.brightness, Brightness.dark);
      expect(find.byTooltip('切换浅色模式'), findsOneWidget);

      expect(find.byTooltip('帮助与关于'), findsOneWidget);
      await tester.tap(find.byKey(const Key('help_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('help_dialog')), findsOneWidget);
      expect(find.text('帮助与关于'), findsOneWidget);
      expect(find.text('词库说明与反馈'), findsOneWidget);
      expect(find.textContaining('由 AI 完成'), findsOneWidget);
      expect(find.textContaining('中文维基'), findsOneWidget);
      expect(find.textContaining('CC BY-NC-SA 3.0'), findsOneWidget);
      expect(find.textContaining('GitHub 提交 Issue'), findsOneWidget);
      expect(find.textContaining('beta.kuang@gmail.com'), findsOneWidget);

      await tester.tap(find.text('明白了'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('help_dialog')), findsNothing);
    },
  );

  testWidgets('opens GitHub repository when tapping AppBar GitHub button', (
    tester,
  ) async {
    final launchedUris = <Uri>[];
    final puzzle = buildValidTestPuzzle(mode: GameMode.raids);
    await pumpDesktopApp(
      tester,
      puzzle: puzzle,
      onLaunchUrl: (uri) async {
        launchedUris.add(uri);
        return true;
      },
    );

    expect(find.byTooltip('GitHub'), findsOneWidget);
    await tester.tap(find.byKey(const Key('github_button')));
    await tester.pumpAndSettle();

    expect(launchedUris, <Uri>[
      Uri.parse('https://github.com/beta/ffxiv_crossword'),
    ]);
  });

  testWidgets(
    'loads today daily puzzle from PuzzleRepository without date switcher',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final repo = PuzzleRepository(clock: () => DateTime(2026, 12, 11));
      await tester.runAsync(repo.ensureLoaded);
      await tester.pumpWidget(FfxivCrosswordApp(repository: repo));
      await tester.pumpAndSettle();

      expect(find.text('日随 · 2026-12-11'), findsOneWidget);
      expect(find.byKey(const Key('daily_date_selector_button')), findsNothing);
    },
  );

  testWidgets(
    'layers clue number and direction indicator above centered cell text',
    (tester) async {
      final puzzle = buildValidTestPuzzle(mode: GameMode.raids);
      await pumpDesktopApp(tester, puzzle: puzzle);

      // Cell (0, 0) carries clue number 1; type a character and re-select it
      // so the cell renders text, clue number, and direction indicator at once.
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '光',
          selection: TextSelection.collapsed(offset: 1),
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(crosswordCellKey(0, 0)));
      await tester.pump();

      final cellFinder = find.byKey(crosswordCellKey(0, 0));
      final stackWidget = tester.widget<Stack>(
        find.descendant(of: cellFinder, matching: find.byType(Stack)),
      );
      // Bottom layer is Center(Text), followed by clue number and direction
      // indicator overlays on upper layers.
      expect(stackWidget.children.length, 3);
      expect(stackWidget.children.first, isA<Center>());
      expect(stackWidget.children[1], isA<Positioned>());
      expect(stackWidget.children[2], isA<Positioned>());

      final cellCenter = tester.getCenter(cellFinder);
      final charCenter = tester.getCenter(
        find.descendant(of: cellFinder, matching: find.text('光')),
      );
      expect(charCenter.dx, closeTo(cellCenter.dx, 1.0));
      expect(charCenter.dy, closeTo(cellCenter.dy, 1.0));

      // Across direction indicator sits vertically centered on the right edge.
      final acrossIndicatorCenter = tester.getCenter(
        find.byKey(const Key('cell_direction_indicator')),
      );
      expect(acrossIndicatorCenter.dy, closeTo(cellCenter.dy, 1.0));
      expect(acrossIndicatorCenter.dx, greaterThan(cellCenter.dx));

      // Toggle to Down: indicator sits horizontally centered on the bottom edge.
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      final downIndicatorCenter = tester.getCenter(
        find.byKey(const Key('cell_direction_indicator')),
      );
      expect(downIndicatorCenter.dx, closeTo(cellCenter.dx, 1.0));
      expect(downIndicatorCenter.dy, greaterThan(cellCenter.dy));
    },
  );

  testWidgets(
    'prompts for confirmation before switching modes or refreshing when board has input',
    (tester) async {
      final dailyPuzzle = buildValidTestPuzzle(
        mode: GameMode.dailyRoulette,
        date: '2026-12-11',
      );
      var loadCount = 0;

      await pumpDesktopApp(
        tester,
        puzzle: dailyPuzzle,
        puzzleLoader: (mode, {int? seed}) {
          loadCount++;
          return buildValidTestPuzzle(
            mode: mode,
            date: mode.isDaily ? '2026-12-11' : null,
          );
        },
      );

      // Type a character into Daily puzzle.
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '光',
          selection: TextSelection.collapsed(offset: 1),
        ),
      );
      await tester.pump();

      // Attempt switching Daily -> Savage, then cancel.
      await tester.tap(find.byKey(const Key('random_mode_selector_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('零式'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('discard_progress_dialog')), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();

      expect(loadCount, 0);
      expect(find.text('日随 · 2026-12-11'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(crosswordCellKey(0, 0)),
          matching: find.text('光'),
        ),
        findsOneWidget,
      );

      // Switch Daily -> Savage and confirm.
      await tester.tap(find.byKey(const Key('random_mode_selector_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('零式'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认切换'));
      await tester.pumpAndSettle();

      expect(loadCount, 1);
      expect(find.text('随机盘面 · 零式'), findsOneWidget);

      // Type into Savage puzzle and click "换一题", then cancel.
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '晓',
          selection: TextSelection.collapsed(offset: 1),
        ),
      );
      await tester.pump();

      await tester.tap(find.byKey(const Key('new_puzzle_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('discard_progress_dialog')), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();

      expect(loadCount, 1);
      expect(
        find.descendant(
          of: find.byKey(crosswordCellKey(0, 0)),
          matching: find.text('晓'),
        ),
        findsOneWidget,
      );

      // Click "换一题" and confirm.
      await tester.tap(find.byKey(const Key('new_puzzle_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认换题'));
      await tester.pumpAndSettle();

      expect(loadCount, 2);
      expect(
        find.descendant(
          of: find.byKey(crosswordCellKey(0, 0)),
          matching: find.text('晓'),
        ),
        findsNothing,
      );

      // Type again and switch Savage -> Daily, then cancel and confirm.
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '红',
          selection: TextSelection.collapsed(offset: 1),
        ),
      );
      await tester.pump();

      await tester.tap(find.byKey(const Key('daily_mode_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('discard_progress_dialog')), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(loadCount, 2);
      expect(find.text('随机盘面 · 零式'), findsOneWidget);

      await tester.tap(find.byKey(const Key('daily_mode_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认切换'));
      await tester.pumpAndSettle();
      expect(loadCount, 3);
      expect(find.text('日随 · 2026-12-11'), findsOneWidget);
    },
  );

  testWidgets(
    'shows daily streak badge leftmost of right-side actions in daily mode only',
    (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        dailyCompletedDatesPrefsKey: <String>['2026-12-09', '2026-12-10'],
      });
      final dailyPuzzle = buildValidTestPuzzle(
        mode: GameMode.dailyRoulette,
        date: '2026-12-11',
      );
      final progressRepo = DailyProgressRepository(
        clock: () => DateTime(2026, 12, 11),
      );

      await pumpDesktopApp(
        tester,
        puzzle: dailyPuzzle,
        dailyProgressRepository: progressRepo,
        puzzleLoader: (mode, {int? seed}) => buildValidTestPuzzle(
          mode: mode,
          date: mode.isDaily ? '2026-12-11' : null,
        ),
      );

      final streakFinder = find.byKey(const Key('daily_streak_badge'));
      expect(streakFinder, findsOneWidget);
      expect(
        find.descendant(of: streakFinder, matching: find.text('连续 2 天')),
        findsOneWidget,
      );

      // Streak badge sits to the left of all right-side AppBar buttons.
      final streakRect = tester.getRect(streakFinder);
      final themeRect = tester.getRect(
        find.byKey(const Key('theme_toggle_button')),
      );
      final githubRect = tester.getRect(find.byKey(const Key('github_button')));
      final helpRect = tester.getRect(find.byKey(const Key('help_button')));
      final dividerRect = tester.getRect(
        find.byKey(const Key('actions_divider')),
      );
      final clearRect = tester.getRect(
        find.byKey(const Key('clear_all_button')),
      );
      final submitRect = tester.getRect(find.byKey(const Key('submit_button')));

      expect(streakRect.right, lessThanOrEqualTo(themeRect.left));
      expect(themeRect.left, lessThan(githubRect.left));
      expect(githubRect.left, lessThan(helpRect.left));
      expect(helpRect.right, lessThanOrEqualTo(dividerRect.left));
      expect(dividerRect.right, lessThanOrEqualTo(clearRect.left));
      expect(clearRect.left, lessThan(submitRect.left));
      expect((streakRect.center.dy - themeRect.center.dy).abs(), lessThan(8));

      // Switching to a random mode hides the daily streak badge.
      await tester.tap(find.byKey(const Key('random_mode_selector_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('零式'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('daily_streak_badge')), findsNothing);

      // Switching back to Daily Roulette shows it again.
      await tester.tap(find.byKey(const Key('daily_mode_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('daily_streak_badge')), findsOneWidget);
    },
  );

  testWidgets(
    'persists daily completion on full solve and restores state on switch and relaunch',
    (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        dailyCompletedDatesPrefsKey: <String>['2026-12-09', '2026-12-10'],
      });
      final dailyPuzzle = buildValidTestPuzzle(
        mode: GameMode.dailyRoulette,
        date: '2026-12-11',
      );
      final progressRepo = DailyProgressRepository(
        clock: () => DateTime(2026, 12, 11),
      );

      await pumpDesktopApp(
        tester,
        puzzle: dailyPuzzle,
        dailyProgressRepository: progressRepo,
        puzzleLoader: (mode, {int? seed}) => buildValidTestPuzzle(
          mode: mode,
          date: mode.isDaily ? '2026-12-11' : null,
        ),
      );

      expect(find.text('连续 2 天'), findsOneWidget);
      expect(find.byKey(const Key('daily_completed_icon')), findsNothing);

      // Incomplete submission does NOT mark today completed or change streak.
      await tester.tap(find.byKey(const Key('submit_button')));
      await tester.pumpAndSettle();
      expect(find.text('连续 2 天'), findsOneWidget);
      expect(progressRepo.isTodayCompleted, isFalse);

      // Fill every cell correctly and submit Daily Roulette.
      await fillAllAnswers(tester, dailyPuzzle);
      await tester.tap(find.byKey(const Key('submit_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('duty_complete_dialog')), findsOneWidget);
      expect(find.text('3 天'), findsOneWidget);
      expect(find.text('连续 3 天'), findsOneWidget);
      expect(find.byKey(const Key('daily_completed_icon')), findsOneWidget);
      expect(progressRepo.isTodayCompleted, isTrue);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList(dailyCompletedDatesPrefsKey), <String>[
        '2026-12-09',
        '2026-12-10',
        '2026-12-11',
      ]);

      await tester.tap(find.text('查看盘面'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('duty_complete_dialog')), findsNothing);
      expect(find.textContaining('今日日随已完成'), findsOneWidget);

      // Completed daily board is locked against editing.
      final firstChar = dailyPuzzle.solutionCells[const GridPoint(0, 0)]!;
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      expect(
        find.descendant(
          of: find.byKey(crosswordCellKey(0, 0)),
          matching: find.text(firstChar),
        ),
        findsOneWidget,
      );

      // Switching away from completed daily does not prompt to discard progress.
      await tester.tap(find.byKey(const Key('random_mode_selector_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('大型任务'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('discard_progress_dialog')), findsNothing);
      expect(find.text('随机盘面 · 大型任务'), findsOneWidget);
      expect(find.byKey(const Key('daily_completed_icon')), findsOneWidget);

      // Switching back to Daily Roulette restores completed state without popup.
      await tester.tap(find.byKey(const Key('daily_mode_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('duty_complete_dialog')), findsNothing);
      expect(find.textContaining('今日日随已完成'), findsOneWidget);
      expect(find.text('连续 3 天'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(crosswordCellKey(0, 0)),
          matching: find.text(firstChar),
        ),
        findsOneWidget,
      );

      // Relaunching the app on the same day restores completion & streak from
      // SharedPreferences.
      final relaunchedRepo = DailyProgressRepository(
        clock: () => DateTime(2026, 12, 11),
      );
      await tester.pumpWidget(
        FfxivCrosswordApp(
          key: const Key('relaunched_app'),
          initialPuzzle: dailyPuzzle,
          dailyProgressRepository: relaunchedRepo,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('duty_complete_dialog')), findsNothing);
      expect(find.textContaining('今日日随已完成'), findsOneWidget);
      expect(find.text('连续 3 天'), findsOneWidget);
      expect(find.byKey(const Key('daily_completed_icon')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(crosswordCellKey(0, 0)),
          matching: find.text(firstChar),
        ),
        findsOneWidget,
      );
    },
  );

  test('isMobileTargetPlatform distinguishes mobile and desktop platforms', () {
    expect(isMobileTargetPlatform(TargetPlatform.android), isTrue);
    expect(isMobileTargetPlatform(TargetPlatform.iOS), isTrue);
    expect(isMobileTargetPlatform(TargetPlatform.windows), isFalse);
    expect(isMobileTargetPlatform(TargetPlatform.macOS), isFalse);
    expect(isMobileTargetPlatform(TargetPlatform.linux), isFalse);
  });

  testWidgets(
    'docks clue banner at bottom on mobile and floats input bar above soft keyboard',
    (tester) async {
      final puzzle = buildValidTestPuzzle(mode: GameMode.raids);
      const surfaceSize = Size(390, 844);
      await pumpMobileApp(
        tester,
        puzzle: puzzle,
        platform: TargetPlatform.iOS,
        surfaceSize: surfaceSize,
      );
      addTearDown(tester.view.resetViewInsets);

      final firstAcross = puzzle.acrossEntries.first;
      final firstDown = puzzle.downEntries.first;

      // Mobile disables the hidden direct grid TextField and starts with the
      // mobile input bar hidden until a cell is tapped.
      expect(find.byKey(crosswordTextInputKey), findsNothing);
      expect(find.byKey(mobileEntryInputBarKey), findsNothing);
      expect(find.byKey(mobileBottomDockKey), findsOneWidget);

      // Active clue banner is docked at the bottom below the grid and clue panel.
      final initialGridRect = tester.getRect(find.byType(CrosswordGrid));
      final initialBannerRect = tester.getRect(
        find.byKey(const Key('active_clue_banner')),
      );
      expect(
        initialBannerRect.top,
        greaterThanOrEqualTo(initialGridRect.bottom - 1.0),
      );
      expect(initialBannerRect.bottom, closeTo(surfaceSize.height, 1.0));

      // Tapping a playable cell reveals the fixed-length text box directly
      // below the bottom-docked active clue banner.
      await tester.tap(
        find.byKey(crosswordCellKey(firstAcross.row, firstAcross.col)),
      );
      await tester.pumpAndSettle();

      // (0, 0) was already selected in Across, so tapping it toggles to Down;
      // tap once more to switch back to Across.
      await tester.tap(
        find.byKey(crosswordCellKey(firstAcross.row, firstAcross.col)),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(mobileEntryInputBarKey), findsOneWidget);
      final bannerRect = tester.getRect(
        find.byKey(const Key('active_clue_banner')),
      );
      final inputBarRect = tester.getRect(find.byKey(mobileEntryInputBarKey));
      expect(inputBarRect.top, greaterThanOrEqualTo(bannerRect.bottom - 1.0));
      expect(inputBarRect.bottom, closeTo(surfaceSize.height, 1.0));

      // Simulate the OS soft keyboard appearing (300px tall): both the bottom
      // clue banner and input bar float up directly above the keyboard.
      const keyboardHeight = 300.0;
      tester.view.viewInsets = const FakeViewPadding(bottom: keyboardHeight);
      await tester.pumpAndSettle();

      final raisedGridRect = tester.getRect(find.byType(CrosswordGrid));
      final raisedBannerRect = tester.getRect(
        find.byKey(const Key('active_clue_banner')),
      );
      final raisedInputBarRect = tester.getRect(
        find.byKey(mobileEntryInputBarKey),
      );
      expect(
        raisedInputBarRect.bottom,
        closeTo(surfaceSize.height - keyboardHeight, 1.0),
      );
      expect(
        raisedInputBarRect.top,
        greaterThanOrEqualTo(raisedBannerRect.bottom - 1.0),
      );
      expect(
        raisedBannerRect.top,
        greaterThanOrEqualTo(raisedGridRect.bottom - 1.0),
      );

      // Dismiss simulated keyboard before continuing interactions.
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();

      final textField = tester.widget<TextField>(
        find.byKey(mobileEntryTextInputKey),
      );
      expect(textField.maxLength, firstAcross.length);
      expect(
        textField.maxLengthEnforcement,
        MaxLengthEnforcement.truncateAfterCompositionEnds,
      );

      // Enter text into the fixed-length text box and apply to the grid.
      await tester.enterText(
        find.byKey(mobileEntryTextInputKey),
        firstAcross.answer,
      );
      await tester.pump();
      await tester.tap(find.byKey(mobileEntryApplyButtonKey));
      await tester.pumpAndSettle();

      // Input bar closes, clue panel returns, and all characters appear in
      // their respective cells.
      expect(find.byKey(mobileEntryInputBarKey), findsNothing);
      expect(find.byType(CluePanel), findsOneWidget);
      for (var i = 0; i < firstAcross.length; i++) {
        final cell = firstAcross.cellAt(i);
        expect(
          find.descendant(
            of: find.byKey(crosswordCellKey(cell.row, cell.col)),
            matching: find.text(firstAcross.characters[i]),
          ),
          findsOneWidget,
        );
      }

      // Tapping another cell in the same entry opens the input bar pre-filled
      // with the existing characters; toggling direction updates maxLength.
      await tester.tap(
        find.byKey(crosswordCellKey(firstAcross.row, firstAcross.col)),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(mobileEntryInputBarKey), findsOneWidget);
      final prefilledField = tester.widget<TextField>(
        find.byKey(mobileEntryTextInputKey),
      );
      expect(prefilledField.controller?.text, firstAcross.answer);

      // Toggle direction to Down via banner button -> updates maxLength to Down entry.
      await tester.tap(find.byKey(const Key('toggle_direction_button')));
      await tester.pumpAndSettle();
      final downField = tester.widget<TextField>(
        find.byKey(mobileEntryTextInputKey),
      );
      expect(downField.maxLength, firstDown.length);

      // Close button hides the input bar without modifying cells.
      await tester.tap(find.byKey(mobileEntryCloseButtonKey));
      await tester.pumpAndSettle();
      expect(find.byKey(mobileEntryInputBarKey), findsNothing);
      expect(find.byType(CluePanel), findsOneWidget);
    },
  );

  testWidgets(
    'collapses and expands bottom clue panel to tab row in narrow desktop viewports',
    (tester) async {
      final puzzle = buildValidTestPuzzle(mode: GameMode.raids);
      await pumpDesktopApp(
        tester,
        puzzle: puzzle,
        surfaceSize: const Size(700, 720),
      );

      final firstAcross = puzzle.acrossEntries.first;
      final toggleFinder = find.byKey(cluePanelToggleButtonKey);
      expect(toggleFinder, findsOneWidget);
      expect(find.byKey(clueItemKey(firstAcross)), findsOneWidget);

      // Toggle button sits to the right of both Across and Down tabs.
      final downTabRect = tester.getRect(find.text('纵向 (10)'));
      final toggleRect = tester.getRect(toggleFinder);
      expect(toggleRect.left, greaterThanOrEqualTo(downTabRect.right - 1.0));

      final expandedPanelHeight = tester.getSize(find.byType(CluePanel)).height;

      // Collapse panel -> clue list disappears and only the tab row remains.
      await tester.tap(toggleFinder);
      await tester.pumpAndSettle();
      expect(find.byKey(clueItemKey(firstAcross)), findsNothing);
      expect(find.text('横向 (10)'), findsOneWidget);
      expect(find.text('纵向 (10)'), findsOneWidget);

      final collapsedPanelHeight = tester
          .getSize(find.byType(CluePanel))
          .height;
      expect(collapsedPanelHeight, lessThan(expandedPanelHeight));
      expect(collapsedPanelHeight, lessThanOrEqualTo(52.0));

      // Tapping a tab while collapsed expands the panel again.
      await tester.tap(find.text('纵向 (10)'));
      await tester.pumpAndSettle();
      expect(find.byKey(clueItemKey(puzzle.downEntries.first)), findsOneWidget);

      // Collapse again and expand via the toggle button.
      await tester.tap(toggleFinder);
      await tester.pumpAndSettle();
      expect(find.byKey(clueItemKey(puzzle.downEntries.first)), findsNothing);

      await tester.tap(toggleFinder);
      await tester.pumpAndSettle();
      expect(find.byKey(clueItemKey(puzzle.downEntries.first)), findsOneWidget);
    },
  );

  testWidgets(
    'auto-hides narrow clue panel when random or daily puzzle is completed',
    (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final randomPuzzle = buildValidTestPuzzle(mode: GameMode.raids);
      final dailyPuzzle = buildValidTestPuzzle(
        mode: GameMode.dailyRoulette,
        date: '2026-12-11',
      );
      final progressRepo = DailyProgressRepository(
        clock: () => DateTime(2026, 12, 11),
      );

      await pumpDesktopApp(
        tester,
        puzzle: randomPuzzle,
        dailyProgressRepository: progressRepo,
        surfaceSize: const Size(700, 760),
        puzzleLoader: (mode, {int? seed}) =>
            mode.isDaily ? dailyPuzzle : buildValidTestPuzzle(mode: mode),
      );

      final firstAcross = randomPuzzle.acrossEntries.first;
      expect(find.byKey(clueItemKey(firstAcross)), findsOneWidget);

      // Complete and submit the random puzzle -> clue panel auto-collapses.
      await fillAllAnswers(tester, randomPuzzle);
      await tester.tap(find.byKey(const Key('submit_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('duty_complete_dialog')), findsOneWidget);

      await tester.tap(find.text('查看盘面'));
      await tester.pumpAndSettle();
      expect(find.byKey(clueItemKey(firstAcross)), findsNothing);
      expect(find.text('横向 (10)'), findsOneWidget);

      // Starting a new random puzzle expands the clue panel again.
      await tester.tap(find.byKey(const Key('new_puzzle_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认换题'));
      await tester.pumpAndSettle();
      expect(find.byKey(clueItemKey(firstAcross)), findsOneWidget);

      // Switch to Daily Roulette, complete and submit -> clue panel auto-collapses.
      await tester.tap(find.byKey(const Key('daily_mode_button')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(clueItemKey(dailyPuzzle.acrossEntries.first)),
        findsOneWidget,
      );

      await fillAllAnswers(tester, dailyPuzzle);
      await tester.tap(find.byKey(const Key('submit_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('duty_complete_dialog')), findsOneWidget);

      await tester.tap(find.text('查看盘面'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(clueItemKey(dailyPuzzle.acrossEntries.first)),
        findsNothing,
      );
      expect(find.text('横向 (10)'), findsOneWidget);
    },
  );

  testWidgets('desktop platform keeps direct grid input and hides mobile bar', (
    tester,
  ) async {
    final puzzle = buildValidTestPuzzle(mode: GameMode.raids);
    await pumpDesktopApp(tester, puzzle: puzzle);

    expect(find.byKey(crosswordTextInputKey), findsOneWidget);
    expect(find.byKey(cluePanelToggleButtonKey), findsNothing);
    await tester.tap(find.byKey(crosswordCellKey(0, 0)));
    await tester.pumpAndSettle();
    expect(find.byKey(mobileEntryInputBarKey), findsNothing);
  });
}
