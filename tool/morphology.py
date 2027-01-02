"""The corpus' grammar of every word, with its known slips corrected.

The app shows the tags as facts ("Tense: Past", "Voice: Active") and the build
draws conclusions from them: the family of a verb, its dictionary form, its
meaning. So a wrong tag is put right here, as the file is read, and every later
step sees only the corrected one.

The places were found by comparing the tags of every verb with its vowelled
form, with the word before it (a subjunctive after إِن) and with its English
gloss ("you", "she"), and the case of every noun with its ending and the word
before it, and then read one by one. `check` and `check_cases` repeat the
comparisons that need no English at every build. Places where grammarians differ
are left as they are: 2:233 تُضَآرَّ as a passive, 6:151 أَلَّا تُشْرِكُوا۟, 7:169 أَن لَّا يَقُولُوا۟,
9:120 وَلَا يَرْغَبُوا۟, 34:6 وَيَرَى, 88:11 تَسْمَعُ.
"""
import collections
import pathlib
import re
import unicodedata

FILE = pathlib.Path(__file__).parent / ".cache" / "quran-morphology.txt"

# (tags the corpus has, tags that are right, places). Said of the verb of the
# word; SUBJECTS says the same of its subject pronoun.
CORRECTIONS = [
    # ---- voice
    # Active perfects with a kasra, which hollow verbs have before a consonant:
    # زِدْنَا, مِتْنَا, خِفْتُ, لِنتَ, طِبْتُمْ, كِلْتُمْ.
    ("PASS", "", """
        3:159:5 16:88:7 17:35:4 17:97:26 18:13:10 23:35:4 23:82:3 26:21:4
        37:16:2 37:53:2 39:73:18 50:3:2 56:47:4"""),
    # Active imperfects with the damma of families II, III and IV. Of III with a
    # doubled root the shape could be either: "Do you argue with me", "do not
    # harm them".
    ("PASS", "", "5:31:7 6:80:4 7:27:14 16:27:10 29:18:2 53:12:1 65:6:8"),
    # Passives without their tag: تُكْوَىٰ, يُغَاثُوا۟, تُظْلَمُ, تُسْكَن, يُنزَفُونَ.
    ("", "PASS", "9:35:7 18:29:20 21:47:7 28:58:10 36:54:3 37:47:7"),

    # ---- tense
    # "He gave", "He enriched", "He made firm": perfects of family IV read as an
    # imperfect with أَ, "I".
    ("IMPF 1S MOOD:IND", "PERF 3MS", "7:190:2 7:190:8 9:75:6 65:7:20"),
    ("IMPF VF:1 1S MOOD:IND", "PERF VF:4 3MS", "9:74:20 79:32:2"),
    ("IMPF VF:1 1S MOOD:SUBJ", "PERF VF:4 3MS", "4:105:10"),  # أَرَىٰكَ, "has shown you"
    ("IMPF MOOD:IND", "PERF", "7:189:13 59:7:29"),  # تَغَشَّىٰهَا, نَهَىٰكُمْ
    ("IMPF 2MS MOOD:IND", "PERF 3MS", "26:61:2"),  # تَرَٰٓءَا ٱلْجَمْعَانِ
    ("PERF", "IMPF MOOD:IND", "79:22:3"),  # يَسْعَىٰ
    # "they disown", "they had overtaken one another": the command looks alike.
    ("IMPV 2MP", "PERF 3MP", "2:167:11 7:38:21 48:25:34 59:9:2"),
    ("PERF PASS 3MP", "IMPV 2MP", "11:55:3"),  # فَكِيدُونِى, "So plot against me"
    ("IMPV", "IMPF MOOD:JUS", "11:37:6"),  # وَلَا تُخَـٰطِبْنِى
    ("IMPF MOOD:JUS", "IMPV", "12:101:18"),  # تَوَفَّنِى, "Cause me to die"

    # ---- family
    # يُغَاثُ of the root of غَيْث, "rain": غِيثَ ٱلنَّاسُ, "they were given rain", is of I.
    # IV would be أَغاثَ, "to help", of the root غوث.
    ("VF:4", "VF:1", "12:49:8"),

    # ---- person
    ("2MS", "1S", "7:17:2"),  # لَـَٔاتِيَنَّهُم, "I will come to them"
    ("3FS", "1S", "69:25:9"),  # لَمْ أُوتَ, "I had not been given"
    ("2MS", "3MS", "2:186:11"),  # دَعَانِ, "he calls Me"
    ("3MS", "3MD", "7:190:4"),  # جَعَلَا, "they both make"
    # The ت of the imperfect is "you" or "she".
    ("3FS", "2MS", """
        4:105:13 4:113:28 7:23:9 7:150:32 9:40:20 9:49:7 9:84:2 10:42:6 10:43:6 10:78:3
        10:94:20 10:95:2 10:99:11 11:17:27 11:36:14 11:46:12 11:49:9 16:127:7 20:131:2
        21:89:7 23:27:27 25:45:2 25:52:2 26:87:2 26:213:2 27:70:2 27:80:3 27:88:3 28:19:14
        28:45:13 28:56:3 28:76:24 28:86:3 28:86:13 28:87:14 28:88:2 29:8:15 29:48:3
        31:15:13 33:37:20 36:10:6 37:56:5 38:22:19 39:19:7 39:46:10 41:39:4 42:7:11"""),
    ("2MS", "3FS", """
        3:120:2 3:120:6 9:50:2 9:50:6 9:55:2 9:85:2 11:87:4 11:113:6 21:80:5 21:103:5
        48:25:22 58:1:6 60:3:2 63:4:3 63:9:5 69:18:4"""),
    ("2D", "3FD", "3:122:6 28:23:15 35:41:7"),  # two groups, two women, sky and earth
    ("3FD", "2D", "46:17:6"),  # أَتَعِدَانِنِىٓ, "Do you promise me"
    ("2MD", "2FD", "66:10:24"),  # ٱدْخُلَا, to two women
    ("2D", "2MP", "4:171:4 5:77:5"),  # لَا تَغْلُوا۟
    ("3MP MOOD:IND", "3FP MOOD:SUBJ", "2:237:16"),  # أَن يَعْفُونَ, the women

    # ---- mood
    # No verb has a jussive in ُ or ونَ.
    ("MOOD:JUS", "MOOD:IND", """
        2:272:28 2:279:17 2:281:15 3:25:15 3:161:21 4:49:13 4:77:47 4:124:15 5:106:45
        6:160:16 8:60:33 10:47:12 10:54:21 16:111:15 17:71:14 21:47:7 23:62:12 36:54:3
        39:69:15 40:28:7 45:22:13 46:19:9"""),
    # Statements and a question, with the long vowel that a jussive loses: لَّا تَرَىٰ,
    # لَا تَعْمَى, بِمَا لَا تَهْوَىٰٓ, مَن يُحْىِ ٱلْعِظَـٰمَ.
    ("MOOD:JUS", "MOOD:IND", "20:107:2 22:46:16 2:87:22 5:70:14 36:78:8"),
    # يَوْمَ يَأْتِ, يَوْمَ يُنَادِ: nothing asks for a jussive. The mushaf leaves out the last
    # letter, as in ٱلْمُنَادِ beside it.
    ("MOOD:JUS", "MOOD:IND", "11:105:2 50:41:3"),
    # Verbs in ىٰ, which look the same in both moods, with nothing before them
    # that asks for a subjunctive.
    ("MOOD:SUBJ", "MOOD:IND", """
        3:5:4 3:23:16 4:108:14 4:127:9 9:32:7 9:94:17 9:96:11 9:105:3 9:127:10 10:104:21
        11:27:8 11:27:13 11:84:19 11:88:20 11:91:9 12:36:8 12:36:14 12:36:25 12:78:13
        12:111:11 14:38:9 16:59:1 16:70:4 16:90:9 17:13:12 17:18:16 17:107:14 22:30:16
        23:37:7 24:40:23 24:47:7 26:218:2 28:20:6 28:53:2 28:80:14 28:84:11 29:51:7 32:11:2
        33:34:3 35:18:30 35:28:9 35:36:7 36:20:6 38:70:2 39:7:8 39:10:17 39:42:2 40:16:5
        40:67:23 41:35:2 41:35:7 45:24:8 45:34:3 50:17:2 53:4:5 53:12:4 53:40:4 53:41:2
        55:27:1"""),
    # The same, written ىٰٓ: إِلَّا مَا يُوحَىٰٓ إِلَىَّ, فَلَا يُجْزَىٰٓ إِلَّا مِثْلَهَا.
    ("MOOD:SUBJ", "MOOD:IND", """
        6:50:20 6:160:11 7:203:12 10:15:30 10:109:3 11:12:5 18:110:6 28:57:14 33:2:3
        40:40:5 41:6:6 46:9:18 46:25:8 53:35:5"""),
    # After أَن, حَتَّىٰ and the like.
    ("MOOD:IND", "MOOD:SUBJ", """
        2:221:5 2:222:14 2:228:10 2:232:9 4:19:19 24:60:12 28:86:5 33:37:25 33:72:10
        65:1:21 65:4:19 65:6:18 74:52:7"""),
    ("MOOD:JUS", "MOOD:SUBJ", "4:3:28 26:3:5"),
    # Joined to such a verb: حَتَّىٰ يُحَكِّمُوكَ ... ثُمَّ لَا يَجِدُوا۟, أَن يَخْسِفَ ... ثُمَّ لَا تَجِدُوا۟,
    # لِّكَيْلَا تَأْسَوْا۟ ... وَلَا تَفْرَحُوا۟; and all that the women pledge in 60:12, أَن لَّا
    # يُشْرِكْنَ ... وَلَا يَسْرِقْنَ.
    ("MOOD:JUS", "MOOD:SUBJ", """
        4:65:12 17:68:13 17:69:18 57:23:7 60:12:10 60:12:14 60:12:16 60:12:18 60:12:21
        60:12:28"""),
    # أَوْ تَرْقَىٰ, one of the demands after حَتَّىٰ; and وَلَا تَجْعَلْ ... فَتُلْقَىٰ, "or you will be
    # thrown", like فَتَقْعُدَ in 17:22.
    ("MOOD:IND", "MOOD:SUBJ", "17:39:14 17:93:8"),
    # After إِن, لَم, لَمَّا and أَيًّا مَّا, the لْ of a command, and in the answer to one.
    ("MOOD:IND", "MOOD:JUS", "2:85:16 2:85:18 18:82:33 24:32:11 35:16:4"),
    # The same of the women, whose verb never changes its ending: ٱدْعُهُنَّ يَأْتِينَكَ,
    # قُل لِّأَزْوَٰجِكَ ... يُدْنِينَ like يَغْضُضْنَ in 24:31, إِن يَشَأْ ... فَيَظْلَلْنَ.
    ("MOOD:IND", "MOOD:JUS", "2:260:33 33:59:8 42:33:5"),
    # لَا تُضَآرَّ, لَا يُضَآرَّ: prohibitions. The fatha only parts the two rs.
    ("MOOD:SUBJ", "MOOD:JUS", "2:233:23 2:282:112"),
    ("MOOD:SUBJ", "MOOD:JUS", """
        5:41:39 8:73:7 9:8:3 9:50:8 9:50:14 9:74:26 9:74:31 9:96:6 11:14:2 11:38:13 14:8:4
        14:31:5 14:31:7 14:34:7 15:3:2 15:3:3 16:18:2 17:25:7 17:53:3 17:110:9 18:20:3
        18:20:5 18:20:7 18:29:19 18:29:20 22:27:5 22:29:2 22:42:2 24:32:9 24:49:5 24:54:7
        24:54:16 24:54:17 26:37:1 29:18:2 33:20:8 33:54:2 33:54:5 35:4:2 35:14:2 35:25:2
        39:7:2 39:7:12 40:12:11 43:83:2 43:83:3 45:14:4 47:36:7 47:36:8 47:37:4 47:38:22
        48:16:15 48:16:21 49:14:16 52:44:2 52:44:7 54:2:2 54:2:4 54:2:5 62:3:4"""),
]

