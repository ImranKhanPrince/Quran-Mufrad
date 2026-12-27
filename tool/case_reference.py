"""Holds the nouns whose ending hides their case against two books of i`rab.

Not part of the build, which stays offline. Run from the project's folder:

    python3 -I -B tool/case_reference.py fetch    the two books, one ayah at a time
    python3 -I -B tool/case_reference.py compare  what they say of each noun
    python3 -I -B tool/case_reference.py compare FOLDER  the same, written there

compare writes all.json, batch-1.json to batch-5.json for readers and unread.json
(what did not fit, and the calls with أيّ that need no reading), into
tool/.cache/i3rab/compare/ unless a folder is named. It never corrects a case:
a slip belongs in CASES_READ of morphology.py. "Agrees" means that a book states the
case the data has and neither states another; where the script cannot tie a statement
to the word, or a book reads it two ways, it says nothing.

The books are read from tafsir.app: al-Jadwal (Mahmud Safi) and al-Da``as.
"""
from __future__ import annotations

import collections
import dataclasses
import json
import pathlib
import re
import sys
import time
import urllib.error
import urllib.request

# -I leaves the script's own folder out of sys.path.
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))

import case_checks  # noqa: E402
import morphology  # noqa: E402

CACHE = pathlib.Path(__file__).resolve().parent / ".cache" / "i3rab"
BOOKS = ("aljadwal", "iraab-daas")
_URL = "https://tafsir.app/get.php?src={book}&s={s}&a={a}&ver=1"
_AGENT = "Mozilla/5.0 (compatible; reference-check)"


def open_nouns() -> tuple[list, list]:
    """The words of every ayah, and the nouns with a hidden case that no rule settles."""
    morph = morphology.read()
    ayahs = case_checks._read(morph)
    settled = set().union(*case_checks.look(morph)[1].values())
    return ayahs, [w for line in ayahs for w in line
                   if w.case and w.hidden and w.place not in settled]


def saved(book: str, s: int, a: int) -> pathlib.Path:
    return CACHE / book / f"{s}-{a}.json"


# ---- fetch


class _Refused(Exception):
    """The site does not want these requests."""


class _NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


def _get(opener, url: str) -> bytes:
    """One answer, after at most three tries."""
    for attempt in range(3):
        time.sleep(0.35 + 3 * attempt * attempt)
        try:
            request = urllib.request.Request(url, headers={"User-Agent": _AGENT})
            with opener.open(request, timeout=30) as answer:
                body = answer.read()
            if not isinstance(json.loads(body)["data"], str):
                raise ValueError("no text in the answer")
            return body
        except urllib.error.HTTPError as error:
            if error.code in (403, 429):
                raise _Refused(f"{error.code} for {url}") from error
            failure = error
        except (OSError, ValueError, KeyError, TypeError) as error:
            failure = error
    raise OSError(f"{url}: {failure}")


def fetch() -> None:
    places = sorted({w.place[:2] for w in open_nouns()[1]})
    opener = urllib.request.build_opener(_NoRedirect)
    wanted = [(book, s, a) for s, a in places for book in BOOKS if not saved(book, s, a).exists()]
    print(f"{len(places)} ayahs, {len(wanted)} texts to fetch", flush=True)
    failed, in_a_row = [], 0
    for n, (book, s, a) in enumerate(wanted, 1):
        try:
            body = _get(opener, _URL.format(book=book, s=s, a=a))
        except _Refused as refusal:
            sys.exit(f"stopped, the site refuses: {refusal}")
        except OSError as error:
            failed.append(str(error))
            print("failed:", error, flush=True)
            in_a_row += 1
            if in_a_row == 10:
                sys.exit("stopped after ten failures in a row")
            continue
        in_a_row = 0
        path = saved(book, s, a)
        path.parent.mkdir(parents=True, exist_ok=True)
        part = path.with_suffix(".part")
        part.write_bytes(body)
        part.replace(path)
        if n % 200 == 0:
            print(f"{n} of {len(wanted)}", flush=True)
    print(f"done: {len(wanted) - len(failed)} fetched, {len(failed)} failed", flush=True)


# ---- letters
#
# The books write ordinary spelling without the mushaf's signs, so words are compared
# as bare letters: no vowels, no alif or hamza of any kind, و or ى with a dagger alif
# as that alif, ى as ي, ة as ت, and a doubled letter once.

_LONG_A = re.compile("[\u0648\u0649\u064a]\u0670(?=.)")
_DROPPED = re.compile("[\u064b-\u065f\u0670\u0640\u06d6-\u06edءأإآاٱؤئ\ufdf0-\ufdff]")


def letters(text: str) -> str:
    text = re.sub("[\u0640\u0653\u06d6-\u06e4\u06e9-\u06ed]", "", text)
    # إِبْرَٰهِۦمَ: the small ya inside a word is a ya; after a pronoun it only lengthens.
    text = re.sub("[\u06e6\u06e7](?=[\u064b-\u065f\u0670]*[\u0621-\u064a\u0671])", "ي", text)
    text = _LONG_A.sub("\u0670", text).replace("\u06e8", "ن")
    text = _DROPPED.sub("", text).translate(str.maketrans("ىة", "يت"))
    text = re.sub("[^\u0621-\u064a]", "", text)
    return re.sub(r"(.)\1+", r"\1", text)


