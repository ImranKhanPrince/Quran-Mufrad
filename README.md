<p align="center"><img src="docs/design/app-icon.png" width="128" alt="The Iqra logo"></p>

# اقرأ · Iqra

A Quran reader for studying vocabulary word by word: tap a word in an ayah to
see its root, verb family and meaning, collect it, and revise the collected
words later as flashcards. Three marks under each word show what is known:
root (orange), family (violet), meaning (green).

Flutter app for Android and the web. Everything works offline; the Quran text,
word glosses and grammar data are bundled in `assets/data`.

## Build

```sh
flutter build apk --release --split-per-abi   # Android
flutter build web --release --no-web-resources-cdn   # web
```

The phone build is `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`.
Always build Android with `--split-per-abi`: it gives that file the version
code 2000 + the build number in `pubspec.yaml`, and Android refuses to install
a build with a lower version code over a higher one. Raise the build number
(`version: 1.0.0+2`, and so on) for every build that is installed on a phone.

The release build is signed with this machine's debug key
(`~/.android/debug.keystore`). An update installs over the old app, and keeps
its words, only when it is signed with the same key, so keep a copy of that
file, or set up a key of your own before the first install that matters.

## Tests

```sh
flutter analyze --no-pub lib test tool
flutter test
```

Every push runs both on GitHub as well (`.github/workflows/tests.yml`), with
the tests in eight parts at the same time; the results are in the Actions tab.

## Where the words are kept

- On Android the app keeps its own save in private storage and writes a copy
  to `Documents/Mufradat/mufradat-backup.json` by itself (within half a
  minute of a change, and whenever the app goes to the background). That copy survives an
  uninstall. After a reinstall, bring it back with Settings, Import: Android
  does not let a new install open the old file by itself, and the new install
  writes its own copy beside it (`mufradat-backup-2.json`).
- On the web the words are in the browser's local storage. Settings, Export a
  copy downloads the same file.

## Data

```sh
python3 tool/fetch_quran.py    # downloads the sources into tool/.cache
python3 tool/build_assets.py   # writes assets/data from that cache
python3 tool/fetch_bangla.py   # downloads the Bangla texts into tool/.cache/bn
python3 tool/build_bn.py       # writes assets/data/bn, the Bangla beside the English
```

`tool/build_assets.py` is the only writer of `assets/data`, and
`tool/build_bn.py` of `assets/data/bn`; run it again after the other. The
Bangla meanings of the dictionary words are in `tool/bn/meanings.tsv`. Every size of
the app icon is cut from the logo, `docs/design/logo-source.png`, by
`python3 tool/make_icons.py` (needs Pillow and NumPy). The sources and
their licences are listed in the app under Settings, Text, fonts and licences,
and at the top of `tool/fetch_quran.py`. Some of them are share-alike or GPL,
which matters if the app is ever given to other people.

## Checks

```sh
flutter analyze
flutter test
```

The tests under `test/shots` write screenshots of every screen at phone,
tablet and desktop sizes. The design and behaviour are described in
`docs/design/spec.md`.