# The subject pronoun written at the end of these verbs has the same wrong
# person: 55:50 تَجْرِيَانِ, "you two", beside a verb tagged "they two".
SUBJECTS = [
    ("2MP", "3MP", "2:167:11 7:38:21 48:25:34 59:9:2"),
    ("3MP", "2MP", "11:55:3"),
    ("3MP", "3FP", "2:237:16"),
    ("2D", "3D", "3:122:6 28:23:15 35:41:7 55:50:3"),
    ("3D", "2D", "46:17:6"),
    ("2D", "2MP", "4:171:4 5:77:5"),
]

# The same of the other pieces of a word: (part of speech and tags the corpus has,
# those that are right, places). Exactly one piece of the word must have the first.
PIECES = [
    # ---- لا
    # "Do not": before a jussive that nothing else asks for. Not every لا before a
    # jussive is one, see NEGATIONS; so each place was read.
    ("P NEG", "P PRO", """
        2:102:33 2:233:22 2:282:15 2:282:72 2:282:111 3:176:1 4:105:12 4:107:1 5:26:10
        7:150:35 9:28:7 9:40:19 9:49:6 9:80:4 9:84:1 10:65:1 10:71:24 11:17:26 11:36:13
        11:37:5 11:46:11 11:81:14 15:65:8 16:127:6 17:22:1 17:23:20 17:26:8 17:29:1
        17:29:7 17:33:16 17:36:1 17:37:1 17:39:8 17:110:13 17:110:16 18:70:4 18:76:7
        18:110:20 21:89:6 23:27:26 25:52:1 26:87:1 26:213:1 27:70:1 28:76:23 28:88:1
        29:8:14 29:33:12 31:13:8 31:15:12 31:18:1 31:23:3 35:8:16 38:26:11 40:4:9
        45:18:8 46:35:8 51:59:8 59:10:13"""),
    # With the nun of emphasis: لَا تَكُونَنَّ. Left as they are: 8:25 لَّا تُصِيبَنَّ and
    # 27:18 لَا يَحْطِمَنَّكُمْ, which are also read as "it will not".
    ("P NEG", "P PRO", """
        2:132:12 2:147:4 3:102:8 3:180:1 3:188:1 3:188:13 6:14:21 6:35:25 6:114:20 7:27:3
        8:59:1 10:94:19 10:95:1 11:89:2 14:42:1 14:47:1 15:88:1 18:19:35 20:117:8 22:67:7
        28:86:12 28:87:1 28:87:13 30:60:6 43:61:4 43:62:1 71:23:2 71:23:5"""),
    # And the reverse: وَأَنتُمْ لَا تُظْلَمُونَ, إِن تَعُدُّوا۟ ... لَا تُحْصُوهَآ, ثُمَّ لَا تَجِدُوا۟.
    ("P PRO", "P NEG", """
        2:272:27 2:279:16 4:77:46 8:60:32 9:39:9 14:34:10 16:18:5 17:68:12 17:69:17
        57:23:6"""),
    ("P PRO", "P NEG FAM:إِنّ", "20:97:9"),  # لَا مِسَاسَ, "no touching", like لَا رَيْبَ

    # ---- other particles
    ("P PRP", "P IMPV", "22:29:2"),  # ثُمَّ لْيَقْضُوا۟, "Then let them", like وَلْيُوفُوا۟ beside it
    ("P REM", "P CAUS", "17:39:14"),  # فَتُلْقَىٰ, see above
    # A waw that only joins or begins a sentence, which the corpus calls circumstantial
    # ("while"): وَعَلَىٰ جُنُوبِكُمْ after قِيَـٰمًا وَقُعُودًا, وَلَا يَجِدُونَ, وَنَسُوا۟ حَظًّا, وَمَأْوَىٰهُ ٱلنَّارُ
    # (الجدول: عاطفة); وَكَيْفَ تَأْخُذُونَهُۥ, whose "while" is the later وَقَدْ, وَسَآءَتْ مَصِيرًا and
    # وَأَعْتَدْنَا لِلْكَـٰفِرِينَ (استئنافية).
    ("P CIRC", "P CONJ", "4:103:8 4:173:18 5:13:12 5:72:28"),
    ("P CIRC", "P REM", "4:21:1 4:97:26 4:151:5"),
    # إِن for إِنَّ, with the لَ that tells it from "if": وَإِن وَجَدْنَآ أَكْثَرَهُمْ لَفَـٰسِقِينَ,
    # "and indeed We found". The corpus has it so in 26:97, 26:186 and other places.
    ("P COND", "P CERT", """
        2:198:21 3:164:19 6:156:10 7:102:6 10:29:6 12:3:11 12:91:7 17:73:1 17:76:1 17:108:4
        25:42:1 37:56:3 37:167:1 39:56:11 62:2:15"""),

    # ---- مَن and ما, tagged as "who" and "what" of a relative clause
    # "Whoever": they make the verb after them a jussive, which only the
    # conditional ones do.
    ("N REL", "N COND", """
        9:23:14 9:63:4 11:17:19 12:90:15 13:33:33 17:97:1 17:97:6 18:17:23 18:17:28 21:29:1
        21:94:1 22:18:26 22:25:17 22:30:2 22:31:6 22:32:2 23:117:1 24:33:40 24:52:1
        25:19:10 25:68:18 31:12:8 31:22:1 33:30:3 33:31:1 33:36:17 33:71:7 34:12:19 35:2:1
        35:2:10 36:68:1 39:23:28 39:36:9 39:37:1 40:33:10 42:23:19 42:44:1 42:46:10 43:36:1
        46:32:1 47:38:11 48:17:13 48:17:23 57:24:6"""),
    # Questions: قُلْ مَن يَرْزُقُكُم, قَالَ فَمَا خَطْبُكُمْ, وَلَئِن سَأَلْتَهُم مَّنْ خَلَقَ.
    ("N REL", "N INTG", """
        4:87:13 9:38:4 10:17:1 10:31:2 11:8:9 11:30:2 11:63:13 12:50:13 12:51:2 12:74:2
        13:16:2 15:32:3 15:56:2 15:57:2 17:51:8 20:49:2 20:51:2 20:92:3 20:95:2 21:42:2
        21:52:5 21:59:2 23:84:2 23:86:2 23:88:2 25:60:7 26:23:3 26:70:5 28:23:17 29:61:3
        29:63:3 30:29:8 31:25:3 33:17:2 34:24:2 36:52:3 36:78:7 38:62:2 38:75:3 39:32:1
        39:38:3 40:16:10 40:29:8 40:41:2 41:15:9 43:9:3 43:87:3 45:23:18 48:11:18 51:31:2
        82:6:3"""),
    # Added for emphasis after أَيْنَ, "wherever", and إِذَا, as the corpus has it in
    # 2:148 and 4:78. Not the ما of أَيْنَ مَا كُنتُمْ تَعْبُدُونَ, "where is what you worshipped".
    ("N REL", "P SUP", """
        3:112:5 16:76:15 19:31:4 33:61:2 57:4:31 58:7:35
        9:92:5 9:124:2 9:127:2 10:51:3 19:66:4 21:45:10 41:20:3 42:37:7"""),

    # ---- entries
    # أَدْعِيَآءَ, "adopted sons", the plural of دَعِيّ; under دُعاء, "the call". See MOVED.
    ("N LEM:دُعاء", "N LEM:دَعِيّ", "33:4:18 33:37:40"),
    # بِوَٰلِدَتِى, "to my mother", of 19:32: وَالِدَة, which has its own entry. See MOVED.
    ("N LEM:والِد", "N LEM:والِدَة", "19:32:2"),
    # Plurals under the entry of another word, now that رِجال is one with رَجُل. See MOVED.
    # فَرِجَالًا, "on foot", no "men"; أَسْفَارِنَا, "our journeys", beside أَسْفَارًا, "books"; the "legs"
    # and "stems" of ساق, which are no "market".
    ("N LEM:رِجال", "N LEM:رَجِل", "2:239:3 22:27:6"),
    ("N LEM:أَسْفار", "N LEM:سَفَر", "34:19:5"),
    ("N LEM:سُوق M", "N LEM:ساق FP", "38:33:5 48:29:39"),

    # ---- number
    # Plurals without their tag, which the app would call singular: بَعْضِ ٱلْأَعْجَمِينَ,
    # وَٱلْبُدْنَ (of بَدَنَة), ءَاثَـٰرِ, بِرِسَـٰلَـٰتِى, ٱلْمَرَافِقِ, صَيَاصِيهِمْ, ٱلْأَقَاوِيلِ, مَعَاذِيرَهُۥ, ٱلتَّرَاقِىَ,
    # فُرَٰدَىٰ, شَتَّىٰ (of شَتِيت), أَهْلِيهِمْ and أَهْلُونَا.
    ("N M", "N MP", "26:198:5 30:50:3 5:6:12 69:44:5"),
    ("N M", "N FP", "22:36:1 75:26:4"),
    ("N F", "N FP", "7:144:7"),
    ("N M", "N P", "6:94:3 34:46:9 75:15:3"),
    ("N MS", "N P", "20:53:19 59:14:18 92:4:3"),
    ("N GEN", "N P GEN", "42:45:19 48:12:9"),
    ("N NOM", "N P NOM", "48:11:8"),
    ("N ACC", "N P ACC", "66:6:6"),
    ("N ROOT:صيص", "N ROOT:صيص FP", "33:26:8"),
    # And the reverse: ذَا ٱلْأَيْدِ and بِأَيْي۟دٍ, "strength", of the root of أَيَّدَ and no "hands"; وَجَنَّتُ
    # نَعِيمٍ, one garden, written with an open ت.
    ("N P", "N M", "38:17:9 51:47:3"),
    ("N FP", "N F", "56:89:3"),
    # بِرَآدِّى رِزْقِهِمْ, "they would not hand over": a plural without its ن, and no two.
    ("N MD", "N MP", "16:71:11"),

    # ---- others
    # وَمِنْ ءَايَـٰتِهِ ٱلْجَوَارِ, "the ships": a noun as in 55:24, and no adjective of "His signs".
    ("N ADJ", "N", "42:32:3"),
    # رُبَمَا: a preposition that the ما, tagged so in the corpus too, keeps from its work.
    # As a noun it would have the case that the corpus gives it, and it has none.
    ("N NOM", "P P", "15:2:1"),
]