def bare(text: str) -> str:
    """Analysis without vowels and with plain alifs, for the grammarians' terms."""
    text = re.sub("[\u064b-\u0652\u0670\u0640]", "", text)
    return re.sub("[أإآٱ]", "ا", text)


def forms(word: case_checks.Word) -> dict:
    """What a book may call this word: letters -> (worth, whether the noun is in it)."""
    pieces = [form for form, _, _ in word.pieces]
    tags = [feats for _, _, feats in word.pieces]
    noun = next((k for k, (_, pos, feats) in enumerate(word.pieces)
                 if pos == "N" and "PRON" not in feats and word.case in feats), -1)
    found = {}
    for i in range(len(pieces)):
        for j in range(i + 1, len(pieces) + 1):
            text = letters("".join(pieces[i:j]))
            if not text:
                continue
            has = i <= noun < j if noun >= 0 else True
            # Without the particles before it or the pronoun after it.
            clean = all("PREF" in tags[k] for k in range(i)) and all(
                "SUFF" in tags[k] for k in range(j, len(pieces)))
            worth = 8 if (i, j) == (0, len(pieces)) else 6 if clean and has else 2
            if worth > found.get(text, (0, False))[0]:
                found[text] = (worth, has)
    if noun >= 0 and noun + 1 < len(pieces):
        # هُدَا before "my" is هدى in a book, and نِعْمَت is نعمة.
        for text in (letters(pieces[noun] + "ي"), letters(pieces[noun]) + "ي"):
            found.setdefault(text, (4, True))
    return found


# ---- the books' texts

_LETTER_NAMES = {letters("ال" + n) for n in
                 ("واو", "فاء", "باء", "كاف", "هاء", "تاء", "ياء", "نون", "ميم", "لام", "ألف",
                  "همزة", "سين")}
# A word in brackets after one of these is only pointed at.
_POINTING = re.compile(
    r"(?:^|\s)(?:و?(?:ب|ل|على|من|في|عن|الى|مع|مثل|ك|كـ|لفظ|محل|ضمير|"
    r"معطوف على|عطف على|خبر المبتدا|من المبتدا|بمعنى))\s*$")
# "The predicate of (كان)" points at it, too.
_NAMING = re.compile(r"(?:^|\s)(?:و?(?:خبر|اسم))\s*$")
_GOVERNORS = ("كان", "ان", "انه", "لكن", "لعل", "ليس", "ليت")


@dataclasses.dataclass
class Entry:
    head: str  # the words the book quotes
    text: str  # what it says of them, footnotes taken out
    notes: list  # the footnotes
    sentence: str  # as the book has it
    cases: set = dataclasses.field(default_factory=set)  # filled in when it is read
    tokens: list = dataclasses.field(default_factory=list)


def _entries(data: str, book: str) -> list[Entry]:
    if book == "aljadwal":
        at = data.find("الإعراب")
        if at >= 0:
            data = data[at + len("الإعراب") + 1:]
        data = re.split(r"\n\s*\*\s", data)[0]
        opening, closing = "(", ")"
    else:
        opening, closing = "﴿", "﴾"
    notes = []

    def keep(match: re.Match) -> str:
        notes.append(match.group(1))
        return f"\x00{len(notes) - 1}\x00"

    data = re.sub(r"\[\[(.*?)\]\]", keep, data, flags=re.S)
    heads = []
    for match in re.finditer(re.escape(opening) + "([^" + opening + closing + "]*)" + re.escape(closing), data):
        before = bare(data[max(0, match.start() - 24):match.start()])
        if re.search(r"و?جملة\s*[:«]?\s*$", before):
            continue
        if re.search(r"(?:بدل من|معطوف(?:ة|ان)? على|عطف على|صفة ل|نعت ل)\s*$", before):
            continue
        after = bare(data[match.end():match.end() + 16]).lstrip()
        if book == "aljadwal" and not after.startswith(("جار", "حرف")) and (_POINTING.search(before) or (
                _NAMING.search(before) and bare(match.group(1)).replace("\u0651", "") in _GOVERNORS)):
            continue
        heads.append(match)
    entries = []
    for k, match in enumerate(heads):
        end = heads[k + 1].start() if k + 1 < len(heads) else len(data)
        rest = data[match.end():end]
        rest = re.split(r"\n?\s*و?جملة\s*[:«]|\n\s*و?جملة\s|والمصدر الم", rest)[0]
        rest = rest[:600]
        sentence = data[match.start():match.end()] + rest
        own = [notes[int(n)] for n in re.findall("\x00(\\d+)\x00", sentence)]
        sentence = re.sub("\x00(\\d+)\x00", lambda m: f"[[{notes[int(m.group(1))]}]]", sentence)
        entry = Entry(match.group(1), re.sub("\x00\\d+\x00", " ", rest), own, sentence.strip())
        entry.tokens = [t for t in (letters(x) for x in re.split(r"[\s،,.:؛\-«»\"]+", entry.head)) if t]
        entries.append(entry)
    return entries


