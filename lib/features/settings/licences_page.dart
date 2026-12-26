import 'package:flutter/material.dart' show Material, MaterialType;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import 'settings_parts.dart';

const _sources = [
  ('Quran text and grammar', 'Quranic Arabic Corpus morphology, via the quran-morphology project'),
  ('Dictionary forms of verbs', 'Wiktionary via kaikki.org, CC BY-SA 4.0, and Qutrub, GPL'),
  ('Word text, glosses and transliteration', 'Quran.com'),
  ('Word text for the Madinah font', 'Quran.com, its QPC Hafs text'),
  ('Translation', 'Saheeh International'),
];

const _kfgqpcLicence = 'assets/licenses/KFGQPC-Hafs.txt';

const _fonts = [
  (
    'KFGQPC Uthmanic Script HAFS',
    '“Madinah” in Settings: the words of the Quran and of the dictionary, in the text that '
        'Quran.com calls QPC Hafs. By the King Fahd Glorious Quran Printing Complex.',
    _kfgqpcLicence,
  ),
  (
    'Amiri Quran',
    '“Amiri” in Settings. Roots, single letters and surah names are always in this font.',
    'assets/licenses/OFL-AmiriQuran.txt',
  ),
  (
    'Mufradat Sans',
    'Source Sans 3, cut to the characters the app needs',
    'assets/licenses/OFL-SourceSans3.txt',
  ),
  (
    'Mufradat Serif',
    'Source Serif 4, cut to the characters the app needs',
    'assets/licenses/OFL-SourceSerif4.txt',
  ),
];

/// The paragraphs of a licence file. Lines broken by hand for a wide terminal
/// are joined again; where they are not ([isWrapped] false), each is a
/// paragraph. Rules of dashes and runs of spaces are dropped, and headings in capitals stay on
/// their own.
List<String> licenceParagraphs(String text, {bool isWrapped = true}) {
  final heading = RegExp(r'^[A-Z][A-Z &]+$|^SIL OPEN FONT LICENSE');
  final rule = RegExp(r'^-+$');
  final spaces = RegExp(r'\s+');
  final paragraphs = <String>[];
  var open = <String>[];
  void close() {
    if (open.isNotEmpty) paragraphs.add(open.join(' '));
    open = [];
  }

  for (final raw in text.split('\n')) {
    final line = raw.trim().replaceAll(spaces, ' ');
    if (line.isEmpty || rule.hasMatch(line)) {
      close();
    } else if (!isWrapped || heading.hasMatch(line)) {
      close();
      paragraphs.add(line);
    } else {
      open.add(line);
    }
  }
  close();
  return paragraphs;
}

/// "Text, fonts and licences": where the Quran data comes from, and the licence
/// of each font.
class LicencesPage extends StatefulWidget {
  const LicencesPage({super.key});

  @override
  State<LicencesPage> createState() => _LicencesPageState();
}

class _LicencesPageState extends State<LicencesPage> {
  late final Future<List<List<String>>> _licences = Future.wait([
    for (final (_, _, asset) in _fonts)
      rootBundle
          .loadString(asset)
          .then((text) => licenceParagraphs(text, isWrapped: asset != _kfgqpcLicence)),
  ]);

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final gutter = WindowClass.of(context).isCompact ? AppSpace.s20 : AppSpace.s40;
    // The same column as in Settings, so that the two pages line up.
    Widget column(Widget child, {double outset = 0}) => Align(
      alignment: Alignment.topCenter,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: settingsColumnWidth + gutter * 2),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter - outset),
          child: SizedBox(width: double.infinity, child: child),
        ),
      ),
    );

    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            column(
              SizedBox(
                height: scaled(context, 48),
                child: const Align(alignment: Alignment.centerLeft, child: BackLink('Settings')),
              ),
              outset: 6, // the chevron has 6 of air inside its box
            ),
            Expanded(
              child: FutureBuilder(
                future: _licences,
                builder: (context, snapshot) {
                  final licences = snapshot.data;
                  final blocks = <Widget>[
                    Semantics(
                      header: true,
                      child: Text('Text, fonts and licences', style: AppType.title.on(c.t1)),
                    ),
                    const SizedBox(height: AppSpace.s12),
                    SettingsSection(
                      label: 'Text',
                      first: true,
                      children: [
                        for (final (what, from) in _sources)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: AppSpace.s6),
                            child: SettingsText(what, subtitle: from),
                          ),
                      ],
                    ),
                    for (final (i, (name, use, _)) in _fonts.indexed) ...[
                      SettingsSection(
                        label: i == 0 ? 'Fonts' : null,
                        children: [SettingsText(name, subtitle: use)],
                      ),
                      if (licences != null)
                        for (final paragraph in licences[i])
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpace.s10),
                            child: Text(paragraph, style: AppType.meta.on(c.t2)),
                          ),
                    ],
                  ];
                  return ListView.builder(
                    padding: EdgeInsets.only(
                      bottom: MediaQuery.paddingOf(context).bottom + AppSpace.s24,
                    ),
                    itemCount: blocks.length,
                    itemBuilder: (context, i) => column(blocks[i]),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
