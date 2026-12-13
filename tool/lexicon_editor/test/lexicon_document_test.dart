import 'package:flutter_test/flutter_test.dart';
import 'package:lexicon_editor/lexicon_document.dart';
import 'package:lexicon_editor/lexicon_file_service.dart';

void main() {
  group('LexiconDocument', () {
    const sampleJson = '''
{
  "version": 1,
  "entries": [
    {
      "id": "loc_limsa_lominsa",
      "answer": "利姆萨罗敏萨",
      "clue": "位于拉诺西亚的海洋都市，黑涡团总部所在地",
      "category": "regions_locations",
      "difficulty": "easy",
      "tags": ["利姆萨罗敏萨", "拉诺西亚", "黑涡团"]
    },
    {
      "id": "npc_yshtola",
      "answer": "雅修特拉",
      "clue": "拂晓血盟的猫魅族贤人",
      "category": "npc_names",
      "difficulty": "hard",
      "tags": ["拂晓血盟", "猫魅族"]
    }
  ]
}''';

    test('decodes and encodes lexicon JSON losslessly', () {
      final document = LexiconDocument.decodeJson(sampleJson);
      expect(document.version, 1);
      expect(document.entries, hasLength(2));
      expect(document.entries[0].id, 'loc_limsa_lominsa');
      expect(document.entries[0].answer, '利姆萨罗敏萨');
      expect(document.entries[0].category, 'regions_locations');
      expect(document.entries[0].difficulty, LexiconDifficulty.easy);
      expect(document.entries[0].tags, ['利姆萨罗敏萨', '拉诺西亚', '黑涡团']);
      expect(document.entries[1].difficulty, LexiconDifficulty.hard);
      expect(document.entries[1].tags, ['拂晓血盟', '猫魅族']);

      final reencoded = document.encodeJson(pretty: true);
      final reparsed = LexiconDocument.decodeJson(reencoded);
      expect(reparsed.version, document.version);
      expect(reparsed.entries, document.entries);
    });

    test('throws FormatException on invalid JSON structure', () {
      expect(
        () => LexiconDocument.decodeJson('[]'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => LexiconDocument.decodeJson('{"version": "1", "entries": []}'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => LexiconDocument.decodeJson(
          '{"version": 1, "entries": [{"id": "a", "answer": "b", "clue": "c", "category": "npc_names", "difficulty": "extreme"}]}',
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('maps canonical categories to Chinese labels with fallback', () {
      expect(categoryDisplayLabel('regions_locations'), '地区与地点');
      expect(categoryDisplayLabel('statuses_mechanics'), '状态与机制');
      expect(
        categoryDisplayLabel('custom_future_category'),
        'custom_future_category',
      );
    });
  });

  group('parentDirectoryOf', () {
    test('extracts parent directory on Windows and POSIX paths', () {
      expect(
        parentDirectoryOf(r'C:\Users\beta\ffxiv_crossword\assets\lexicon.json'),
        r'C:\Users\beta\ffxiv_crossword\assets',
      );
      expect(
        parentDirectoryOf('/Users/beta/ffxiv_crossword/assets/lexicon.json'),
        '/Users/beta/ffxiv_crossword/assets',
      );
      expect(parentDirectoryOf('lexicon.json'), isNull);
      expect(parentDirectoryOf(null), isNull);
    });
  });
}