# ---- which word an entry speaks of


def align(tokens: list, words: list) -> list:
    """For each (entry, letters) of the books, in the book's order, the one word it
    stands for, or None: every best way of laying the book's words along the Quran's,
    in order, must agree. `words` are what `forms` gives."""
    n, m = len(tokens), len(words)
    worth = [[0] * m for _ in range(n)]
    for i, (entry, text) in enumerate(tokens):
        for j in range(m):
            if text in words[j]:
                worth[i][j] = words[j][text][0]

    def run(order_t, order_w):
        # best[j]: the most that the tokens so far are worth when the last is laid at
        # or before word j.
        best = [0] * m
        out = [None] * n
        for i in order_t:
            here, top = [0] * m, 0
            for j in order_w:
                top = max(top, best[j])
                here[j] = top + worth[i][j] if worth[i][j] else 0
            out[i] = here
            top = 0
            for j in order_w:
                top = max(top, best[j], here[j])
                best[j] = top
        return out, max(best, default=0)

    forward, total = run(range(n), range(m))
    backward, _ = run(range(n - 1, -1, -1), range(m - 1, -1, -1))
    found = []
    for i in range(n):
        at = [j for j in range(m) if worth[i][j] and forward[i][j] + backward[i][j] - worth[i][j] == total]
        found.append(at[0] if len(at) == 1 else None)
    return found


# ---- what an entry says

_KANA = (r"(?:(?:ل|و|ف|ال)?(?:كان|كانت|كانوا|كنت|كنتم|كنتما|كنا|كن|كونوا|يكون|تكون|اكون|نكون|يكونوا|"
         r"تكونوا|يكونا|تكونا|يكن|تكن|اكن|نكن|يك|تك|ليس|ليست|ليسوا|لست|لستم|لسن|اصبح|اصبحت|اصبحوا|"
         r"يصبح|تصبح|ظل|ظلت|ظلوا|ظلتم|صار|صارت|امسى|بات|مازال|ما زال|ما زالت|زال|زالت|يزال|يزالون|"
         r"تزال|دام|دامت|دمت|دمتم|ما دام|برح|يبرح|نبرح|تفتا|فتئ|انفك|ما الحجازية|ما العاملة عمل ليس|"
         r"لا العاملة عمل ليس|لات|الفعل الناقص|لناقص|الناقص))")
_INNA = r"(?:(?:ل|و|ف)?(?:ان|انه|انهم|انك|انكم|اننا|لكن|لعل|ليت|لا النافية للجنس|الحرف المشبه))"
_SECOND = r"(?:\s+(?:اول|ثان|ثاني|ثالث|رابع|مقدم|مقدما|مؤخر|اخر|محذوف))*"
_FOLLOWER = re.compile(
    r"^[\s:،]*(?:و)?(?:هو |هي )?(?:اسم موصول[^،.]*?\s)?(معطوف|معطوفة|معطوفان|عطف(?! بيان)|نعت|صفة|صفتان|نعتان|بدل|توكيد|تاكيد|عطف بيان)(?!\w)")


def _cut(text: str) -> str:
    """The part of an entry that speaks of its own word."""
    text = bare(text)
    text = re.split(r"[.؟!](?=\s|$)", text.strip(" .،:\n"))[0]
    # What comes after these speaks of another word.
    text = re.split(
        r"متعلق|يتعلق|والفاعل|وفاعله|ونائب|واسمها|واسمه|وخبرها|وخبره|والخبر|والمفعول|ومفعوله|والعائد|"
        r"والتقدير|وتقدير|تقديره|والجملة|وجملة|والمصدر|وان وما|وهو مضاف|وهو فعل|والجار|تعلق|وظرف|"
        r"(?:وهي|وهو|التي هي) (?:ال)?مضاف|"
        r"[،,]?\s*(?<!\w)و?(?:ها|هما|هم|هن|كم|نا)\s+(?=ضمير|في محل|مضاف|فاعل|مفعول|اسم)|"
        r"[،,]?\s*(?<!\w)و\(?(?:ال)?(?:هاء|كاف|ياء|تاء|نون|واو|ميم|ها|الف)\)?(?!\w)|"
        r"[،,]\s*(?:ال)?(?:هاء|كاف|ياء|تاء)\s+(?:ضمير|في محل|مضاف)", text)[0]
    return text


