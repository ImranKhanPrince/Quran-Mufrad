#!/usr/bin/env python3
"""Quiet Focus, final: builds the HTML mockups. Word data comes from the app's own assets."""
import json, os, re
HERE = os.path.dirname(os.path.abspath(__file__))
A = os.path.join(HERE, "..", "..", "assets", "data") + os.sep
CSS = open(os.path.join(HERE, "style.css"), encoding="utf-8").read().replace("{{F}}", "file://" + os.path.join(HERE, "fonts"))
SURAH2 = json.load(open(A + "surah/002.json"))["ayahs"]
META = json.load(open(A + "meta.json"))["surahs"]
L, R = "learning", "remembered"

# state: None | "fam" (uncollected, root met) | (status, root, family, meaning); 1 known, 0 not yet, None n/a
ST = {"آمَنَ": (L, 1, 1, 0), "كِتاب": (R, 1, None, 1), "أَنفَقَ": (L, 0, 0, 1), "مُتَّقي": (L, 1, 0, 0), "يُوقِنُ": "fam"}
LEX = json.load(open(A + "lexicon.json"))["lemmas"]
DEEP = set(json.load(open(os.path.join(HERE, "deep-words.json"))))
PAUSE = re.compile("[\u06d6-\u06dc]")
arnum = lambda n: "".join("٠١٢٣٤٥٦٧٨٩"[int(c)] for c in str(n))

def svg(d, s=16, vb=16, sw=1.5):
    return (f'<svg width="{s}" height="{s}" viewBox="0 0 {vb} {vb}" fill="none" stroke="currentColor" stroke-width="{sw}" '
            f'stroke-linecap="round" stroke-linejoin="round">{d}</svg>')
DOWN = svg('<path d="M4 6.5 8 10.5l4-4"/>', 14)
RIGHT = svg('<path d="M6.5 4 10.5 8l-4 4"/>', 14)
LEFT = svg('<path d="M9.5 4 5.5 8l4 4"/>')
CHECK = svg('<path d="M3.5 8.5 6.5 11.5 12.5 4.5"/>', 15, sw=1.8)
SEARCH = svg('<circle cx="7" cy="7" r="4.25"/><path d="M10.2 10.2 13.5 13.5"/>')
PEN = svg('<path d="M3 13l.7-2.8L10.9 3a1.3 1.3 0 0 1 1.9 0l.2.2a1.3 1.3 0 0 1 0 1.9L5.8 12.3z"/>', 14, sw=1.3)
PLUS = svg('<path d="M8 3.5v9M3.5 8h9"/>')
NAV = {
    "Read": svg('<path d="M12 6.8C10 5.3 7 4.8 3.5 5.2v12.6c3.5-.4 6.5.1 8.5 1.6 2-1.5 5-2 8.5-1.6V5.2C17 4.8 14 5.3 12 6.8zM12 6.8v12.6"/>', 22, 24, 1.6),
    "Revise": svg('<rect x="4" y="7.5" width="13" height="12" rx="2"/><path d="M8 4.5h10a2 2 0 0 1 2 2v9M8 15.5h5"/>', 22, 24, 1.6),
    "Library": svg('<path d="M5 4.5v15M9.5 4.5v15M14 5l4.5 14.2"/>', 22, 24, 1.6),
    "Settings": svg('<path d="M4 8h8.5M17.5 8H20M4 16h2.5M11.5 16H20"/><circle cx="15" cy="8" r="2.5"/><circle cx="9" cy="16" r="2.5"/>', 22, 24, 1.6)}

def tb(st, size=""):
    c = f"tb {size}".strip()
    if st is None: return f'<span class="{c}"></span>'
    if st == "fam": return f'<span class="{c}"><i class="hint"></i><i class="na"></i><i class="na"></i></span>'
    if st[0] == R: return f'<span class="{c} rem"><b></b></span>'
    f = lambda v, k: f'<i class="{k} {"on" if v == 1 else "na" if v is None else "off"}"></i>'
    return f'<span class="{c}">{f(st[1], "r")}{f(st[2], "f")}{f(st[3], "m")}</span>'
def one(k, s): return f'<span class="one"><i class="{k} {s}"></i></span>'
def ui(t, cls=""): return f'<span class="ar ui {cls}" dir="rtl">{t}</span>'
def sp(root): return " ".join(root)

def word(ar, gloss, st, sel=False, gl=False, hide=False, mark=True, cls=""):
    g = f'<span class="gl">{"· · ·" if hide else gloss.strip()}</span>' if gl else ""
    return f'<span class="w{" sel" if sel else ""}{" deep" if ar in DEEP else ""}{" pw" if PAUSE.search(ar) else ""}{cls}"><span class="ar">{ar}</span>{tb(st) if mark else ""}{g}</span>'