# The gender of a word, said of all its places: (corpus lemma, root, {tag it has: tag
# that is right}). The corpus has "masculine" for many a feminine that does not show it.
# Here are only those that are certain; the others were not looked at.
GENDERS = [
    # Masculine: نَبَاتًا حَسَنًا as in 3:37, and the burden of وَازِرَةٌ, whose gender it was given.
    ("نَبات", "نبت", {"F": "M"}),
    ("وِزْر", "وزر", {"F": "M", "FP": "MP"}),
    # Feminine by their last letter, like ذِكْرَىٰ and بُشْرَىٰ: تِّلْكَ دَعْوَىٰهُمْ.
    ("دَعْوَى", "دعو", {"M": "F"}),
    ("نَجْوَى", "نجو", {"M": "F"}),
    ("تَقْوَى", "وقي", {"M": "F", "": "F"}),
    ("طُوبَى", "طيب", {"M": "F"}),
    ("شُورَى", "شور", {"M": "F"}),
    ("سُوٓأَى", "سوأ", {"M": "F"}),
    ("طَغْوَى", "طغي", {"M": "F"}),
    ("سُقْيا", "سقي", {"M": "F"}),
    # Feminine by use, as the Quran has them: هِىَ عَصَاىَ, تَضَعَ ٱلْحَرْبُ أَوْزَارَهَا, فَتَزِلَّ قَدَمٌۢ,
    # وَٱلْتَفَّتِ ٱلسَّاقُ, وَٱلْعِيرَ ٱلَّتِىٓ, ٱلْإِبِلِ كَيْفَ خُلِقَتْ, إِلَى ٱلنَّحْلِ أَنِ ٱتَّخِذِى; or as the corpus has
    # the word elsewhere, كَأْس and رِجْل; and نَعْل.
    ("عَصا", "عصو", {"M": "F", "": "F"}),
    ("حَرْب", "حرب", {"M": "F"}),
    ("قَدَم", "قدم", {"M": "F", "MP": "FP"}),
    ("ساق", "سوق", {"M": "F", "MD": "FD"}),
    ("عِير", "عير", {"M": "F"}),
    ("إِبِل", "أبل", {"M": "F"}),
    ("نَحْل", "نحل", {"M": "F"}),
    ("كَأْس", "كأس", {"M": "F"}),
    ("رِجْل", "رجل", {"M": "F", "MD": "FD"}),
    ("نَعْلَي", "نعل", {"MD": "FD"}),
    # Plurals that the corpus tags as singulars. حِجَارَة is the plural of حَجَر.
    ("حِجارَة", "حجر", {"F": "MP"}),
    ("ضِعاف", "ضعف", {"": "P"}),
    ("غُيُوب", "غيب", {"M": "MP"}),
    ("خُضْر", "خضر", {"M": "P"}),
    ("ذُلُل", "ذلل", {"M": "P"}),
    ("لُدّ", "لدد", {"MS": "MP"}),
    ("نُذُور", "نذر", {"M": "MP"}),
    ("رِعاء", "رعي", {"M": "MP"}),
    ("سِراع", "سرع", {"M": "MP"}),
    ("شُهُب", "شهب", {"M": "MP"}),
    # Plurals of feminine words, one with their singular by now (twins.py).
    ("سِنِين", "سنو", {"MP": "FP"}),
    ("عِصِيّ", "عصو", {"MP": "FP"}),
    ("دَوائِر", "دور", {"MP": "FP"}),
    ("مَعايِش", "عيش", {"MP": "FP"}),
    ("مَدائِن", "مدن", {"MP": "FP"}),
    ("فَواكِه", "فكه", {"MP": "FP"}),
    ("صَوافّ", "صفف", {"MP": "FP"}),
    ("نَواصِي", "نصي", {"P": "FP"}),
]

# Words with "my", whose ya the mushaf leaves out: وَنُذُرِ, "and My warnings". The corpus
# has an empty piece for it at the other places of the kind, as in 13:30 مَتَابِ.
MY = "13:36:25 50:14:9 54:16:4 54:18:6 54:21:4 54:30:4 54:37:9 54:39:3"

