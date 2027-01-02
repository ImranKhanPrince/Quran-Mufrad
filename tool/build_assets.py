#!/usr/bin/env python3
"""Build the app's offline data bundle from the cache made by fetch_quran.py.

  python3 tool/build_assets.py

Writes
  assets/data/meta.json           surah list
  assets/data/lexicon.json        roots and dictionary words (lemmas)
  assets/data/tags.json           grammar tag table, which the surah files index
  assets/data/occ.json            where every dictionary word occurs
  assets/data/first.json          the first place of every dictionary word, and of
                                  the perfect, imperfect and command of every verb
  assets/data/search.json         what the dictionary search looks through
  assets/data/surah/NNN.json      words of each surah, ayah by ayah
  assets/data/madinah.json        the same words as the Madinah font needs them:
                                  every spelling once, and its number for each word
  assets/data/deep-words.json     words that need a higher line in Amiri

A dictionary word that the corpus lists twice is one entry here (twins.py).

Formats are positional arrays to keep the files small; lib/core/quran_repo.dart
is the reader and documents every field.
"""
import collections
import json
import pathlib
import re
import unicodedata

import case_checks
import deep_words
import meanings
import morphology
import names
import noun_family
import search_index
import spelling
import twins
import verb_citation

ROOT = pathlib.Path(__file__).parent.parent
CACHE = ROOT / "tool" / ".cache"
OUT = ROOT / "assets" / "data"

NOUN_KINDS = ["ACT_PCPL", "PASS_PCPL", "VN", "PN", "PRON", "DEM", "REL", "T", "LOC", "NV", "INL"]

# The corpus gives free-standing pronouns no dictionary form; use the usual one.
PRONOUNS = {
    "3MS": "هُوَ", "3FS": "هِيَ", "3MP": "هُمْ", "3FP": "هُنَّ", "3D": "هُمَا",
    "3MD": "هُمَا", "3FD": "هُمَا", "2MS": "أَنتَ", "2FS": "أَنتِ", "2MP": "أَنتُمْ",
    "2FP": "أَنتُنَّ", "2D": "أَنتُمَا", "2MD": "أَنتُمَا", "2FD": "أَنتُمَا",
    "1S": "أَنَا", "1P": "نَحْنُ",
}

# Which imperfect to show in the sarf row, best first: (person, mood).
IMPF_PREFERENCE = [
    ("3MS", "MOOD:IND"), ("3MS", "MOOD:SUBJ"), ("3FS", "MOOD:IND"),
    ("1P", "MOOD:IND"), ("2MS", "MOOD:IND"), ("1S", "MOOD:IND"),
]


def dump(path: pathlib.Path, obj) -> int:
    path.parent.mkdir(parents=True, exist_ok=True)
    data = json.dumps(obj, ensure_ascii=False, separators=(",", ":"))
    path.write_text(data, encoding="utf-8")
    return len(data.encode("utf-8"))


def clean_translation(text: str) -> str:
    text = re.sub(r"<sup[^>]*>.*?</sup>", "", text)
    text = re.sub(r"<[^>]+>", "", text)
    return re.sub(r"\s+", " ", text).strip()


def clean_gloss(text: str) -> str:
    return re.sub(r"\s+", " ", text or "").strip()


# Marks, signs and the tatweel: what the two texts write differently.
MARKS = re.compile("[\u064B-\u065F\u0670\u06D6-\u06ED\u0640\u200F\\s]")
LETTERS = str.maketrans({"ٱ": "ا", "أ": "ا", "إ": "ا", "آ": "ا", "ؤ": "و", "ئ": "ى", "ي": "ى",
                         "ء": None})
# افْتَرَاهُ, which the other text spells ٱفۡتَرَىٰهُ like the other places.
OTHER_LETTERS = {(11, 13, 3): ("افتراه", "افترىه")}


def letters(text: str) -> str:
    return MARKS.sub("", text).translate(LETTERS)


def madinah_word(place: tuple[int, int, int], word: dict) -> str:
    """The word in the spelling for the Madinah font. It must be the word that
    the rest of the app has at this place."""
    text = word["text_qpc_hafs"].strip()
    here, there = letters(word["text_uthmani"]), letters(text)
    assert there and (here == there or OTHER_LETTERS.get(place) == (here, there)), (
        f"the two texts differ at {place}: {word['text_uthmani']} and {text}")
    return text