def ayah(n, sel=None, gl=False, tr=True, hide=None, states=None):
    """hide: the lemma whose meaning is still hidden, or None"""
    a = SURAH2[n - 1]; ws = []
    has = hide and any(w[3] >= 0 and LEX[w[3]][0] == hide and (LEX[w[3]][1] >= 0 or sel is not None) for w in a["w"])
    for i, w in enumerate(a["w"]):
        lem = LEX[w[3]][0] if w[3] >= 0 else None
        ws.append(word(w[0], w[1], (states or ST).get(lem), sel == i, gl, bool(hide) and lem == hide))
    ws[-1] = f'<span class="pair">{ws[-1]}<span class="w end"><span class="ar">۝{arnum(n)}</span><span class="tb"></span></span></span>'
    t = ""
    if tr:
        t = (f'<p class="tr hid"><span>{a["t"]}</span><em>Translation hidden while you guess <b>Show</b></em></p>' if has
             else f'<p class="tr">{a["t"]}</p>')
    return (f'<article class="ayah" id="a{n}"><div class="key">2:{n}</div><div class="body"><div class="flow{" gl-on" if gl else ""}" dir="rtl">'
            f'{"".join(ws)}</div>{t}</div></article>')

STATUS = ('<div class="status"><span>9:41</span><span class="sys"><svg width="17" height="11" viewBox="0 0 17 11" fill="currentColor"><rect y="7" width="3" height="4" rx=".8"/><rect x="4.6" y="5" width="3" height="6" rx=".8"/><rect x="9.2" y="2.5" width="3" height="8.5" rx=".8"/><rect x="13.8" width="3" height="11" rx=".8"/></svg>'
          '<svg width="25" height="12" viewBox="0 0 25 12" fill="none"><rect x=".5" y=".5" width="21" height="11" rx="3" stroke="currentColor" opacity=".45"/><rect x="2" y="2" width="15" height="8" rx="1.6" fill="currentColor"/><rect x="23" y="4" width="1.6" height="4" rx=".8" fill="currentColor" opacity=".45"/></svg></span></div>')
G = '<div class="gesture"></div>'
def nav(active):
    return ('<nav class="nav"><a class="brand">' + tb((L, 1, 1, 1)) + '</a>' + "".join(
        f'<a class="item{" on" if n == active else ""}{" last" if n == "Settings" else ""}">{i}<span>{n}</span></a>' for n, i in NAV.items()) + G + '</nav>')

def surah_rows(k):
    o = []
    for s in META[:k]:
        on = s[0] == 2
        o.append(f'<a class="surow{" on" if on else ""}"><span class="n">{s[0]}</span><span class="nm"><b>{s[2]}</b><span>{s[3]} · {"ayah 3 of " if on else ""}{s[4]}</span></span>{ui(s[1])}</a>')
    return "".join(o)
SURAHS = f'<aside class="side"><div class="s-head"><div class="field">{SEARCH}<span>Surah or 2:255</span></div></div><div class="s-list">{surah_rows(15)}</div></aside>'

KEYS = [((L, 1, 1, 1), "Root, family and meaning known"), ((L, 0, 0, 0), "Learning, none known yet"), ((L, 1, None, 1), "Family does not apply"),
        ((R, 1, 1, 1), "Remembered"), ("fam", "Not collected, but you have met its root")]
def mkey(cls="", sec="sec"): return f'<section class="{sec} mkey {cls}"><div class="lab q">The marks, always root, family, meaning</div><div class="ks">' + "".join(f'<div class="k">{tb(s)}<span>{t}</span></div>' for s, t in KEYS) + '<div class="k"><span></span><span>Hold a word to collect it</span></div></div></section>'

FAM = {1: ("I", "فَعَلَ", "the plain verb"), 4: ("IV", "أَفْعَلَ", "to cause / to make (causative)"), 8: ("VIII", "اِفْتَعَلَ", "to do for oneself (reflexive)")}
def toggle(k, v, words=("Known", "Not yet")):
    if v is None: return "<span></span>"
    return f'<button class="fl {k}{" on" if v else ""}">{CHECK if v else ""}{words[0] if v else words[1]}</button>'
PL = '<span class="plus">+</span>'
def pen(t): a, _, b = t.rpartition(" "); return f'{a} <span class="nb">{b}{PEN}</span>'
def note(t, empty, tg=0): return f'<div class="note{"" if t else " empty"}{" tg2" if tg else ""}"><p>{pen(t or empty)}</p></div>'

def answers(w):
    """Contents of the three answers, shared by the panel and the flashcard."""
    if w["root"]:
        r = f'<div class="l1 rl">{ui(sp(w["root"]), "rt")}<a class="uses">{w["root_n"]}×{RIGHT}</a></div>' + note(w.get("root_note"), "Add what this root means", 1)
    else: r = '<div class="none">No root</div>'
    if w["fam"]:
        n, p, d = FAM[w["fam"]]; f = f'<div class="l1"><span class="fam-n">Family {n}</span>{ui(p, "pt")}</div><div class="sys">{d}</div>'
    else: f = '<div class="none">No verb family</div>'
    m = f'<div class="mean">{w["gloss"]}</div>' + note(w.get("morph"), "Add how it morphed" if w["root"] else "Add a note")
    return r, f, m