# The case of nouns whose ending or neighbour shows that the corpus has another.
# From surah 9 to 57 it calls many of them nominative that are not.
CASES = [
    # Duals and plurals in ي, which no nominative has: after a noun or a preposition,
    # and as objects and the like. بَيْنَ يَدَيْهِ; فَوَجَدَ فِيهَا رَجُلَيْنِ. In 11:40 and 23:27
    # مِن كُلٍّ زَوْجَيْنِ ٱثْنَيْنِ is the object, as this mushaf reads.
    ("N NOM", "N GEN", """
        9:2:9 9:3:26 9:52:7 10:37:14 11:24:2 12:111:16 13:11:5 13:14:14 18:33:2 18:82:5 18:93:5
        18:96:8 20:110:4 21:28:4 22:76:4 25:48:7 26:197:8 26:198:5 27:61:13 27:63:12 28:27:7
        28:28:6 34:9:6 34:12:16 34:31:11 34:46:22 35:31:11 36:9:4 36:45:7 41:14:6 41:25:8
        41:42:6 43:38:9 46:21:13 46:30:13 48:10:10 48:16:8 49:1:7 49:10:6 53:9:3 55:17:2
        55:17:4 57:12:8 58:12:9"""),
    ("N NOM", "N ACC", """
        9:101:17 10:93:3 11:40:12 11:40:13 11:114:3 12:99:7 12:100:2 13:3:14 13:3:15 14:33:5
        14:35:10 15:88:3 16:7:7 16:76:4 17:4:10 17:16:7 17:70:3 17:101:8 18:18:12 18:32:7
        18:42:5 23:27:17 23:27:18 23:64:4 25:53:4 26:17:4 26:22:7 28:15:10 28:23:14 28:54:4
        33:30:11 33:31:10 33:68:3 34:16:8 34:16:9 35:1:9 36:14:4 38:45:6 40:11:4 40:11:6
        40:53:6 45:16:3 51:49:5 53:45:3 57:28:9"""),
    # Other visible endings, and words after بَيْن, فَوْق, بَعْد, كُلّ and غَيْر that end in a ya or a
    # long a: فَوْقَ رَأْسِى, كُلُّ أُنثَىٰ.
    ("N NOM", "N ACC", "10:2:3 18:18:6 18:18:8 26:19:2 27:60:13 39:17:12 39:23:7 69:25:10"),
    ("N NOM", "N GEN", "23:50:9 51:7:2 80:18:2 39:28:4 12:36:17 12:100:37 13:8:6 46:30:9"),
    ("N GEN", "N NOM", """
        4:8:7 9:67:2 9:71:2 18:46:6 18:46:7 19:76:6 19:76:7 37:48:2 38:31:5 38:52:2 39:38:22
        39:38:29 49:9:2 50:41:4 55:12:4 57:13:4"""),
    ("N ACC", "N NOM", "7:160:18 9:10:10 46:32:14"),
    ("N ACC", "N GEN", "10:21:7 11:10:5 41:50:7 14:37:8 58:13:5 11:1:8"),
    # وَأُخَرَ يَابِسَـٰتٍ, seen beside the seven green ears: it goes with سَبْعَ, "seven".
    ("N NOM", "N ACC", "12:43:14"),
    ("N GEN", "N ACC", "12:43:15"),
    # Called with what it belongs to ("my Lord", "O children of Adam") a noun is
    # accusative, as the corpus has it in 2:54 يَـٰقَوْمِ and 3:35 رَبِّ.
    ("N NOM", "N ACC", """
        10:71:8 11:28:2 11:29:1 11:30:1 11:42:13 11:45:5 11:47:2 11:50:6 11:51:1 11:52:1
        11:61:6 11:63:2 11:64:1 11:72:2 11:78:11 11:84:6 11:85:1 11:88:2 11:89:1 11:92:2
        11:93:1 12:4:5 12:5:2 12:33:2 12:63:6 12:65:9 12:67:2 12:81:5 12:84:4 12:87:1 12:97:2
        12:100:9 12:101:1 14:35:4 14:36:1 14:40:1 15:36:2 15:39:2 17:24:8 17:80:2 18:49:9
        19:4:13 19:6:7 19:8:2 19:10:2 21:46:8 21:89:5 21:97:10 23:23:7 23:26:2 23:39:2 23:93:2
        23:94:1 23:97:2 23:98:3 23:99:7 23:118:2 25:28:1 26:12:2 26:83:1 26:117:2 26:169:1
        27:44:19 27:46:2 28:16:2 28:17:2 28:21:6 28:24:8 28:26:3 28:33:2 29:30:2 29:36:6
        29:56:1 33:30:1 36:52:2 36:60:4 37:20:2 37:102:6 37:102:17 38:35:2 38:79:2 39:16:15
        39:39:2 39:53:2 39:56:4 40:29:1 40:30:4 40:32:1 40:38:4 40:39:1 40:41:1 43:51:6 43:68:1
        43:88:2 46:15:22 55:33:1"""),
    # With "my", which leaves no room for an ending: إِنَّ ٱبْنِى, "my son" after إِنَّ; عَلَى
    # ٱللَّهِ رَبِّى.
    ("N NOM", "N ACC", """
        2:38:11 10:15:36 11:41:9 11:45:7 11:56:15 11:57:17 11:61:25 11:90:7 11:92:12
        12:23:19 12:50:20 12:53:3 12:53:13 12:86:4 12:86:5 12:98:5 12:100:39 14:7:10
        14:39:11 15:42:2 15:49:2 15:50:2 17:65:2 18:52:4 18:56:15 18:102:6 18:106:7 18:106:8
        20:93:4 21:37:6 22:26:12 23:110:5 25:17:11 25:30:5 26:29:5 26:62:5 26:82:6 26:117:4
        26:169:3 27:40:36 27:44:22 28:16:5 28:25:8 29:56:5 34:36:3 34:39:3 34:45:11 34:48:3
        36:26:6 38:78:3 39:13:6 39:14:6 40:44:6 54:37:8 54:39:2"""),
    ("N NOM", "N GEN", """
        5:31:22 10:15:25 10:53:6 11:56:5 12:38:3 12:93:7 12:100:12 17:85:8 17:93:21 17:100:7
        18:98:9 18:98:14 18:109:7 18:109:14 27:40:23 28:38:10 34:3:9 37:57:3 38:32:8"""),
    # Words in a long a, whose cases all sound the same, by their place in the sentence:
    # ءَاتَيْنَا مُوسَى ٱلْكِتَـٰبَ; نَبَإِ مُوسَىٰ وَفِرْعَوْنَ. And أَخَا, أَبَا and the like,
    # which show it.
    ("N NOM", "N ACC", """
        2:260:8 3:152:24 7:117:6 9:40:36 9:52:6 9:78:7 9:107:20 11:50:3 11:61:3 11:84:3
        11:96:3 11:110:3 12:5:5 12:63:12 12:65:19 12:69:7 12:76:17 12:80:11 13:14:18 14:5:3
        16:62:10 16:89:23 16:102:12 17:2:2 17:60:10 17:69:7 17:101:3 18:1:11 21:3:4 21:15:4
        21:48:3 21:84:15 21:90:5 22:11:20 23:45:3 23:45:4 23:49:3 25:22:5 25:35:3 25:35:7
        26:10:4 26:36:3 26:65:2 27:10:2 27:45:5 27:80:4 28:27:6 28:31:3 28:43:3 28:43:10
        29:36:3 29:51:13 30:52:4 32:23:3 33:69:8 34:37:8 34:46:9 36:12:4 37:59:3 38:25:7
        38:40:4 38:43:8 39:21:29 39:42:17 40:23:3 40:26:5 40:53:3 40:54:2 41:45:3 41:50:23
        42:9:11 43:46:3 43:80:7 44:56:7 46:33:16 48:27:5 50:8:2 50:37:4 53:13:4 53:20:3
        53:41:4 53:45:5 53:47:4 53:50:4 56:62:4"""),
    ("N NOM", "N GEN", """
        8:42:7 11:17:13 11:60:4 16:30:13 16:90:7 16:90:8 16:97:7 17:1:11 17:15:15 17:26:3
        26:48:2 26:61:6 28:3:5 28:7:4 28:10:4 28:38:23 28:42:4 28:76:6 30:38:3 30:50:14
        32:21:4 33:33:8 35:18:5 35:18:18 37:8:5 38:69:7 39:7:19 39:10:11 39:37:11 40:3:7
        40:37:6 40:40:14 41:39:17 46:12:4 48:26:19 49:13:7 53:7:3 53:27:9 53:38:5 53:49:4
        53:56:5 55:78:4 58:9:14 58:12:10"""),
    ("N GEN", "N NOM", """
        4:8:6 9:51:10 9:73:8 9:95:13 10:57:12 11:41:6 11:41:7 13:18:24 13:29:5 16:29:7
        17:94:8 18:55:8 22:13:8 22:78:40 22:78:42 24:43:35 24:57:8 27:2:1 27:77:2 28:36:11
        29:25:22 29:68:16 34:43:23 39:23:22 39:32:14 39:60:13 41:44:15 41:44:25 43:63:3
        44:41:4 45:11:2 45:21:13 45:34:9 47:12:21 47:25:11 47:32:15 53:23:25 55:54:7
        57:15:10 57:15:13"""),
    ("N GEN", "N ACC", """
        33:40:4 4:161:2 11:68:7 11:102:6 11:117:5 12:21:8 12:30:8 12:111:20 16:28:4 16:64:11
        16:89:21 16:102:11 21:60:3 25:38:2 28:43:13 28:59:16 31:3:1 32:13:6 32:23:12 33:48:6
        33:53:16 34:18:8 34:46:8 38:26:13 40:53:4 40:54:1 41:17:5 47:19:14 53:19:3 53:42:4
        53:51:1 54:37:9 54:39:3"""),
    ("N ACC", "N GEN", """
        8:67:14 9:113:12 11:119:15 18:12:5 20:12:9 38:45:7 38:85:7 42:20:14 44:40:5 55:54:8
        58:13:6"""),
    # The subject, or what is said of it, on a weak letter: وَلِكُلِّ قَوْمٍ هَادٍ; عِقَابِ for
    # عِقَابِى.
    ("N GEN", "N NOM", """
        9:2:13 12:42:5 13:7:15 13:10:11 13:30:28 13:32:13 16:96:7 16:101:13 31:33:15 33:5:14
        33:37:19 54:16:4 54:18:6 54:21:4 54:30:4 57:26:11"""),
    # The object, or the word after إِنَّ, in ـات, whose i is both cases: خَلَقَ ٱلسَّمَـٰوَٰتِ.
    ("N GEN", "N ACC", """
        9:11:11 9:36:14 9:57:5 9:68:4 9:72:4 9:72:5 9:89:4 9:99:11 9:99:14 9:100:16 9:104:11
        10:67:13 11:7:4 11:11:5 11:23:5 11:114:9 12:35:8 12:76:26 13:2:4 13:2:22 13:3:22
        13:4:25 13:29:4 14:5:18 14:19:6 14:23:5 14:23:6 14:32:4 15:75:4 15:81:2 15:85:3
        16:3:2 16:12:13 16:16:1 16:57:3 16:79:5 16:79:16 17:9:12 17:21:9 17:99:7 18:30:5
        18:107:5 21:30:6 22:14:7 22:14:8 22:16:3 22:16:4 22:23:7 22:23:8 22:30:4 22:50:4
        22:52:24 22:56:9 22:72:5 22:72:17 23:30:4 24:21:10 24:33:30 24:41:12 24:55:7
        24:58:46 24:59:16 24:61:74 25:10:10 25:59:3 25:70:12 26:227:5 27:60:3 27:86:13
        27:93:5 28:36:5 28:45:15 28:47:15 28:59:13 29:7:4 29:9:4 29:24:18 29:58:4 29:61:5
        30:8:8 30:15:5 30:21:18 30:22:12 30:23:12 30:24:19 30:28:25 30:37:13 30:45:5 31:8:5
        31:10:2 31:25:5 31:31:16 32:4:4 32:19:5 32:26:16 33:4:15 33:39:3 33:49:6 33:50:17
        33:50:19 33:50:21 33:50:23 34:4:5 34:11:3 34:19:16 34:43:5 35:7:9 35:8:20 35:27:11
        35:41:4 36:34:3 36:81:4 37:153:2 38:24:20 38:29:6 39:5:2 39:38:5 39:42:24 39:52:13
        40:13:4 40:58:8 40:81:2 41:8:5 41:53:2 42:22:12 42:23:9 42:26:5 42:33:12 43:9:5
        43:16:5 45:3:5 45:8:2 45:13:14 45:17:2 45:21:11 45:25:5 45:30:5 45:35:4 46:3:3
        46:7:5 46:20:8 46:27:8 46:33:7 47:2:4 47:12:7 47:12:8 48:5:4 48:17:18 48:29:50
        50:9:8 50:10:2 50:38:3"""),
    # Names and other words without tanween, whose a is both cases: فَإِنَّ جَهَنَّمَ; ءَالِ
    # فِرْعَوْنَ.
    ("N GEN", "N ACC", """
        9:49:13 11:119:11 14:29:1 14:39:9 15:43:2 17:8:9 17:18:15 17:55:14 17:59:12 17:63:7
        18:100:2 18:102:12 21:29:10 21:72:3 21:72:4 21:78:1 21:78:2 21:79:2 21:83:1 21:85:2
        27:15:3 27:15:4 27:36:3 28:76:2 29:27:3 29:27:4 29:39:1 29:54:4 31:12:3 32:13:12
        34:10:3 37:123:2 37:139:2 38:30:3 38:34:3 38:41:3 38:45:4 38:45:5 38:56:1 38:85:2
        40:60:12 48:6:19 53:20:1"""),
    ("N ACC", "N GEN", """
        9:31:10 11:97:6 11:97:9 12:38:4 12:58:3 12:94:9 14:6:13 17:70:4 23:17:5 23:50:3
        24:13:5 26:11:2 26:44:6 26:48:3 26:95:2 28:3:6 28:8:3 28:9:3 33:13:6 36:60:5
        37:114:5 37:120:4 40:24:3 40:28:6 40:37:20 40:45:8 40:46:11 43:51:10 43:57:4 44:17:5
        54:41:4 57:27:9"""),
]

