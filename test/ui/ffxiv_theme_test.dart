import 'dart:io';

import 'package:ffxiv_crossword/ui/ffxiv_theme.dart';
import 'package:flutter_test/flutter_test.dart';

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
  });
}
