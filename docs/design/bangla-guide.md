# Bangla guide for اقرأ (ইকরা)

For every translator of this round. Each term is decided once; do not vary it. Where a good second choice exists it is in the last column, only so that the owner can overrule it in one place.
**Facts** are marked [F] (read in the code or data, or measured). Everything else is a decision of this guide.

## 1. Voice

One careful teacher speaking quietly to one adult learner. Short, warm, exact. Never childish, never official.

| Rule | Do | Not |
|---|---|---|
| Address the user as আপনি, but leave the pronoun out where the verb shows it | শব্দে চাপুন | আপনি শব্দে চাপুন; শব্দে চাপো |
| Chalito only, the words people speak | পরে দেখুন, এখনো না | পরবর্তীতে অবলোকন করুন, অদ্যাবধি |
| Buttons and links: imperative in -উন, 1 to 3 words, no stop | শুরু করুন, সব দেখুন | শুরু, শুরু করতে এখানে চাপুন |
| **The learner's own state is said in his voice**, first person, no pronoun | জানি, এখনো না, পেরেছি, শিখছি, আবার শিখব | আপনি জানেন, জ্ঞাত |
| Titles, tabs, section labels: nouns, no stop | সংগ্রহ, অভিধান | সংগ্রহ। |
| Full sentences end with the danda, without a space before it | পরে আবার চেষ্টা করুন। | চেষ্টা করুন । / করুন. |
| Messages say what happened, then what to do. Passive without blame | শেষ পরিবর্তনগুলো সেভ করা যায়নি। | আপনি সেভ করতে ব্যর্থ হয়েছেন |
| Questions in dialogs name the thing; the buttons answer with a verb | শব্দটি বাদ দেবেন? · রেখে দিন / বাদ দিন | আপনি কি নিশ্চিত? · হ্যাঁ / না |
| Empty states: one sentence, at most one action | পড়ার সময় যে শব্দ সংগ্রহে রাখবেন, তা এখানে থাকবে। | এখানে কিছু নেই! |
| No pressure (spec 1.6): nothing is overdue, lost, or late | অপেক্ষায় আছে, আবার আসবে | বাকি পড়েছে, পিছিয়ে আছেন, ব্যর্থ, ভুল হয়েছে |
| Praise is a plain fact | গতবারের চেয়ে বেশি পেরেছেন। | দারুণ! অসাধারণ! |
| No exclamation marks, no emoji, no দয়া করে, no অনুগ্রহ করে, no কেবলমাত্র | | |

What the English copy rules (spec 10) become: "sentence case" falls away (Bangla has no capitals: drop every `toUpperCase`, `toLowerCase`, `_capitalise` on Bangla strings). "No upper-case labels" falls away. " · " between facts stays. "×" after counts stays in number columns only (section 3). No exclamation marks: stays.

**Spelling.** Bangla Academy rules, with these fixed: কুরআন, সূরা, আয়াত, আল্লাহ, আরবি, বাংলা, ইংরেজি, শ্রেণি, এখনো, আরও, কোনো, ভালো, হলো, করুন, জানুয়ারি. কী asks "what", কি asks yes or no. Negatives: যায়নি, হয়নি joined; করে না, নেই apart. Classifier joined to its noun: শব্দটি, শব্দগুলো (never সমূহ).
**Encoding.** Everything NFC (so য়, ড়, ঢ় are two code points each, ো is one). Let a test check it; typed search text must be brought to the same form.

## 2. Glossary