def panel(w, reveal="rfm", key=False, sheet=None):
    st = w["state"]; col = st not in (None, "fam")
    fl = st[1:] if col else (0 if w["root"] else None, 0 if w["fam"] else None, 0)
    rows = ""
    for k, lab, v, body in zip("rfm", ("Root", "Family", "Meaning"), fl, answers(w)):
        na = v is None
        if not na and k not in reveal:
            met = k == "r" and (w.get("met") or st == "fam" or (col and st[1] == 1))
            body = f'<button class="veil"><span>Tap to reveal</span>{"<small>Met before</small>" if met else ""}</button>'
        s = "na" if na else "on" if v else "hint" if (k == "r" and st == "fam") else "off"
        rows += f'<div class="kr"><div class="kl">{one(k, s)}<span class="lab">{lab}</span></div><div>{body}</div>{toggle(k, v)}</div>'
    hidden = any(v is not None and k not in reveal for k, v in zip("rfm", fl))
    segs = "".join(f'<span class="seg">{PL if i else ""}<span class="ar ui">{a}</span><span class="sgl">{l}{f"<small>{x}</small>" if x else ""}</span></span>' for i, (a, l, x) in enumerate(w["segs"]))
    parts = f'<section class="sec parts"><div class="lab q">Breakdown</div><div class="segs" dir="rtl">{segs}</div></section>'
    if hidden:
        rest = ('<div class="lock"><span class="lab">Grammar</span><a class="act u"><span>Show</span></a></div>'
                '<div class="lock"><span class="lab">Dictionary word</span><p>After root and family</p></div><div class="lock"><span class="lab">Forms in the Quran</span><p>After root and family</p></div>')
    else:
        gram = "".join(f'<div class="g"><span>{a}</span><b>{b}{f"<small>{c}</small>" if c else ""}</b></div>' for a, b, c in w["grammar"])
        rest = f'<section class="sec"><div class="lab q">Grammar</div><div class="grid">{gram}</div></section>'
        rest += f'<section class="sec lem"><div><div class="lab q">Dictionary word</div><p>{w["lemma_n"]}× in the Quran</p></div>{ui(w["lemma"])}</section>'
        if w.get("sarf"):
            rest += (f'<section class="sec"><div class="lab q">Forms in the Quran</div><div class="sarf" dir="rtl" style="--n:{min(5, len(w["sarf"]))}">' +
                     "".join(f'<div class="sf{" cur" if i == w.get("cur") else ""}">{ui(a)}<span>{l}</span></div>' for i, (a, l) in enumerate(w["sarf"])) + '</div></section>')
    if col and st[0] == L: acts = f'<button class="btn done">{CHECK}Collected</button><button class="btn ghost">Mark remembered</button>'
    elif col: acts = f'<button class="btn done">{CHECK}Remembered</button><button class="btn ghost">Back to learning</button>'
    else: acts = '<button class="btn primary">Collect word</button>'
    already = "" if col else '<div class="already"><span>Already know this word?</span><a class="act u"><span>Mark remembered</span></a></div>'
    sty = f' style="--sheet:{sheet}px"' if sheet else ""
    return f'''<aside class="panel"{sty}><div class="grab"><i></i></div><div class="p-scroll">
<header class="p-head"><div class="p-meta"><div class="p-tr">{w["tr"]}</div><div class="p-pos">{w["pos"]} · {w["loc"]}</div></div><div class="p-word">{ui(w["ar"])}{tb(st, "lg")}</div></header>
<section class="know"><div class="rowhead"><span class="lab q">{"Guess, then reveal" if hidden else "What you know"}</span>{'<a class="act u"><span>Reveal all</span></a>' if hidden else ""}</div>{rows}</section>
{parts}{rest}{already}{mkey() if key else ""}</div><div class="p-actions">{acts}</div>{G}</aside>'''

IMPF = [("Tense", "Present-future", "muḍāriʿ"), ("Person", "3rd masc. plural", ""), ("Voice", "Active", ""), ("Mood", "Indicative", "marfūʿ")]
SUBJ = ("ونَ", "subject pronoun", "3rd masc. pl.")
W_AMANA = dict(ar="يُؤْمِنُونَ", tr="yu'minūna", gloss="believe", pos="Verb", loc="2:3, word 2", state=ST["آمَنَ"], root="أمن", root_n=879, root_note="safety, security, being free from fear",
    fam=4, morph="safety → to give trust → to believe", segs=[("يُؤْمِنُ", "verb", "imperfect"), SUBJ], grammar=IMPF, lemma="آمَنَ", lemma_n=537, cur=1,
    sarf=[("آمَنَ", "perfect"), ("يُؤْمِنُ", "imperfect"), ("إِيمان", "verbal noun"), ("مُؤْمِن", "active participle"), ("ءَامِنْ", "command")])
W_YUQIN = dict(ar="يُوقِنُونَ", tr="yūqinūna", gloss="firmly believe", pos="Verb", loc="2:4, word 12", state="fam", root="يقن", root_n=28, fam=4, segs=[("يُوقِنُ", "verb", "imperfect"), SUBJ], grammar=IMPF, lemma="يُوقِنُ", lemma_n=12)
W_YUQIN_C = dict(W_YUQIN, state=(L, 0, 0, 0), met=1)  # the same word just after a tap has collected it
W_RAYB = dict(ar="رَيْبَ ۛ", tr="rayba", gloss="doubt", pos="Noun", loc="2:2, word 4", state=(L, 0, None, 0), root="ريب", root_n=36, fam=0, segs=[("رَيْبَ", "noun", "")], grammar=[("Status", "Accusative", "naṣb"), ("Gender", "Masculine", "")], lemma="رَيْب", lemma_n=18)
W_ANFAQ = dict(ar="يُنفِقُونَ", tr="yunfiqūna", gloss="they spend", pos="Verb", loc="2:3, word 8", state=ST["أَنفَقَ"], root="نفق", root_n=111, fam=4, segs=[("يُنفِقُ", "verb", "imperfect"), SUBJ], grammar=IMPF, lemma="أَنفَقَ", lemma_n=68, cur=1,
    sarf=[("أَنفَقَ", "perfect"), ("يُنفِقُ", "imperfect"), ("إِنفاق", "verbal noun"), ("مُنفِق", "active participle")])
