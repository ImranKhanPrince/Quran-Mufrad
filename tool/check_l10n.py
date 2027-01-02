#!/usr/bin/env python3
"""Checks the app's own text, lib/l10n/*.dart.

    python3 tool/check_l10n.py [FOLDER]

Prints one line for each thing that is wrong, `file:line: what`, and ends with
1 if there was any. It knows the rules of docs/design/l10n.md that a script can
test:

  - Bangla text: NFC, no ASCII digits, no straight quotes, no wrong apostrophe,
    no three dots, no full stop or bar where a danda belongs, no exclamation
    mark, no space before punctuation or two in a row, no Latin letters but for
    the names in NAMES, no word of AVOID, no ending hung on an inserted value.
  - Each area has an interface and two classes with the same members, and a
    text is not the same in both languages, unless it is in SAME.

Raw strings (r'…') are patterns, not text, and are not looked at. A line that
is right although it breaks a rule ends with `// l10n-ok: why`.
"""
import pathlib
import re
import sys
import unicodedata

# Written in Latin letters (and digits) in Bangla too. Longer ones first.
NAMES = [
    'King Fahd Glorious Quran Printing Complex', 'KFGQPC Uthmanic Script HAFS',
    'Quranic Arabic Corpus', 'Saheeh International', 'Mufradat Bangla Serif',
    'Mufradat Bangla Sans', 'Noto Serif Bengali', 'Noto Sans Bengali', 'Documents/Mufradat',
    'mufradat-backup', 'quran-morphology', 'Source Serif 4', 'Source Sans 3', 'Mufradat Serif',
    'Mufradat Sans', 'CC BY-SA 4.0', 'Amiri Quran', 'kaikki.org', 'Wiktionary', 'Quran.com',
    'Documents', 'QPC Hafs', 'English', 'Qutrub', 'Google', 'Space', 'Enter', 'Esc', 'GPL', 'SIL OFL 1.1',
]
# Members that may be the same in both languages: 'area.member'.
SAME = set()
# The guide has another word for each of these.
AVOID = {
    'পরিবার': 'বাব', 'ফর্ম': 'রূপ or বাব', 'সেশন': 'রিভিশন', 'দয়া করে': 'nothing',
    'অনুগ্রহ করে': 'nothing', 'সমূহ': '-গুলো', 'সংরক্ষণ': 'সেভ', 'ভুল': 'এখনো না',
}
# The only words that end with a full stop.
SHORT = ['পুং', 'স্ত্রী', 'একব', 'দ্বিব', 'বহুব', 'জানু', 'ফেব্রু', 'সেপ্টে', 'অক্টো', 'নভে', 'ডিসে', 'বৃহ']

GAP = '\ufffc'  # where a value is inserted
BANGLA = '\u0980-\u09ff'
MARK = re.compile(r'//\s*l10n-ok:\s*\S')


class Text:
    """A string literal: its text with GAP for each inserted value."""

    def __init__(self, line, text, raw):
        self.line, self.text, self.raw = line, text, raw


def read(source):
    """The literals of Dart [source] with their places, and the source with
    the inside of strings and comments blanked."""
    texts, blank = [], list(source)
    n = len(source)

    def hide(a, b):
        for k in range(a, b):
            if blank[k] != '\n':
                blank[k] = ' '

    def code(i, closing):
        """Reads code from [i] to the brace that closes it, or to the end."""
        depth = 0
        while i < n:
            c = source[i]
            if source.startswith('//', i):
                end = source.find('\n', i)
                end = n if end < 0 else end
                hide(i, end)
                i = end
            elif source.startswith('/*', i):
                end = source.find('*/', i)
                end = n if end < 0 else end + 2
                hide(i, end)
                i = end
            elif c in '\'"':
                i = string(i)
            else:
                if c == '{':
                    depth += 1
                elif c == '}':
                    if closing and depth == 0:
                        return i
                    depth -= 1
                i += 1
        return i

    def string(i):
        raw = i > 0 and source[i - 1] == 'r' and not re.match(r'\w', source[i - 2:i - 1] or ' ')
        start, quote = i, source[i] * 3 if source.startswith(source[i] * 3, i) else source[i]
        i += len(quote)
        out = []
        at = len(texts)
        texts.append(None)
        while i < n and not source.startswith(quote, i):
            if not raw and source[i] == '\\':
                u = re.compile(r'\\u(?:\{([0-9A-Fa-f]+)\}|([0-9A-Fa-f]{4}))').match(source, i)
                out.append(chr(int(u[1] or u[2], 16)) if u else {'n': '\n'}.get(source[i + 1], source[i + 1]))
                i = u.end() if u else i + 2
            elif not raw and source.startswith('${', i):
                out.append(GAP)
                i = code(i + 2, True) + 1
            elif not raw and (name := re.compile(r'\$[A-Za-z_][A-Za-z0-9_]*').match(source, i)):
                out.append(GAP)
                i = name.end()
            else:
                out.append(source[i])
                i += 1
        end = i + len(quote)
        hide(start, end)
        texts[at] = (start, Text(source.count('\n', 0, start) + 1, ''.join(out), raw))
        return end

    code(0, False)
    return texts, ''.join(blank)


def classes(blank):
    """{name: (kind, start, end)} of the classes; kind is 'interface' or ''."""
    found = {}
    for m in re.finditer(r'^(abstract interface |final )?class (\w+)[^{]*\{', blank, re.M):
        depth, i = 1, m.end()
        while depth and i < len(blank):
            depth += {'{': 1, '}': -1}.get(blank[i], 0)
            i += 1
        found[m[2]] = ('interface' if (m[1] or '').startswith('abstract') else '', m.end(), i - 1)
    return found


