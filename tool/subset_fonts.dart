/// Rebuilds `tool/common_zh_chars.txt` from the GB2312 baseline plus project
/// data and subsets local MiSans static TTF weights for bundling in Flutter Web
/// (CanvasKit) and desktop fallbacks.
///
/// Usage:
///   dart run tool/subset_fonts.dart [options]
///
/// By default, this script:
///   1. Rebuilds `tool/common_zh_chars.txt` as the deduplicated union of the
///      preserved GB2312 Level-1 + Level-2 baseline (`tool/gb2312_chars.txt`)
///      and all CJK ideographs found in `assets/lexicon.json`,
///      `assets/daily_puzzles.json`, and `lib/**/*.dart`.
///   2. Subsets `MiSans-Regular.ttf` and `MiSans-Bold.ttf` from `--source-dir`
///      (defaults to the repository root `.`) into `assets/fonts/` using the
///      Flutter SDK's bundled `font-subset` (HarfBuzz) binary.
///
/// Pass `--chars-only` to rebuild `tool/common_zh_chars.txt` without running
/// `font-subset`.
library;

import 'dart:convert';
import 'dart:io';

const String _defaultSourceDir = '.';
const String _defaultOutputDir = 'assets/fonts';
const String _defaultBaseZhCharsPath = 'tool/gb2312_chars.txt';
const String _defaultCommonZhCharsPath = 'tool/common_zh_chars.txt';
const int _charsPerLine = 64;

const List<String> _fontFileNames = <String>[
  'MiSans-Regular.ttf',
  'MiSans-Bold.ttf',
];

/// Common CJK and typographic punctuation/symbols kept as optional codepoints
/// so player input and standard Simplified Chinese copy never trigger remote
/// font fallbacks.
const List<int> _extraOptionalCodePoints = <int>[
  0x00B7, // middle dot
  0x00D7, // multiplication sign
  0x00F7, // division sign
  0x00B0, // degree sign
  0x00B1, // plus-minus sign
  0x2014, // em dash
  0x2018, // left single quotation mark
  0x2019, // right single quotation mark
  0x201C, // left double quotation mark
  0x201D, // right double quotation mark
  0x2022, // bullet
  0x2026, // horizontal ellipsis
  0x2190, // leftwards arrow
  0x2191, // upwards arrow
  0x2192, // rightwards arrow
  0x2193, // downwards arrow
  0x25A0, // black square
  0x25A1, // white square
  0x25B2, // black up-pointing triangle
  0x25BC, // black down-pointing triangle
  0x25C6, // black diamond
  0x25C7, // white diamond
  0x25CB, // white circle
  0x25CF, // black circle
  0x2605, // black star
  0x2606, // white star
  0x2713, // check mark
  0x2715, // multiplication x
  0x3000, // ideographic space
  0x3001, // ideographic comma
  0x3002, // ideographic full stop
  0x3005, // ideographic iteration mark
  0x3008, // left angle bracket
  0x3009, // right angle bracket
  0x300A, // left double angle bracket
  0x300B, // right double angle bracket
  0x300C, // left corner bracket
  0x300D, // right corner bracket
  0x300E, // left white corner bracket
  0x300F, // right white corner bracket
  0x3010, // left black lenticular bracket
  0x3011, // right black lenticular bracket
  0x3014, // left tortoise shell bracket
  0x3015, // right tortoise shell bracket
  0xFFE5, // fullwidth yen sign
];

class _CliOptions {
  const _CliOptions({
    this.sourceDir = _defaultSourceDir,
    this.fontSubsetPath,
    this.outputDir = _defaultOutputDir,
    this.baseCharsPath = _defaultBaseZhCharsPath,
    this.commonCharsPath = _defaultCommonZhCharsPath,
    this.charsOnly = false,
    this.showHelp = false,
  });

  final String sourceDir;
  final String? fontSubsetPath;
  final String outputDir;
  final String baseCharsPath;
  final String commonCharsPath;
  final bool charsOnly;
  final bool showHelp;
}