# The compound numbers, أَحَدَ عَشَرَ to تِسْعَةَ عَشَرَ, and ٱثْنَا عَشَرَ with its sisters. The
# second half is built on fatha and has no case (الدعّاس and الجدول: جزء مبني على الفتح
# لا محل له من الإعراب), so it gets none here; its place in the sentence is told by the
# first half. The corpus gives each a case, after the fatha.
SECOND_HALVES = [
    ("N ACC", "N", "5:12:10 7:160:3 7:160:19 9:36:7 12:4:9 74:30:3"),
    ("N GEN", "N", "2:60:12"),
]
# First halves that are built on fatha too, so that the ending shows no case: they have
# that of their place. تِسْعَةَ of عَلَيْهَا تِسْعَةَ عَشَرَ is the delayed subject, nominative;
# أَحَدَ عَشَرَ of 12:4 is what was seen, accusative. ٱثْنَا and its sisters are not built.
BUILT = {(12, 4, 8), (74, 30, 2)}

# More of the same, one place a line, in any order: the place, the case the corpus has,
# the case that is right, and the words it was read in, which only a reader needs. Add
# new ones here. A place that already stands in CASES is changed there instead; the
# build says so. If a rule of case_checks.py then reports the place or a neighbour,
# either the correction is wrong or the place belongs in RIGHT of that file.
CASES_READ = """
    # The object in ـات or in a long a, or joined to one: يَعْمَلُونَ ٱلسَّيِّـَٔاتِ.
    11:78:9    GEN ACC   كَانُوا۟ يَعْمَلُونَ ٱلسَّيِّـَٔاتِ
    11:114:11  GEN ACC   إِنَّ ٱلْحَسَنَـٰتِ يُذْهِبْنَ ٱلسَّيِّـَٔاتِ
    16:45:4    GEN ACC   ٱلَّذِينَ مَكَرُوا۟ ٱلسَّيِّـَٔاتِ
    25:70:11   GEN ACC   يُبَدِّلُ ٱللَّهُ سَيِّـَٔاتِهِمْ حَسَنَـٰتٍ
    26:51:7    GEN ACC   أَن يَغْفِرَ لَنَا رَبُّنَا خَطَـٰيَـٰنَآ
    28:84:14   GEN ACC   ٱلَّذِينَ عَمِلُوا۟ ٱلسَّيِّـَٔاتِ
    29:7:7     GEN ACC   لَنُكَفِّرَنَّ عَنْهُمْ سَيِّـَٔاتِهِمْ
    29:12:9    GEN ACC   وَلْنَحْمِلْ خَطَـٰيَـٰكُمْ
    37:105:3   NOM ACC   قَدْ صَدَّقْتَ ٱلرُّءْيَآ
    40:45:3    GEN ACC   فَوَقَىٰهُ ٱللَّهُ سَيِّـَٔاتِ مَا مَكَرُوا۟
    42:45:19   GEN ACC   خَسِرُوٓا۟ أَنفُسَهُمْ وَأَهْلِيهِمْ
    47:2:16    GEN ACC   كَفَّرَ عَنْهُمْ سَيِّـَٔاتِهِمْ
    48:5:13    GEN ACC   وَيُكَفِّرَ عَنْهُمْ سَيِّـَٔاتِهِمْ
    # Like the same words at 6:165 and like وَذَا ٱلنُّونِ in the ayah before.
    43:32:16   GEN ACC   وَرَفَعْنَا بَعْضَهُمْ فَوْقَ بَعْضٍ دَرَجَـٰتٍ
    21:89:1    GEN ACC   وَزَكَرِيَّآ إِذْ نَادَىٰ رَبَّهُۥ
    # What someone is, after كانَ.
    35:42:9    NOM ACC   لَّيَكُونُنَّ أَهْدَىٰ مِنْ إِحْدَى ٱلْأُمَمِ
    # After the word it owns, وَءَاخِرُ.
    10:10:9    NOM GEN   وَءَاخِرُ دَعْوَىٰهُمْ أَنِ ٱلْحَمْدُ لِلَّهِ
    # An adjective with the case of its noun.
    29:53:5    GEN NOM   وَلَوْلَآ أَجَلٌ مُّسَمًّى
    31:22:11   ACC GEN   بِٱلْعُرْوَةِ ٱلْوُثْقَىٰ
    40:67:28   GEN ACC   وَلِتَبْلُغُوٓا۟ أَجَلًا مُّسَمًّى
    # Genitives in َ, of words that have no tanween: they describe a genitive, explain
    # it or are joined to one. The word after most of them has its visible ٍ.
    3:87:9     ACC GEN   لَعْنَةَ ٱللَّهِ وَٱلْمَلَـٰٓئِكَةِ وَٱلنَّاسِ أَجْمَعِينَ
    12:20:4    ACC GEN   بِثَمَنٍ بَخْسٍ دَرَٰهِمَ مَعْدُودَةٍ
    12:46:15   ACC GEN   وَسَبْعِ سُنۢبُلَـٰتٍ خُضْرٍ وَأُخَرَ يَابِسَـٰتٍ
    34:13:7    ACC GEN   مِن مَّحَـٰرِيبَ وَتَمَـٰثِيلَ وَجِفَانٍ
    35:1:12    ACC GEN   أُو۟لِىٓ أَجْنِحَةٍ مَّثْنَىٰ وَثُلَـٰثَ وَرُبَـٰعَ
    35:1:13    ACC GEN   أُو۟لِىٓ أَجْنِحَةٍ مَّثْنَىٰ وَثُلَـٰثَ وَرُبَـٰعَ
    37:46:1    ACC GEN   بِكَأْسٍ مِّن مَّعِينٍ بَيْضَآءَ لَذَّةٍ
    56:18:2    ACC GEN   بِأَكْوَابٍ وَأَبَارِيقَ وَكَأْسٍ
    58:7:30    ACC GEN   وَلَآ أَدْنَىٰ مِن ذَٰلِكَ وَلَآ أَكْثَرَ
    # A kasra that is no genitive: the word has lost its last letter, a ya of its own or
    # the one of "my".
    13:36:25   GEN NOM   وَإِلَيْهِ مَـَٔابِ
    22:25:16   GEN NOM   سَوَآءً ٱلْعَـٰكِفُ فِيهِ وَٱلْبَادِ
    30:50:13   GEN NOM   إِنَّ ذَٰلِكَ لَمُحْىِ ٱلْمَوْتَىٰ
    37:163:4   GEN NOM   إِلَّا مَنْ هُوَ صَالِ ٱلْجَحِيمِ
    41:39:16   GEN NOM   إِنَّ ٱلَّذِىٓ أَحْيَاهَا لَمُحْىِ ٱلْمَوْتَىٰٓ
    42:32:3    GEN NOM   وَمِنْ ءَايَـٰتِهِ ٱلْجَوَارِ
    50:14:9    GEN NOM   فَحَقَّ وَعِيدِ
    # Its fatha shows the case: a word with ٱلْ has no other genitive than in a kasra.
    42:17:6    GEN ACC   أَنزَلَ ٱلْكِتَـٰبَ بِٱلْحَقِّ وَٱلْمِيزَانَ
    # A built word has the case of its place, whatever its ending (BUILT).
    74:30:2    ACC NOM   عَلَيْهَا تِسْعَةَ عَشَرَ
"""


def _cases_read() -> list[tuple[str, str, str]]:
    """CASES_READ in the form of the tables above it."""
    known = {place for _, _, places in CASES for place in places.split()}
    out = []
    for line in filter(None, map(str.strip, CASES_READ.splitlines())):
        if line.startswith("#"):
            continue
        place, was, now, *_ = line.split()
        assert {was, now} < {"NOM", "ACC", "GEN"} and was != now, f"no two cases: {line}"
        assert place not in known, f"{place} is corrected twice; change it where it stands first"
        known.add(place)
        out.append((f"N {was}", f"N {now}", place))
    return out

# لا before a jussive that something else asks for, so "not" and no prohibition:
# إِن تَدْعُوهُمْ لَا يَسْمَعُوا۟. The last two are read both ways.
NEGATIONS = """
    3:75:15 4:123:12 6:25:18 6:70:29 7:146:14 7:146:21 7:169:25 7:193:5 7:198:5 9:8:5
    9:39:9 14:34:10 16:18:5 16:76:17 22:73:23 35:14:3 35:18:11 36:23:9 36:23:14 46:32:2
    47:36:11 47:38:27 49:14:19 71:27:6 9:120:14 10:88:24"""

# 16:92 أَرْبَىٰ مِنْ, "more numerous than": a comparative, tagged as a verb.
NOUNS = {(16, 92, 18): (["PERF", "VF:4", "3MS"], ["MS", "NOM"])}
# 53:48 أَغْنَىٰ وَأَقْنَىٰ, "enriches and gives possessions": a verb, tagged as a noun.
VERBS = {(53, 48, 4): (["MS", "NOM"], ["PERF", "VF:4", "3MS"])}

