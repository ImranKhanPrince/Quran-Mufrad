#!/usr/bin/env python3
"""Download the raw Quran data used to build the app's assets.

Everything is cached under tool/.cache/ so the script can be re-run safely.

  python3 tool/fetch_quran.py

Sources
  - api.quran.com (v4): word text (Uthmani, and the spelling of the King Fahd
    Complex for its own font, text_qpc_hafs), word-by-word English gloss,
    transliteration, verse translation (Saheeh International, resource 20).
  - github.com/mustafa0x/quran-morphology: a corrected fork of the
    Quranic Arabic Corpus morphology v0.4 (corpus.quran.com), GPL.
  - kaikki.org: English Wiktionary's Arabic verbs, extracted by wiktextract.
    CC BY-SA 4.0 and GFDL (en.wiktionary.org/wiki/Wiktionary:Copyrights). Used
    by verb_citation.py for the vowelled perfect of each verb. The file is
    about 630 MB, so only the headword lines are kept.
  - github.com/linuxscout/qutrub: table of three-letter verbs with their
    vowels, GPL. The second witness for the vowels of form I.
"""
import json
import pathlib
import time
import urllib.request

CACHE = pathlib.Path(__file__).parent / ".cache"
API = "https://api.quran.com/api/v4"
MORPH_URL = (
    "https://raw.githubusercontent.com/mustafa0x/quran-morphology/"
    "master/quran-morphology.txt"
)
WIKTIONARY_URL = (
    "https://kaikki.org/dictionary/Arabic/pos-verb/"
    "kaikki.org-dictionary-Arabic-by-pos-verb.jsonl"
)
QUTRUB_URL = (
    "https://raw.githubusercontent.com/linuxscout/qutrub/"
    "master/libqutrub/triverbtable.py"
)
TRANSLATION_ID = 20  # Saheeh International
WORD_FIELDS = ("text_uthmani", "text_qpc_hafs")
UA = {"User-Agent": "generic-client"}


def get(url: str) -> bytes:
    last = None
    for attempt in range(5):
        try:
            req = urllib.request.Request(url, headers=UA)
            with urllib.request.urlopen(req, timeout=60) as r:
                return r.read()
        except Exception as e:  # network hiccup: wait and retry
            last = e
            time.sleep(2 + attempt * 3)
    raise RuntimeError(f"failed: {url}: {last}")


def fetch_wiktionary_verbs(out: pathlib.Path) -> None:
    """Streams the verb file and keeps one line per verb entry: the headword
    lines ("رَشَدَ • (rašada) I (non-past يَرْشُدُ …)"), the root when the entry
    names it, and the English senses."""
    kept = []
    req = urllib.request.Request(WIKTIONARY_URL, headers=UA)
    with urllib.request.urlopen(req, timeout=120) as r:
        expected, read = int(r.headers["Content-Length"]), 0
        for line in r:
            read += len(line)
            entry = json.loads(line)
            heads = [
                t["expansion"] for t in entry.get("head_templates", [])
                if t["name"] == "ar-verb"
            ]
            if not heads:
                continue  # an inflected form, not a dictionary entry
            roots = [
                t["args"].get("1", "") for t in entry.get("etymology_templates", [])
                if t["name"] in ("ar-root", "ar-rootbox")
            ]
            kept.append(json.dumps({
                "word": entry["word"], "heads": heads, "roots": roots,
                "senses": [g for s in entry.get("senses", []) for g in s.get("glosses", [])[:1]],
            }, ensure_ascii=False))
    assert read == expected, f"download cut short: {read} of {expected}"
    out.write_text("\n".join(kept) + "\n", encoding="utf-8")


def is_complete(chapter: pathlib.Path) -> bool:
    """Whether a cached chapter has every field that is asked for today."""
    return chapter.exists() and all(
        word.get(field)
        for verse in json.loads(chapter.read_text(encoding="utf-8"))
        for word in verse["words"]
        for field in WORD_FIELDS
    )


def fetch_chapter(number: int, verses_count: int, out: pathlib.Path) -> None:
    verses, page = [], 1
    while True:
        url = (
            f"{API}/verses/by_chapter/{number}?words=true"
            f"&word_fields={','.join(WORD_FIELDS)}&translations={TRANSLATION_ID}"
            f"&per_page=50&page={page}"
        )
        data = json.loads(get(url))
        verses.extend(data["verses"])
        if not data["pagination"]["next_page"]:
            break
        page += 1
        time.sleep(0.15)
    assert len(verses) == verses_count, (number, len(verses))
    out.write_text(json.dumps(verses, ensure_ascii=False), encoding="utf-8")


def main() -> None:
    CACHE.mkdir(exist_ok=True)
    (CACHE / "chapters").mkdir(exist_ok=True)

    morph = CACHE / "quran-morphology.txt"
    if not morph.exists():
        morph.write_bytes(get(MORPH_URL))

    wiktionary = CACHE / "wiktionary-arabic-verbs.jsonl"
    if not wiktionary.exists():
        fetch_wiktionary_verbs(wiktionary)
    qutrub = CACHE / "qutrub-triverbtable.txt"  # Python source, only ever parsed as text
    if not qutrub.exists():
        qutrub.write_bytes(get(QUTRUB_URL))

    chapters_file = CACHE / "chapters.json"
    if not chapters_file.exists():
        chapters_file.write_bytes(get(f"{API}/chapters"))
    chapters = json.loads(chapters_file.read_text())["chapters"]

    for ch in chapters:
        n = ch["id"]
        out = CACHE / "chapters" / f"{n:03d}.json"
        if is_complete(out):
            continue
        fetch_chapter(n, ch["verses_count"], out)
        print(f"chapter {n}: {ch['verses_count']} verses", flush=True)
        time.sleep(0.15)


if __name__ == "__main__":
    main()