W_MUTTAQ = dict(ar="لِّلْمُتَّقِينَ", tr="lil'muttaqīna", gloss="for the God-conscious", pos="Noun", loc="2:2, word 7", state=ST["مُتَّقي"], root="وقي", root_n=258, fam=8,
    segs=[("لِّ", "preposition", ""), ("لْ", "definite article", ""), ("مُتَّقِينَ", "active participle", "")], lemma="مُتَّقي", lemma_n=49, cur=2,
    grammar=[("Status", "Genitive", "jarr"), ("Number", "Plural", ""), ("Gender", "Masculine", ""), ("Type", "Definite", "with al-")],
    sarf=[("اتَّقَى", "perfect"), ("يَتَّقِى", "imperfect"), ("مُتَّقي", "active participle"), ("ٱتَّقِ", "command")])
W_MIN = dict(ar="مِن", tr="min", gloss="from", pos="Particle", loc="2:4, word 8", state=(L, None, None, 0), root="", fam=0, segs=[("مِن", "preposition", "")], grammar=[("Kind", "Preposition", "")], lemma="مِن", lemma_n=3226)

JS = r"""<script>
document.fonts.ready.then(function(){
document.querySelectorAll('.flow').forEach(function(f){            // same line breaking as spec 7.1
 var c=[].slice.call(f.children),W=f.clientWidth+.5,g=parseFloat(getComputedStyle(f).columnGap),w=c.map(e=>e.getBoundingClientRect().width),L=[[]],lw=l=>l.reduce((a,i)=>a+w[i],0)+g*(l.length-1);
 c.forEach((e,i)=>{var l=L[L.length-1];if(l.length&&lw(l)+g+w[i]>W)L.push([i]);else l.push(i)});
 if(L.length>1){var a=L[L.length-2],b=L[L.length-1];while(a.length>2&&lw(b)<.4*W&&lw(b)+g+w[a[a.length-1]]<lw(a))b.unshift(a.pop())}
 L.slice(1).forEach(l=>{var s=document.createElement('span');s.className='br';f.insertBefore(s,c[l[0]])})
 L.forEach((l,j)=>{if(l.some(i=>/[\u06D6-\u06DC]/.test(c[i].textContent))){l.forEach(i=>c[i].classList.add('ps'));var a=f.closest('.ayah');if(a&&!j)a.classList.add('ps1')}});
 var win=f.dataset.win;if(win){var t=c.findIndex(e=>e.matches('.target')),k=L.findIndex(l=>l.includes(t)),lo=Math.max(0,Math.min(k-1,L.length-3)),hi=lo+2;
  L.forEach((l,j)=>{if(j<lo||j>hi)l.forEach(i=>c[i].remove())});f.querySelectorAll('.br').forEach(e=>{var n=e.nextElementSibling,p=e.previousElementSibling;if(!n||n.matches('.br')||!p)e.remove()});}
});
document.querySelectorAll('.parts').forEach(function(p){                // breakdown: one row, or a stacked list
 var s=p.querySelector('.segs'),k=[].slice.call(s.children),t=k.reduce((a,e)=>a+e.getBoundingClientRect().width,0)+12*(k.length-1);if(t>p.clientWidth)p.classList.add('stack')});
var q=document.body.dataset.at;if(q&&innerWidth<600){var e=document.getElementById(q),s=document.querySelector('.scroll');s.style.paddingBottom='500px';s.scrollTop=e.offsetTop-s.offsetTop+(e.previousElementSibling?1:0);
 var x=document.querySelector('.w.sel'),p=document.querySelector('.panel');if(x&&p&&!p.hasAttribute('style')){var o=x.getBoundingClientRect().bottom+4-p.getBoundingClientRect().top;if(o>0)s.scrollTop+=o}}
});
</script>"""
def page(theme, body, at="", attr=""):
    return f'<!doctype html>\n<html lang="en"><head><meta charset="utf-8"><title>Mufradat</title><style>{CSS}</style></head>\n<body class="{theme}" data-at="{at}" {attr}>\n{body}\n{JS}</body></html>\n'

def reader(theme="light", sel=None, w=None, reveal="rfm", gl=False, at="", key=False, sheet=None, q=None, ay=(2, 3, 4, 5), phone_panel=True, extra="", states=None):
    hide = w["lemma"] if w and "m" not in reveal else None
    body = "".join(ayah(n, sel[1] if sel and sel[0] == n else None, gl, True, hide, states) for n in ay)
    top = (f'<header class="bar"><div class="lft"><button class="surah-btn"><span class="n">2</span>Al-Baqarah{DOWN}</button><span class="where">The Cow · 286 ayahs</span></div>'
           f'<div class="toggles"><button class="tg on"><span>Translation</span></button><button class="tg{" on" if gl else ""}"><span>Gloss</span></button></div></header>')
    style = f' style="--q:{q}px"' if q else ""
    return page(theme, f'<div class="app{"" if w else " two"}">{STATUS}{nav("Read")}{SURAHS}<main class="reader"{style}>{top}<div class="scroll">{body}</div></main>{panel(w, reveal, key, sheet) if w else ""}{extra}</div>', at)

