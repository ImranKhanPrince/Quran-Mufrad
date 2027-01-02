#!/usr/bin/env python3
"""Writes the Bangla of the app's data, assets/data/bn.

  python3 tool/build_bn.py [--allow-missing]

Reads the built English assets, which it never writes, and
  tool/.cache/bn       the gloss under every word and the translation of every
                       ayah (tool/fetch_bangla.py)
  tool/bn/meanings.tsv the meaning of every dictionary word
                       (tool/bn/assemble_meanings.py)
  tool/bn/surahs.tsv   the names of the surahs
  tool/bn/gloss_fixes.tsv
                       the few glosses of a place that the source has empty or
                       plainly wrong
so run it after tool/build_assets.py. Everything is stored by position, beside
the English file of the same name:

  bn/lexicon.json   {"glosses": [meaning by Lemma.id],
                     "surahs": [[name, meaning, other names...] by number]}
  bn/surah/NNN.json {"n": 2, "ayahs": [{"t": translation, "g": [gloss per word]}]}
  bn/first.json     [gloss of every row of `words` in first.json]
  bn/search.json    {"words": ["বই=203 লেখা=9" by Lemma.id], "skip": [[word]]}
                    `skip`: see LEVELS in tool/bn/search_words.py

It stops when a word has no Bangla meaning or one that was made for another
English meaning than the word has now. With --allow-missing the English stands
in for what is missing. All text is NFC.
"""
import argparse
import collections
import json
import pathlib
import re
import sys
import unicodedata

ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tool" / "bn"))

import search_words  # noqa: E402
from dump_meanings import CACHE, DATA, keys, load  # noqa: E402

OUT = DATA / "bn"
SOURCES = ROOT / "tool" / "bn"

_SPACES = re.compile(r"\s+")
# The signs of a quotation that goes on over the next words. On one word they
# only look like a mistake.
_QUOTE = re.compile("''|\"")
_BANGLA = re.compile("[\u0985-\u09b9]")
_FOOTNOTE = re.compile(r"\[[০-৯]+\]")
# ':' typed for the letter ঃ: অত:পর.
_COLON = re.compile("(?<=[\u0980-\u09ff]):(?=[\u0980-\u09ff])")
# Slips of the source in punctuation, each at one place or two.
_SLIPS = (("হ:তে", "হ'তে"), ("মু`মিন", "মু’মিন"), (")_", ")"), ("\u200d", ""))

def clean_gloss(text):
    text = unicodedata.normalize("NFC", text)
    for wrong, right in _SLIPS:
        text = text.replace(wrong, right)
    text = _SPACES.sub(" ", _QUOTE.sub("", _COLON.sub("ঃ", text))).strip()
    # A full stop of another script at the end: "সম্মানিত."
    return text if text.endswith("..") else text.removesuffix(".")


def clean_translation(text):
    """Without the marks of the footnotes, which the app does not have."""
    return _FOOTNOTE.sub("", unicodedata.normalize("NFC", text)).strip()


def dump(name, value):
    path = OUT / name
    path.parent.mkdir(parents=True, exist_ok=True)
    text = json.dumps(value, ensure_ascii=False, separators=(",", ":"))
    assert unicodedata.is_normalized("NFC", text), name
    path.write_text(text, encoding="utf-8")
    return path.stat().st_size


def table(name):
    """The rows of a .tsv below its heading."""
    lines = (SOURCES / name).read_text(encoding="utf-8").splitlines()
    width = lines[0].count("\t")
    rows = [line.split("\t") for line in lines[1:]]
    assert all(len(row) == width + 1 for row in rows), f"{name}: a row with another number of cells"
    assert unicodedata.is_normalized("NFC", "".join(cell for row in rows for cell in row[-2:])), name
    return rows