def main() -> None:
    morph = morphology.read()
    case_checks.check(morph)

    roots: dict[str, int] = {}
    root_counts: list[int] = []
    lemmas: dict[tuple[str, int], int] = {}
    lem_info: list[dict] = []
    feat_table: dict[str, int] = {}
    occ: list[list[int]] = []
    written = names.Names()

    def feat_id(pos: str, feats: list[str]) -> int:
        kept = [f for f in feats if f and not f.startswith(("ROOT:", "LEM:"))]
        key = "|".join([pos] + kept)
        if key not in feat_table:
            feat_table[key] = len(feat_table)
        return feat_table[key]

    def root_number(root: str | None) -> int:
        if not root:
            return -1
        if root not in roots:
            roots[root] = len(roots)
            root_counts.append(0)
        return roots[root]

    def new_entry(lemma: str, root_id: int) -> dict:
        """A dictionary word of which no place is counted yet."""
        return {
            "text": lemma, "root": root_id, "count": 0,
            "pos": collections.Counter(), "form": collections.Counter(),
            "kind": collections.Counter(), "forms": collections.Counter(),
            "glosses": [], "rows": [],
            "places": {}, "spelled": {}, "words": collections.Counter(),
            "others": collections.defaultdict(list), "verbs": [], "nouns": [],
            # What `count_place` was given, and the words of the corpus whose
            # places are counted here as well (twins.py).
            "calls": [], "also": [],
        }

    def lemma_number(lemma: str, root_id: int) -> int:
        key = (lemma, root_id)
        if key not in lemmas:
            lemmas[key] = len(lem_info)
            lem_info.append(new_entry(lemma, root_id))
            occ.append([])
        return lemmas[key]

    def add_place(at, lemma, root, here, segs, main) -> int:
        """Counts a word of the text for its dictionary word; the number of that."""
        place, _, gloss = here[:3]
        lemma_id = lemma_number(lemma, root_number(root))
        if root:
            root_counts[root_number(spelling.shown_root(lemma, root))] += 1
        written.add(gloss, "PN" in segs[main][2])
        count_place(lem_info[lemma_id], at, here, segs, main)
        occ[lemma_id].append(place)
        return lemma_id

    def count_place(info: dict, at, here, segs, main) -> None:
        """Adds what one place says of its dictionary word to `info`."""
        place, text, gloss = here[:3]
        mform, mpos, mfeats = segs[main]
        info["calls"].append((at, here, segs, main))
        info["count"] += 1
        info["pos"][mpos] += 1
        info["rows"].append(here)
        vf = next((int(f[3:]) for f in mfeats if f.startswith("VF:")), 0)
        # A place of another verb than the rest of the entry.
        other = verb_citation.OTHER_FAMILY.get(at)
        if other:
            assert mpos == "V", f"no verb at {at}"
            info["others"][other].append(place)
        else:
            info["form"][vf] += 1
        if mpos == "V":
            kind = "V"
            info["verbs"].append((at, mform, mfeats))
            if not other:
                info["forms"][(mform, tuple(mfeats))] += 1
                info["places"].setdefault((mform, tuple(mfeats)), here)
        elif mpos == "N":
            info["nouns"].append(place)
            kind = next((k for k in NOUN_KINDS if k in mfeats), "N")
        else:
            kind = next((f for f in mfeats if not f.startswith(("LEM:", "FAM:"))), "P")
        info["kind"][kind] += 1
        said = meanings.Said.of(gloss, segs, main)
        if not other:
            info["glosses"].append(said)
        info["words"].update(search_index.gloss_words(said.gloss or gloss))
        info["spelled"][text] = None
        # Not for بِهِ, whose dictionary word is the prefix itself.
        if "PREF" not in segs[main][2]:
            info["spelled"].update(dict.fromkeys(search_index.without_prefixes(segs)))

    def fold_twins() -> list[int]:
        """Counts the places of the entries of twins.MOVED for the entry that
        stays, drops the others and numbers what is left anew, in the order it had.
        Returns the new number of every old one.

        An entry that gets places here, or was given one late (MOVED and PARTED of morphology.py),
        is counted again from the start with its places in the order of the Quran,
        as if the corpus had had them there."""
        root_names = list(roots)
        number = {
            f"{info['text']}|{root_names[info['root']] if info['root'] >= 0 else ''}": i
            for i, info in enumerate(lem_info)}
        assert len(number) == len(lem_info), "two entries would be saved under one key"
        into = {}
        for old, new in twins.MOVED.items():
            assert old in number and new in number, f"twins.py: no entry {old} or {new}"
            assert new not in twins.MOVED, f"twins.py: {new} goes itself"
            was, stays = lem_info[number[old]], lem_info[number[new]]
            assert was["root"] == stays["root"] and set(was["pos"]) == set(stays["pos"]), (
                f"twins.py: {old} and {new} are not the same kind of word")
            into[number[old]] = number[new]

        parts = collections.defaultdict(list)
        for old, new in into.items():
            parts[new].append(old)
        for i, info in enumerate(lem_info):
            if i in into:
                continue
            calls = [c for part in [i, *parts.get(i, [])] for c in lem_info[part]["calls"]]
            calls.sort(key=lambda c: c[1][0])
            if [c[1][0] for c in calls] == [c[1][0] for c in info["calls"]]:
                continue
            whole = new_entry(info["text"], info["root"])
            for call in calls:
                count_place(whole, *call)
            whole["also"] = [lem_info[part]["text"] for part in parts.get(i, [])]
            lem_info[i] = whole
            occ[i] = [c[1][0] for c in calls]

        kept = [i for i in range(len(lem_info)) if i not in into]
        new_number = {old: new for new, old in enumerate(kept)}
        renumbered = [new_number[into.get(i, i)] for i in range(len(lem_info))]
        lem_info[:] = [lem_info[i] for i in kept]
        occ[:] = [occ[i] for i in kept]
        return renumbered

    chapters = json.loads((CACHE / "chapters.json").read_text())["chapters"]
    meta = []
    total_words = 0
    sizes = 0
    madinah = []  # surah -> ayah -> word, in the spelling for the Madinah font
    surahs = []
    late = []

    for ch in chapters:
        n = ch["id"]
        verses = json.loads((CACHE / "chapters" / f"{n:03d}.json").read_text())
        ayahs = []
        madinah.append([])
        for v in verses:
            s, a = (int(x) for x in v["verse_key"].split(":"))
            api_words = [w for w in v["words"] if w["char_type_name"] == "word"]
            mwords = morph[(s, a)]
            assert len(api_words) == len(mwords), f"word count mismatch at {s}:{a}"
            words = []
            madinah[-1].append(
                [madinah_word((s, a, i), aw) for i, aw in enumerate(api_words, start=1)])
            for i, aw in enumerate(api_words, start=1):
                segs = mwords[i]
                stems = [
                    k for k, sg in enumerate(segs)
                    if "PREF" not in sg[2] and "SUFF" not in sg[2]
                ]
                rooted = [k for k in stems if any(f.startswith("ROOT:") for f in segs[k][2])]
                main = rooted[0] if rooted else (stems[0] if stems else 0)
                mform, mpos, mfeats = segs[main]
                lemma = next((f[4:] for f in mfeats if f.startswith("LEM:")), None)
                if lemma is None and "PRON" in mfeats:
                    # "بِهِ", "لَكُمْ": the word is its preposition; "هُمْ": a pronoun.
                    preps = [
                        k for k, sg in enumerate(segs[:main])
                        if sg[1] == "P" and any(f.startswith("LEM:") for f in sg[2])
                    ]
                    if preps:
                        main = preps[-1]
                        mform, mpos, mfeats = segs[main]
                        lemma = next(f[4:] for f in mfeats if f.startswith("LEM:"))
                    else:
                        lemma = next((PRONOUNS[f] for f in mfeats if f in PRONOUNS), None)
                root = next((f[5:] for f in mfeats if f.startswith("ROOT:")), None)
                gloss = clean_gloss(aw["translation"]["text"])

                place = s * 1_000_000 + a * 1000 + i
                text = aw["text_uthmani"].strip()
                translit = (aw["transliteration"]["text"] or "").strip()
                pieces = [[spelling.piece(sg[0], text), feat_id(sg[1], sg[2])] for sg in segs]
                here = [place, text, gloss, translit, main, pieces]

                word = [text, gloss, translit, -1, main, pieces]
                moved_from = morphology.MOVED.get((s, a, i)) or morphology.PARTED.get((s, a, i))
                if (s, a, i) in spelling.APART:
                    was, apart = spelling.APART[(s, a, i)]
                    assert lemma == was, f"the word at {s}:{a}:{i} is {lemma}"
                    moved_from, lemma = (lemma, root), apart
                if moved_from:
                    # Dictionary words are numbered by their first place in the
                    # corpus' files. One that a correction adds comes last, so that
                    # the number of every other stays what it was.
                    was, was_root = moved_from
                    lemma_number(was, root_number(was_root))
                    late.append((word, ((s, a, i), lemma, root, here, segs, main)))
                elif lemma:
                    word[3] = add_place((s, a, i), lemma, root, here, segs, main)
                words.append(word)
                total_words += 1
            tr = v["translations"][0]["text"] if v.get("translations") else ""
            ayahs.append({"t": clean_translation(tr), "w": words})
        surahs.append({"n": n, "ayahs": ayahs})
        meta.append([
            n, ch["name_arabic"], ch["name_simple"], ch["translated_name"]["name"],
            ch["verses_count"], ch["revelation_place"], 1 if ch["bismillah_pre"] else 0,
        ])

    # Those of build 1.0.0+9 after those of the builds before it, and the words that get an
    # entry there in the order they were added (morphology.PARTED_ENTRIES), each with its places
    # in the order of the Quran.
    added_in = {word: n for n, word in enumerate(morphology.PARTED_ENTRIES)}
    late.sort(key=lambda item: (item[1][0] in morphology.PARTED,
                                added_in.get((item[1][1], item[1][2]), -1)))
    before = len(lem_info)
    for word, added in late:
        word[3] = add_place(*added)
    root_names = list(roots)
    parted_entries = [(info["text"], root_names[info["root"]]) for info in lem_info[before:]
                      if info["calls"][0][0] in morphology.PARTED]
    assert parted_entries == [(unicodedata.normalize("NFC", word), root)
                              for word, root in morphology.PARTED_ENTRIES], (
        f"PARTED_ENTRIES is not the list of the new words: {parted_entries}")
    renumbered = fold_twins()
    for surah in surahs:
        for ayah in surah["ayahs"]:
            for word in ayah["w"]:
                if word[3] >= 0:
                    word[3] = renumbered[word[3]]
        sizes += dump(OUT / "surah" / f"{surah['n']:03d}.json", surah)

    def top(counter):
        return counter.most_common(1)[0][0] if counter else ""

    def conjugation(cited, root, corpus_lemmas, segments):
        """The imperfect, its tag, and the command to show beside the verb."""
        impf, impv = collections.Counter(), collections.Counter()
        for form, tags, n in segments:
            if "PERF" in tags or "PASS" in tags or not verb_citation.owns(cited, form, tags):
                continue
            if "IMPV" in tags:
                if "2MS" in tags:
                    impv[form] += n
                continue
            for rank, (pgn, mood) in enumerate(IMPF_PREFERENCE):
                if pgn in tags and mood in tags:
                    impf[(rank, form, f"{pgn}|{mood}")] += n
                    break
            else:
                if "3MP" in tags and form.endswith("\u064f") and verb_citation.root_type(root) != "defective":
                    # يَعْمَهُونَ without its ending is the singular يَعْمَهُ. The
                    # Quran's spelling does not always survive the cut (يَطَـُٔ).
                    lemma = next((w for w in corpus_lemmas
                                  if verb_citation.plain(form) == verb_citation.plain(w)), None)
                    if lemma:
                        form = lemma
                    elif "ـ" in form:
                        continue
                    impf[(len(IMPF_PREFERENCE), form, "|".join(IMPF_PREFERENCE[0]))] += n
                elif "3MS" in tags and "MOOD:JUS" in tags and not form.endswith("\u0650"):
                    impf[(len(IMPF_PREFERENCE) + 1, form, "3MS|MOOD:JUS")] += n
        if not impf:
            return ["", "", top(impv)]
        best = min(rank for rank, _, _ in impf)
        form, tag = top(collections.Counter(
            {(form, tag): n for (rank, form, tag), n in impf.items() if rank == best}
        ))
        return [form, tag, top(impv)]

    def first_of_tense(tense, cited, info):
        """The first place of a verb in `tense`: active and a form of the verb
        shown, if the Quran has such a place, or else any."""
        def rank(item):
            (form, tags), here = item
            wrong = "PASS" in tags or ("PERF" not in tags and not verb_citation.owns(cited, form, tags))
            return wrong, here[0]
        found = [item for item in info["places"].items() if tense in item[0][1]]
        return min(found, key=rank)[1] if found else None

    def key_of(info) -> tuple[str, str]:
        """The word as the hand-made tables of the tools name it."""
        root = root_names[info["root"]] if info["root"] >= 0 else ""
        return unicodedata.normalize("NFC", info["text"]), root

    books = verb_citation.Dictionaries()
    spelling.check([(*key_of(info), top(info["pos"])) for info in lem_info])
    how = collections.Counter()
    by_hand = []
    lemma_rows = []
    # By lemma: its first place, with the word there. In an entry of two families
    # the first of the one it is listed under.
    first = []
    for info in lem_info:
        elsewhere = {p for places in info["others"].values() for p in places}
        if top(info["pos"]) == "V":
            elsewhere.update(info["nouns"])
        first.append(next(here for here in info["rows"] if here[0] not in elsewhere))
    first_rows = list(first)
    tenses = {}
    moved = {}
    nouns_in_verbs = {}
    spelled, english = [], []
    chosen = meanings.Chooser()
    name_spellings = written.spellings()
    in_english = dict(names.IN_ENGLISH)
    outside = {}
    for lemma_id, info in enumerate(lem_info):
        is_verb = top(info["pos"]) == "V"
        family = top(info["form"]) or 0
        row = [
            info["text"], info["root"], family, top(info["pos"]),
            top(info["kind"]), info["count"], "", "", "", "",
        ]
        passive = False
        if is_verb:
            segments = [(form, list(tags), n) for (form, tags), n in info["forms"].items()]
            root = root_names[info["root"]]
            cited = verb_citation.cite(info["text"], root, family, segments, books)
            row[0] = cited.text
            passive = "PASS" in cited.kind
            row[7:10] = conjugation(cited, root, [info["text"], *info["also"]], segments)
            given = verb_citation.imperfect_by_hand(cited, info["text"], info["verbs"])
            if given:
                assert not row[7], f"the Quran has {row[7]}: no need of {given}"
                row[7:9] = given, "|".join(IMPF_PREFERENCE[0])
                by_hand.append(f"{cited.text} {given}")
            # The corpus files some verbs under a wrong family (تَجَلَّى under I).
            # `cited.family` is 0 where there is none to say.
            if cited.family and cited.family != family:
                moved[cited.text] = (family, cited.family)
                row[2] = cited.family
            # Only for verbs: the corpus' own lemma, if it differs, which stays
            # part of the word's identity; what the text is when it is not a
            # dictionary form, as corpus tags; whether an active perfect occurs;
            # its places of another family: رَأَى, I, also holds some of أَرَى, IV,
            # and أَوْفَى two of a noun, which have no family: 0.
            row += [
                info["text"] if info["text"] != cited.text else "",
                cited.kind,
                1 if any("PERF" in tags and "PASS" not in tags for _, tags, _ in segments) else 0,
            ]
            how[cited.how] += 1
            for at, form, tags in info["verbs"]:
                stray = verb_citation.stray_family(form, tags, root, row[2])
                listed = verb_citation.OTHER_FAMILY.get(at, 0)
                assert stray == listed or at in verb_citation.BY_READING | verb_citation.NOT_STRAYS, (
                    f"{at} {form}: of family {stray}, listed as {listed}")
                assert listed != row[2], f"{at} is of the family of its verb"
            if info["nouns"]:
                info["others"][0] = info["nouns"]
                nouns_in_verbs[cited.text] = info["nouns"]
            row.append([[f, places] for f, places in sorted(info["others"].items())])
            places = []
            for tense in ("PERF", "IMPF", "IMPV"):
                here = first_of_tense(tense, cited, info)
                if here is None:
                    places.append(-1)
                elif here is first[lemma_id]:
                    places.append(lemma_id)
                else:
                    places.append(len(first_rows))
                    first_rows.append(here)
            tenses[lemma_id] = places
        else:
            word, root = key_of(info)
            row[0] = spelling.shown(info["text"], root)
            if root:
                row[1] = roots[spelling.shown_root(word, root)]
            # Only for a word that is shown in another spelling or under another
            # root than the corpus has: that spelling, if it differs, and the
            # number of that root. They stay the word's identity.
            if (row[0], row[1]) != (info["text"], info["root"]):
                row += [info["text"] if info["text"] != row[0] else "", info["root"]]
        gloss = chosen.gloss(key_of(info), row[0], info["glosses"], is_verb, passive)
        row[6] = names.write(gloss, name_spellings)
        family = verb_citation.shown_family(
            info["text"], root_names[info["root"]] if info["root"] >= 0 else "", row[2])
        if family > 10:
            outside[row[0]] = (row[2], family)
            row[2] = family
        lemma_rows.append(row)
    families = collections.defaultdict(set)  # of the verbs of a root
    for row in lemma_rows:
        if row[3] == "V":
            families[row[1]] |= {row[2], *(f for f, _ in row[13])}
    noun_family.check([
        (info["text"], row[0], root_names[row[1]], row[2], row[4], families[row[1]])
        for info, row in zip(lem_info, lemma_rows) if row[3] == "N" and row[1] >= 0])
    shown = {(row[0], row[1]) for row in lemma_rows}
    for info, row in zip(lem_info, lemma_rows):
        headwords = [row[0], row[7], row[9]]
        if row[3] != "V":
            headwords += spelling.typed(row[0])
            # The spelling of the corpus too, which the app showed before; not where
            # it is another word of the root by now, as هَواء is.
            if (info["text"], row[1]) not in shown:
                headwords.append(info["text"])
        # And the words of the corpus that had an entry of their own.
        headwords += info["also"]
        spelled.append(search_index.forms_field(headwords, info["spelled"]))
    print("verbs", dict(how))
    assert len(by_hand) == len(verb_citation.IMPERFECTS), by_hand
    print("imperfects by hand", *by_hand, sep="; ")
    print("family corrected", moved)
    print("outside the ten families", outside)
    print("nouns in entries of verbs", nouns_in_verbs)

    chosen.report()

    telling = search_index.telling_words(
        [(info["words"], info["count"], row[6], key_of(info)) for info, row in zip(lem_info, lemma_rows)])
    before, after = (sum(map(len, x)) for x in ([i["words"] for i in lem_info], telling))
    print(f"English words {before}, without rare ones {after}")
    for info, words in zip(lem_info, telling):
        for name in in_english.pop(unicodedata.normalize("NFC", info["text"]), "").split():
            words[name] = info["count"]
        english.append(search_index.words_field(words))
    assert not in_english, f"no such names: {in_english}"

    # The most frequent spelling first, so that most numbers are short.
    count = collections.Counter(w for surah in madinah for ayah in surah for w in ayah)
    madinah_forms = sorted(count, key=lambda w: (-count[w], w))
    number = {w: i for i, w in enumerate(madinah_forms)}
    assert count.total() == total_words

    feats = [None] * len(feat_table)
    for k, i in feat_table.items():
        feats[i] = k
    root_list = [None] * len(roots)
    for k, i in roots.items():
        root_list[i] = k

    dump(OUT / "meta.json", {"surahs": meta})
    assert len(set(deep_words.DEEP)) == len(deep_words.DEEP)
    dump(OUT / "deep-words.json", deep_words.DEEP)
    lex = dump(OUT / "lexicon.json", {
        "roots": root_list, "rootCounts": root_counts, "lemmas": lemma_rows,
        "moved": twins.MOVED,
    })
    dump(OUT / "tags.json", feats)
    oc = dump(OUT / "occ.json", occ)
    fi = dump(OUT / "first.json", {"words": first_rows, "tenses": tenses})
    se = dump(OUT / "search.json", {
        "forms": spelled, "words": english, "skip": sorted(search_index.FUNCTION_WORDS),
        "names": sorted({
            w for name in [*name_spellings, *names.IN_ENGLISH.values()]
            for w in search_index.gloss_words(name)}),
    })
    mad = dump(OUT / "madinah.json", {
        "forms": madinah_forms,
        "surahs": [[[number[w] for w in ayah] for ayah in surah] for surah in madinah],
    })
    print(f"words {total_words}, lemmas {len(lemma_rows)}, roots {len(root_list)}, "
          f"tag strings {len(feats)}")
    print(f"surah files {sizes/1e6:.1f} MB, lexicon {lex/1e3:.0f} KB, occ {oc/1e3:.0f} KB, "
          f"first {fi/1e3:.0f} KB, search {se/1e3:.0f} KB, "
          f"madinah {mad/1e3:.0f} KB with {len(madinah_forms)} spellings")


if __name__ == "__main__":
    main()
