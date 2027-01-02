import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';

/// An English word typed with an ending is also looked for in its other forms,
/// even where one meaning has the form typed: "opening" finds فَتَحَ, "opened",
/// besides جَيْب, "bosom, neck opening of a garment". Before build 1.0.0+9 no
/// meaning had these forms, and the other forms were all that was found.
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
    'releases': ('سرح مرج رسل', 'رسل'),
    'incited': ('جرم فزز أزز', 'نزغ'),
    'lights': ('نور خفف ضوأ برق', 'ضوأ'),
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

  test('"wear" finds the two verbs that have it since build 1.0.0+9', () {
    // لَبِسَ, "wear", and بَلِيَ, "decay, wear out".
    expect(names('wear'), containsAll(['لبس', 'بلو']));
    expect(names('wears'), containsAll(['لبس', 'بلو']));
  });
}
