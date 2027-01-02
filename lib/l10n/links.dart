/// Text of links out of the app: tafsir, image search.
///
/// How to add one: docs/design/l10n.md.
library;

import 'common.dart';

abstract interface class LinksText {
  /// The link in the foot of an ayah.
  String get tafsir;

  /// What a screen reader says for that link; [ayah] is the ayah's number.
  String openTafsir(int ayah);

  /// The name of the image search, for a tooltip.
  String get pictures;

  /// Said about a meaning that can be pressed long, as a sentence of its own.
  String get picturesHint;

  /// The same as the name of the long press itself: a screen reader puts its
  /// own words before it ("double tap and hold to …").
  String get picturesAction;

  /// Told when the browser could not be opened.
  String get noBrowser;
}

final class LinksEn implements LinksText {
  const LinksEn();

  static const _common = CommonEn();

  @override
  String get tafsir => 'Tafsir';
  @override
  String openTafsir(int ayah) => 'Open the tafsir of ayah ${_common.number(ayah)} in the browser';
  @override
  String get pictures => 'Pictures';
  @override
  String get picturesHint => 'Long press for pictures of this meaning';
  @override
  String get picturesAction => 'see pictures of this meaning';
  @override
  String get noBrowser => 'The browser could not be opened';
}

final class LinksBn implements LinksText {
  const LinksBn();

  static const _common = CommonBn();

  @override
  String get tafsir => 'তাফসীর';
  @override
  String openTafsir(int ayah) => 'আয়াত ${_common.number(ayah)}-এর তাফসীর ব্রাউজারে খুলুন';
  @override
  String get pictures => 'ছবি';
  @override
  String get picturesHint => 'অর্থে চেপে ধরলে গুগলে ছবি খুলবে';
  @override
  String get picturesAction => 'ছবি দেখুন';
  @override
  String get noBrowser => 'ব্রাউজার খোলা যায়নি';
}
