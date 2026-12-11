import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const FfxivCrosswordApp());
}

class FfxivCrosswordApp extends StatelessWidget {
  const FfxivCrosswordApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(title: 'FFXIV Crossword', home: Scaffold());
  }
}