# Nouns whose family the corpus leaves out or has wrong, said of every place of
# the word: (corpus lemma, root) -> (family, kind). noun_family.py finds them.
DERIVED = {
    # Without a family, while مُهاجِر, مُبارَك or مُعْتَد beside them have theirs.
    ("مُعْتَدي", "عدو"): (8, "ACT_PCPL"),
    ("مُبارَكَة", "برك"): (3, "PASS_PCPL"),
    ("مُخْتال", "خيل"): (8, "ACT_PCPL"),
    ("مُؤْصَدَة", "وصد"): (4, "PASS_PCPL"),
    ("مُضاعَفَة", "ضعف"): (3, "PASS_PCPL"),
    ("مُفَصَّلَة", "فصل"): (2, "PASS_PCPL"),
    ("تَذْكِير", "ذكر"): (2, "VN"),
    ("مُتَجاوِرَة", "جور"): (6, "ACT_PCPL"),
    ("مُقْنِعِي", "قنع"): (4, "ACT_PCPL"),
    ("مُعْتَرّ", "عرر"): (8, "ACT_PCPL"),
    ("مُضْطَرّ", "ضرر"): (8, "PASS_PCPL"),
    ("مُهْلِكِي", "هلك"): (4, "ACT_PCPL"),
    ("مُبَشِّرَة", "بشر"): (2, "ACT_PCPL"),
    ("مُسْوَدَّة", "سود"): (9, "ACT_PCPL"),
    ("مُرْتاب", "ريب"): (8, "ACT_PCPL"),
    ("مُنبَثّ", "بثث"): (7, "ACT_PCPL"),
    ("مُهاجِرَة", "هجر"): (3, "ACT_PCPL"),
    # Verbal nouns of III on فِعال, whose verb the Quran has too: قاتَلَ, جاهَدَ,
    # جادَلَ, عاقَبَ, خاطَبَ, مارَى; and of IV like إِصْباح and إِشْراق.
    ("قِتال", "قتل"): (3, "VN"),
    ("جِهاد", "جهد"): (3, "VN"),
    ("جِدال", "جدل"): (3, "VN"),
    ("عِقاب", "عقب"): (3, "VN"),
    ("خِطاب", "خطب"): (3, "VN"),
    ("مِراء", "مري"): (3, "VN"),
    # The same of a verb that the Quran does not have: لاوَذَ, ماسَّ, قاصَّ, جاهَرَ. The و of
    # لِواذ is only kept in III. Not لِزام, which may be of I.
    ("لِواذ", "لوذ"): (3, "VN"),
    ("مِساس", "مسس"): (3, "VN"),
    ("قِصاص", "قصص"): (3, "VN"),
    ("جِهار", "جهر"): (3, "VN"),
    ("إِبْكار", "بكر"): (4, "VN"),
    # Family I, again beside a twin that has it (ظالِم, عابِد, مَعْلُوم).
    ("ظالِمِي", "ظلم"): (1, "ACT_PCPL"),
    ("عابِدَة", "عبد"): (1, "ACT_PCPL"),
    ("حاضِرِي", "حضر"): (1, "ACT_PCPL"),
    ("مَعْلُومَة", "علم"): (1, "PASS_PCPL"),
    ("يابِسَة", "يبس"): (1, "ACT_PCPL"),
    ("تائِبَة", "توب"): (1, "ACT_PCPL"),
    ("سائِحَة", "سيح"): (1, "ACT_PCPL"),
    ("عاصِفَة", "عصف"): (1, "ACT_PCPL"),
    ("رادِّي", "ردد"): (1, "ACT_PCPL"),
    # With a wrong one.
    ("تَكاثُر", "كثر"): (6, "VN"),
    ("لاقِي", "لقي"): (1, "ACT_PCPL"),
    ("ضِعاف", "ضعف"): (0, ""),  # plural of ضَعِيف
    ("سِراع", "سرع"): (0, ""),  # of سَرِيع
    ("حِداد", "حدد"): (0, ""),  # of حَدِيد, "sharp"
    # Plurals of participles, one with their singular (twins.py).
    ("رِعاء", "رعي"): (1, "ACT_PCPL"),  # of راعٍ, "shepherd"
    ("خَزَنَت", "خزن"): (1, "ACT_PCPL"),
    ("زُرّاع", "زرع"): (1, "ACT_PCPL"),
    ("كَوافِر", "كفر"): (1, "ACT_PCPL"),
    ("صَوافّ", "صفف"): (1, "ACT_PCPL"),
    ("تَراقِي", "ترق"): (0, ""),  # of تَرْقُوَة, "collar bone"
    ("مَجُوس", "مجس"): (0, ""),  # a foreign name
}

# 7:22 فَدَلَّىٰهُمَا, "he made both of them fall": دَلَّى of the root of دَلْو, "bucket",
# which the corpus files under دَلَّ, "to show"; and the two أَدْعِيَآء of PIECES. Two
# verbs of family IV that the corpus files under family I: 9:37 يُضَلُّ بِهِ ٱلَّذِينَ
# كَفَرُوا۟ is the passive of أَضَلَّ, since ضَلَّ takes no object, and 53:51 فَمَآ أَبْقَىٰ,
# "He left none", is its perfect, that of بَقِيَ being بَقِيَ. And 19:32 بِوَٰلِدَتِى, "to my
# mother", which the corpus files under وَالِد, "father"; and the plurals beside it in
# PIECES. The word it is -> where it was. With the marks in the order of the corpus.
MOVED = {
    (7, 22, 1): ("د\u064eل\u0651\u064e", "دلل"),
    (9, 37, 6): ("ض\u064eل\u0651\u064e", "ضلل"),
    (53, 51, 3): ("ب\u064eق\u0650ي\u064e", "بقي"),
    (19, 32, 2): ("والِد", "ولد"),
    (2, 239, 3): ("رِجال", "رجل"),
    (22, 27, 6): ("رِجال", "رجل"),
    (34, 19, 5): ("أَسْفار", "سفر"),
    (38, 33, 5): ("سُوق", "سوق"),
    (48, 29, 39): ("سُوق", "سوق"),
    (33, 4, 18): ("دُعاء", "دعو"),
    (33, 37, 40): ("دُعاء", "دعو"),
}
_MOVES = [
    ("ROOT:دلل LEM:د\u064eل\u0651\u064e VF:1", "ROOT:دلو LEM:د\u064eل\u0651\u064eى VF:2", "7:22:1"),
    ("LEM:ض\u064eل\u0651\u064e VF:1", "LEM:أ\u064eض\u064eل\u0651\u064e VF:4", "9:37:6"),
    ("LEM:ب\u064eق\u0650ي\u064e VF:1", "LEM:ت\u064fب\u0652ق\u0650ي VF:4", "53:51:3"),
]

# Places that are another word than the one the corpus files them under (LEM), found when
# every meaning of the dictionary was held against all places of its word. The corpus has the
# tens under the units (أَرْبَعِين under أَرْبَع), plurals under a word of the root that is not
# their singular (أَغْلال, of غُلّ, under غِلّ), and verbs that differ in the middle vowel or in
# the family as one (تَهْوَىٰ, "desire", with تَهْوِى, "fall"). Each row: the root, the word of the
# corpus, the word it is; the tags that change with it, as they are and as they are right, by
# what stands before the root in the corpus and by what stands after the word; the places.
# A word that no earlier build had gets an entry after all others (build_assets.py), in the
# order of PARTED_ENTRIES. MOVED, above, says the same of the places moved before.
PARTED_NOUNS = [
    # ---- the tens. عِشْرُون, خَمْسِين, سِتِّين and ثَمانِين are words of their own in the corpus too.
    ("ربع", "أَرْبَع", "أَرْبَعِين", "", "", "2:51:4 5:26:5 7:142:10 46:15:19"),
    ("ثلث", "ثَلاث", "ثَلاثِين", "", "", "7:142:3 46:15:12"),
    ("سبع", "سَبْع", "سَبْعِين", "", "", "7:155:4 9:80:10 69:32:5"),
    ("تسع", "تِسْع", "تِسْعُون", "", "", "38:23:6"),

    # ---- plurals, now under their singular
    ("غلل", "غِلّ", "غُلّ", "", "", "7:157:27 13:5:17 34:33:24 36:8:5 40:71:2 76:4:5"),
    ("شعر", "شِعْر", "شَعْر", "", "", "16:80:21"),
    # بِـَٔانِيَةٍ مِّن فِضَّةٍ, "vessels of silver"; عَيْنٍ ءَانِيَةٍ of 88:5 is "boiling", a participle.
    ("أني", "آنِيَة", "إِناء", "ACT_PCPL VF:1 | F", "| MP", "76:15:3"),
    # كَانَ هُودًا أَوْ نَصَـٰرَىٰ: the plural of هائِد (الجدول), the participle of هادَ; no name of
    # the prophet Hud.
    ("هود", "هُود", "هائِد", "PN | M", "ACT_PCPL VF:1 | MP", "2:111:8 2:135:3 2:140:10"),
    ("شحح", "شُحّ", "شَحِيح", "", "", "33:19:1 33:19:22"),
    ("حلم", "حُلُم", "حِلْم", "", "", "52:32:3"),  # أَحْلَـٰمُهُم, "their minds"
    ("حفظ", "حَفِيظ", "حافِظ", "", "", "6:61:7"),  # حَفَظَة, like خَزَنَة of خازِن
    # "Like you", "the like of it": أَمْثال of مِثْل, as أَمْثال of مَثَل are "examples".
    ("مثل", "مَثَل", "مِثْل", "", "",
     "6:38:12 6:160:6 7:194:8 47:10:16 47:38:29 56:23:1 56:61:4 76:28:8"),

    # ---- verbal nouns that were taken for a plural, and a participle taken for a number
    ("قوم", "قائِم", "قِيام", "ACT_PCPL VF:1 | MP", "VN VF:1 | M", "4:5:9 5:97:6 51:45:4"),
    ("خصم", "خَصِيم", "خِصام", "| MP", "VN VF:3 | M", "43:18:7"),  # فِى ٱلْخِصَامِ, "in dispute"
    ("وقي", "تَقِيّ", "تُقاة", "| FP", "VN VF:1 | FS", "3:102:7"),  # like 3:28
    ("ثني", "ثانِي", "ثانٍ", "", "ACT_PCPL VF:1 |", "22:9:1"),  # ثَانِىَ عِطْفِهِۦ

    # ---- plurals under a word of their root that is not their singular, the second look
    # وَٱلرُّكَّعِ ٱلسُّجُودِ, "and those who bow and prostrate": سُجُود here is the plural of
    # ساجِد, as رُكَّع is of راكِع; at its other four places it is "prostration".
    ("سجد", "سُجُود", "ساجِد", "", "ACT_PCPL VF:1 |", "2:125:22 22:26:16"),
    # لَيَالٍ, "nights", is the plural of لَيْلَة (ثَلَـٰثَ لَيَالٍ, وَلَيَالٍ عَشْرٍ: a feminine), not of لَيْل.
    ("ليل", "لَيْل", "لَيْلَة", "| P", "| FP", "19:10:12 34:18:15 69:7:4"),
    ("ليل", "لَيْل", "لَيْلَة", "| MP", "| FP", "89:2:1"),
    # حَرَمًا ءَامِنًا, "a safe sanctuary": the noun حَرَم, not the adjective حَرام, "sacred".
    ("حرم", "حَرام", "حَرَم", "", "", "28:57:12 29:67:5"),
]
PARTED_VERBS = [
    # ---- of family I, with another middle vowel
    ("هوي", "هَوَى", "هَوِيَ", "", "", "2:87:22 5:70:14 53:23:19"),
    ("فرق", "فَرَقْ", "فَرِقَ", "", "", "9:56:10"),
    ("نصب", "نُصِبَتْ", "نَصِبَ", "", "", "94:7:3"),
    ("حصر", "حَصِرَتْ", "حَصَرَ", "", "", "9:5:10"),
    ("بعد", "بَعُدَتْ", "بَعِدَ", "", "", "11:95:9"),
    # يَلْبَسُونَ, "they wear": لَبِسَ يَلْبَسُ; تَلْبِسُوا۟ ٱلْحَقَّ بِٱلْبَـٰطِلِ, "mix", is لَبَسَ يَلْبِسُ.
    ("لبس", "لَبَسْ", "لَبِسَ", "", "", "16:14:12 18:31:15 35:12:19 44:53:1"),
    # وَمُلْكٍ لَّا يَبْلَىٰ, "a kingdom that does not decay": بَلِيَ يَبْلَى, not بَلا يَبْلُو, "test".
    ("بلو", "بَلَوْ", "بَلِيَ", "", "", "20:120:13"),
    # وَبِدَارًا أَن يَكْبَرُوا۟, "before they grow up": كَبِرَ يَكْبَرُ, not كَبُرَ يَكْبُرُ, "be great".
    ("كبر", "كَبُرَ", "كَبِرَ", "", "", "4:6:19"),
    # ---- and of another family
    ("غني", "أَغْنَى", "غَنِيَ", "", "", "7:92:6 10:24:37 11:68:3 11:95:3"),
    ("هوي", "هَوَى", "أَهْوَى", "VF:1 |", "VF:4 |", "53:53:2"),
    ("ظهر", "أَظْهَرَ", "تَظاهَرُ", "VF:4 |", "VF:6 |", "28:48:22"),
    ("مري", "تَمارَ", "تُمارِ", "", "", "42:18:17"),
    ("مري", "تَمارَ", "تُمارِ", "VF:1 |", "VF:3 |", "53:12:1"),
]
# The places of both -> (word of the corpus, root), as in MOVED.
PARTED = {
    tuple(map(int, place.split(":"))): (was, root)
    for root, was, _, _, _, places in PARTED_NOUNS + PARTED_VERBS for place in places.split()}