def stated(text: str) -> tuple[set, bool]:
    """The cases that an entry's words state, and whether the word is a built one."""
    a = _cut(text)
    built = bool(re.search(r"مبني(?:ة)? (?:على|في)", a))
    lafz = re.search(r"(مجرور|مرفوع|منصوب)\w* لفظا|لفظا (مجرور|مرفوع|منصوب)", a)
    if lafz:
        word = lafz.group(1) or lafz.group(2)
        return {{"مجرور": "GEN", "مرفوع": "NOM", "منصوب": "ACC"}[word]}, built
    # The case of a place in the sentence is not the case of an ending.
    a = re.sub(r"(?:و)?في (?:ال)?محل (?:ال)?(?:رفع|نصب|جر)\w*(?: (?:خبر|مبتدا|فاعل|نائب فاعل|مفعول(?: به)?|"
               r"حال|صفة|نعت|بدل|اسم|مضاف اليه)\w*)?", " ", a)
    a = re.sub(r"(?:و)?(?:مرفوع|منصوب|مجرور)\w* (?:محلا|في المحل)|محلا (?:مرفوع|منصوب|مجرور)\w*", " ", a)
    # "Particle of jarr" and the like say nothing of the word.
    a = re.sub(r"حرف(?: \S+)? (?:و)?(?:ال)?(?:جر|نصب)\w*(?: و(?:ال)?(?:نصب|جر|مصدري)\w*)?", " ", a)
    a = re.sub(r"(?:حرف|اداة) (?:جر|نصب)|مصدري ونصب|واو الحال|فعل الحال", " ", a)
    cases = set()
    if re.search(r"مرفوع|(?<!\w)(?:و)?(?:ال|ب|في ال)?رفع(?:ه|ها|هما|هم)?(?!\w)|علامة (?:ال)?رفع", a):
        cases.add("NOM")
    if re.search(r"منصوب|(?<!\w)(?:و)?(?:ال|ب|في ال)?نصب(?:ه|ها|هما|هم)?(?!\w)|علامة (?:ال)?نصب|بنزع الخافض", a):
        cases.add("ACC")
    if re.search(r"مجرور|(?<!\w)(?:و)?(?:ال|ب|في ال)?جر(?:ه|ها|هما|هم)?(?!\w)|علامة (?:ال)?جر", a):
        cases.add("GEN")
    follower = _FOLLOWER.match(a)
    # A follower has the case of what it follows, so "a description of the subject"
    # tells it; otherwise "a hal of the subject" says only hal.
    if not follower:
        a = re.sub(r"(حال\w*|بدل|تمييز)\s+(?:\S+\s+)?من\s+\S+(?:\s+(?:\S+))?", r"\1 ", a)
        a = re.sub(r"(?<!\w)(?:من|على|في|عن|الى)\s+(?:ال)?(?:مبتدا|خبر|فاعل|مفعول|حال|ضمير)\w*", " ", a)
    khabar = r"(?<!\w)(?:و|ف|ل|ال)?خبر(?:ا|ان|ين)?(?!\w)"
    of_kana = re.compile(khabar + _SECOND + r"\s+(?:ل|عن )?\(?" + _KANA + r"(?!\w)")
    of_inna = re.compile(khabar + _SECOND + r"\s+(?:ل)?\(?" + _INNA + r"(?!\w)")
    name_kana = re.compile(r"(?<!\w)(?:و|ف|ل)?اسم" + _SECOND + r"\s+(?:ل)?\(?" + _KANA + r"(?!\w)")
    name_inna = re.compile(r"(?<!\w)(?:و|ف|ل)?اسم" + _SECOND + r"\s+(?:ل)?\(?"
                           r"(?:(?:ل|و|ف)?(?:ان|انه|لكن|لعل|ليت|كان(?=\s*مشدد)|الحرف المشبه))(?!\w)")
    # كان and كأن look alike without the hamza.
    plain = re.sub("[\u064b-\u0652\u0670\u0640]", "", text)
    kaanna = bool(re.search("(?:خبر|اسم)[^.،]{0,8}كأن", plain))
    if kaanna:
        if re.search(khabar, a):
            cases.add("NOM")
        if re.search(r"(?<!\w)اسم\s+(?:ل)?\(?كان", a):
            cases.add("ACC")
    else:
        if of_kana.search(a):
            cases.add("ACC")
        if of_inna.search(a):
            cases.add("NOM")
        if name_kana.search(a):
            cases.add("NOM")
        if name_inna.search(a):
            cases.add("ACC")
    rest = of_kana.sub(" ", of_inna.sub(" ", a))
    # "Its predicate" may be that of إنّ or of كان.
    rest = re.sub(r"(?<!\w)(?:و|ف)?خبر(?:ها|ه|هما|هم)(?!\w)|(?<!\w)خبر\s+ل(?:ها|ه|هما|هم)(?!\w)", " ", rest)
    if re.search(khabar, rest):
        cases.add("NOM")
    if re.search(r"(?<!\w)(?:و|ف|ل|ال)?مبتدا(?:ن|ين|ا)?(?!\w)", rest):
        cases.add("NOM")
    if re.search(r"(?<!اسم )(?<!اسم ال)(?<!\w)(?:و|ف|ل|ال|نائب |نائب ال)?فاعل(?!\w)", rest):
        cases.add("NOM")
    if re.search(r"(?<!اسم )(?<!اسم ال)(?<!\w)(?:و|ف|ل)?(?:ال)?مفعول(?:ا|ان|ين)?(?!\w)(?!\s*مقدر)", rest):
        cases.add("ACC")
    if re.search(r"^[\s:،]*(?:و)?(?:هو )?(?:حال|حالي|حالان|تمييز|ظرف)(?!\w)|(?<!\w)(?:و|او )(?:حال|تمييز)(?!\w)|"
                 r"(?<!\w)(?:حال|تمييز) (?:منصوب|من)", rest):
        cases.add("ACC")
    if re.search(r"مضاف اليه|بالاضافة", a):
        cases.add("GEN")
    if re.search(r"منادى مضاف(?!\s+اليه)", a):
        cases.add("ACC")
    # "وقتل مفعوله": its object, its subject, what is said of it.
    if re.search(r"(?<!\w)(?:و)?مفعول(?:ه|ها|اه)(?!\w)", a):
        cases.add("ACC")
    if re.search(r"(?<!\w)(?:و)?(?:فاعل(?:ه|ها)|خبره)(?!\w)(?!\s+(?:ضمير|مستتر|محذوف))", a):
        cases.add("NOM")
    return cases, built


