/// Text of the Library, the page of a root, and the marks.
///
/// How to add one: docs/design/l10n.md.
library;

abstract interface class LibraryText {}

final class LibraryEn implements LibraryText {
  const LibraryEn();
}

final class LibraryBn implements LibraryText {
  const LibraryBn();
}