def grade(k, lab, v, key):
    if v is None: return f'<div class="grade na"><b>{lab}</b><small>Does not apply</small></div>'
    return f'<button class="grade {k}{" on" if v else ""}"><b><span>{lab}</span>{CHECK if v else ""}</b><small><span>{"Got it" if v else "Not yet"}</span><kbd>{key}</kbd></small><i class="{"" if v else "off"}"></i></button>'
def card(theme="light", w=W_AMANA, n=3, idx=1, last=(L, 1, 0, 0), front=False, win=False, now=None):
    a = SURAH2[n - 1]; st = now or w["state"]
    ws = [word(x[0], "", None, mark=False, cls=" target" if i == idx else "") for i, x in enumerate(a["w"])]
    ws[-1] = f'<span class="pair">{ws[-1]}<span class="w end"><span class="ar">۝{arnum(n)}</span></span></span>'
    flow = f'<div class="key">Al-Baqarah 2:{n}</div><div class="flow" dir="rtl"{" data-win=1" if win else ""}>{"".join(ws)}</div>'
    if win: flow += '<a class="act u whole"><span>Show the whole ayah</span></a>'
    bar = f'<header class="rv-bar"><button class="txt">End session</button><span class="cnt"><b>4</b> of 9</span><button class="txt e">Skip</button><div class="prog"><i style="width:33.3%"></i></div></header>'
    if True:
        bd = '<span>+</span>'.join(f'{ui(x)}<span>{l}</span>' for x, l, _ in w["segs"])
        ans = answers(w)
        cells = "".join(f'<div class="ans"><div class="kl">{one(k, "na" if v is None else "on" if v else "off")}<span class="lab">{lab}</span></div><div>{b}</div></div>'
                        for k, lab, v, b in zip("rfm", ("Root", "Family", "Meaning"), st[1:], ans))
        allk = all(v is None or v for v in st[1:]); napp = sum(v is not None for v in st[1:]); gh = " ghosted" if front else ""
        link = "" if napp < 2 else "Clear" if allk else "All three" if napp == 3 else "Both"
        rv = '<button class="btn primary shown"><span>Reveal</span><kbd>Space</kbd></button>'
        acts = rv if front else '<button class="btn ghost"><span>Mark remembered</span><kbd>R</kbd></button><button class="btn primary"><span>Next word</span><kbd>Enter</kbd></button>'
        body = f'''<section class="rv-front">{flow}{"" if win else f'<p class="tr{gh}">{a["t"]}</p>'}</section><section class="rv-ans{gh}">
<div class="rv-word"><div class="lt"><div class="t">{w["tr"]}</div><div class="bd" dir="rtl">{bd}</div></div>{ui(w["ar"], "big")}</div>
<div class="rv-grid">{cells}<div class="rv-q"><span class="lab">What did you get?</span><span class="h">Tap each one you knew</span>{f'<a class="act u"><span>{link}</span></a>' if link else ""}</div>
{"".join(grade(k, lab, v, str(i + 1)) for i, (k, lab, v) in enumerate(zip("rfm", ("Root", "Family", "Meaning"), st[1:])))}</div>
<div class="then"><span>Last time</span>{tb(last)}<span>now</span>{tb(st)}<span>{"Comes back in 3 days" if allk else "Comes back soon"}</span></div>
<div class="rv-actions">{acts}</div></section>{f'<div class="rv-actions one-b ph">{rv}</div>' if front else ""}'''
    return page(theme, f'<div class="app two session">{STATUS}{nav("Revise")}<main class="rv">{bar}<div class="rv-body"><div class="rv-col">{body}</div></div>{G}</main></div>')

# the 14 collected words: gloss, lemma, root, kind, state. Glosses and counts are the lexicon's.
LIB = [("believed", "آمَنَ", "أمن", "Family IV · verb", ST["آمَنَ"]), ("he spends", "أَنفَقَ", "نفق", "Family IV · verb", ST["أَنفَقَ"]),
       ("the righteous", "مُتَّقي", "وقي", "Family VIII · active participle", ST["مُتَّقي"]), ("a book", "كِتاب", "كتب", "noun", ST["كِتاب"]),
       ("certainly", "يَقِين", "يقن", "noun", (L, 1, None, 1)), ("faith", "إِيمان", "أمن", "Family IV · verbal noun", (L, 1, 0, 1)),
       ("favored", "أَنْعَمَ", "نعم", "Family IV · verb", (L, 1, 0, 1)), ("those who earned wrath", "مَغْضُوب", "غضب", "Family I · passive participle", (L, 1, 1, 1)),
       ("astray", "ضالّ", "ضلل", "Family I · active participle", (L, 0, 1, 1)), ("trustworthy", "أَمِين", "أمن", "noun", (L, 1, None, 1)),
       ("a path", "صِراط", "صرط", "noun", (R, 1, None, 1)), ("believers", "مُؤْمِن", "أمن", "Family IV · active participle", (R, 1, 1, 1)),
       ("I worship", "عَبَدَ", "عبد", "Family I · verb", (R, 1, 1, 1)), ("lord", "رَبّ", "ربب", "noun", (R, 1, None, 1))]