class _RebuildResult {
  const _RebuildResult({
    required this.baselineCount,
    required this.extraProjectCount,
    required this.totalCount,
  });

  final int baselineCount;
  final int extraProjectCount;
  final int totalCount;
}

Future<void> main(List<String> args) async {
  final options = _parseArgs(args);
  if (options.showHelp) {
    _printUsage();
    return;
  }

  final projectFiles = _collectProjectFiles();
  final rebuildResult = _rebuildCommonZhChars(
    baseCharsFile: File(options.baseCharsPath),
    outputCharsFile: File(options.commonCharsPath),
    projectFiles: projectFiles,
  );
  stdout.writeln(
    'Updated ${options.commonCharsPath}: ${rebuildResult.totalCount} unique '
    'characters (${rebuildResult.baselineCount} baseline + '
    '${rebuildResult.extraProjectCount} extra from lexicon/puzzles/UI).',
  );

  if (options.charsOnly) {
    return;
  }

  final fontSubsetExecutable = _resolveFontSubsetBinary(options.fontSubsetPath);
  final sourceDir = Directory(options.sourceDir);
  final outputDir = Directory(options.outputDir);
  if (!outputDir.existsSync()) {
    outputDir.createSync(recursive: true);
  }

  final requiredCodePoints = <int>{};
  final optionalCodePoints = <int>{};

  // Require printable ASCII for all Latin letters, digits, and UI symbols.
  for (var cp = 0x0020; cp <= 0x007E; cp++) {
    requiredCodePoints.add(cp);
  }

  // Require every non-control character referenced by game data and Dart UI.
  for (final file in projectFiles) {
    _addFileCodePoints(file, requiredCodePoints);
  }

  // Include the rebuilt common Simplified Chinese character set (GB2312
  // Level-1 + Level-2 baseline plus any extra project ideographs) and
  // fullwidth ASCII / CJK punctuation as optional codepoints for player IME
  // input.
  final commonCharsFile = File(options.commonCharsPath);
  if (commonCharsFile.existsSync()) {
    _addFileCodePoints(commonCharsFile, optionalCodePoints);
  }
  for (var cp = 0xFF01; cp <= 0xFF5E; cp++) {
    optionalCodePoints.add(cp);
  }
  optionalCodePoints.addAll(_extraOptionalCodePoints);
  optionalCodePoints.removeAll(requiredCodePoints);

  final requiredSorted = requiredCodePoints.toList()..sort();
  final optionalSorted = optionalCodePoints.toList()..sort();
  final totalCodePoints = requiredSorted.length + optionalSorted.length;

  stdout.writeln(
    'Collected $totalCodePoints unique codepoints '
    '(${requiredSorted.length} required project/ASCII + '
    '${optionalSorted.length} optional common Simplified Chinese/punctuation).',
  );

  final stdinPayload = <String>[
    for (final cp in requiredSorted) '$cp',
    for (final cp in optionalSorted) 'optional:$cp',
  ].join(' ');

  for (final fileName in _fontFileNames) {
    final sourceFile = File('${sourceDir.path}/$fileName');
    if (!sourceFile.existsSync()) {
      stderr.writeln(
        'Missing source font: ${sourceFile.path}. '
        'Place $fileName in ${sourceDir.path} or pass --source-dir <dir>.',
      );
      exitCode = 1;
      return;
    }

    final outputFile = File('${outputDir.path}/$fileName');
    await _runFontSubset(
      executable: fontSubsetExecutable,
      sourceFile: sourceFile,
      outputFile: outputFile,
      stdinPayload: stdinPayload,
    );
  }
}

