#!/usr/bin/env python3
"""Writes assets/data/pieces.json: what every harf and pronoun means, in English
and Bangla, for the setting "Meanings of harf and pronouns".

  python3 tool/build_pieces.py           check the tables and write the asset
  python3 tool/build_pieces.py --check   check, and fail if the asset differs

Reads
  tool/pieces/meanings.tsv   one row for every kind of particle or pronoun piece,
                             joined by piece_stored + tags + lemma_key +
                             attachment; then the dictionary rows (row_type
                             "dictionary word"), joined by lemma_key
  tool/pieces/places.tsv     single places whose wording or kind is another than
                             their row's
and, to check them, the built data: assets/data/surah, tags.json and
lexicon.json, which it never writes. Run it after tool/build_assets.py. With a
new table: copy the two files over the two above and run it again.

An empty field of places.tsv means "as in the row". Its fields go in two
groups, each filled whole or not at all: show + meaning_en + meaning_bn, and the
six kind fields kind_code ... term_ar.

It stops when a particle or pronoun piece of the data has no row, a row has no
piece or the wrong count, a place line hits no piece of its form and tags, a
group of a place line is half filled, a kind code stands for two sets of texts,
or a text is not NFC or has Latin letters or ASCII digits in Bangla.

The asset (lib/core/piece_notes.dart reads it); every text is a number into
`texts`, so that a repeated one is stored once:

  {"texts":    [every label, kind sentence, Arabic term and meaning],
   "kinds":    [[code, label_en, label_bn, kind_en, kind_bn, term_ar]],
   "wordings": [[show (0 meaning, 1 remark), meaning_en, meaning_bn]],
   "tags":     [the tag strings of the rows, "P|P|PREF"],
   "roles":    ["subject", "alone", ...]  (the names; a role is its number),
   "rows":     [[piece_stored, tag, lemma_key, attachment, kind, wording,
                 [role, wording, kind, role, wording, kind, ...]]],
               attachment: 0 prefix, 1 suffix, 2 whole word, 3 stem; the last
               list is there for pronouns only
   "dictionary": [[lemma_key, kind, wording]],
   "placeHosts": [lemma keys of the isms whose pronoun reads as after a harf],
   "places":   [packed, piece index, wording or -1, kind or -1, ...] in the
               order of the Quran; packed (WordLoc.packed) is the difference to
               the one before, or to 0}
"""
import argparse
import collections
import csv
import json
import pathlib
import re
import sys
import unicodedata

ROOT = pathlib.Path(__file__).resolve().parent.parent
DATA = ROOT / "assets" / "data"
SOURCES = ROOT / "tool" / "pieces"
OUT = DATA / "pieces.json"

ATTACHMENTS = ["attached-prefix", "attached-suffix", "whole word", "stem of a word with attachments"]
ROLES = ["subject", "alone", "after-inna", "object", "after-harf", "place-noun", "possessive"]
SHOWS = ["meaning", "remark"]
KIND_FIELDS = ["label_en", "label_bn", "kind_en", "kind_bn", "term_ar"]
WORDING_FIELDS = ["show", "meaning_en", "meaning_bn"]
# Key columns and words of the mushaf are spelled byte for byte as in the data.
RAW = {"piece_stored", "piece_bare", "tags", "lemma_key", "attachment", "word"}

# The dictionary words without a root that count as particles or pronouns
# beside those of pos P and of these kinds: questions and conditions tagged N.
QUESTION_LEMMAS = {"ماذا|", "أَيْن|", "كَم|", "مَتَى|", "أَنَّى|", "كَأَيِّن|", "مَهْما|", "أَيّان|"}
FUNCTION_KINDS = {"PRON", "DEM", "REL", "T", "LOC", "NV"}
NOUN_FUNCTION_TAGS = {"PRON", "DEM", "REL", "INTG", "COND"}