def start(theme="light"):
    ws = "".join(ui(x[1]) for x in LIB if x[4][0] == L)
    return page(theme, f'''<div class="app two">{STATUS}{nav("Revise")}<main class="st stp"><h1 class="h1">Revise</h1><div class="cen"><div class="waiting" dir="rtl">{ws}</div>
<h2>9 words are ready</h2><p class="p">About 3 minutes. Stop whenever you like, the rest will wait.</p><div class="seg2"><button class="on">5 words</button><button>All 9</button></div></div><button class="btn primary">Start</button></main></div>''')
def summary(theme="light"):
    s = "".join(f'<div class="s">{one(k, "on")}<b>{t}</b><span class="sub">{c}</span></div>' for k, t, c in (("r", "Root", "7 of 9"), ("f", "Family", "4 of 6"), ("m", "Meaning", "8 of 9")))
    c = "".join(f'<div class="c"><span>{t}</span>{ui(a)}</div>' for a, t in (("آمَنَ", "meaning, new today"), ("أَنفَقَ", "root, new today")))
    return page(theme, f'''<div class="app two session">{STATUS}{nav("Revise")}<main class="st rv"><div class="cen"><h2>9 words revised</h2><p class="p">You knew more than last time on two of them.</p><div class="sum">{s}</div><div class="chg">{c}</div></div>
<div class="rv-actions" style="width:100%"><button class="btn ghost">Another round</button><button class="btn primary">Done</button></div>{G}</main></div>''')

def library(theme="light", w=None, view="Words"):
    seg = f'<div class="seg2"><button class="{"on" if view == "Words" else ""}">Words</button><button class="{"on" if view != "Words" else ""}">Roots</button></div>'
    mk = lambda t, c, k=0, on=0: f'<button class="chip{" on" if on else ""}">{"<i></i>" if k else ""}<span>{t}</span><span class="c">{c}</span></button>'
    op = lambda t, c, k=0, on=0: f'<a class="fopt{" on" if on else ""}{"" if k else " s"}">{"<i></i>" if k else ""}<span>{t}</span><span class="c">{c}</span></a>'
    st, ms = [("All", 14, 0, 1), ("Learning", 9), ("Remembered", 5)], [("Root", 2, 1), ("Family", 4, 1), ("Meaning", 2, 1)]
    find = f'<div class="field">{SEARCH}<span>Arabic, meaning or root</span></div>'
    pane = f'<aside class="side"><div class="fpane"><h1 class="h1">My words</h1><p class="sub">14 words from 11 roots</p>{seg}{find}{"".join(op(*x) for x in st)}<div class="lab">Missing</div>{"".join(op(*x) for x in ms)}</div></aside>'
    if view == "Words":
        rows = "".join(f'<li class="wr{" on" if w and lem == w["lemma"] else ""}"><div><div class="mn">{g}</div><div class="mt">{ui(sp(r))}<span>{ty}{" · remembered" if s[0] == R else ""}</span></div></div>'
                       f'<span class="rtc ar" dir="rtl">{sp(r)}</span><div class="lm">{ui(lem)}{tb(s)}</div></li>' for g, lem, r, ty, s in LIB)
        chips = f'<div class="chips"><div class="crow">{"".join(mk(*x) for x in st)}</div><div class="crow"><span class="lab lead">Missing</span>{"".join(mk(*x) for x in ms)}</div></div>'
    else:
        g = {}
        for x in LIB: g.setdefault(x[2], []).append(x)
        tot = {"أمن": 15, "نفق": 9, "وقي": 8, "كتب": 7, "يقن": 5, "نعم": 9, "غضب": 5, "ضلل": 8, "صرط": 1, "عبد": 6, "ربب": 4}
        rows = "".join(f'<li class="wr rr"><div><div class="{"mn" if r == "أمن" else "sub"}">{"safety, security, being free from fear" if r == "أمن" else "Add what this root means"}</div>'
                       f'<div class="lt2">{len(v)} of {tot[r]} words collected</div></div>{ui(sp(r))}</li>' for r, v in g.items()); chips = '<div style="height:12px"></div>'
    return page(theme, f'''<div class="app{"" if w else " two"}">{STATUS}{nav("Library")}{pane}<main class="lb"><div class="lb-bar only-x">All words<span>Newest first</span></div>
<header class="lb-head"><h1 class="h1">{"My words" if view == "Words" else "My roots"}</h1>{seg}<p class="sub">14 words from 11 roots</p></header>{find}{chips}<ul class="wl">{rows}</ul></main>{panel(w) if w else ""}</div>''', attr='data-lib=1')

ROOTS = [(4, [("آمَنَ", "verb", "believed", 537, ST["آمَنَ"]), ("مُؤْمِن", "active participle", "believers", 202, (R, 1, 1, 1)), ("إِيمان", "verbal noun", "faith", 45, (L, 1, 0, 1)), ("مُؤْمِنَة", "active participle", "believing", 28, None)]),
         (1, [("أَمِنَ", "verb", "entrusts", 20, None), ("آمِن", "active participle", "secure", 16, None), ("آمِنَة", "active participle", "secure", 1, None), ("مَأْمُون", "passive participle", "to be felt secure", 1, None)]),
         (8, [("اؤْتُمِنَ", "verb", "is entrusted", 1, None)]),
         (0, [("أَمِين", "noun", "trustworthy", 14, (L, 1, None, 1)), ("أَمْن", "noun", "security", 5, None), ("أَمانَة", "noun", "of their trusts", 4, None), ("أَمَنَة", "noun", "security", 2, None), ("أَمانَت", "noun", "his trust", 2, None), ("مَأْمَن", "noun", "his place of safety", 1, None)])]
