#!/usr/bin/env python3
"""Download the Bangla texts used to build the app's Bangla assets.

Everything is cached under tool/.cache/bn/ so the script can be re-run safely.

  python3 tool/fetch_bangla.py

Sources
  - api.quran.com (v4), language bn: the word-by-word Bangla gloss of every
    word, and the chapter list with its Bangla names. Same terms as the English
    glosses that fetch_quran.py takes from there.
  - quranenc.com (v1): the Bangla translation of the Rowwad Translation Center
    (key bengali_rwwad), ayah by ayah, with its footnotes apart. It is the
    Bangla translation that QuranEnc lists, and may be passed on unchanged with
    its source and version named. The entry of QuranEnc's list that was
    downloaded, with the version, is kept in tool/.cache/bn/translation.json.
"""
import json
import pathlib
import time
import urllib.request

CACHE = pathlib.Path(__file__).parent / ".cache"
OUT = CACHE / "bn"
API = "https://api.quran.com/api/v4"
ENC = "https://quranenc.com/api/v1"
TRANSLATION = "bengali_rwwad"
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


def fetch_words(number: int, verses_count: int, out: pathlib.Path) -> None:
    """The glosses of one chapter: for every ayah the list of its words, each
    [position, kind, gloss, language]. The kind is "word" or "end" (the ayah number)."""
    verses, page = [], 1
    while True:
        url = (
            f"{API}/verses/by_chapter/{number}?words=true&language=bn"
            f"&word_translation_language=bn&word_fields=text_uthmani"
            f"&per_page=50&page={page}"
        )
        data = json.loads(get(url))
        for verse in data["verses"]:
            words = []
            for word in verse["words"]:
                gloss = word["translation"]
                # A few come back in English, where there is no Bangla: the language is kept.
                words.append([
                    word["position"], word["char_type_name"], gloss["text"],
                    gloss["language_name"],
                ])
            verses.append({"key": verse["verse_key"], "words": words})
        if not data["pagination"]["next_page"]:
            break
        page += 1
        time.sleep(0.15)
    assert len(verses) == verses_count, (number, len(verses))
    out.write_text(json.dumps(verses, ensure_ascii=False), encoding="utf-8")


def fetch_translation(number: int, verses_count: int, out: pathlib.Path) -> None:
    data = json.loads(get(f"{ENC}/translation/sura/{TRANSLATION}/{number}"))["result"]
    assert [int(a["aya"]) for a in data] == list(range(1, verses_count + 1)), number
    out.write_text(
        json.dumps(
            [{"aya": int(a["aya"]), "translation": a["translation"], "footnotes": a["footnotes"]}
             for a in data],
            ensure_ascii=False,
        ),
        encoding="utf-8",
    )


def main() -> None:
    (OUT / "words").mkdir(parents=True, exist_ok=True)
    (OUT / "translation").mkdir(exist_ok=True)

    names = OUT / "chapters.json"
    if not names.exists():
        names.write_bytes(get(f"{API}/chapters?language=bn"))
    version = OUT / "translation.json"
    if not version.exists():
        listed = json.loads(get(f"{ENC}/translations/list"))["translations"]
        (entry,) = [t for t in listed if t["key"] == TRANSLATION]
        version.write_text(json.dumps(entry, ensure_ascii=False), encoding="utf-8")

    chapters = json.loads((CACHE / "chapters.json").read_text())["chapters"]
    for ch in chapters:
        n, count = ch["id"], ch["verses_count"]
        words = OUT / "words" / f"{n:03d}.json"
        if not words.exists():
            fetch_words(n, count, words)
            time.sleep(0.15)
        translation = OUT / "translation" / f"{n:03d}.json"
        if not translation.exists():
            fetch_translation(n, count, translation)
            time.sleep(0.15)
        print(f"chapter {n}: {count} verses", flush=True)


if __name__ == "__main__":
    main()