# The words of both that had no entry before, as (word, root), in the order they were added.
# Their entries are numbered in this order, after all others: a new one goes at the end,
# so that no entry before it gets another number, wherever its places are.
PARTED_ENTRIES = [
    ("أَرْبَعِين", "ربع"), ("هَوِيَ", "هوي"), ("هائِد", "هود"), ("قِيام", "قوم"), ("غَنِيَ", "غني"),
    ("ثَلاثِين", "ثلث"), ("سَبْعِين", "سبع"), ("غُلّ", "غلل"), ("حَصَرَ", "حصر"), ("فَرِقَ", "فرق"),
    ("بَعِدَ", "بعد"), ("شَعْر", "شعر"), ("ثانٍ", "ثني"), ("شَحِيح", "شحح"), ("تِسْعُون", "تسع"),
    ("خِصام", "خصم"), ("حِلْم", "حلم"), ("أَهْوَى", "هوي"), ("إِناء", "أني"), ("نَصِبَ", "نصب"),
    ("كَبِرَ", "كبر"), ("لَبِسَ", "لبس"), ("بَلِيَ", "بلو"), ("حَرَم", "حرم"),
]

_KINDS = {"ACT_PCPL", "PASS_PCPL", "VN"}

_ORDER = ["PERF|IMPF|IMPV", "VF:.*", "PASS", "ROOT:.*", "LEM:.*", "FAM:.*",
          "[123]?[MF]?[SDP]", "MOOD:.*"]


def _rank(tag: str) -> int:
    """The place of a tag of a verb in the order the corpus writes them."""
    return next(k for k, p in enumerate(_ORDER) if re.fullmatch(p, tag))


def _by_place(table: list) -> dict:
    out = collections.defaultdict(list)
    for was, now, places in table:
        for place in places.split():
            out[tuple(map(int, place.split(":")))].append((was.split(), now.split()))
    return out


def _parted(table: list) -> list[tuple[str, str, str]]:
    """PARTED_NOUNS or PARTED_VERBS as (tags it has, tags that are right, places)."""
    def tags(around: str, root: str, word: str) -> str:
        before, _, after = around.partition("|")
        return " ".join([*before.split(), f"ROOT:{root}", f"LEM:{word}", *after.split()])

    return [(tags(has, root, was), tags(right, root, now), places)
            for root, was, now, has, right, places in table]


def _changed(feats: list[str], was: list[str], now: list[str], place) -> list[str]:
    assert all(feats.count(t) == 1 for t in was) and not set(now) & (set(feats) - set(was)), (
        f"{place}: {feats} is not what {was} corrects")
    return [t for t in feats if t not in was] + now


def _nfc(text: str) -> str:
    """Marks may be typed in either order; the corpus has one."""
    return unicodedata.normalize("NFC", text)


def _derived(feats: list[str], family: int, kind: str) -> list[str]:
    """The tags of a noun with the family and the kind that are right."""
    rest = [t for t in feats if t not in _KINDS and not t.startswith("VF:")]
    return ([kind, f"VF:{family}"] if family else []) + rest


def read() -> dict:
    """(surah, ayah) -> word -> [(form, part of speech, tags)] of its pieces."""
    morph = collections.defaultdict(lambda: collections.defaultdict(list))
    verbs = _by_place(CORRECTIONS + _MOVES + _parted(PARTED_VERBS))
    subjects = _by_place(SUBJECTS)
    nouns, to_verbs = dict(NOUNS), dict(VERBS)
    derived = {(_nfc(lemma), root): right for (lemma, root), right in DERIVED.items()}
    unused = set(derived)
    for line in FILE.read_text(encoding="utf-8").splitlines():
        if not line.strip():
            continue
        loc, form, pos, joined = line.split("\t")
        s, a, w, _ = (int(x) for x in loc.split(":"))
        place, feats = (s, a, w), joined.split("|")
        if pos == "V":
            for was, now in verbs.pop(place, ()):
                feats = sorted(_changed(feats, was, now, place), key=_rank)
            if place in nouns:
                pos, feats = "N", _changed(feats, *nouns.pop(place), place)
        elif place in subjects and "PRON" in feats and "SUFF" in feats:
            for was, now in subjects.pop(place):
                feats = _changed(feats, was, now, place)
        elif pos == "N" and place in to_verbs:
            pos = "V"
            feats = sorted(_changed(feats, *to_verbs.pop(place), place), key=_rank)
        elif pos == "N":
            word = tuple(_nfc(next((t[len(k):] for t in feats if t.startswith(k)), ""))
                         for k in ("LEM:", "ROOT:"))
            if word in derived:
                feats = _derived(feats, *derived[word])
                unused.discard(word)
        morph[(s, a)][w].append((form, pos, feats))
    left = [*verbs, *subjects, *nouns, *to_verbs, *unused]
    assert not left, f"corrections of what is not there: {left}"
    _cut_again(morph)
    _correct_pieces(morph)
    _correct_genders(morph)
    _mark_emphatic(morph)
    check(morph)
    check_cases(morph)
    return morph


def _places(text: str) -> list[tuple[int, int, int]]:
    return [tuple(map(int, place.split(":"))) for place in text.split()]


def _correct_pieces(morph: dict) -> None:
    parted = [(f"N {was}", f"N {now}", places) for was, now, places in _parted(PARTED_NOUNS)]
    for was, now, places in PIECES + parted + CASES + _cases_read() + SECOND_HALVES:
        (pos, *tags), (new_pos, *new_tags) = was.split(), now.split()
        for s, a, w in _places(places):
            pieces = morph[(s, a)][w]
            found = [k for k, (_, p, feats) in enumerate(pieces)
                     if p == pos and all(t in feats for t in tags)]
            assert len(found) == 1, f"{s}:{a}:{w}: {len(found)} pieces are {was}"
            form, _, feats = pieces[found[0]]
            at = feats.index(tags[0])  # the first tag says what the piece is
            rest = [t for t in feats if t not in tags]
            pieces[found[0]] = (form, new_pos, rest[:at] + new_tags + rest[at:])
    for s, a, w in _places(MY):
        pieces = morph[(s, a)][w]
        assert pieces[-1][0].endswith("\u0650") and "SUFF" not in pieces[-1][2], pieces
        pieces.append(("", "N", ["PRON", "SUFF", "1S"]))


def _correct_genders(morph: dict) -> None:
    right = {(_nfc(lemma), root): tags for lemma, root, tags in GENDERS}
    used = set()
    for words in morph.values():
        for pieces in words.values():
            for k, (form, pos, feats) in enumerate(pieces):
                word = tuple(_nfc(next((t[len(p):] for t in feats if t.startswith(p)), ""))
                             for p in ("LEM:", "ROOT:"))
                if pos != "N" or word not in right:
                    continue
                was = next((t for t in feats if re.fullmatch("[MF]?[SDP]|[MF]", t)), "")
                now = right[word].get(was)
                if now is None:
                    continue
                used.add((word, was))
                at = feats.index(was) if was else feats.index("LEM:" + next(
                    t[4:] for t in feats if t.startswith("LEM:"))) + 1
                pieces[k] = (form, pos, [*feats[:at], now, *feats[at + bool(was):]])
    left = {(word, was) for word, tags in right.items() for was in tags} - used
    assert not left, f"genders of what is not there: {left}"


def _cut_again(morph: dict) -> None:
    """Words that the corpus cuts in the wrong place."""
    # كِتَـٰبِيَهْ, "my record", like the same word in 69:19. The ه only keeps the vowel of
    # the ya at the end of the ayah; the corpus calls it "his".
    pieces = morph[(69, 25)][10]
    (form, pos, feats), (rest, _, tags) = pieces
    assert form.endswith("يَ") and tags == ["PRON", "SUFF", "3MS"], pieces
    pieces[:] = [(form[:-2], pos, feats), (form[-2:] + rest, "N", ["PRON", "SUFF", "1S"])]
    # يَـٰصَـٰحِبَىِ ٱلسِّجْنِ, "O two companions of the prison": the ya is the ending of the dual,
    # which the corpus calls "my"; and it has a ya too many inside the word.
    for ayah in (39, 41):
        pieces = morph[(12, ayah)][1]
        (form, pos, feats), (rest, _, tags) = pieces[1:]
        assert "ىٰ" in form and "1S" in tags and feats[-1] == "NOM", pieces
        pieces[1:] = [(form.replace("ى", "") + rest, pos, [*feats[:-1], "MD", "ACC"])]