def root(theme="light", w=None):
    out = ""
    for f, rows in sorted(ROOTS, key=lambda x: x[0] or 99):
        rs = "".join(f'<li class="fr{"" if s else " un"}{" on" if w and lem == w["lemma"] else ""}"><span class="sl">{CHECK if s else PLUS}</span><div class="ty">{g or ty}{f"<small>{ty}</small>" if g else ""}</div><span class="ct">{c}×</span><div class="lm">{ui(lem)}{tb(s) if s else ""}</div></li>' for lem, ty, g, c, s in rows)
        tot = sum(r[3] for r in rows); times = f"{tot} use{'s' if tot > 1 else ''}"
        if f: h = f'<span class="hl"><span class="rom">{FAM[f][0]}</span> {ui(FAM[f][1])}</span><div class="c">{times}</div><div class="d">{FAM[f][2]}</div>'
        else: h = f'<span class="hl"><span class="rom" style="font-size:21px">Other nouns</span></span><div class="c">{times}</div><div class="d">no verb family</div>'
        out += f'<section class="fam"><div class="fam-h">{h}</div><ul class="fam-rows">{rs}</ul></section>'
    return page(theme, f'''<div class="app{"" if w else " two"}">{STATUS}{nav("Library")}<main class="rp"><header class="rp-bar"><a class="back">{LEFT}<span>Roots</span></a></header><div class="rp-body">
<section class="hero"><div><div class="lab q">What this root means to you</div><div class="rn">safety, security, being free from {pen('fear')}</div></div><div class="letters ar" dir="rtl">أ م ن</div></section>
<div class="stats"><span><b>879</b> uses</span><span><b>15</b> words</span><span><b>4</b> collected</span><span class="met">{one("r", "on")}Root known</span></div>{out}</div></main>{panel(w) if w else ""}</div>''')

def settings(theme="light"):
    sw = lambda t, on, s="": f'<div class="sr"><span>{t}{f"<small>{s}</small>" if s else ""}</span><span class="sw{" on" if on else ""}"></span></div>'
    return page(theme, f'''<div class="app two">{STATUS}{nav("Settings")}<main class="set"><h1 class="h1">Settings</h1><div class="set-b">
<section class="sg"><div class="lab q">Backup</div><div class="sr" style="min-height:44px"><span>Saved 2 minutes ago<small>Every change is saved on this phone by itself</small></span></div><p class="path" style="margin-top:4px">Documents/Mufradat/mufradat-backup.json</p>
<div class="two-b"><button class="btn ghost">Export a copy</button><button class="btn ghost">Import</button></div></section>
<section class="sg"><div class="lab q">Reading</div>{sw("Collect on tap", 1, "Tapping a word adds it to your words")}{sw("Translation", 1)}{sw("Gloss under each word", 0)}{sw("Guess first", 1, "Root, family and meaning start hidden")}</section>
<section class="sg"><div class="lab q">Appearance</div><div class="sr"><span>Theme</span><div class="seg2"><button class="on">System</button><button>Light</button><button>Dark</button></div></div>
<div class="slider"><span>Arabic size</span><div class="tk"><i></i><u></u></div><span>100%</span></div><div class="sample"><div class="ar" dir="rtl">ذَٰلِكَ ٱلْكِتَـٰبُ لَا رَيْبَ</div></div></section>
<section class="sg"><div class="sr"><span>The marks</span><span class="val">{tb((L, 1, 1, 1))}{RIGHT}</span></div><div class="sr"><span>Text, fonts and licences</span><span class="val">{RIGHT}</span></div></section></div></main></div>''')
def surahs(theme="light"):
    return page(theme, f'<div class="app two">{STATUS}{nav("Read")}<main class="lb"><header class="rp-bar"><a class="back">{LEFT}<span>2:3</span></a></header><header class="lb-head" style="padding-top:0"><h1 class="h1">Surahs</h1></header><div class="field">{SEARCH}<span>Surah or 2:255</span></div><div style="padding:8px 14px">{surah_rows(12)}</div></main></div>')

ST_C = dict(ST, **{"يُوقِنُ": (L, 0, 0, 0)})
SNACK = '<div class="snack"><span>Collected &nbsp;يُوقِنُونَ</span><b>Undo</b></div>'
SNACK_A = SNACK.replace("snack", "snack act-bar")
O = {"reader-phone": (reader(sel=(3, 1), w=W_AMANA, reveal="rf", at="a3"), 390, 844), "reader-phone-dark": (reader("dark", gl=True), 390, 844),
 "reader-tablet": (reader(sel=(4, 11), w=W_YUQIN_C, reveal="", key=True, states=ST_C, extra=SNACK), 834, 1194), "reader-desktop": (reader(sel=(3, 1), w=W_AMANA), 1440, 900),
 "reader-tablet-landscape": (reader(sel=(2, 6), w=W_MUTTAQ), 1194, 834), "revise-phone": (card(), 390, 844), "revise-desktop": (card(), 1440, 900),
 "revise-start-phone": (start(), 390, 844), "library-phone": (library(), 390, 844), "library-desktop": (library(w=W_ANFAQ), 1440, 900),
 "root-tablet": (root(), 834, 1194), "root-phone": (root(), 390, 844), "settings-phone": (settings(), 390, 844)}
