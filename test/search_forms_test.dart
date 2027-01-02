import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';

/// An English word typed with an ending is also looked for in its other forms,
/// even where one meaning has the form typed: "opening" finds فَتَحَ, "opened",
/// after جَيْب, "bosom, neck opening of a garment". Before build 1.0.0+9 no
/// meaning had these forms, and the other forms were all that was found. What
/// has the form typed goes first, and a form of another word, as "was" is of
/// "be", is not looked for as that word.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RootDictionary dictionary;
  setUpAll(() async {
    dictionary = RootDictionary.of(await QuranRepo.load());
    await dictionary.loadSearch();
  });

  List<String> names(String query) => [
    for (final m in dictionary.search(query)) m.root?.letters ?? m.via!.text,
  ];

  // What build 1.0.0+8 found, and the root of the meaning that has the form typed.
  const found = {
    'travels': ('سير سري ظعن ضرب', 'سيح'),
    'sinning': ('ذنب أثم خطأ جنح حوب حنث جرم عنت', 'فجر'),
    'opening': ('فتح نشر بين شقق ظهر شرح صدع فجو عري', 'جيب'),
    'gathers': ('حشر جمع وقت', 'وسق'),
    'climbs': ('صعد سور', 'ظهر'),
    'corrupts': ('فسد', 'دسو'),
    'grasps': ('مسك درك أخذ', 'قبض'),
    'restrains': ('كفف حصر قصر ثبت كظم', 'ثبت'),
    'accused': ('رمي لوم', 'رمي'),
    'incited': ('جرم فزز أزز', 'نزغ'),
    'cushioned': ('رفرف نمرق', 'وكأ'),
    'heading': ('رأس خمر رهط شوي دمغ قمح', 'أمم'),
  };

  test(
    'a form with an ending finds all that its other forms find, and the meaning that has it',
    () {
      for (final MapEntry(key: query, value: (before, own)) in found.entries) {
        expect(names(query), containsAll({...before.split(' '), own}), reason: query);
      }
    },
  );

  // What build 1.0.0+8 found for words that are a meaning themselves and end
  // like a form of another: the other forms do not go before them.
  const first = {
    'was': 'كون ليس كَأَنّ ضيع وصل خوف حبط غسل بذر',
    'being': 'بشر',
    'goods': 'عرض بضع',
    'evening': 'عشو أصل مسو',
  };

  test('a word that is a meaning itself finds that first', () {
    for (final MapEntry(key: query, value: before) in first.entries) {
      final roots = before.split(' ');
      expect(names(query).take(roots.length), unorderedEquals(roots), reason: query);
    }
  });

  test('"wear" finds the two verbs that have it since build 1.0.0+9', () {
    // لَبِسَ, "wear", and بَلِيَ, "decay, wear out".
    expect(names('wear'), containsAll(['لبس', 'بلو']));
    expect(names('wears'), containsAll(['لبس', 'بلو']));
  });
}
