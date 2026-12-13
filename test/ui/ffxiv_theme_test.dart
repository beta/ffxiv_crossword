import 'dart:convert';
import 'dart:io';

import 'package:ffxiv_crossword/ui/ffxiv_theme.dart';
import 'package:flutter_test/flutter_test.dart';

bool _isCjkIdeograph(int cp) {
  return (cp >= 0x3400 && cp <= 0x4DBF) ||
      (cp >= 0x4E00 && cp <= 0x9FFF) ||
      (cp >= 0xF900 && cp <= 0xFAFF) ||
      (cp >= 0x20000 && cp <= 0x323AF);
}

Set<int> _readNonWhitespaceRunes(String path) {
  final content = File(path).readAsStringSync(encoding: utf8);
  return content.runes.where((cp) => cp > 0x0020).toSet();
}

void main() {
  group('FFXIV theme font configuration', () {
    test('uses bundled MiSans as primary font family when enabled for web', () {
      final light = buildFfxivLightTheme(useBundledFont: true);
      final dark = buildFfxivDarkTheme(useBundledFont: true);

      expect(bundledCjkFontFamily, 'MiSans');
      expect(light.textTheme.bodyMedium?.fontFamily, bundledCjkFontFamily);
      expect(dark.textTheme.bodyMedium?.fontFamily, bundledCjkFontFamily);
      expect(
        light.textTheme.bodyMedium?.fontFamilyFallback?.first,
        bundledCjkFontFamily,
      );
      expect(
        dark.textTheme.bodyMedium?.fontFamilyFallback?.first,
        bundledCjkFontFamily,
      );
    });

    test('keeps bundled MiSans in fallback chain on desktop without overriding system primary font', () {
      final light = buildFfxivLightTheme(useBundledFont: false);
      final dark = buildFfxivDarkTheme(useBundledFont: false);

      expect(
        light.textTheme.bodyMedium?.fontFamily,
        isNot(bundledCjkFontFamily),
      );
      expect(
        dark.textTheme.bodyMedium?.fontFamily,
        isNot(bundledCjkFontFamily),
      );
      expect(
        light.textTheme.bodyMedium?.fontFamilyFallback,
        contains(bundledCjkFontFamily),
      );
      expect(
        dark.textTheme.bodyMedium?.fontFamilyFallback,
        contains(bundledCjkFontFamily),
      );
    });

    test('bundles subsetted MiSans Regular and Bold TTF assets', () {
      final regular = File('assets/fonts/MiSans-Regular.ttf');
      final bold = File('assets/fonts/MiSans-Bold.ttf');

      expect(regular.existsSync(), isTrue);
      expect(bold.existsSync(), isTrue);
      expect(regular.lengthSync(), greaterThan(100 * 1024));
      expect(bold.lengthSync(), greaterThan(100 * 1024));
    });

    test('common_zh_chars.txt preserves full GB2312 baseline and covers all lexicon and puzzle CJK characters', () {
      final baseline = _readNonWhitespaceRunes('tool/gb2312_chars.txt');
      final common = _readNonWhitespaceRunes('tool/common_zh_chars.txt');

      // GB2312 Level-1 (3,755) + Level-2 (3,008) = 6,763 characters.
      expect(baseline.length, 6763);
      expect(baseline, contains('弈'.runes.single));
      expect(common.containsAll(baseline), isTrue);

      for (final assetPath in const <String>[
        'assets/lexicon.json',
        'assets/daily_puzzles.json',
      ]) {
        final assetIdeographs = File(assetPath)
            .readAsStringSync(encoding: utf8)
            .runes
            .where(_isCjkIdeograph)
            .toSet();
        expect(
          common.containsAll(assetIdeographs),
          isTrue,
          reason:
              '$assetPath contains CJK ideographs missing from '
              'tool/common_zh_chars.txt; run dart run tool/subset_fonts.dart',
        );
      }
    });
  });
}