W_KTB = dict(ar="فَٱكْتُبُوهُ ۚ", tr="fa-uk'tubūhu", gloss="then write it", state=(L, 1, 0, 1), root="كتب", root_n=319, fam=1, segs=[], pos="", loc="")
DARK_ST = dict(ST)
DENSE = {l[0]: (R, 1, None, 1) for l in LEX if l[0] in ("ذا", "الَّذِي", "فِي", "إِلَى", "ما", "لا")}
DENSE.update({"آمَنَ": (L, 1, 1, 0), "كِتاب": (R, 1, None, 1), "أَنفَقَ": (L, 0, 0, 1), "مُتَّقي": (L, 1, 0, 0), "يُوقِنُ": "fam", "رَيْب": (L, 1, None, 0), "هُدًى": (L, 1, None, 1), "غَيْب": (L, 0, None, 0), "أَقامَ": (L, 1, 1, 1),
 "صَلاة": (R, 1, None, 1), "رَزَقَ": (L, 1, 0, 1), "مِن": (L, None, None, 1), "أَنزَلَ": (L, 0, 0, 0), "قَبْل": (L, 1, None, 1), "آخِر": (L, 1, None, 0), "هُمْ": (L, None, None, 0), "عَلَى": (R, None, None, 1), "رَبّ": (L, 1, None, 1), "مُفْلِح": "fam"})
X = {"reader-phone-sheet-dark": (reader("dark", sel=(3, 1), w=W_AMANA, reveal="rf", at="a3"), 390, 844), "reader-phone-sheet-full": (reader(sel=(3, 1), w=W_AMANA, at="a3", sheet=776), 390, 844),
 "reader-phone-collect": (reader(sel=(4, 11), w=W_YUQIN_C, reveal="", key=True, at="a4", states=ST_C, extra=SNACK_A), 390, 844), "reader-phone-particle": (reader(sel=(4, 7), w=W_MIN, at="a4"), 390, 844),
 "reader-phone-pause": (reader(sel=(2, 3), w=W_RAYB, reveal="", at="a2", states=dict(ST, **{"رَيْب": (L, 0, None, 0)})), 390, 844), "root-tablet-pane": (root(w=W_AMANA), 834, 1194), "library-tablet-pane": (library(w=W_ANFAQ), 834, 1194), "revise-front-tablet": (card(front=True), 834, 1194),
 "reader-phone-dense": (reader(states=DENSE), 390, 844), "reader-phone-dense-dark": (reader("dark", states=DENSE), 390, 844), "reader-phone-largest": (reader(q=48, gl=True), 390, 844), "reader-phone-smallest": (reader(q=24, states=DENSE), 390, 844),
 "reader-phone-2-7": (reader(ay=(7, 282), extra=SNACK, states=dict(ST, **{"عَظِيم": (L, 1, None, 1), "غِشاوَة": (L, 0, None, 0)})), 390, 844), "reader-tablet-dark": (reader("dark", sel=(4, 11), w=W_YUQIN, reveal="", key=True), 834, 1194), "reader-desktop-dark": (reader("dark", sel=(3, 1), w=W_AMANA), 1440, 900),
 "revise-front-phone": (card(front=True), 390, 844), "revise-front-long-phone": (card(w=W_KTB, n=282, idx=9, front=True, win=True), 390, 844), "revise-phone-dark": (card("dark"), 390, 844), "revise-tablet": (card(now=(L, 0, 0, 0)), 834, 1194),
 "revise-na-phone": (card(w=dict(W_AMANA, ar="ٱلْكِتَـٰبُ", tr="l-kitābu", gloss="(is) the book", state=(L, 1, None, 1), root="كتب", root_n=319, root_note="", morph="", fam=0, segs=[("ٱلْ", "definite article", ""), ("كِتَٰبُ", "noun", "")]), n=2, last=(L, 0, None, 1)), 390, 844),
 "revise-summary-phone": (summary(), 390, 844), "revise-start-desktop": (start(), 1440, 900), "library-phone-dark": (library("dark"), 390, 844), "library-tablet": (library(), 834, 1194), "roots-phone": (library(view="Roots"), 390, 844), "surahs-phone": (surahs(), 390, 844),
 "root-tablet-dark": (root("dark"), 834, 1194), "root-desktop": (root(), 1440, 900), "settings-phone-dark": (settings("dark"), 390, 844)}
os.makedirs(os.path.join(HERE, "html"), exist_ok=True); os.makedirs(os.path.join(HERE, "extras"), exist_ok=True)
jobs = []
for d, pre in ((O, ""), (X, "extras/")):
    for k, (h, w, hh) in d.items():
        open(os.path.join(HERE, "html", k + ".html"), "w", encoding="utf-8").write(h); jobs.append(f"{pre}{k} {k} {w} {hh}")
open(os.path.join(HERE, "scratch", "jobs.txt"), "w").write("\n".join(jobs) + "\n")
print(len(jobs), "pages")
