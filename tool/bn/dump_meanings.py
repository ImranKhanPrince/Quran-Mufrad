#!/usr/bin/env python3
"""What a translator needs to write the Bangla dictionary meaning of every word.

  python3 tool/bn/dump_meanings.py OUT_DIR [--batch 160]

Writes OUT_DIR/in-NN.jsonl, one line for each dictionary word, the words of one
root together (so that they are translated side by side), words without a root
first. A line has: the key under which the word is saved, the word as shown,
root, kind, verb family, its imperfect if a verb, the number of places, the
English meaning to translate, the most frequent English and Bangla glosses of
its places with their counts, and example places.

Reads the built assets and tool/.cache/bn (fetch_bangla.py). Changes nothing.
"""
import argparse
import collections
import json
import pathlib
import unicodedata

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
DATA = ROOT / "assets" / "data"
CACHE = ROOT / "tool" / ".cache" / "bn"


def load(path):
    return json.loads(path.read_text(encoding="utf-8"))


def keys(lexicon):
    """`Lemma.key` of every row, as lib/core/quran_repo.dart makes it."""
    roots = lexicon["roots"]
    out = []
    for row in lexicon["lemmas"]:
        word = row[10] if len(row) > 10 and row[10] else row[0]
        root = row[11] if row[3] != "V" and len(row) > 11 else row[1]
        out.append(f"{word}|{roots[root] if root >= 0 else ''}")
    return out


def bangla_glosses():
    """The Bangla gloss of every place, by packed place."""
    out = {}
    for n in range(1, 115):
        for verse in load(CACHE / "words" / f"{n:03d}.json"):
            s, a = map(int, verse["key"].split(":"))
            words = [w for w in verse["words"] if w[1] == "word"]
            for i, word in enumerate(words, 1):
                out[s * 1000000 + a * 1000 + i] = unicodedata.normalize("NFC", word[2].strip())
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--batch", type=int, default=160)
    args = ap.parse_args()

    lexicon, occ = load(DATA / "lexicon.json"), load(DATA / "occ.json")
    surahs = {n: load(DATA / "surah" / f"{n:03d}.json")["ayahs"] for n in range(1, 115)}
    bangla = bangla_glosses()
    assert len(bangla) == sum(len(a["w"]) for s in surahs.values() for a in s)
    roots = lexicon["roots"]

    lines = []
    for i, (row, key) in enumerate(zip(lexicon["lemmas"], keys(lexicon))):
        english, said, pairs = collections.Counter(), collections.Counter(), {}
        for place in occ[i]:
            s, a, w = place // 1000000, place // 1000 % 1000, place % 1000
            here = surahs[s][a - 1]["w"][w - 1]
            english[here[1].strip()] += 1
            said[bangla[place]] += 1
            pairs.setdefault(here[1].strip(), [f"{s}:{a}:{w}", here[0], here[1].strip(), bangla[place]])
        examples = [pairs[gloss] for gloss, _ in english.most_common(4)]
        line = {
            "key": key, "ar": row[0], "root": roots[row[1]] if row[1] >= 0 else "",
            "pos": row[3], "kind": row[4], "family": row[2], "places": row[5], "en": row[6],
        }
        if row[3] == "V" and row[7]:
            line["imperfect"] = row[7]
        line["en_places"] = english.most_common(6)
        line["bn_places"] = said.most_common(8)
        line["examples"] = examples
        lines.append((line["root"], i, line))

    lines.sort(key=lambda t: (t[0] != "", t[0], t[1]))
    out = pathlib.Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    # A root is never cut in two.
    batches, batch = [], []
    for n, (root, _, line) in enumerate(lines):
        if len(batch) >= args.batch and (not root or root != lines[n - 1][0]):
            batches.append(batch)
            batch = []
        batch.append(line)
    batches.append(batch)
    for n, batch in enumerate(batches, 1):
        (out / f"in-{n:02d}.jsonl").write_text(
            "".join(json.dumps(l, ensure_ascii=False, separators=(",", ":")) + "\n" for l in batch),
            encoding="utf-8")
    print(f"{len(lines)} words in {len(batches)} files, {min(map(len, batches))} to {max(map(len, batches))} each")


if __name__ == "__main__":
    main()