_OTHERWISE = re.compile(r"(?:\d+\W*)?(?:او|و?يجوز|و?قيل|و?يصح|و?جوز|و?يحتمل|و?اجاز|و?اعربه|هو|هذا)")
_OPENING = re.compile(r"^\W*(?:و)?(?:(?:يجوز|يصح|يحتمل)\s+(?:ان )?(?:يكون|تكون|(?:ان )?تعرب\w*|اعراب\w*(?: \S+)?|نصبه)?|"
                      r"او|قيل)\s*(?:او )?")


# A bare "خبر" after كان or ليس may be its predicate, which is not nominative.
_SURE_NOM = re.compile(
    r"مرفوع|(?<!\w)(?:و)?(?:ال|ب)?رفع|مبتدا|فاعل|خبر(?:\s+\S+)?\s+(?:ل)?\(?(?:ان|انه|لكن|لعل|مبتدا)|"
    r"اسم\s+\(?(?:كان|ليس)")


def _noted(entry: Entry) -> set:
    """The cases of the other readings that a footnote or a later sentence gives."""
    cases = set()
    later = re.split(r"[.؟!](?=\s|$)", bare(entry.text).strip(" .،:\n"))[1:]
    notes = [part for note in entry.notes for part in re.split(r"[.؟!؛]+", bare(note))]
    for note in [*notes, *later]:
        text = note.strip(" ،-\r\n\t")
        if _OTHERWISE.match(text):
            cases |= stated(_OPENING.sub(" ", text))[0]
    return cases


def _plain(word: str) -> str:
    """A word of a book without vowels, its alifs kept: كادح is not كدحا."""
    return re.sub("[^\u0621-\u064a]", "", bare(word))


def _referent(entry: Entry) -> set:
    """The word that a follower follows, as it may be written."""
    a = _cut(entry.text)
    match = re.match(
        r"^[\s:،]*(?:(?:اسماء|اسمان|الفاظ) )?(?:و)?(?:معطوف\w*|عطف(?! بيان)|نعت\w*|صفة|صفتان|بدل|توكيد|تاكيد|عطف بيان)"
        r"(?:\s+(?:ثان|ثانية|ثالثة|اول|اولى|معنوي|لفظي))?\s+(?:على |من |ل(?= )|لـ )?\s*(\(?)([^\s()،,.]+)\)?(.*)",
        a, re.S)
    if not match:
        return set()
    word, rest = match.group(2), match.group(3).strip()
    if word in ("ما", "من", "محل", "اسم", "خبر", "لفظ", "جملة", "قبله", "سابقه", "الضمير"):
        return set()
    # "معطوف على بغير علم" follows a phrase, and which of its words is not said.
    if rest and not rest.startswith(("،", ",", ".", "و", "مرفوع", "منصوب", "مجرور", "مثل", "تبع", "[", "\x00")):
        return set()
    word = _plain(word)
    found = {word}
    if word.startswith("لل"):
        found.add("ال" + word[2:])
    elif word.startswith("ل"):
        found.add(word[1:])
    return {f for f in found if len(f) > 1}


def read_entries(entries: list) -> None:
    """Gives every entry its cases; a follower that states none takes that of the
    entry it names."""
    for k, entry in enumerate(entries):
        cases, built = stated(entry.text)
        entry.cases = set() if built else cases
        if cases:
            entry.place_case = set(cases)
        else:
            entry.place_case = set()
        # The place of a built word, for what follows it.
        if built or not entry.place_case:
            entry.place_case = {{"رفع": "NOM", "نصب": "ACC", "جر": "GEN"}[c] for c in
                                re.findall(r"في محل (رفع|نصب|جر)", _cut(entry.text))} or entry.place_case
        entry.follows = None
        if cases or built or not _FOLLOWER.match(_cut(entry.text)):
            continue
        wanted = _referent(entry)
        if not wanted or "منادى" in bare(entry.text):
            continue
        for other in reversed(entries[max(0, k - 25):k]):
            heads = [t for t in (_plain(x) for x in re.split(r"[\s،,.]+", other.head)) if t]
            at = next((i for i, t in enumerate(heads) if t in wanted or t[:1] in "وف" and t[1:] in wanted), -1)
            if at < 0 or len(heads) != len(other.tokens):
                continue
            of_it = other.place_case if len(other.tokens) == 1 else _of_token(other, other.tokens[at], at)
            if len(of_it) == 1 and "منادى" not in bare(other.text):
                entry.cases = set(of_it)
                entry.place_case = set(of_it)
                entry.follows = other
            break


