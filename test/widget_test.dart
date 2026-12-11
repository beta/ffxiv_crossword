import 'package:ffxiv_crossword/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('renders an empty window', (WidgetTester tester) async {
    await tester.pumpWidget(const FfxivCrosswordApp());

    expect(find.byType(Scaffold), findsOneWidget);
  });
}