List<File> _collectProjectFiles() {
  final files = <File>[];
  for (final path in const <String>[
    'assets/lexicon.json',
    'assets/daily_puzzles.json',
  ]) {
    final file = File(path);
    if (file.existsSync()) {
      files.add(file);
    }
  }

  final libDir = Directory('lib');
  if (libDir.existsSync()) {
    final dartFiles =
        libDir
            .listSync(recursive: true)
            .whereType<File>()
            .where((file) => file.path.endsWith('.dart'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    files.addAll(dartFiles);
  }
  return files;
}

_RebuildResult _rebuildCommonZhChars({
  required File baseCharsFile,
  required File outputCharsFile,
  required List<File> projectFiles,
}) {
  if (!baseCharsFile.existsSync()) {
    throw StateError(
      'Missing baseline character file: ${baseCharsFile.path}. '
      'Pass --base-chars <path> to specify a valid baseline file.',
    );
  }

  // Preserve baseline ordering so diffs stay minimal when extra characters are
  // appended from lexicon updates.
  final orderedCodePoints = <int>[];
  final seen = <int>{};
  for (final cp in baseCharsFile.readAsStringSync(encoding: utf8).runes) {
    if (cp > 0x0020 && seen.add(cp)) {
      orderedCodePoints.add(cp);
    }
  }
  final baselineCount = orderedCodePoints.length;

  final extraProjectCodePoints = <int>{};
  for (final file in projectFiles) {
    for (final cp in file.readAsStringSync(encoding: utf8).runes) {
      if (_isCjkIdeograph(cp) && !seen.contains(cp)) {
        extraProjectCodePoints.add(cp);
      }
    }
  }

  final extraSorted = extraProjectCodePoints.toList()..sort();
  orderedCodePoints.addAll(extraSorted);

  final buffer = StringBuffer();
  for (var i = 0; i < orderedCodePoints.length; i += _charsPerLine) {
    final end = (i + _charsPerLine < orderedCodePoints.length)
        ? i + _charsPerLine
        : orderedCodePoints.length;
    buffer.writeln(String.fromCharCodes(orderedCodePoints.sublist(i, end)));
  }

  if (!outputCharsFile.parent.existsSync()) {
    outputCharsFile.parent.createSync(recursive: true);
  }
  outputCharsFile.writeAsStringSync(buffer.toString(), encoding: utf8);

  return _RebuildResult(
    baselineCount: baselineCount,
    extraProjectCount: extraSorted.length,
    totalCount: orderedCodePoints.length,
  );
}

bool _isCjkIdeograph(int cp) {
  return (cp >= 0x3400 && cp <= 0x4DBF) || // CJK Extension A
      (cp >= 0x4E00 && cp <= 0x9FFF) || // CJK Unified Ideographs
      (cp >= 0xF900 && cp <= 0xFAFF) || // CJK Compatibility Ideographs
      (cp >= 0x20000 && cp <= 0x323AF); // CJK Extensions B-G
}

_CliOptions _parseArgs(List<String> args) {
  var sourceDir = _defaultSourceDir;
  String? fontSubsetPath;
  var outputDir = _defaultOutputDir;
  var baseCharsPath = _defaultBaseZhCharsPath;
  var commonCharsPath = _defaultCommonZhCharsPath;
  var charsOnly = false;
  var showHelp = false;

  for (var i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '-h':
      case '--help':
        showHelp = true;
      case '--chars-only':
        charsOnly = true;
      case '--source-dir':
        sourceDir = _requireArgValue(args, ++i, '--source-dir');
      case '--font-subset':
        fontSubsetPath = _requireArgValue(args, ++i, '--font-subset');
      case '--output-dir':
        outputDir = _requireArgValue(args, ++i, '--output-dir');
      case '--base-chars':
        baseCharsPath = _requireArgValue(args, ++i, '--base-chars');
      case '--common-chars':
        commonCharsPath = _requireArgValue(args, ++i, '--common-chars');
      default:
        throw ArgumentError('Unknown option: ${args[i]}');
    }
  }

  return _CliOptions(
    sourceDir: sourceDir,
    fontSubsetPath: fontSubsetPath,
    outputDir: outputDir,
    baseCharsPath: baseCharsPath,
    commonCharsPath: commonCharsPath,
    charsOnly: charsOnly,
    showHelp: showHelp,
  );
}

String _requireArgValue(List<String> args, int index, String flag) {
  if (index >= args.length) {
    throw ArgumentError('Missing value for $flag');
  }
  return args[index];
}

void _printUsage() {
  stdout.writeln('''
Rebuild tool/common_zh_chars.txt and subset MiSans TTF files for FFXIV Crossword.

Usage:
  dart run tool/subset_fonts.dart [options]

Options:
  --chars-only            Only rebuild common_zh_chars.txt without subsetting fonts
  --base-chars <path>     Preserved common Simplified Chinese baseline file
                          (default: $_defaultBaseZhCharsPath)
  --common-chars <path>   Generated common character list path
                          (default: $_defaultCommonZhCharsPath)
  --source-dir <dir>      Directory containing MiSans-Regular.ttf and
                          MiSans-Bold.ttf (default: $_defaultSourceDir)
  --output-dir <dir>      Output directory for subsetted fonts
                          (default: $_defaultOutputDir)
  --font-subset <path>    Explicit path to Flutter SDK font-subset executable
  -h, --help              Show this usage message
''');
}

void _addFileCodePoints(File file, Set<int> target) {
  final content = file.readAsStringSync(encoding: utf8);
  for (final cp in content.runes) {
    if (cp >= 0x0020) {
      target.add(cp);
    }
  }
}

String _resolveFontSubsetBinary(String? explicitPath) {
  if (explicitPath != null) {
    if (!File(explicitPath).existsSync()) {
      throw StateError('font-subset binary not found at: $explicitPath');
    }
    return explicitPath;
  }

  final platformDir = switch (Platform.operatingSystem) {
    'windows' => 'windows-x64',
    'macos' => 'darwin-x64',
    'linux' => 'linux-x64',
    final os => throw UnsupportedError('Unsupported host OS: $os'),
  };
  final binaryName = Platform.isWindows ? 'font-subset.exe' : 'font-subset';

  final candidateRoots = <Directory>[];
  final envRoot = Platform.environment['FLUTTER_ROOT'];
  if (envRoot != null && envRoot.isNotEmpty) {
    candidateRoots.add(Directory(envRoot));
  }

  // When invoked via Flutter's bundled Dart SDK, Platform.resolvedExecutable is
  // `<flutter_root>/bin/cache/dart-sdk/bin/dart[.exe]`.
  final dartBinDir = File(Platform.resolvedExecutable).parent;
  candidateRoots.add(dartBinDir.parent.parent.parent.parent);

  for (final root in candidateRoots) {
    final candidate = File(
      '${root.path}/bin/cache/artifacts/engine/$platformDir/$binaryName',
    );
    if (candidate.existsSync()) {
      return candidate.path;
    }
  }

  throw StateError(
    'Unable to locate Flutter SDK $binaryName. '
    'Set FLUTTER_ROOT or pass --font-subset <path>.',
  );
}

Future<void> _runFontSubset({
  required String executable,
  required File sourceFile,
  required File outputFile,
  required String stdinPayload,
}) async {
  final process = await Process.start(executable, <String>[
    outputFile.path,
    sourceFile.path,
  ]);
  process.stdin.writeln(stdinPayload);
  await process.stdin.flush();
  await process.stdin.close();

  final stdoutText = await utf8.decodeStream(process.stdout);
  final stderrText = await utf8.decodeStream(process.stderr);
  final code = await process.exitCode;

  if (code != 0) {
    stderr.writeln('font-subset failed for ${sourceFile.path} (exit $code):');
    if (stdoutText.isNotEmpty) stderr.writeln(stdoutText);
    if (stderrText.isNotEmpty) stderr.writeln(stderrText);
    throw ProcessException(executable, <String>[
      outputFile.path,
      sourceFile.path,
    ], 'Exit code $code');
  }

  final originalBytes = sourceFile.lengthSync();
  final subsetBytes = outputFile.lengthSync();
  final reductionPct = ((originalBytes - subsetBytes) / originalBytes * 100)
      .toStringAsFixed(1);
  stdout.writeln(
    '${outputFile.path}: $originalBytes -> $subsetBytes bytes '
    '($reductionPct% reduction)',
  );
}