_PLURAL = re.compile(r"^[\s:،]*(?:و)?(?:اسمان|اسمين|اسماء|الفاظ|خبران|صفتان|نعتان|حالان|مفعولان|معطوفان|"
                     r"معطوفتان|مبتدا وخبر)(?!\w)")
_JOINERS = {letters(w) for w in ("ولا", "لا", "أو", "ثم", "إلا", "بل")}
_PARTICLES = {letters(w) for w in ("من", "في", "على", "عن", "الى", "مع", "ب", "ل", "حتى", "منذ")}


# A word of a phrase named again in the entry and said what it is: "وقتل مفعوله".
_ROLE = re.compile(r"(?:فاعل|نائب|مفعول|مبتدا|خبر|حال(?!\w)|تمييز|ظرف|مضاف|اسم(?!\w)|اسمها|منادى|"
                   r"منصوب|مرفوع|مجرور|معطوف|عطف|بدل|صفة|نعت)")
# One of these after another word starts what is said of that word.
_SUBJECT_OF = re.compile(r"(?:فاعل|نائب|مفعول|مبتدا|خبر|حال(?!\w)|تمييز|ظرف|مضاف|معطوف|عطف|بدل|صفة|نعت)")


def _named(entry: Entry, text: str) -> set | None:
    """What the entry says where it names the word again, or None if it does not."""
    words = bare(entry.text).split()
    found = None
    for i, word in enumerate(words[:-1]):
        word = word.strip("،.:؛«»()")
        if not (letters(word) == text or word[:1] in "وف" and letters(word[1:]) == text):
            continue
        # "جملة يحب المحسنين خبره" is said of the sentence.
        if not _ROLE.match(words[i + 1]) or any("جمل" in w for w in words[max(0, i - 3):i]):
            continue
        if any(re.search("يجوز|قيل", w) for w in words[max(0, i - 3):i]):
            return set()
        part = [words[i + 1]]
        for k in range(i + 2, len(words)):
            after = words[k]
            if part[-1].endswith(("،", ".")) or after.startswith("و") and not after.startswith("وعلامة"):
                break
            if k + 1 < len(words) and _SUBJECT_OF.match(words[k + 1]) and not _ROLE.match(after):
                break
            part.append(after)
        cases, built = stated(" ".join(part))
        if built:
            return set()
        found = (found or set()) | cases
    return found


def _of_verb(entry: Entry, verb: case_checks.Word) -> set:
    """"﴿قال موسى﴾ فعل ماض وفاعله": the noun that follows the verb in a quoted pair."""
    text = bare(entry.text)
    subject = re.search(r"و(?:ال)?فاعل(?:ه)?(?!\w)(?!\s+(?:ضمير|مستتر|هو|هي|انت|نحن|انا))", text)
    target = re.search(r"و(?:ال)?مفعول(?:ه| به)?(?!\w)(?!\s+(?:محذوف|مقدر|اول))", text)
    # A verb with its subject in it leaves none for the noun.
    if case_checks._HAS_SUBJECT.search(" ".join(verb.verb)):
        subject = None
    elif target and re.search(r"(?<!\w)(?:و)?(?:ال)?فاعل", text):
        return set()
    if bool(subject) == bool(target):
        return set()
    return {"NOM" if subject else "ACC"}


def _of_token(entry: Entry, text: str, at: int) -> set:
    """What the entry says of one word of the phrase it quotes."""
    if len(entry.tokens) == 1:
        return entry.cases
    if len(text) > 1:
        cases = _named(entry, text)
        if cases is not None:
            return cases
    start = _cut(entry.text).strip(" :،")
    # "﴿الصادقين والقانتين﴾ عطف على" speaks of each word of its list.
    listed = all(word.startswith("و") for word in entry.head.split()[1:])
    if _PLURAL.match(start) or listed and _FOLLOWER.match(start):
        return entry.cases
    # "﴿خالدين فيها﴾ حال": of the first word.
    if at == 0 and re.match(r"(?:و)?(?:حال|ظرف|تمييز)(?!\w)", start):
        return entry.cases
    # "﴿ولا متخذي﴾ عطف على": the first word is a particle.
    if len(entry.tokens) == 2 and at == 1 and entry.tokens[0] in _JOINERS and (
            _FOLLOWER.match(start) or re.match(r"(?:مرفوع|منصوب|مجرور)", start)):
        return entry.cases
    if len(entry.tokens) == 2 and at == 1 and entry.tokens[0] in _PARTICLES:
        return entry.cases if re.match(r"^[\s:،]*(?:جار|متعلق)", bare(entry.text)) else set()
    return set()


