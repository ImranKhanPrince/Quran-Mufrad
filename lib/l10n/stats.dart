/// Text of the statistics page.
///
/// How to add one: docs/design/l10n.md.
library;

abstract interface class StatsText {}

final class StatsEn implements StatsText {
  const StatsEn();
}

final class StatsBn implements StatsText {
  const StatsBn();
}