### 2a. How Arabic terms are written in Bangla letters
- ض ظ ز ذ → য (যমীর, যরফ, মুযাফ, জযম); ج → জ; س ص ث → স; ش → শ; ط ت → ত; ح ه → হ; ق ك → ক; خ → খ; غ → গ; و (w) → ও / ওয়া.
- Long ī → ী, long ū → ূ after a consonant (যমীর, মাজরূর, মানসূব); after a vowel ই / উ (মাফউল).
- ʿayn and hamza only where leaving them out misreads: a raised comma ’ (U+2019, **never** the ASCII '): ফে’ল, মা’রিফা, তা’কীদ, মারফূ’. At the start of a word: nothing.
- Genitive link is -ে : হারফে জার, ইসমে ফায়েল, নূনে তা’কীদ.
- Well-known names keep their known spelling even against these rules.

### 2b. The interface
| English | Bangla | Note / second choice |
|---|---|---|
| Iqra (app) | ইকরা | the logo and launcher stay اقرأ |
| Read (tab) | পড়ুন | |
| Revise (tab, title); to revise | রিভিশন; রিভিশন দিন | everyone says it. Second: ঝালাই |
| Library (tab) | সংগ্রহ | goes with সংগ্রহে রাখা. Second: লাইব্রেরি |
| Dictionary | অভিধান | |
| Settings | সেটিংস | |
| Statistics (new page) | পরিসংখ্যান | |
| Language; Bangla; English; word | ভাষা; বাংলা; English; শব্দ | each language in its own name, in both modes |
| My words / My roots / All words / All roots | আমার শব্দ / আমার মূল / সব শব্দ / সব মূল | |
| root | মূল | Second: মাদ্দা, ধাতু. **So never use মূল as "main" or "original"**: say আসল, প্রধান |
| family | বাব | see 2c |
| meaning | অর্থ | |
| gloss (reader toggle); Gloss under each word | শব্দার্থ; প্রতিটি শব্দের নিচে অর্থ | |
| translation | অনুবাদ | |
| tafsir | তাফসীর | |
| ayah, surah, the Quran | আয়াত, সূরা, কুরআন | |
| place (where a word occurs) | জায়গা | counted: টি |
| use, "90×" | বার | no টি: ৯০ বার |
| to collect; Collect word | সংগ্রহে রাখা; সংগ্রহে রাখুন | |
| Collected (state) / not collected | সংগ্রহে আছে / সংগ্রহে নেই | undo bar: সংগ্রহে রাখা হলো: يُوقِنُونَ |
| Learning | শিখছি | |
| Remembered; Mark remembered | মুখস্থ; মুখস্থ হয়েছে | Second: মনে আছে (but that reads like "Got it") |
| Marked remembered | মুখস্থ বলে রাখা হলো | |
| Back to learning | আবার শিখব | |
| Known / Not yet (word panel) | জানি / এখনো না | |
| Root known / Root not known yet | মূল জানা / মূল এখনো অজানা | short: মূল অজানা |
| Got it / Not yet (card) | পেরেছি / এখনো না | never ভুল, পারিনি |
| Does not apply | প্রযোজ্য নয় | |
| Missing (filter) | এখনো অজানা | list title: মূল ও অর্থ এখনো অজানা |
| Met before; you have met its root | আগে দেখা; এর মূল আগে দেখেছেন | |
| to guess; Guess first; Guess, then reveal | ভাবা; আগে ভাবুন; আগে ভাবুন, পরে দেখুন | not অনুমান: thinking, not betting |
| Reveal; Reveal all; Tap to reveal | দেখুন; সব দেখুন; দেখতে চাপুন | |
| Show / hide | দেখুন / আড়াল করুন | hidden: আড়ালে |
| tap / hold (long press) | চাপুন / চেপে ধরুন | one word for touch and mouse. Second: ট্যাপ করুন |
| note; Add a note | নোট; নোট লিখুন | |
| Add what this root means / how it morphed | মূলটির অর্থ লিখুন / শব্দটি কীভাবে বদলেছে, লিখুন | |
| Breakdown; Grammar; Dictionary word | শব্দের অংশ; ব্যাকরণ; অভিধানের রূপ | |
| Forms in the Quran | কুরআনে যেসব রূপ আছে | |
| letter (of a root) | অক্ষর | not হরফ: too near হারফ |
| session; End session; Skip; Next word; Finish | রিভিশন; শেষ করুন; এড়িয়ে যান; পরের শব্দ; শেষ করুন | no word সেশন. Skip is not বাদ দিন |
| Start / Practise / Another round / Done | শুরু করুন / অনুশীলন করুন / আরেকবার / হয়ে গেছে | |
| Comes back (a word) | আবার আসবে | 6.3 |
| backup; import; export; file | ব্যাকআপ; ইমপোর্ট; এক্সপোর্ট; ফাইল | verbs with করুন |
| Export a copy (the button, and where a text names it) | এক্সপোর্ট করুন | no কপি: beside ইমপোর্ট করুন at 320 wide it would be shrunk |
| save, saved | সেভ করা, সেভ হয়েছে | Second: সংরক্ষণ |
| copy, folder, storage | কপি, ফোল্ডার, স্টোরেজ | |
| browser, phone, app, internet | ব্রাউজার, ফোন, অ্যাপ, ইন্টারনেট | |
| search; Clear search; filters; Clear filters | খুঁজুন; লেখা মুছুন; ফিল্টার; ফিল্টার তুলে দিন | |
| No words match.; Open the reader; Open root page | কোনো শব্দ মেলেনি।; কুরআন খুলুন; মূলের পাতা খুলুন | page: পাতা |
| Undo / Details / Try again / OK / Cancel / Close | ফিরিয়ে নিন / বিস্তারিত / আবার চেষ্টা করুন / ঠিক আছে / থাক / বন্ধ করুন | Cancel, second: বাতিল |
| Keep / Remove / Replace | রেখে দিন / বাদ দিন / বদলে দিন | deleted: মুছে যাবে |
| Back; Back to Roots | ফিরে যান; ফিরে যান: মূল | 6.2 |
| Appearance; Theme: System, Light, Dark | চেহারা; থিম: ফোনের মতো, হালকা রং, গাঢ় রং | on the web: সিস্টেমের মতো. হালকা alone is a grammar term here |
| Arabic font, Arabic size; Madinah, Amiri | আরবি ফন্ট, আরবি লেখার আকার; মাদানী, আমিরি | |
| Reading (section); Collect on tap | পড়া; চাপলেই সংগ্রহে | |
| Newest first; A to Z; Most used; Text, fonts and licences | নতুনগুলো আগে; আরবি বর্ণক্রম; বেশি ব্যবহৃত; লেখা, ফন্ট ও লাইসেন্স | |
| Meaning of particles and pronouns (new switch) | হারফ ও যমীরের অর্থ | subtitle: শব্দের অংশে হারফ ও যমীরের অর্থ দেখাবে |
| See pictures on Google (new, long press) | গুগলে ছবি দেখুন | hint: অর্থে চেপে ধরলে গুগলে ছবি খুলবে |
| Tafsir of this ayah (new) | এই আয়াতের তাফসীর | |
| streak, score, goal | avoid (spec 1.6 forbids streaks) | level, stage: ধাপ |

**The marks.** "The marks, always root, family, meaning" → চিহ্নের ক্রম: মূল, বাব, অর্থ. Title "The marks" → চিহ্নগুলো. Rows: মূল, বাব ও অর্থ জানা · শিখছি, এখনো কোনোটি জানা নয় · বাব প্রযোজ্য নয় · মুখস্থ · সংগ্রহে নেই, তবে মূল আগে দেখেছেন. Under them: সংগ্রহে রাখতে শব্দটি চেপে ধরুন. The order root, family, meaning never changes.

### 2c. Family: বাব
"Family IV" → **বাব ৪**. Why: বাব is the word every Bangladeshi book of sarf uses for these patterns; পরিবার is a literal copy nobody uses for verbs, and ফর্ম says nothing. Its danger: madrasa books number differently (they count the six vowel patterns of family I, নাসারা, দারাবা …, as babs, and name the others by their verbal noun). So the number never stands alone for long: the pattern in Arabic stands beside it (it does already), and the opened explanation gives the name.

| | Title | Name | Short line (panel, card, root page) | English |
|---|---|---|---|---|
| I | বাব ১ | মুজাররাদ | সাদামাটা ক্রিয়া | the plain verb |
| II | বাব ২ | তাফঈল | জোর দিয়ে বা বারবার করা, কিংবা করানো | to do it intensely, or make someone do it |
| III | বাব ৩ | মুফাআলা | কারও সঙ্গে বা কারও প্রতি করা | to do it with or towards someone |
| IV | বাব ৪ | ইফআল | করানো, ঘটানো | to cause / to make |
| V | বাব ৫ | তাফা’উল (تَفَعُّل) | নিজের ওপর, ধাপে ধাপে করা | to do it to oneself, step by step |
| VI | বাব ৬ | তাফাউল (تَفَاعُل) | পরস্পর করা | to do it to one another |
| VII | বাব ৭ | ইনফিআল | নিজে থেকে হয়ে যাওয়া | it happens to the subject |
| VIII | বাব ৮ | ইফতিআল | নিজের জন্য করা | to do for oneself |
| IX | বাব ৯ | ইফইলাল | কোনো রং বা গুণ ধারণ করা | to take on a colour or trait |
| X | বাব ১০ | ইস্তিফআল | চাওয়া, খোঁজা | to seek it or ask for it |

V and VI are told apart by the Arabic only: always print it with the name. "No verb family" → কোনো বাব নেই. "Outside the ten families" → দশ বাবের বাইরে. "a four-letter pattern" → চার অক্ষরের ওজন. "a rare pattern for colours" → রঙের একটি বিরল ওজন. Pattern = ওজন. "Other nouns" → অন্যান্য ইসম.

### 2d. Kinds of word (`_nounKindLabels`, `kindLabel`, `segmentLabel`)
Policy: the Arabic term in Bangla letters where learners meet it in lesson one; plain Bangla where the Arabic name is rare.

| English | Bangla | Note |
|---|---|---|
| verb / noun / particle | ফে’ল / ইসম / হারফ | school Bangla: ক্রিয়া, বিশেষ্য, অব্যয়. Running prose about meaning may say ক্রিয়া |
| adjective | সিফাত | বিশেষণ |
| active / passive participle | ইসমে ফায়েল / ইসমে মাফউল | |
| verbal noun | মাসদার | |
| proper noun | আলম (নাম) | in a remark: নাম |
| pronoun | যমীর | সর্বনাম |
| subject / object / possessive pronoun | কর্তা-যমীর / কর্ম-যমীর / মালিকানার যমীর | |
| demonstrative; relative pronoun | ইসমে ইশারা; ইসমে মাওসূল | |
| time adverb; location adverb | যরফে যামান; যরফে মাকান | |
| verb-like noun | ইসমে ফে’ল | |
| disconnected letters | হুরূফে মুকাত্তাআত | |
| perfect / imperfect / imperative, command | মাযী / মুযারে / আমর | |
| passive perfect / passive imperfect | মাজহূল মাযী / মাজহূল মুযারে | |
| Form in the Quran | কুরআনের রূপ | |

### 2e. Particles (`_particleLabels`, all 38, and the nūn)
| Tag | Bangla | Tag | Bangla |
|---|---|---|---|
| P preposition | হারফে জার | CONJ conjunction | হারফে আতফ |
| DET definite article | আলিফ-লাম | NEG negative | না-বোধক হারফ |
| EMPH emphatic lām | লামে তা’কীদ | nūn of emphasis | নূনে তা’কীদ |
| COND conditional | শর্তের হারফ | RSLT result | শর্তের জবাবের হারফ |
| INTG question | প্রশ্নের হারফ | ANS answer | জবাবের হারফ |
| ADDR address suffix | সম্বোধনের কাফ | VOC vocative | হারফে নিদা |
| SUB subordinating | মাসদারের হারফ | ACC inna and sisters | ইন্না ও তার বোনেরা |
| RES restriction | সীমিত করার হারফ | EXP exceptive | ব্যতিক্রমের হারফ |
| DIST distance lām | দূরত্বের লাম | ATT attention | সতর্ক করার হারফ |
| CERT certainty | নিশ্চয়তার হারফ | PRO prohibition | নিষেধের হারফ |
| PRP lām of purpose | উদ্দেশ্যের লাম | IMPV lām of command | আদেশের লাম |
| CIRC circumstantial wāw | অবস্থার ওয়াও | COM comitative wāw | সঙ্গের ওয়াও |
| SUP supplemental | অতিরিক্ত হারফ | PREV preventive mā | বাধাদানের মা |
| FUT future | ভবিষ্যতের হারফ | RET retraction | কথা ফেরানোর হারফ |
| CAUS cause | কারণের হারফ | EXL explanation | বিশদ করার হারফ |
| AMD amendment | সংশোধনের হারফ | INC inceptive | সূচনার হারফ |
| INT interpretation | ব্যাখ্যার হারফ | EXH exhortation | তাগিদের হারফ |
| SUR surprise | আকস্মিকতার হারফ | AVR aversion | ধমকের হারফ |
| EQ equalization | সমতার হামযা | REM resumption | নতুন বাক্যের হারফ |
| INL | হুরূফে মুকাত্তাআত | only for stress | শুধু জোর দিতে |

**The owner's light and heavy harf** (the app has no such labels today [F: pieces.md 10]). Reading of his words, to be confirmed by him:

| His words | What it is | Bangla |
|---|---|---|
| harf of jar | prepositions | হারফে জার |
| harf of nasb | إِنَّ and sisters, before a noun | হারফে নাসব |
| light harf | makes the muḍāriʿ manṣūb: أَنْ، لَنْ، كَيْ … | হালকা করার হারফ (নাসব) |
| lighter / lightest harf | makes it majzūm: لَمْ، لَمَّا، لا of prohibition, lām of command, إِنْ | সবচেয়ে হালকা করার হারফ (জযম) |
| heavy, heavier | **not certain.** Perhaps the two nūns of emphasis (khafīfa, thaqīla) | নূনে খাফীফা (হালকা নূন), নূনে সাকীলা (ভারী নূন) |

ইন্না ও তার বোনেরা is the kind, হারফে নাসব is what it does; the label shows the kind, the explanation the effect.

### 2f. The Grammar section (`grammarFacts`)
Value = Arabic term, remark = plain Bangla. This turns the English order round ("Nominative · rafʿ") because here the Arabic term is the one learned.

| Label | Values: value · remark |
|---|---|
| Status → অবস্থা | মারফূ’ · কর্তার রূপ; মানসূব · কর্মের রূপ; মাজরূর · সম্বন্ধের রূপ |
| Number → বচন | একবচন · ওয়াহিদ; দ্বিবচন · তাসনিয়া; বহুবচন · জমা |
| Gender → লিঙ্গ | পুংলিঙ্গ · মুযাক্কার; স্ত্রীলিঙ্গ · মুয়ান্নাস |
| Type → ধরন | মা’রিফা · নির্দিষ্ট; with ال: মা’রিফা · আলিফ-লামসহ; proper noun: মা’রিফা · নাম; to a pronoun: মা’রিফা · যমীরের মুযাফ; নাকিরা · অনির্দিষ্ট; মুযাফ বা তানবীন ছাড়া |
| Tense → কাল | মাযী · অতীত; মুযারে · বর্তমান ও ভবিষ্যৎ; আমর · আদেশ |
| Person → পুরুষ | গায়েব (3rd), হাযির (2nd), মুতাকাল্লিম (1st), then gender, then number |
| Voice → বাচ্য | মা’রূফ · কর্তৃবাচ্য; মাজহূল · কর্মবাচ্য |
| Mood → অবস্থা | মারফূ’ · স্বাভাবিক; মানসূব · হালকা; মাজযূম · সবচেয়ে হালকা; নূনে তা’কীদ · জোর দেওয়া |
| Kind → ধরন | the label of 2d or 2e |

- Number and gender keep the Bangla word first: everyone knows it. Status and Mood share one word, as ই’রাব does in Arabic; they never appear together [F: nouns get Status, verbs get Mood].
- কর্তার রূপ, কর্মের রূপ name the case as "nominative" does; they do not claim that the word *is* the subject or object. Do not write কর্তা alone.
- The states themselves, in prose: রফ’, নাসব, জার, জযম.
- Abbreviated (`Pgn.short`): পুং., স্ত্রী., একব., দ্বিব., বহুব.: "গায়েব পুং. বহুব.". In `compact` the number in full: "গায়েব পুং. বহুবচন". No 3য় or ৩য় পুরুষ: that is the English count, and নাম পুরুষ would collide with নাম.

### 2g. Pronoun meanings (form to use wherever one is needed)
Base for the switch of 2b; whoever writes the final table may add to it, not change these. Use তুমি / তোমরা for the second person, as Bangla translations of the Quran do. Third singular is "সে, তিনি": where the pronoun means Allah only তিনি, তাঁকে, তাঁর is right, and the tag cannot tell, so give both.

| Tag | Subject | Object | Possessive |
|---|---|---|---|
| 1S / 1P | আমি / আমরা | আমাকে / আমাদের | আমার / আমাদের |
| 2MS, 2FS | তুমি; for the feminine তুমি (নারী) | তোমাকে | তোমার |
| 2D | তোমরা দুজন | তোমাদের দুজনকে | তোমাদের দুজনের |
| 2MP, 2FP | তোমরা; for the feminine তোমরা (নারী) | তোমাদের | তোমাদের |
| 3MS | সে, তিনি | তাকে, তাঁকে | তার, তাঁর |
| 3FS | সে (নারী) | তাকে | তার |
| 3D, 3MD, 3FD | তারা দুজন | তাদের দুজনকে | তাদের দুজনের |
| 3MP, 3FP | তারা; for the feminine তারা (নারী) | তাদের | তাদের |

For things: সেটি, সেটিকে, সেটির (هَا and هُ often mean a thing or a group); for several things সেগুলো, সেগুলোকে, সেগুলোর. Where a gender mark is needed inside a meaning write (নারী), not (স্ত্রী.), which can be read as "wife". After a harf of jar use the form the harf needs: لَهُ তার জন্য, مِنْهُ তার থেকে.

### 2h. Dictionary meanings
One convention for all 1,466 verbs: the verb in **-া**: বিশ্বাস করা, জানা, নাযিল করা; not বিশ্বাস করল. Passive: নাযিল হওয়া. Nouns singular without টি. Senses with a comma, at most three. No pronouns, no attached "জন্য", "থেকে".

## 3. Numbers and punctuation

**Bangla digits everywhere the app itself prints a number in Bangla mode**, ayah references included: সূরা আল-বাকারা ২:২৫৫, ৯টি শব্দ, ৯০%. Mixed digits in one screen look careless, and printed Bangla Qurans use them. They also behave better beside Arabic: Bangla digits are strong left-to-right letters in Unicode, Latin ones are weak and can jump to the other side of an Arabic word [F: bidi class L against EN].

| Case | Rule | Example |
|---|---|---|
| Things | number + টি joined, noun in the singular | ১টি শব্দ, ৯টি শব্দ, ৪টি জায়গা, ৭টি আয়াত, ৩টি মূল |
| Times, minutes, hours, days, months | no টি | ৯০ বার, ৩ মিনিট, ২ ঘণ্টা, ৫ দিন, ২ মাস |
| "90× in the Quran" | word, not sign | কুরআনে ৯০ বার |
| Number column of a list row | sign | ৯০× |
| Zero | say it | এখনো কোনো শব্দ নেই, not ০টি শব্দ (০ is fine in a figure tile or chart) |
| n of m in tight space | slash with thin room | ৩ / ২০; screen reader: ২০টির মধ্যে ৩ নম্বর শব্দ |
| n of m in a sentence | total first | ১৫টি শব্দের ৪টি সংগ্রহে আছে |
| Thousands | Bangla grouping: three, then twos | ১,৬৫১; ৭৭,৪২৯; ১,২৩,৪৫৬ |
| Percent | sign joined | ৯০% |
| Ordinals | rarely; then | ১ম, ২য়, ৩য়, ৪র্থ, ৫ম, ৬ষ্ঠ, ৭ম, ৮ম, ৯ম, ১০ম. A position: ৫ নম্বর শব্দ |
| Ranges | en dash | ২:১–৫ |
| Dates | day month year, no ordinal, no comma | ২ জানুয়ারি ২০২৭; in charts ২ জানু. |
| Months, short | | জানু., ফেব্রু., মার্চ, এপ্রিল, মে, জুন, জুলাই, আগস্ট, সেপ্টে., অক্টো., নভে., ডিসে. |
| Weekdays, short | the week of a chart starts on শনি | শনি, রবি, সোম, মঙ্গল, বুধ, বৃহ., শুক্র |
| Relative time | | এইমাত্র, ৫ মিনিট আগে, ৩ দিন পরে, আজ, গতকাল, আগামীকাল |

- **Latin digits stay** in file names, paths, version numbers and licence names (CC BY-SA 4.0), on the key caps 1, 2, 3, A, R (they name a key of the keyboard), and in everything saved.
- **Input accepts all digits.** Surah search knows only 0-9 and Arabic digits today [F: surah_search `_western`; `\d` is ASCII]: ০-৯ must be added, or "২:২৫৫" finds nothing. Also accept ঃ (visarga) for the colon: many keyboards give it.
- Numbers as words: one only in running prose, as a choice of style (একটি শব্দ); never for a computed value. The list "one … twenty" (revise_session 349-353) is not translated: use digits.
- Danda । after full sentences; ? for questions; comma and semicolon as in English. No stop after a label, button, title, chip, or a line that is only a fact ("কুরআনে ৯০ বার").
- Quotation marks “ ” as in English; the two apostrophes '' of the Quran.com glosses are to be removed.
- Brackets ( ) only for an explanation. Dash: avoid; use a comma or a new sentence. Hyphen: in compounds (কর্তা-যমীর) and after the article in names (আল-বাকারা).
- " · " between facts stays, with normal spaces; put the longer, more variable fact last.

## 4. What stays as it is

- All Arabic: words, roots, patterns, surah names in Arabic, ayah marks (Arabic-Indic digits).
- The Latin transliteration of words (yu'minūna), in italics. It is data, and Bangla letters cannot show its long vowels and emphatics.
- Key caps: Space, Enter, Esc. Licence texts.
- Names: Quranic Arabic Corpus, quran-morphology, Wiktionary, kaikki.org, Qutrub, Quran.com, Saheeh International, KFGQPC Uthmanic Script HAFS, Amiri Quran, Mufradat Sans, Mufradat Serif, Source Sans 3, Source Serif 4, GPL, CC BY-SA 4.0. The sentence around them is Bangla. Never decline a Latin name with a joined ending: "Quran.com থেকে", or hyphen: "Quran.com-এর".
- File names and folders: `mufradat-backup`, `Documents/Mufradat`.
- In code: enum names, saved values, keys of records. No Bangla string may be compared with in logic (strings.md c lists where English is today).

## 5. Fonts

[F] None of the 8 bundled fonts has a Bangla letter (strings.md d), and the six Mufradat files also lack the danda and the joiners U+200C/D. Without bundled fonts Android uses its own and the web build would have to fetch one.

**Choice.** Names and places from memory, not downloaded or checked today; read each OFL.txt for a reserved name before cutting or renaming.

| Role | Family | Weights | Usual place |
|---|---|---|---|
| sans, beside Source Sans 3 | **Noto Sans Bengali** | 400, 500, 600 | fonts.google.com/noto/specimen/Noto+Sans+Bengali; github.com/notofonts/bengali |
| serif, beside Source Serif 4 | **Noto Serif Bengali** | 400, 500 | fonts.google.com/noto/specimen/Noto+Serif+Bengali; same repository |

- Why: both SIL OFL 1.1, complete conjuncts, the needed weights exist as real weights, and they are one design. Google Fonts gives variable files; take the static instances or cut them, as was done for the Latin ones, keeping all Bengali glyphs **and** the GSUB and GPOS tables (a cut by characters that drops layout features breaks conjuncts).
- Second choices: Hind Siliguri (sans, 400/500/600, friendlier, well known in Bangladesh); Tiro Bangla (serif, beautiful, but 400 only, so no 500 for titles).
- Bundle as `Mufradat Bangla Sans` and `Mufradat Bangla Serif`, with licence files and two rows on the licences page.

**Metrics.** [F] Noto Serif Bengali (the copy in the Android SDK, 2048 units): ascent 1.019, descent 0.394. Source Sans 1.024 / 0.400, Source Serif 1.036 / 0.335. So it sits on the line of Source Sans almost exactly; beside Source Serif it is about 0.04 em off. When cutting, set the vertical metrics of each Bangla file to those of its Latin partner: then a mixed line keeps exactly the height of a Latin one. Noto Sans Bengali was not available here: check its numbers.

**How Flutter should choose.** Keep Latin as `fontFamily` and add the Bangla family as `fontFamilyFallback`, in the two private bases of app_type.dart (`_sans`, `_serif`), in both languages. All styles derive from them, Latin names and transliteration keep Source, Arabic styles are untouched, and the word বাংলা in the English settings is right too. The two existing fallbacks (root_note 133, word_note 188, `[Amiri Quran]`) must list both, Bangla first. The ’ then comes from Source: fine.

**Italic.** Bangla has no italic; Flutter would slant it artificially. `label` (and every italic style except transliteration) must be upright when its text is Bangla. This needs a style that knows the language, not the fallback.

**Letter spacing.** 0 for Bangla (title has -0.28, titlePane -0.24): negative spacing tears the headline (matra).

**Size and line height.** [F, measured with CoreText in Noto Serif Bengali, Bangla Sangam MN is alike] Ink of ordinary words reaches 0.97 em above the baseline (ি, ী, রেফ, চাঁদ) and 0.35 em below (ৃ, ু, ক্ষু), rare stacks 0.50 (bold 0.54). Source needs far less. So:
- Same point sizes as Latin; nothing under 13. Do not enlarge: body height is between the Latin x-height and capitals.
- Minimum line height **1.35 em sans, 1.4 em serif** wherever text can wrap or is cut with an ellipsis. Reason: a `Text` with `TextOverflow.ellipsis` that is really cut is **clipped to its own box** [F: paragraph.dart 921-939], so at `height: 1` or 1.23 it loses its top signs; uncut text paints past its box without harm.

| Style | Now | Bangla | Style | Now | Bangla |
|---|---|---|---|---|---|
| title 28 | 36 | 40 | meaning 21 | 28 | 30 |
| titlePane 24 | 30 | 34 | rowTitle 17 | 23 | 24 |
| headline 27 | 34 | 38 | translation 16 / 17 | 25 / 26 | 27 / 29 |
| rootNote 27 / 20 | 35 / 27 | 38 / 28 | note 15, label 14.5 | 20 | 22, 21 |
| numeral 32 / 28 (a digit) | 38 / 34 | same | body 15, action 14 | 20 | 21, 20 |
| answer 26 | 32 | 37 | sys 14, meta 13.5 | 19, 18 | 20, 19 |
| button 15, bar 17 | 1.0 | 1.0 in a centred box, else 1.35 | gloss, nav 13 | 16 | 18 |

- Fixed rows that have to absorb this: library row 72 (texts at 9 and 40), list row 68, place row 88, surah row 56/60, undo bar 48, veil 44. At one line each the additions are 1 to 3 px; recheck the baselines instead of raising every row.
- `controls.dart` 174 sets action to `height: 1` in segments, and the search field forces a strut (371): check both with "ঐক্য", "র্কী", "ক্ষুদ্র".
- **Test string** for clipping, for every style: `চাঁদ ঐক্য র্কী দ্রুত ক্ষুদ্র স্ত্রী হৃদয় স্ফূর্তি`.

**Width.** [F, 42 pairs of app strings at equal size: Bangla in Noto Serif Bengali against Source Sans Medium] Bangla takes about **0.80** of the English width overall. The fear of wide text holds only for single short words: Skip 26 → এড়িয়ে যান 55, Not yet 43 → 47, Most used 60 → 63, Newest first 70 → 80 (px at 14). Measure again with the sans.

## 6. Hard cases

700 rows, 117 with an interpolation, 27 with " · " [F: counted in strings.tsv]. Rule: **translate the message, not the literal.** One function per whole message, all parts as arguments; never join translated fragments.

### 6.1 Plurals
`counted(n, 'word')` cannot be translated: the unit decides between টি, বার and nothing. Give one function per unit: `words(n)` ৯টি শব্দ, `roots(n)`, `places(n)` ৪টি জায়গা, `uses(n)` ৯০ বার, `ayahs(n)`. One and many are the same in Bangla, so "1 word was / 9 words were" becomes one sentence. Plural -গুলো never follows a number.

### 6.2 Endings on inserted text
Bangla puts case at the end of a word (-এর, -কে, -তে), and the ending changes with the last sound. Do not hang an ending on an inserted value; turn the sentence so that the value stands free, best after a colon or at the end.
| English build | Bangla |
|---|---|
| 'Collected $word' | সংগ্রহে রাখা হলো: $word |
| 'Back to $label' | ফিরে যান: $label (screen reader only; visible text is the label) |
| 'Collect ${lemma.text}' | সংগ্রহে রাখুন: … |
| 'Root note: $text. Edit' | মূলের নোট: $text। বদলাতে চাপুন |
| 'Note on ${family.title}' | $title, নোট (বাব ৪, নোট) |
| 'Open $_place in the reader' | কুরআনে খুলুন: ২:৩, ৪ নম্বর শব্দ |
| 'Open root page, $root' | মূলের পাতা খুলুন: أ م ن |

Exceptions that are safe: a Bangla digit + টি / বার, and a fixed list written out by hand (বাব ৪-এর is always right with -এর after a digit).

### 6.3 English order inside an interpolation
| English | Bangla |
|---|---|
| '$words from $roots' | ১১টি মূলের ১৪টি শব্দ |
| 'ayah N of M' | আয়াত ৫ / ২৮৬ |
| '${meaning} · N ayahs' | গাভী · ২৮৬টি আয়াত |
| 'Saved N minutes ago' | N মিনিট আগে সেভ হয়েছে; এইমাত্র সেভ হয়েছে |
| 'Comes back $wait' (soon, later today, in N days, in N months) | একটু পরেই আবার আসবে; আজই আবার আসবে; ৩ দিন পরে আবার আসবে; ২ মাস পরে আবার আসবে. `waitLabel` must return the kind and number, not text |
| 'The next word comes back $next. You can still practise a few words.' | পরের শব্দ ৩ দিন পরে আসবে। চাইলে এখনই কয়েকটি অনুশীলন করতে পারেন। |
| 'N words are ready' / 'Some words …' / 'Nothing is waiting' | ৯টি শব্দ তৈরি / কিছু শব্দ তৈরি / এখন কোনো শব্দ অপেক্ষায় নেই |
| 'About M minutes. Stop whenever you like, the rest will wait.' | প্রায় ৩ মিনিট। যখন ইচ্ছা থামুন, বাকিগুলো অপেক্ষা করবে। |
| 'All $due' | সব ১৮টি |
| 'N words revised' | ৯টি শব্দের রিভিশন হলো |
| 'You knew more … on two of them.' | গতবারের চেয়ে ২টি শব্দে বেশি পেরেছেন। / সবগুলোতে … / plain: গতবারের চেয়ে বেশি পেরেছেন। |
| 'root and meaning, new today' | মূল ও অর্থ, আজ নতুন জানা |
| 'N of M words collected' | ৮টি শব্দের ৩টি সংগ্রহে |
| '4 places are family I' / '2 places are nouns' | ৪টি জায়গায় বাব ১ / ২টি জায়গায় ইসম |
| 'also under family IV' / 'listed twice' | বাব ৪-এও আছে / দুবার আছে |
| 'Import N words?' / 'Imported N words' | ২১৪টি শব্দ ইমপোর্ট করবেন? / ২১৪টি শব্দ ইমপোর্ট হয়েছে |
| 'The N words on this phone / in this browser will be deleted.' | এই ফোনের / এই ব্রাউজারের ১৪টি শব্দ মুছে যাবে। |

Lists: two items with ও (মূল ও অর্থ), three with a comma and ও (মূল, বাব ও অর্থ), no comma before ও. আর and এবং are not used in lists.

### 6.4 Number and unit in two spans
root_page 301-313 and session_view 260-265 print a bold number, then " unit". Keep number first, but the ending belongs to the number: [**৯০** বার] [**১২টি** শব্দ] [**৩টি** সংগ্রহে]. The function returns (strong, rest) with টি in the strong part and the space in the rest. Session: [**৩**][ / ২০].

### 6.5 Strings that are cut apart or compared
`Grammar.split` cuts at " · " and " ("; `segmentLabel(...).split(' · ')` in word_sections 196 and card_answers 102; `switch (cell.label)` in word_forms 31-37; `fact.label == 'Person'`; `label == 'Back'` [F: strings.md c]. Translate only after these give separate fields or an enum.

### 6.6 Prose from fragments (backup_section 34-97, 216-220, 311-313)
Write each of the cases as one whole text. Use no "he / it" chains; repeat the noun. Models:
- শেষ সেভটি খোলা যায়নি, তাই তার আগেরটি খোলা হয়েছে। শেষ কিছু পরিবর্তন না-ও থাকতে পারে।
- ৩টি তথ্য পড়া যায়নি। সেগুলো ফাইলে যেমন ছিল তেমনই আছে। (record = তথ্য; for one record: সেভ করা ফাইলে তা যেমন ছিল তেমনই আছে।)
- আগে ইমপোর্ট করে থাকলে ‘ঠিক আছে’ চাপুন: নইলে বাদ দেওয়া শব্দগুলো ফিরে আসবে।
- একই শব্দ যা একাধিকবার ছিল, এখন একটিই। চিহ্ন ও নোট একসঙ্গে রাখা হয়েছে।
A button named in prose stands in ‘ ’ and has exactly the button's text.

### 6.7 Screen-reader text
Whole phrases, no " · ", no abbreviations, no "×": "মূল জানা, বাব জানা, অর্থ এখনো অজানা।" Abbreviations such as পুং. are read badly: give the full form there.

### 6.8 Single letters and abbreviations
Roman numerals → Bangla digits (বাব ৪; on the root page the large numeral is ৪). Key caps stay Latin. পুং., স্ত্রী., একব., দ্বিব., বহুব. are the only abbreviations of grammar, জানু. and so on the only ones of dates.

### 6.9 Search
- Hints: "আরবি, অর্থ বা মূল"; surah field "সূরা বা ২:২৫৫".
- Meanings are matched in Bangla **and** English in both modes. Surah names match the Bangla, Latin and Arabic name.
- Fold before comparing Bangla: drop ’ ' - and spaces; ী=ি, ূ=ু; য=জ; ণ=ন; ষ=শ=স=ছ; ৎ=ত; ত্ব=ত; a final হ falls. Then আল বাকারাহ, ইয়াসিন, জুমার are found.

### 6.10 Most likely to overflow
Measured room against width in Noto Serif Bengali, one line, phone 360 [F for the numbers]:
| Place | Text | Width / room |
|---|---|---|
| word_forms label, 68 | ইসমে মাফউল | 68 / 68: no reserve, let it take its two lines |
| root_groups heading, 124 (79 compact, numeralWords 21) | দশ বাবের বাইরে | 120 / 124; breaks into two or three lines at 79 |
| Breakdown label, 104 (13.5 px) | শর্তের জবাবের হারফ; কথা ফেরানোর হারফ; all other labels of 2e | 99; 98; 93 or less / 104 at 1.0, tight or wrapping at 1.3 |
| Grammar half, about 164 | মুযারে · বর্তমান ও ভবিষ্যৎ | 141 / 164 at 1.0, wraps at 1.3 |
| card question line, about 328 | কোনগুলো পেরেছেন? + যেগুলো জানতেন, চাপুন + সবগুলো | 111 + 113 + 42 + gaps of 20 = 286 |
| dictionary order, 2 segments in 272 | আরবি বর্ণক্রম, বেশি ব্যবহৃত | 69 and 63: fits |
| number columns 60 / 44 | ১,৬৮২ বার against ১,৬৮২× | 53 against 40: use the × form there |
| list title | মূল, বাব ও অর্থ এখনো অজানা | variable, test at 1.3 |

Safe with room to spare: tab names (23 to 39 of 70), toggles জানি / এখনো না (47 of about 64), the three grade buttons (58 of about 90), both panel buttons (under 90 of about 143). Long meanings and surah names in list rows are cut with an ellipsis: mind the clipping of section 5.

## 7. Surah names

`surah-names-bn.tsv`: number, Latin name as in meta.json, Bangla name. Names follow the Arabic name the app shows beside them, article with hyphen (আন-নাস), no final হ for ة. Bangladeshi Qurans print another name for some surahs; search should find these too, and the list could show them if the owner wishes:
17 বনী ইসরাঈল · 40 আল-মু’মিন · 41 হা-মীম আস-সাজদা · 76 আদ-দাহর · 94 আল-ইনশিরাহ · 99 আয-যিলযাল · 111 লাহাব · 47 মুহাম্মদ · 36 ইয়াসীন · 20 তাহা.

With the word সূরা: সূরা আল-বাকারা. In prose with a case ending write সূরা first and decline জায়গা or আয়াত, not the name.

**Surah meanings** ("The Cow") are not in the file. The Bangla ones of Quran.com (probe/ch.json) cannot be taken as they are [F: read all 114]. Examples to replace: 2 বকনা-বাছুর → গাভী · 5 → খাবারের দস্তরখান · 9 অনুশোচনা → তওবা · 17 ইহুদি জাতি → রাতের সফর · 20 and 22 carry stray dots → ত্বা-হা, হজ · 23 → মুমিনরা · 49 আবাস → কক্ষসমূহ · 63 → মুনাফিকরা · 103 → সময় · 113 নিশিভোর → ভোর. Someone should write all 114.

## 8. Before handing in

1. Only terms of section 2; grep your file for পরিবার, ফর্ম, সেশন, দয়া, সমূহ সংরক্ষণ, ভুল, the ASCII apostrophe, and Latin digits.
2. NFC; danda without a space; no exclamation mark.
3. Read every message aloud once with a real value in it (1, 9, 1,651).
4. Say which strings you were unsure of; do not invent a term silently.

## 9. Terms decided after the guide was written
Decided when all screen texts were translated and reviewed together. They hold like the glossary of section 2.
Accepted as the translators chose them unless marked (new) or (changed).

| English | Bangla | Note |
|---|---|---|
| What you know | যা জানি | both in the word panel and on Statistics |
| No root | মূল নেই | কোনো মূল নেই only for an empty search |
| Note on how it morphed | শব্দটি কীভাবে বদলেছে, তার নোট | spoken name |
| {root}. Open root page, {n} uses | {root}। মূলের পাতা খুলুন, কুরআনে {n} বার | spoken; 6.2 has only the form without uses |
| Back to learning, as message | আবার শিখছি | (changed) the button stays আবার শিখব |
| Removed from your words | সংগ্রহ থেকে বাদ দেওয়া হলো | (changed) |
| Close word | শব্দটি বন্ধ করুন | |
| After root and family | মূল ও বাবের পরে | |
| Already know this word? | শব্দটি আগে থেকেই জানেন? | |
| flags, marks | চিহ্ন | |
| Show all N places | কুরআনের {n}টি জায়গাই দেখুন | (changed) |
| What this root means to you / short | এই মূল আপনার কাছে কী বোঝায় / আপনার কাছে এর অর্থ | |
| Import your words in Settings. | সেটিংসে গিয়ে আপনার শব্দগুলো ইমপোর্ট করুন। | |
| Clear / Both / All three (grading) | তুলে দিন / দুটিই / সবগুলো | |
| Last time, now, First time | গতবার, এবার, প্রথমবার | |
| soon, later today, in 1 day | একটু পরেই, আজই, আগামীকাল | one month is ১ মাস পরে, with the digit |
| Surahs (title) | সূরা | |
| Last seen ... | শেষবার দেখেছেন আজ / গতকাল / {n} দিন আগে / {n} মাস আগে | (changed) |
| Starting again, Extra practice, Trying again | নতুন করে শুরু, বাড়তি অনুশীলন, আবার চেষ্টা | |
| Your revision | আপনার রিভিশন | |
| stages | শুরু, কাঁচা, পাকছে, পাকা, মুখস্থ | owner's ear |
| step; moved up a step | ধাপ; এক ধাপ এগিয়েছে | (changed tense) |
| knew all of it | সবটা পেরেছেন | |
| not all known | কিছু অজানা ছিল | never পারেননি |
| review (one graded card); answers | উত্তর, {n}টি উত্তর; শেষ উত্তরগুলো | (changed) রিভিশন is the whole session or the day |
| waits N days (stage notes) | {n} দিনের মধ্যে / পরে আবার আসে | (changed) no বিরতি |
| new, or started again (stage note of শুরু) | নতুন, বা নতুন করে শুরু | also true of a word put back by “Back to learning” |
| not asked any more | রিভিশনে আর আসে না | |
| Ready to revise | রিভিশনের জন্য তৈরি | |
| also “x” (search) | এ ছাড়া “x” | |
| dictionary word, as unit of counting | অভিধানের শব্দ | the section label stays অভিধানের রূপ |
| damaged; restored | নষ্ট; ফিরিয়ে আনা | |
| install, uninstall | ইনস্টল, আনইনস্টল | used with করা, never as a bare noun |
| does not answer (folder) | সাড়া মিলছে না | |
| Iqra backup | ইকরা ব্যাকআপ; in sentences ইকরা অ্যাপের ব্যাকআপ | never ইকরার |
| vowel; long alif; deep colour | হরকত; লম্বা আলিফ; গাঢ় রং | |
| doubled letter | অক্ষরটি দুবার আসে | (changed) |
| physical trait | শরীরের কোনো বৈশিষ্ট্য | (changed) a trait alone stays গুণ |
| causative, reflexive, reciprocal, pretending | দিয়ে করানো; নিজের ওপর করা; পরস্পর; ভান করা | |
| deliberate effort | ইচ্ছা করে, চেষ্টার সঙ্গে | |
| short: three particles | শর্তের জবাব, কথা ফেরানো, আকস্মিকতা | Breakdown only |
| short: Skip, Done, Back, Import, A to Z, Missing | এড়ান, শেষ, ফিরুন, ইমপোর্ট, বর্ণক্রম, অজানা | only if the long one does not fit |
| সাথে and সঙ্গে | সাথে in the meanings of particles, সঙ্গে in the app's own sentences | the glosses say সাথে |
