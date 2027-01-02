/// Text of the meanings of harf and pronouns in the breakdown of a word.
///
/// How to add one: docs/design/l10n.md.
library;

abstract interface class PiecesText {}

final class PiecesEn implements PiecesText {
  const PiecesEn();
}

final class PiecesBn implements PiecesText {
  const PiecesBn();
}