# A pronoun on these isms reads as after a harf: "before them / তাদের আগে".
PLACE_HOSTS = [
    "بَيْن|بين", "عِند|عند", "مَع|", "لَدَى|", "لَدُن|لدن", "قَبْل|قبل", "بَعْد|بعد", "فَوْق|فوق",
    "تَحْت|تحت", "خَلْف|خلف", "وَراء|وري", "أَمام|أمم", "حَوْل|حول", "دُون|دون", "خِلال|خلل",
    "قِبَل|قبل", "غَيْر|غير", "مِثْل|مثل", "كُلّ|كلل", "بَعْض|بعض", "أَحَد|أحد", "إِحْدَى|أحد",
    "أَكْثَر|كثر", "كِلا|كلو", "سُبْحان|سبح", "وَيْل|", "حَسْب|حسب", "أَيّ|أيي",
]

_LATIN_OR_DIGIT = re.compile(r"[A-Za-z0-9]")
_PERSON = re.compile(r"^[123][MF]?[SDP]$")


class Fail(Exception):
    pass


def read_tsv(path):
    with open(path, encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f, delimiter="\t", quoting=csv.QUOTE_NONE))


def load_data():
    """The words of the Quran as (surah, ayah, word, text, lemma key, main, segments),
    segments as (form, tags); and the lexicon's rows."""
    tags = json.loads((DATA / "tags.json").read_text(encoding="utf-8"))
    lexicon = json.loads((DATA / "lexicon.json").read_text(encoding="utf-8"))
    roots = lexicon["roots"]
    lemmas = []
    for r in lexicon["lemmas"]:
        # As _Lexicon.fromJson in lib/core/quran_repo.dart makes Lemma.key.
        is_verb = r[3] == "V"
        corpus_word = r[10] if len(r) > 10 and r[10] != "" else r[0]
        corpus_root = r[11] if not is_verb and len(r) > 10 else r[1]
        key = f"{corpus_word}|{roots[corpus_root] if corpus_root >= 0 else ''}"
        lemmas.append({"key": key, "root": r[1], "pos": r[3], "kind": r[4]})
    words = []
    for path in sorted((DATA / "surah").glob("*.json")):
        surah = json.loads(path.read_text(encoding="utf-8"))
        for a, ayah in enumerate(surah["ayahs"], 1):
            for w, raw in enumerate(ayah["w"], 1):
                lemma = raw[3]
                key = lemmas[lemma]["key"] if lemma >= 0 else ""
                segments = [(s[0], tags[s[1]]) for s in raw[5]]
                words.append((surah["n"], a, w, raw[0], key, raw[4], segments))
    return words, lemmas


def function_lemmas(lemmas):
    return {
        l["key"]
        for l in lemmas
        if l["root"] < 0
        and l["kind"] != "PN"
        and (l["pos"] == "P" or l["kind"] in FUNCTION_KINDS or l["key"] in QUESTION_LEMMAS)
    }


def is_particle_or_pronoun(word, index, function):
    """Whether piece [index] of [word] gets a note: a harf, anything joined to a
    word, a pronoun, pointing, connecting, question or condition word, and the
    main piece of a rootless particle-like dictionary word."""
    tags = word[6][index][1].split("|")
    if tags[0] == "P" or "PREF" in tags or "SUFF" in tags:
        return True
    if tags[0] == "N" and set(tags) & NOUN_FUNCTION_TAGS:
        return True
    return index == word[5] and word[4] in function


def attachment(word, index):
    tags = word[6][index][1].split("|")
    if "PREF" in tags:
        return 0
    if "SUFF" in tags:
        return 1
    return 2 if len(word[6]) == 1 else 3


def row_key(word, index):
    form, tags = word[6][index]
    return (form, tags, word[4] if index == word[5] else "", attachment(word, index))


def pronoun_role(word, index, kind_code, place_hosts):
    """The role of the pronoun piece [index], as lib/core/piece_notes.dart finds it;
    only to check the roles column."""
    segments = word[6]
    tags = segments[index][1].split("|")
    if kind_code.startswith("PIYYA"):
        return "object"
    if "SUFF" not in tags:
        before = segments[index - 1][1].split("|") if index > 0 else []
        return "after-harf" if before[:2] == ["P", "P"] else "alone"
    host = index - 1
    while host > 0 and "SUFF" in segments[host][1].split("|"):
        host -= 1
    host_tags = segments[host][1].split("|") if host >= 0 else None
    if host_tags is None:
        return "alone"
    if host_tags[0] == "V":
        return "subject" if is_subject(segments, index, host) else "object"
    if host_tags[0] == "P":
        return "after-harf" if host_tags[1] == "P" else "after-inna"
    if (host == word[5] and word[4] in place_hosts) or "LOC" in host_tags or "NV" in host_tags:
        return "place-noun"
    return "possessive"


