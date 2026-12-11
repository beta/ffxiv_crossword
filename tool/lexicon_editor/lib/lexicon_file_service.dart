/// File open and save abstraction backed by `file_selector`.
library;

import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';

/// Result returned when the user selects and opens a lexicon file.
class OpenedLexiconFile {
  const OpenedLexiconFile({
    required this.name,
    required this.content,
    this.path,
  });

  /// File name (e.g. `lexicon.json`).
  final String name;

  /// Full file system path on desktop platforms, or `null` on web.
  final String? path;

  /// Decoded UTF-8 file contents.
  final String content;
}

/// Abstract file picker and persistence service for testability.
abstract interface class LexiconFileService {
  /// Opens a file chooser dialog for selecting a `lexicon.json` file.
  ///
  /// Returns `null` if the user cancels the dialog.
  Future<OpenedLexiconFile?> openLexiconFile({String? initialDirectory});

  /// Opens a save file dialog and writes [content] as UTF-8.
  ///
  /// Returns the destination path (or file name on web), or `null` if canceled.
  Future<String?> saveLexiconFile({
    required String content,
    required String suggestedName,
    String? initialDirectory,
  });
}

/// Production [LexiconFileService] using `package:file_selector`.
class FileSelectorLexiconFileService implements LexiconFileService {
  const FileSelectorLexiconFileService();

  static const XTypeGroup _jsonTypeGroup = XTypeGroup(
    label: 'JSON',
    extensions: <String>['json'],
    uniformTypeIdentifiers: <String>['public.json'],
    mimeTypes: <String>['application/json'],
  );

  @override
  Future<OpenedLexiconFile?> openLexiconFile({String? initialDirectory}) async {
    final file = await openFile(
      acceptedTypeGroups: const <XTypeGroup>[_jsonTypeGroup],
      initialDirectory: initialDirectory,
    );
    if (file == null) {
      return null;
    }

    final content = await file.readAsString();
    final path = file.path.isEmpty ? null : file.path;
    return OpenedLexiconFile(
      name: file.name.isNotEmpty ? file.name : 'lexicon.json',
      path: path,
      content: content,
    );
  }

  @override
  Future<String?> saveLexiconFile({
    required String content,
    required String suggestedName,
    String? initialDirectory,
  }) async {
    final bytes = Uint8List.fromList(utf8.encode(content));
    final dataFile = XFile.fromData(
      bytes,
      mimeType: 'application/json',
      name: suggestedName,
    );

    if (kIsWeb) {
      await dataFile.saveTo(suggestedName);
      return suggestedName;
    }

    final location = await getSaveLocation(
      acceptedTypeGroups: const <XTypeGroup>[_jsonTypeGroup],
      suggestedName: suggestedName,
      initialDirectory: initialDirectory,
    );
    if (location == null) {
      return null;
    }

    await dataFile.saveTo(location.path);
    return location.path;
  }
}

/// Extracts the parent directory from a file [path], supporting both Windows
/// (`\`) and POSIX (`/`) separators.
String? parentDirectoryOf(String? path) {
  if (path == null || path.isEmpty) {
    return null;
  }
  final lastSlash = path.lastIndexOf('/');
  final lastBackslash = path.lastIndexOf(r'\');
  final index = lastSlash > lastBackslash ? lastSlash : lastBackslash;
  if (index <= 0) {
    return null;
  }
  return path.substring(0, index);
}
