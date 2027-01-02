/// The language of the app's own text and of the meanings it shows.
///
/// The names are saved (`settings.language`), so they never change. A file
/// without the setting means [defaultAppLanguage].
enum AppLanguage { bn, en }

/// The language until the user has chosen one.
///
/// A variable only for the tests: `test/flutter_test_config.dart` sets it to
/// English for all of them. The app never changes it.
AppLanguage defaultAppLanguage = AppLanguage.bn;
