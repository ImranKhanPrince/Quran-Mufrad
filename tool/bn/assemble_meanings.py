#!/usr/bin/env python3
"""Builds tool/bn/meanings.tsv, the Bangla meaning of every dictionary word.

  python3 tool/bn/assemble_meanings.py BATCH_DIR [--decided FILE]...

BATCH_DIR holds the files of the translators, one line per word, tab separated:
the key of the word first, and its Bangla meaning
  in final-NN.tsv (checked): last column
  in out-NN.tsv (not checked yet): second column; a remark may follow
beside the in-NN.jsonl that tool/bn/dump_meanings.py wrote. final-NN wins over
out-NN. Says which batches are missing or not checked, and which words have no
meaning. Those are left out of the table, and tool/build_bn.py then needs
--allow-missing.

FILE holds what was decided afterwards about single words: a table with a
heading, of which the columns "key" and "bangla_final" (or "bangla") are read,
and the English it was written for, "english_final" (or "english"), if it has
one. They win over the batches, and a later FILE over an earlier one.

A meaning made for another English meaning than the word has now is left out
too, and named: that of a batch, whose in-NN.jsonl says the English it was
asked for, or of a FILE.

The table has one line per word, sorted by root like the batches: key, Arabic,
English, Bangla. The first three are only there to read it by, and for
build_bn.py to notice an English meaning that was changed afterwards.
"""
import argparse
import collections
import json
import pathlib
import re
import unicodedata

from dump_meanings import DATA, keys, load

OUT = pathlib.Path(__file__).resolve().parent / "meanings.tsv"
HEAD = "key\tarabic\tenglish\tbangla"

# What a meaning may hold besides Bangla letters: “ঝড়ের গতি, বাতাস (ঠান্ডা)”.
_MEANING = re.compile("[\u0980-\u09ff\u200c ,;:()/’“”‘\u0964-]+")


def read_batch(folder, number):
    """(meaning by key, whether it was checked), or None."""
    for name, column in ((f"final-{number}.tsv", -1), (f"out-{number}.tsv", 1)):
        path = folder / name
        if not path.exists():
            continue
        out = {}
        for line in path.read_text(encoding="utf-8").splitlines():
            if not line.strip():
                continue
            cells = line.split("\t")
            assert len(cells) > 1, f"{name}: no meaning in {line!r}"
            assert cells[0] not in out, f"{name}: {cells[0]} twice"
            out[cells[0]] = " ".join(unicodedata.normalize("NFC", cells[column]).split())
        return out, column == -1
    return None


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    ap.add_argument("batches", type=pathlib.Path)
    ap.add_argument("--decided", type=pathlib.Path, action="append", default=[])
    args = ap.parse_args()

    lexicon = load(DATA / "lexicon.json")
    rows = dict(zip(keys(lexicon), lexicon["lemmas"]))
    meanings, unchecked, missing = {}, [], []
    asked_for = {}  # the English each meaning was made for
    numbers = sorted(p.stem[3:] for p in args.batches.glob("in-*.jsonl"))
    assert numbers, f"no in-NN.jsonl in {args.batches}"
    for number in numbers:
        asked = {row["key"]: row["en"] for row in map(json.loads, (
            args.batches / f"in-{number}.jsonl").read_text(encoding="utf-8").splitlines())}
        batch = read_batch(args.batches, number)
        if batch is None:
            missing.append(number)
            continue
        found, checked = batch
        if not checked:
            unchecked.append(number)
        assert set(found) <= set(asked), f"batch {number}: not asked for {set(found) - set(asked)}"
        assert not meanings.keys() & found.keys()
        meanings.update(found)
        asked_for.update((key, asked[key]) for key in found)
    changed = collections.Counter()
    for path in args.decided:
        head, *lines = path.read_text(encoding="utf-8").splitlines()
        head = head.split("\t")
        column = "bangla_final" if "bangla_final" in head else "bangla"
        english = next((c for c in ("english_final", "english") if c in head), None)
        for line in lines:
            row = dict(zip(head, line.split("\t")))
            meaning = " ".join(unicodedata.normalize("NFC", row[column]).split())
            assert meaning, f"{path.name}: no meaning for {row['key']}"
            changed[path.name] += meanings.get(row["key"]) != meaning
            meanings[row["key"]] = meaning
            asked_for[row["key"]] = row[english] if english else None
    unknown = meanings.keys() - rows.keys()
    assert not unknown, f"not in the dictionary: {sorted(unknown)}"
    stale = sorted(k for k, m in meanings.items()
                   if asked_for.get(k) is not None and asked_for[k] != rows[k][6])
    for key in stale:
        del meanings[key]

    empty = [k for k, m in meanings.items() if not m]
    odd = [(k, m) for k, m in meanings.items() if m and not _MEANING.fullmatch(m)]
    for key in empty:
        del meanings[key]
    roots = lexicon["roots"]
    order = {k: (r[1] >= 0, roots[r[1]] if r[1] >= 0 else "", i) for i, (k, r) in enumerate(rows.items())}
    lines = [HEAD]
    for key in sorted(meanings, key=order.get):
        cells = [key, rows[key][0], rows[key][6], meanings[key]]
        assert not any("\t" in c or "\n" in c for c in cells), key
        lines.append("\t".join(cells))
    OUT.write_text("\n".join(lines) + "\n", encoding="utf-8")

    print(f"{len(meanings)} of {len(rows)} words have a meaning, from {len(numbers)} batches")
    print("batches not checked yet:", " ".join(unchecked) or "none")
    print("batches missing:", " ".join(missing) or "none")
    for path in args.decided:
        print(changed[path.name], "changed by", path.name)
    if stale:
        print(len(stale), "made for another English meaning, left out:")
        for key in stale:
            print(f"  {key}: {asked_for[key]!r}, now {rows[key][6]!r}")
    if empty:
        print(len(empty), "empty:", " ".join(empty[:20]))
    for key, meaning in odd:
        print("look at:", key, meaning)


if __name__ == "__main__":
    main()