def members(blank, start, end):
    """{name: (start, end)} of the getters and methods of a class body."""
    found, depth, i, begin = {}, 0, start, start
    while i < end:
        c = blank[i]
        depth += {'{': 1, '(': 1, '[': 1, '}': -1, ')': -1, ']': -1}.get(c, 0)
        # A member ends with a semicolon, or with the brace of its body.
        if depth == 0 and (c == ';' or (c == '}' and '=>' not in blank[begin:i])):
            text = blank[begin:i + 1]
            head = re.split(r'=>|=', text)[0]
            # The brace of named parameters is inside the round ones.
            name = re.search(r'\bget (\w+)', head) or re.search(r'(\w+)\s*\(', head)
            if name and not head.lstrip().startswith(('const ', 'static ')):
                found[name[1]] = (begin, i + 1)
            begin = i + 1
        i += 1
    return found


def faults(text):
    """What is wrong with a Bangla [text]."""
    if unicodedata.normalize('NFC', text) != text:
        yield 'not NFC'
    rest = text
    for name in NAMES:
        rest = rest.replace(name, '\ufffd')
    if m := re.search('[0-9]+', rest):
        yield f'ASCII digits "{m[0]}": use l10n.common.number or digits'
    if m := re.search('[A-Za-z\u00c0-\u00d6\u00d8-\u00f6\u00f8-\u024f]+', rest):
        yield f'Latin letters "{m[0]}": not in NAMES'
    if re.search('[\'"`\u00b4\u02bc]', rest):
        yield 'a straight quote or a wrong apostrophe: use \u201c \u201d or \u2019'
    if '...' in rest:
        yield 'three dots: use \u2026 or a danda'
    if '!' in rest:
        yield 'an exclamation mark'
    if re.search(f'[|\u0965]|[{BANGLA}]\\s*\uff5c', rest):
        yield 'a wrong danda: use \u0964'
    short = '|'.join(SHORT)
    for m in re.finditer(rf'([{BANGLA}]+)\.', rest):
        if not re.fullmatch(short, m[1]):
            yield f'a full stop after "{m[1]}": a sentence ends with \u0964'
    if re.search(r'\s[\u0964,;:?)\u201d]', rest):
        yield 'a space before punctuation'
    if re.search(r'  |\( |\u201c ', rest):
        yield 'a stray space'
    if m := re.search(rf'{GAP}(?!টি)([{BANGLA}]+)', rest):
        yield f'the ending "{m[1]}" hangs on an inserted value: turn the sentence round'
    for word, other in AVOID.items():
        if word in rest:
            yield f'"{word}": the guide says {other}'


def check(path):
    source = path.read_text(encoding='utf-8')
    lines = source.split('\n')
    texts, blank = read(source)
    wrong = []

    def tell(line, what):
        if not MARK.search(lines[line - 1]):
            wrong.append((path, line, what))

    for k, line in enumerate(lines, 1):
        if unicodedata.normalize('NFC', line) != line:
            tell(k, 'not NFC')
    for start, text in texts:
        if not text.raw and re.search(f'[{BANGLA}]', text.text):
            for what in faults(text.text):
                if what != 'not NFC' or lines[text.line - 1].isascii():
                    tell(text.line, what)

    area = path.stem
    if area == 'l10n':
        return wrong
    made = classes(blank)
    faces = [name for name, (kind, _, _) in made.items() if kind and name.endswith('Text')]
    if len(faces) != 1:
        tell(1, 'an area has one abstract interface class …Text')
        return wrong
    base = faces[0][:-4]
    both = {}
    for name in (faces[0], base + 'En', base + 'Bn'):
        if name not in made:
            tell(1, f'class {name} is missing')
            return wrong
        both[name] = members(blank, *made[name][1:])
    face, en, bn = both[faces[0]], both[base + 'En'], both[base + 'Bn']

    def line_of(at):
        return blank.count('\n', 0, at + len(blank[at:]) - len(blank[at:].lstrip())) + 1

    def said(span):
        return [t.text for start, t in texts if span[0] <= start < span[1] and not t.raw]

    for name, span in face.items():
        for other, has in ((base + 'En', en), (base + 'Bn', bn)):
            if name not in has:
                tell(line_of(span[0]), f'{name} is missing in {other}')
        if name not in en or name not in bn:
            continue
        english, bangla = said(en[name]), said(bn[name])
        worded = any(re.search('[A-Za-z]', t) for t in english)
        if worded and english == bangla and f'{area}.{name}' not in SAME:
            tell(line_of(bn[name][0]), f'{name} is the same in both languages')
    # Latin letters alone in the Bangla class: text that was not translated.
    _, begin, end = made[base + 'Bn']
    for start, text in texts:
        if begin <= start < end and not text.raw and not re.search(f'[{BANGLA}]', text.text):
            for what in faults(text.text):
                tell(text.line, what)
    _, begin, end = made[base + 'En']
    for start, text in texts:
        if begin <= start < end and re.search(f'[{BANGLA}]', text.text):
            tell(text.line, 'Bangla in the English text')
    return wrong


def main():
    folder = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else (
        pathlib.Path(__file__).resolve().parent.parent / 'lib' / 'l10n')
    files = sorted(folder.glob('*.dart'))
    if not files:
        sys.exit(f'no .dart files in {folder}')
    wrong = sorted({w for path in files for w in check(path)})
    for path, line, what in wrong:
        print(f'lib/l10n/{path.name}:{line}: {what}')
    print(f'{len(files)} files, {len(wrong)} faults')
    sys.exit(1 if wrong else 0)


if __name__ == '__main__':
    main()