def read_meanings(lexicon, allow_missing):
    """The Bangla meaning of every dictionary word, by its id."""
    wanted = {key: row[6] for key, row in zip(keys(lexicon), lexicon["lemmas"])}
    rows = table("meanings.tsv")
    found = {key: (english, bangla.strip()) for key, _, english, bangla in rows}
    assert len(found) == len(rows), "meanings.tsv has a key twice"
    assert found.keys() <= wanted.keys(), f"not in the dictionary: {sorted(found.keys() - wanted.keys())}"
    stale = [key for key, (english, _) in found.items() if english != wanted[key]]
    assert not stale, f"the English meaning is another now, look at the Bangla again: {stale}"
    missing = [key for key in wanted if not found.get(key, ("", ""))[1]]
    if missing and not allow_missing:
        sys.exit(f"{len(missing)} words have no Bangla meaning, the first: {missing[:5]}\n"
                 "--allow-missing takes the English for them")
    return [found[key][1] if key in found and found[key][1] else english
            for key, english in wanted.items()], len(missing)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    ap.add_argument("--allow-missing", action="store_true")
    args = ap.parse_args()

    lexicon, first, occ = (load(DATA / f"{n}.json") for n in ("lexicon", "first", "occ"))
    surahs = load(DATA / "meta.json")["surahs"]
    meanings, missing = read_meanings(lexicon, args.allow_missing)

    names = table("surahs.tsv")
    assert [int(row[0]) for row in names] == [row[0] for row in surahs]
    assert all(_BANGLA.search(cell) for row in names for cell in row[1:3])
    size = dump("lexicon.json", {
        "glosses": meanings,
        "surahs": [[name, meaning, *(n for n in also.split(", ") if n)]
                   for _, name, meaning, also in names],
    })

    fixes = {place: (was, gloss) for place, _, _, was, gloss in table("gloss_fixes.tsv")}
    fixed = len(fixes)
    glosses = {}  # by packed place
    ayahs = marks = 0
    for number, *_, in surahs:
        english = load(DATA / "surah" / f"{number:03d}.json")["ayahs"]
        words = load(CACHE / "words" / f"{number:03d}.json")
        translation = load(CACHE / "translation" / f"{number:03d}.json")
        assert len(words) == len(translation) == len(english), number
        out = []
        for a, (here, verse, told) in enumerate(zip(english, words, translation), 1):
            assert verse["key"] == f"{number}:{a}" and told["aya"] == a
            said = [gloss for _, kind, gloss, _ in verse["words"] if kind == "word"]
            for w, text in enumerate(said, 1):
                place = f"{number}:{a}:{w}"
                if place in fixes:
                    was, said[w - 1] = fixes.pop(place)
                    assert unicodedata.normalize("NFC", text) == was, f"{place} is {text} now"
            said = [clean_gloss(gloss) for gloss in said]
            assert len(said) == len(here["w"]), f"{number}:{a}: {len(said)} glosses, {len(here['w'])} words"
            assert all(_BANGLA.search(g) for g in said), f"{number}:{a}"
            text = clean_translation(told["translation"])
            assert _BANGLA.search(text) and "[" not in text, f"{number}:{a}"
            marks += len(_FOOTNOTE.findall(told["translation"]))
            for w, gloss in enumerate(said, 1):
                glosses[number * 1000000 + a * 1000 + w] = gloss
            out.append({"t": text, "g": said})
        size += dump(f"surah/{number:03d}.json", {"n": number, "ayahs": out})
        ayahs += len(out)

    assert not fixes, f"no such places: {list(fixes)}"

    size += dump("first.json", [glosses[row[0]] for row in first["words"]])

    entries = []
    for row, meaning, places in zip(lexicon["lemmas"], meanings, occ):
        outside, inside = collections.Counter(), collections.Counter()
        for place in places:
            said, explained = search_words.gloss_words(glosses[place])
            outside.update(said)
            inside.update(explained)
        # An explanation counts where it is given again and again.
        for word, n in inside.items():
            if n > 1 and n * 4 >= len(places):
                outside[word] += n
        entries.append((outside, len(places), meaning))
    told = search_words.telling_words(entries)
    size += dump("search.json", {
        "words": [search_words.field(counts) for counts in told],
        "skip": [sorted(level) for level in search_words.LEVELS],
    })

    print(f"{len(surahs)} surahs, {ayahs} ayahs, {len(glosses)} words, {marks} footnote marks taken out")
    print(f"{fixed} glosses put right by hand")
    print(f"{len(meanings)} dictionary meanings, {missing} of them still English")
    print(f"{len(first['words'])} first places, {sum(len(c) for c in told)} words to search")
    print(f"{size} bytes in {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