# ---- compare


# al-Jadwal often gives one text for several ayahs and does not say which. So its words
# are laid along the ayahs around the one asked for as well: with too few, a word of the
# next ayah would be laid on this one.
_AROUND = 6


def _texts(book: str, s: int, a: int):
    """The book's answer for the ayah: the text and the ayahs it may speak of."""
    path = saved(book, s, a)
    if not path.exists():
        return None
    answer = json.loads(path.read_bytes())
    data = answer["data"]
    if book == "aljadwal":
        # A later ayah of the group may stand by its number: "(158- 159)", "165".
        part = re.split(r"\n\s*\*\s", data[max(data.find("الإعراب"), 0):])[0]
        numbers = [int(n) for found in re.findall(r"^\s*\(?(\d+(?:\s*-\s*\d+)?)\)?[\s(]", part, re.M)
                   for n in re.findall(r"\d+", found)]
        numbers = [a, *(n for n in numbers if abs(n - a) <= 20)]
        return data, range(max(1, min(numbers) - _AROUND), max(numbers) + _AROUND + 1)
    start = answer.get("ayahs_start", a)
    count = answer.get("count", 0)
    if not start <= a <= start + count:
        start, count = a, 0
    return data, range(start, start + count + 1)


def said(book: str, nouns: list, by_ayah: dict) -> dict:
    """place -> (case or None, the sentence of the book, a remark)."""
    out, seen = {}, {}
    by_word = {word.place: word for line in by_ayah.values() for word in line}
    for noun in nouns:
        s, a, w = noun.place
        found = _texts(book, s, a)
        if found is None:
            out[noun.place] = (None, "", "not fetched")
            continue
        data, span = found
        if not data.strip():
            out[noun.place] = (None, "", "the book has nothing here")
            continue
        key = (s, span.start, span.stop, data)
        if key not in seen:
            entries = _entries(data, book)
            read_entries(entries)
            words = [word for n in span for word in by_ayah.get((s, n), [])]
            tokens, owners = [], []
            for entry in entries:
                for at, text in enumerate(entry.tokens):
                    if book == "aljadwal" and text in _LETTER_NAMES:
                        continue
                    tokens.append((entry, text))
                    owners.append((entry, at))
            laid = align(tokens, [forms(word) for word in words])
            at_word = {}
            for (entry, text), (_, at), j in zip(tokens, owners, laid):
                if j is not None:
                    at_word.setdefault(words[j].place, []).append((entry, text, at))
            for entry in entries:
                if ".." not in entry.head and "…" not in entry.head:
                    continue
                mine = [j for (e, _), j in zip(tokens, laid) if e is entry and j is not None]
                for j in range(min(mine, default=0) + 1, max(mine, default=0)):
                    if j not in mine and words[j].joined:
                        text = max(forms(words[j]).items(), key=lambda item: item[1])[0]
                        at_word.setdefault(words[j].place, []).append((entry, text, 1))
            seen[key] = at_word
        word = next(x for x in by_ayah[(s, a)] if x.place == noun.place)
        parts = forms(word)
        after_kana = any("FAM:كَان" in feats for x in by_ayah[(s, a)]
                         if noun.place[2] - 12 <= x.place[2] < noun.place[2]
                         for _, _, feats in x.pieces)
        cases, sentences, noted = set(), [], set()
        for entry, text, at in seen[key].get(noun.place, []):
            if not parts[text][1]:
                continue
            here = _of_token(entry, text, at)
            before = by_word.get(noun.place[:2] + (noun.place[2] - 1,))
            if not here and at == 1 and len(entry.tokens) == 2 and before is not None and before.verb \
                    and len(before.pieces) and entry.tokens[0] in forms(before):
                here = _of_verb(entry, before)
            if "NOM" in here and after_kana and not _SURE_NOM.search(
                    _cut((entry.follows or entry).text)):
                here = here - {"NOM"}
            # "﴿بالأفق﴾ خبره" is said of the phrase: the noun itself is genitive.
            if any("P" in feats for feats in word.leads):
                here = here & {"GEN"}
            if not here:
                continue
            cases |= here
            noted |= _noted(entry)
            sentence = entry.sentence
            if entry.follows is not None:
                sentence = f"{entry.follows.sentence} ... {sentence}"
            sentences.append((here, sentence))
        if not sentences:
            mine = [e.sentence for e, t, _ in seen[key].get(noun.place, []) if parts[t][1]]
            out[noun.place] = (None, " ... ".join(mine), "no case stated" if mine else "not found")
            continue
        sentence = " ... ".join(text for _, text in sentences)
        if letters(word.lemma) in _BUILT:
            out[noun.place] = (None, sentence, "a built word")
        elif len(cases) > 1:
            out[noun.place] = (None, sentence, "two cases stated")
        elif noted - cases:
            out[noun.place] = (None, sentence, "a footnote reads it another way")
        elif not cases <= noun.can:
            out[noun.place] = (None, sentence, f"states {min(cases)}, which the ending does not allow")
        else:
            out[noun.place] = (min(cases), sentence, "")
    return out


