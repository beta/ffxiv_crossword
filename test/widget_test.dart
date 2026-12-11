import 'package:ffxiv_crossword/main.dart';
import 'package:ffxiv_crossword/ui/crossword_grid.dart';
import 'package:ffxiv_crossword/ui/ui_labels.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('renders playable crossword home screen', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const FfxivCrosswordApp());
    // Allow rootBundle disk I/O to complete outside FakeAsync before settling.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();

    expect(find.text(appTitleZh), findsOneWidget);
    expect(find.byType(CrosswordGrid), findsOneWidget);
    expect(find.byKey(const Key('submit_button')), findsOneWidget);

    final gridContext = tester.element(find.byType(CrosswordGrid));
    expect(Localizations.localeOf(gridContext), appLocaleZhCn);
  });
}