_SUBJECT_FORMS = {
    "ت", "نا", "وا", "و", "ون", "ا", "ان", "ن", "تم", "تن", "تما", "ين", "ي", "ى", "تمو", "تا", "ءو",
}
_MARKS = re.compile("[\u064b-\u065f\u0670\u06d6-\u06ed\u0640\u08d3-\u08ff]")
_PGN = re.compile(r"^([123])?([MF])?([SDP])?$")


def pgn(tags):
    parts = tags.split("|")
    for t in parts[1:]:
        if not t or (t == "P" and parts[0] == "P"):
            continue
        m = _PGN.match(t)
        if m:
            return (int(m.group(1) or 0), m.group(2) or "", m.group(3) or "")
    return None


def is_subject(segments, index, host):
    """segmentLabelParts of lib/core/grammar.dart: subject or object pronoun."""
    verb, pron = pgn(segments[host][1]), pgn(segments[index][1])
    same = (
        verb is not None
        and pron is not None
        and verb[0] == pron[0]
        and verb[2] == pron[2]
        and (verb[1] == pron[1] or not pron[1] or not verb[1])
    )
    third_singular = verb is not None and verb[0] == 3 and verb[2] == "S"
    return (
        index == host + 1
        and same
        and not third_singular
        and _MARKS.sub("", segments[index][0]) in _SUBJECT_FORMS
    )


def check_text(where, column, value, errors):
    if column in RAW or column in ("row", "packed", "piece_index", "places", "place"):
        return
    if unicodedata.normalize("NFC", value) != value:
        errors.append(f"{where}: {column} is not NFC: {value}")
    if column.endswith("_bn"):
        text = value
        if column == "by_role_bn":
            text = "; ".join(part.split("=", 1)[-1] for part in value.split("; "))
        if _LATIN_OR_DIGIT.search(text):
            errors.append(f"{where}: {column} has a Latin letter or an ASCII digit: {value}")