# Built words: what a book says of one is its place in the sentence.
_BUILT = {letters(w) for w in ("أنى", "كم", "كأين", "كيف", "اللهم")}


def judge(case: str, says: list) -> str:
    stated_cases = {c for c in says if c}
    if stated_cases - {case}:
        return "disagree"
    return "agree" if stated_cases else "unknown"


_AYY = morphology._nfc("أَيّ")


def results() -> list[dict]:
    ayahs, nouns = open_nouns()
    by_ayah = {line[0].place[:2]: line for line in ayahs if line}
    flat = [word for line in ayahs for word in line]
    where = {word.place: k for k, word in enumerate(flat)}
    books = {book: said(book, nouns, by_ayah) for book in BOOKS}
    out = []
    for noun in nouns:
        k = where[noun.place]
        sura = noun.place[0]
        around = [x for x in flat[max(0, k - 5):k + 6] if x.place[0] == sura]
        entry = {
            "place": ":".join(map(str, noun.place)),
            "word": _written(noun),
            "around": " ".join(f"[{_written(x)}]" if x is noun else _written(x) for x in around),
            "case": noun.case,
            "can": sorted(noun.can),
        }
        # أيّ in a call: the data always has ACC, the case of its place.
        if noun.lemma == _AYY and noun.case == "ACC" and noun.pieces[-1][0].startswith("ه"):
            entry["call"] = True
        for book in BOOKS:
            case, sentence, remark = books[book][noun.place]
            entry[book] = {"says": case, "sentence": sentence, "remark": remark}
        entry["outcome"] = judge(noun.case, [entry[book]["says"] for book in BOOKS])
        out.append(entry)
    return out


def _written(word: case_checks.Word) -> str:
    return "".join(form for form, _, _ in word.pieces)


_PER_FILE, _FILES, _CUT = 110, 5, 5000


def _write(path: pathlib.Path, value) -> None:
    path.write_text(json.dumps(value, ensure_ascii=False, indent=1), encoding="utf-8")


def _for_reader(entry: dict) -> dict:
    """The entry with the whole text of each book for its ayah."""
    s, a, _ = map(int, entry["place"].split(":"))
    out = dict(entry)
    for book in BOOKS:
        path = saved(book, s, a)
        found = _texts(book, s, a)
        data, span = found if found else ("", range(a, a + 1))
        out[book] = dict(entry[book], text=data[:_CUT], cut=len(data) > _CUT, file=str(path))
        if book != "aljadwal" and len(span) > 1:
            out[book]["ayahs"] = f"{s}:{span.start}-{span.stop - 1}"
    return out


def compare(folder: str = "") -> None:
    missing = len({(book, *w.place[:2]) for w in open_nouns()[1] for book in BOOKS
                   if not saved(book, *w.place[:2]).exists()})
    if missing:
        print(f"note: {missing} texts wanted by a noun are not fetched")
    found = results()
    out = pathlib.Path(folder).resolve() if folder else CACHE / "compare"
    out.mkdir(parents=True, exist_ok=True)
    _write(out / "all.json", found)
    print(len(found), "nouns:", dict(collections.Counter(e["outcome"] for e in found)))
    for book in BOOKS:
        print(book, dict(collections.Counter(e[book]["says"] or e[book]["remark"].split(",")[0] for e in found)))
    # For the readers: first what a book reads otherwise, then what no book decides.
    # A call with أيّ that no book decides has nothing to read: the books call it built,
    # in the place of an accusative, which is how the data names every one of them.
    wanted = [e for outcome in ("disagree", "unknown") for e in found
              if e["outcome"] == outcome and not (e.get("call") and outcome == "unknown")]
    calls = [dict(e, why="a call with أيّ: nothing to read") for e in found
             if e.get("call") and e["outcome"] == "unknown"]
    read = wanted[:_PER_FILE * _FILES]
    unread = [dict(e, why="no room in the batches") for e in wanted[_PER_FILE * _FILES:]] + calls
    for old in out.glob("batch-*.json"):
        old.unlink()
    for n in range(0, len(read), _PER_FILE):
        part = read[n:n + _PER_FILE]
        name = f"batch-{n // _PER_FILE + 1}.json"
        _write(out / name, [_for_reader(e) for e in part])
        print(name, len(part), dict(collections.Counter(e["outcome"] for e in part)),
              " ".join(f"{e['outcome']} {e['place']}" for e in (part[0], part[-1])))
    _write(out / "unread.json", unread)
    if unread:
        print("unread.json", len(unread), "of which calls with أيّ", len(calls), "- from",
              unread[0]["place"], "to", unread[-1]["place"])
    print("written to", out)


def main() -> None:
    if sys.argv[1:] == ["fetch"]:
        fetch()
    elif sys.argv[1:2] == ["compare"] and len(sys.argv) <= 3:
        compare(*sys.argv[2:])
    else:
        sys.exit("usage: case_reference.py fetch | compare [folder for the results]")


if __name__ == "__main__":
    main()
