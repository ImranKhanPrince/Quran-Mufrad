import 'package:flutter/material.dart' show Material, MaterialType;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/l10n.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import 'settings_parts.dart';

/// Each text and where it is from.
List<(String, String)> get _sources => [
  (l10n.settings.quranAndGrammar, l10n.settings.quranAndGrammarFrom),
  (l10n.settings.verbForms, l10n.settings.verbFormsFrom),
  (l10n.settings.wordText, 'Quran.com'),
  (l10n.settings.wordTextMadinah, l10n.settings.wordTextMadinahFrom),
  (l10n.common.translation, 'Saheeh International'),
];

const _kfgqpcLicence = 'assets/licenses/KFGQPC-Hafs.txt';

/// The fonts with their licence files.
const _fonts = {
  'KFGQPC Uthmanic Script HAFS': _kfgqpcLicence,
  'Amiri Quran': 'assets/licenses/OFL-AmiriQuran.txt',
  'Mufradat Sans': 'assets/licenses/OFL-SourceSans3.txt',
  'Mufradat Serif': 'assets/licenses/OFL-SourceSerif4.txt',
  'Mufradat Bangla Sans': 'assets/licenses/OFL-NotoSansBengali.txt',
  'Mufradat Bangla Serif': 'assets/licenses/OFL-NotoSerifBengali.txt',
};

/// What each of [_fonts] is for, or is made from, in the same order.
List<String> get _fontUses => [
  l10n.settings.madinahUse,
  l10n.settings.amiriUse,
  l10n.settings.cutFrom('Source Sans 3'),
  l10n.settings.cutFrom('Source Serif 4'),
  l10n.settings.cutFrom('Noto Sans Bengali'),
  l10n.settings.cutFrom('Noto Serif Bengali'),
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
    for (final asset in _fonts.values)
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
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: BackLink(l10n.common.settings),
                ),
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
                      child: Text(l10n.settings.licences, style: AppType.title.on(c.t1)),
                    ),
                    const SizedBox(height: AppSpace.s12),
                    SettingsSection(
                      label: l10n.settings.licencesOfText,
                      first: true,
                      children: [
                        for (final (what, from) in _sources)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: AppSpace.s6),
                            child: SettingsText(what, subtitle: from),
                          ),
                      ],
                    ),
                    for (final (i, name) in _fonts.keys.indexed) ...[
                      SettingsSection(
                        label: i == 0 ? l10n.settings.licencesOfFonts : null,
                        children: [SettingsText(name, subtitle: _fontUses[i])],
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