def build():
    errors = []

    def need(ok, message):
        if not ok:
            errors.append(message)
        return ok

    rows = read_tsv(SOURCES / "meanings.tsv")
    places = read_tsv(SOURCES / "places.tsv")
    words, lemmas = load_data()
    lemma_keys = {l["key"] for l in lemmas}
    function = function_lemmas(lemmas)
    by_packed = {w[0] * 1000000 + w[1] * 1000 + w[2]: w for w in words}

    for n, r in enumerate(rows, 2):
        for column, value in r.items():
            check_text(f"meanings.tsv line {n}", column, value or "", errors)
    for n, p in enumerate(places, 2):
        for column, value in p.items():
            check_text(f"places.tsv line {n}", column, value or "", errors)

    # -- one set of texts per kind code
    kinds = {}

    def kind_of(where, fields):
        code = fields["kind_code"]
        texts = tuple(fields[f] for f in KIND_FIELDS)
        if not need(code and all(texts[:4]), f"{where}: a kind field is empty"):
            return code
        if code in kinds:
            need(kinds[code] == texts, f"{where}: kind {code} has other texts than before")
        else:
            kinds[code] = texts
        return code

    # -- rows
    piece_rows, dictionary_rows = [], []
    for n, r in enumerate(rows, 2):
        where = f"meanings.tsv line {n} (row {r['row']})"
        if not need(r["show"] in SHOWS, f"{where}: show is {r['show']!r}"):
            continue
        need(r["meaning_en"] and r["meaning_bn"], f"{where}: a meaning is empty")
        r["_kind"] = kind_of(where, r)
        if r["row_type"] == "dictionary word":
            need(r["lemma_key"] in lemma_keys, f"{where}: no dictionary word {r['lemma_key']}")
            dictionary_rows.append(r)
        elif need(r["row_type"] == "piece", f"{where}: row_type is {r['row_type']!r}"):
            if need(r["attachment"] in ATTACHMENTS, f"{where}: attachment {r['attachment']!r}"):
                piece_rows.append(r)
    keys = {}
    for r in piece_rows:
        key = (r["piece_stored"], r["tags"], r["lemma_key"], ATTACHMENTS.index(r["attachment"]))
        need(key not in keys, f"row {r['row']}: the same key as row {keys.get(key, {}).get('row')}")
        keys[key] = r
    by_row = {r["row"]: r for r in rows}
    dictionary_keys = [r["lemma_key"] for r in dictionary_rows]
    need(len(set(dictionary_keys)) == len(dictionary_keys), "a dictionary word has two rows")

    # -- every particle and pronoun piece has a row, and only those
    found = collections.defaultdict(list)
    for w in words:
        for i in range(len(w[6])):
            key = row_key(w, i)
            if is_particle_or_pronoun(w, i, function):
                if need(key in keys, f"{w[0]}:{w[1]}:{w[2]} piece {i} {key}: no row"):
                    found[key].append((w, i))
            else:
                need(key not in keys, f"{w[0]}:{w[1]}:{w[2]} piece {i}: a row, but no particle")
    for key, r in keys.items():
        need(len(found[key]) == int(r["places"]),
             f"row {r['row']}: {len(found[key])} places, the table says {r['places']}")

    # -- pronouns: wording and kind by role
    place_hosts = [k for k in PLACE_HOSTS if k in lemma_keys]
    for r in piece_rows:
        r["_roles"] = []
        if not r["roles"]:
            continue
        counts = {}
        for part in r["roles"].split("; "):
            name, count = part.rsplit(" ", 1)
            counts[name] = int(count)
        en = dict(part.split("=", 1) for part in r["by_role_en"].split("; "))
        bn = dict(part.split("=", 1) for part in r["by_role_bn"].split("; "))
        where = f"row {r['row']}"
        if not need(list(counts) == list(en) == list(bn) and set(counts) <= set(ROLES),
                    f"{where}: roles, by_role_en and by_role_bn do not agree"):
            continue
        found_roles = collections.Counter(
            pronoun_role(w, i, r["kind_code"], set(place_hosts))
            for w, i in found[(r["piece_stored"], r["tags"], r["lemma_key"],
                               ATTACHMENTS.index(r["attachment"]))])
        need(found_roles == collections.Counter(counts),
             f"{where}: roles {dict(found_roles)} in the data, {counts} in the table")
        for name in counts:
            code = role_kind(r["kind_code"], name)
            need(code in kinds or code == r["kind_code"], f"{where}: no row has kind {code}")
            r["_roles"].append((name, (r["show"], en[name], bn[name]), code))

    # -- places
    seen = set()
    place_lines = []
    wording_lines = collections.Counter()
    for n, p in enumerate(places, 2):
        where = f"places.tsv line {n} ({p['place']})"
        r = by_row.get(p["row"])
        if not need(r is not None and r["row_type"] == "piece", f"{where}: no piece row {p['row']}"):
            continue
        packed, index = int(p["packed"]), int(p["piece_index"])
        w = by_packed.get(packed)
        if not need(w is not None and 0 <= index < len(w[6]), f"{where}: no such piece"):
            continue
        need(f"{w[0]}:{w[1]}:{w[2]}" == p["place"], f"{where}: packed is {packed}")
        need(w[6][index] == (p["piece_stored"], p["tags"]),
             f"{where}: the piece there is {w[6][index]}, not {p['piece_stored']} {p['tags']}")
        need(row_key(w, index) == (r["piece_stored"], r["tags"], r["lemma_key"],
                                   ATTACHMENTS.index(r["attachment"])),
             f"{where}: the piece there is not of row {p['row']}")
        need((packed, index) not in seen, f"{where}: a second line for this piece")
        seen.add((packed, index))
        wording = [p[f] for f in WORDING_FIELDS]
        kind = [p[f] for f in ["kind_code"] + KIND_FIELDS]
        need(all(wording) or not any(wording), f"{where}: show and meanings only half filled")
        need(all(kind[:5]) or not any(kind), f"{where}: the kind fields only half filled")
        need(any(wording) or any(kind), f"{where}: nothing in it")
        if any(wording):
            need(p["show"] in SHOWS, f"{where}: show is {p['show']!r}")
            wording_lines[p["row"]] += 1
        place_lines.append((packed, index, tuple(wording) if all(wording) else None,
                            kind_of(where, p) if any(kind) else None))
    for r in piece_rows:
        need(wording_lines[r["row"]] == int(r["places_with_other_wording"] or 0),
             f"row {r['row']}: {wording_lines[r['row']]} place lines with a wording, the "
             f"table says {r['places_with_other_wording']}")

    if errors:
        raise Fail("\n".join(errors[:40]) + (f"\n… and {len(errors) - 40} more" if len(errors) > 40 else ""))

    # -- the asset
    texts, text_ids = [], {}

    def text(value):
        if value not in text_ids:
            text_ids[value] = len(texts)
            texts.append(value)
        return text_ids[value]

    kind_codes = sorted(kinds)
    kind_ids = {code: i for i, code in enumerate(kind_codes)}
    kind_list = [[code, *(text(t) for t in kinds[code])] for code in kind_codes]
    wordings, wording_ids = [], {}

    def wording(show, en, bn):
        key = (SHOWS.index(show), text(en), text(bn))
        if key not in wording_ids:
            wording_ids[key] = len(wordings)
            wordings.append(list(key))
        return wording_ids[key]

    tag_list = sorted({r["tags"] for r in piece_rows})
    tag_ids = {t: i for i, t in enumerate(tag_list)}
    out_rows = []
    for r in piece_rows:
        row = [r["piece_stored"], tag_ids[r["tags"]], r["lemma_key"],
               ATTACHMENTS.index(r["attachment"]), kind_ids[r["_kind"]],
               wording(r["show"], r["meaning_en"], r["meaning_bn"])]
        if r["_roles"]:
            row.append([x for name, (show, en, bn), code in r["_roles"]
                        for x in (ROLES.index(name), wording(show, en, bn), kind_ids[code])])
        out_rows.append(row)
    out_dictionary = [[r["lemma_key"], kind_ids[r["_kind"]],
                       wording(r["show"], r["meaning_en"], r["meaning_bn"])]
                      for r in dictionary_rows]
    out_places, last = [], 0
    for packed, index, words_, kind in sorted(place_lines, key=lambda x: x[:2]):
        out_places += [packed - last, index, wording(*words_) if words_ else -1,
                       kind_ids[kind] if kind else -1]
        last = packed
    asset = {
        "texts": texts,
        "kinds": kind_list,
        "wordings": wordings,
        "tags": tag_list,
        "roles": ROLES,
        "rows": out_rows,
        "dictionary": out_dictionary,
        "placeHosts": place_hosts,
        "places": out_places,
    }
    data = json.dumps(asset, ensure_ascii=False, separators=(",", ":")) + "\n"
    by_kind = collections.Counter()
    for key, r in keys.items():
        by_kind[r["kind_code"]] += len(found[key])
    summary = (f"{len(piece_rows)} piece rows, {len(dictionary_rows)} dictionary rows, "
               f"{len(place_lines)} place lines, {sum(by_kind.values())} pieces with a note, "
               f"{len(kinds)} kinds, {len(texts)} texts")
    return data.encode("utf-8"), summary


def role_kind(code, role):
    """The kind of a pronoun by its role (pieces-meanings.md, section 5)."""
    if code.startswith("PIYYA"):
        return code
    return {"subject": "PSUBJ", "alone": "PALONE"}.get(role, "PATT")


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--check", action="store_true",
                        help="write nothing; fail if the asset is not what it would write")
    args = parser.parse_args()
    try:
        data, summary = build()
    except Fail as e:
        print(e, file=sys.stderr)
        return 1
    if args.check:
        if not OUT.exists() or OUT.read_bytes() != data:
            print(f"{OUT.relative_to(ROOT)} is not what the tables give: run tool/build_pieces.py",
                  file=sys.stderr)
            return 1
        print(f"{OUT.relative_to(ROOT)} is up to date: {summary}")
        return 0
    OUT.write_bytes(data)
    print(f"wrote {OUT.relative_to(ROOT)}, {len(data):,} bytes: {summary}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
