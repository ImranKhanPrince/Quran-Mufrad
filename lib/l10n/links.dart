/// Text of links out of the app: tafsir, image search.
///
/// How to add one: docs/design/l10n.md.
library;

abstract interface class LinksText {}

final class LinksEn implements LinksText {
  const LinksEn();
}

final class LinksBn implements LinksText {
  const LinksBn();
}