def _mark_emphatic(morph: dict) -> None:
    """MOOD:EMPH for a verb with the nun of emphasis. The corpus calls most of them
    indicative and some jussive, for the same لَا تَحْسَبَنَّ; but the nun takes the
    place of the ending that would show a mood."""
    # لَـَٔاتِيَنَّهُم, the only one with the nun left on the verb.
    pieces = morph[(7, 17)][2]
    form, pos, feats = pieces[1]
    assert form[-3] == "ن" and pos == "V", pieces
    pieces[1:2] = [(form[:-3], pos, feats), (form[-3:], "P", ["EMPH", "SUFF", "LEM:ن"])]
    for words in morph.values():
        for pieces in words.values():
            if not any("EMPH" in feats and "SUFF" in feats for _, _, feats in pieces):
                continue
            for k, (form, pos, feats) in enumerate(pieces):
                if pos == "V":
                    pieces[k] = (form, pos, [
                        "MOOD:EMPH" if t.startswith("MOOD:") else t for t in feats])


# ---- the comparison

_SIGNS = re.compile("[\u06d6-\u06ed\u0640\u0653]")  # of recitation, and the madd
_MARKS = re.compile("[\u064b-\u065f\u0670\u06d6-\u06ed\u0640]")
_FIVE = re.compile("[23]M?P|2FS|[23][MF]?D")  # the persons whose indicative ends in ن
# Verbs whose ending hides the mood, read one by one: subjunctives joined to one
# that is further back than the nearest verb. 34:6 وَيَرَى is read both ways.
_READ = {(8, 42, 27), (34, 6, 1), (53, 26, 18), (60, 12, 28)}
_MERGED = {(12, 11, 6)}  # تَأْمَ۫نَّا, two ns in one


def _governor(form: str, pos: str, feats: list[str]) -> str:
    """The mood that a piece asks for in the verb after it, or empty."""
    if pos == "P":
        word = _MARKS.sub("", form)
        if {"PRO", "IMPV"} & set(feats) or "NEG" in feats and word in ("لم", "لما"):
            return "JUS"
        if "COND" in feats and word.startswith("إ"):
            return "JUS"
        if {"PRP", "CAUS"} & set(feats) or "NEG" in feats and word == "لن":
            return "SUBJ"
        if word == "حتى" and "P" in feats or "SUB" in feats and word in ("أن", "أ", "كى", "كيلا"):
            return "SUBJ"
    return "JUS" if pos == "N" and "COND" in feats else ""


def check(morph: dict) -> None:
    """Compares the mood of every imperfect with its ending and with what stands
    before it. What it finds belongs in the tables above."""
    slips = []
    read_nots = set(_places(NEGATIONS))
    for (s, a), words in morph.items():
        line = [((s, a, w), piece) for w in sorted(words) for piece in words[w]]
        nearest = ""  # the mood asked for last, or of the last verb
        for k, (place, (form, pos, feats)) in enumerate(line):
            mood = next((t[5:] for t in feats if t.startswith("MOOD:")), "")
            if pos != "V" or not mood or mood == "EMPH":
                nearest = _governor(form, pos, feats) or ("" if pos == "V" else nearest)
                continue
            before = line[k - 1][1] if k else ("", "", [])
            asked = _governor(*before)
            person = next(t for t in feats if re.fullmatch("[123][MF]?[SDP]", t))
            text = _SIGNS.sub("", form)
            allowed = {"IND", "SUBJ", "JUS"}
            hidden = False
            if _FIVE.fullmatch(person):
                # The ن comes after the و, ا or ي of the person, or in one with the
                # ن of نِى: أَتُحَـٰٓجُّوٓنِّى.
                ends = [_SIGNS.sub("", f) for p, (f, _, t) in line[k + 1:k + 3]
                        if p == place and "PRON" in t]
                ends = ends or [text[-2:]]  # تَعْجَبِينَ, one piece in the corpus
                raised = ("ن" in ends[0] or ends[1:] and re.match(
                    "ن[\u064e-\u0650]?\u0651", ends[1]))
                allowed = {"IND"} if raised else {"SUBJ", "JUS"}
            elif person in ("2FP", "3FP"):
                hidden = True
            elif text[-1] in "\u0670ىيوا":
                allowed = {"IND", "SUBJ"}
                hidden = text[-1] in "\u0670ى" and not text.endswith("\u0650ى")
            elif text[-1] == "\u0652":
                allowed = {"JUS"}
            elif text[-1] == "\u064f":
                allowed = {"IND", "JUS"}
            elif text[-1] == "\u064e":
                allowed = {"SUBJ", "JUS"}
            if mood not in allowed and place not in _MERGED:
                slips.append(f"{place} {form}: {mood}, by its ending {sorted(allowed)}")
            if asked and mood != asked:
                slips.append(f"{place} {form}: {mood}, after {before[0]}")
            if hidden and mood == "SUBJ" and nearest != "SUBJ" and place not in _READ:
                slips.append(f"{place} {form}: SUBJ, and nothing asks for it")
            if (mood == "JUS" and before[1] == "P" and "NEG" in before[2]
                    and _MARKS.sub("", before[0]) == "لا" and not _governor(*line[k - 2][1])
                    and line[k - 1][0] not in read_nots):
                slips.append(f"{line[k - 1][0]} {before[0]}: NEG before a jussive")
            nearest = mood
    assert not slips, "verbs to look at, see morphology.py:\n  " + "\n  ".join(slips)


# Words that keep one ending in every case, and the أَيّ of يَـٰٓأَيُّهَا.
_FIXED = {"قَبْل", "بَعْد", "حَيْث", "أَيّ", "اللَّهُمَّ", "رُب"}
# Whose own last letter is a ya: أَيْدِى, "hands"; مَوَٰلِيكُمْ, "your allies".
_IN_YA = {"يَد", _nfc("مَوالِي")}
_BEFORE_GENITIVE = {"بين", "فوق", "عند", "تحت", "خلف", "كل", "بعض", "غير"}


_BEFORE_NAMES = {"بنى", "ءال", "ابن", "ٱبن", "قوم", "أهل", "ملة"}  # ءَالِ فِرْعَوْنَ
# The nouns that show their case in a long vowel, and what each says: أَبَآ أَحَدٍ.
_OF_FIVE = {_nfc(word) for word in ("أَب", "أَخ", "ذُو")}
_LONG = {"و": "NOM", "ا": "ACC", "ي": "GEN", "ى": "GEN"}
_SISTERS = re.compile("نَّ$|لَعَلَّ$|لَيْتَ$")  # إِنَّ, أَنَّ, كَأَنَّ, لَـٰكِنَّ: إِنَّ جَهَنَّمَ


def check_cases(morph: dict) -> None:
    """Compares the case of every noun with its ending, where that shows it, and with
    the word before it. What it finds belongs in CASES."""
    slips = []
    fixed = {_nfc(word) for word in _FIXED}
    for (s, a), words in morph.items():
        before = ("", "", [])
        for w in sorted(words):
            called = article = False
            for form, pos, feats in words[w]:
                called |= "VOC" in feats
                article |= "DET" in feats
                case = next((t for t in feats if t in ("NOM", "ACC", "GEN")), "")
                if pos != "N" or not case or "PRON" in feats:
                    if "DET" not in feats:
                        before = (form, pos, feats)
                    continue
                lemma = next((_nfc(t[4:]) for t in feats if t.startswith("LEM:")), "")
                number = next((t[-1] for t in feats if re.fullmatch("[MF]?[SDP]", t)), "")
                text = _SIGNS.sub("", form)
                allowed = {"NOM", "ACC", "GEN"}
                if (s, a, w) in BUILT:
                    pass
                elif number == "D":
                    allowed = {"NOM"} if re.search("[ا\u0670](نِ)?$", text) else {"ACC", "GEN"}
                elif number == "P" and re.search("ين(\u064e)?$|\u0650[ىي]$", text) and lemma not in _IN_YA:
                    allowed = {"ACC", "GEN"}
                elif text[-1:] in ("\u064f", "\u064c") and lemma not in fixed and not called:
                    allowed = {"NOM"}
                elif text[-1:] == "\u064e" and number != "P" and lemma not in fixed:
                    allowed = {"ACC"} if article else {"ACC", "GEN"}
                elif text[-1:] == "\u0650" and number not in ("P", "D") and called:
                    allowed = {"ACC"}
                following = next(iter(words[w][words[w].index((form, pos, feats)) + 1:]), ("", "", []))
                last = _MARKS.sub("", form)[-1]
                if lemma in _OF_FIVE and number not in ("P", "D") and last in _LONG and "1S" not in following[2]:
                    allowed = {_LONG[last]}
                elif number == "P" and re.search("[\u064e\u0670]ا?ت\u0650$", text) and "1S" not in following[2]:
                    allowed = {"ACC", "GEN"}
                starts = form == words[w][0][0]
                if starts and before[1] == "P" and _SISTERS.search(_SIGNS.sub("", before[0])):
                    allowed = allowed & {"ACC"} or {"ACC"}
                governor = _MARKS.sub("", before[0])
                if "P" in before[2] and before[1] == "P" or (
                        starts and "PN" in feats and before[1] == "N" and governor in _BEFORE_NAMES) or (
                        before[1] == "N" and governor in _BEFORE_GENITIVE
                        and not re.search("[\u064b-\u064d]", before[0])
                        and not (governor == "غير" and case == "ACC" and before[0].endswith("\u064e"))):
                    allowed = allowed & {"GEN"} or {"GEN"}
                if case not in allowed:
                    slips.append(f"{s}:{a}:{w} {form}: {case}, not of {sorted(allowed)}")
                before = (form, pos, feats)
    assert not slips, "nouns to look at, see CASES of morphology.py:\n  " + "\n  ".join(slips)
