#!/usr/bin/env python3
"""Erzeugt scripts/voice/simlish_avoid.gd — die Sperrliste des Simlish-Generators.

Hintergrund (Phase 87): Der Generator baut Wörter aus Silben der Form
Anfang + Vokal + (Endung), 1–3 Silben, immer mit demselben Vokal. Damit
diese Wörter in keiner echten Sprache etwas bedeuten, werden hier alle
Wörter aus Häufigkeitslisten ermittelt, die genau dieses Muster erfüllen,
und als Sperrliste ausgegeben.

Aufruf:  python3 tools/simlish_avoid_build.py   (braucht: pip install wordfreq)
"""
import re
import sys
from collections import defaultdict

from wordfreq import top_n_list

# Muss mit scripts/voice/simlish_phrase.gd übereinstimmen.
ONSETS = ["b", "d", "g", "k", "m", "n", "p", "r", "s", "t", "w", "z", "l", "f",
          "h", "j", "v", "ch", "sh", "br", "kr", "tr", "gl", "bl", "pl", "sk", "st",
          "fl", "dr", "gr"]
VOWELS = ["a", "e", "i", "o", "u", "ei", "au", "eu", "oo", "ee", "ai", "aa", "ii"]
CODAS = ["", "n", "m", "l", "r", "s", "t", "k", "ng", "sch"]
# Endungen, die nur Ausrufe (EXCLAIM in SimlishPhrase) benutzen dürfen. Sie
# werden bei der Mustersuche mitgenommen, damit auch Ausrufe nie echt sind.
EXCLAIM_CODAS = ["h", "z", "sh"]
MIN_LEN = 3

# Häufigkeitslisten: (Sprache, Anzahl Wörter)
LANGS = {"de": 400000, "en": 200000, "tr": 30000, "ar": 30000, "ru": 30000,
         "pl": 30000, "fr": 30000, "es": 30000, "it": 30000, "nl": 30000,
         "ku": 30000, "sr": 10000, "hr": 10000, "bs": 10000, "el": 10000,
         "pt": 10000, "sv": 10000, "da": 10000, "no": 10000, "fi": 10000,
         "cs": 10000, "hu": 10000, "ro": 10000, "bg": 10000, "uk": 10000,
         "fa": 10000, "hi": 10000, "ur": 10000, "id": 10000, "ms": 10000,
         "vi": 10000, "ja": 10000, "zh": 10000, "ko": 10000, "he": 10000,
         "sq": 10000, "mk": 10000, "sl": 10000, "lt": 10000, "lv": 10000,
         "is": 10000, "ga": 5000, "cy": 5000, "eu": 5000, "ca": 5000,
         "gl": 5000, "af": 5000, "sw": 5000, "az": 5000, "kk": 5000,
         "uz": 5000, "tk": 5000, "mn": 5000, "hy": 5000, "ka": 5000,
         "tg": 5000, "ky": 5000, "tt": 5000, "my": 5000, "km": 5000,
         "lo": 5000, "ne": 5000, "si": 5000, "ta": 5000, "te": 5000,
         "ml": 5000, "kn": 5000, "pa": 5000, "or": 5000, "sd": 5000,
         "ps": 5000, "ckb": 5000, "am": 5000, "so": 5000, "ha": 5000,
         "yo": 5000, "ig": 5000, "st": 5000, "tn": 5000, "sn": 5000,
         "ti": 5000, "om": 5000}

# Ergänzung: echte Wörter, die in Frequenzlisten fehlen können (Interjektionen,
# Mundart, flektierte Formen, Lallwörter).
SUPPLEMENT = """
husch tusch wusch dusch kusch drusch fusch musch nusch pusch rusch lusch gusch zusch schusch
lasch fesch resch rasch wasch nisch disch gisch lisch risch krisch drisch trisch grisch glisch blisch plisch
skisch stisch flisch schisch chisch shisch brisch tasch basch gasch kasch masch nasch pasch sasch sesch desch
tesch mesch nesch vesch wesch zesch hesch jesch gesch kesch lesch besch zasch fasch brusch krusch grusch trusch
glusch blusch plusch flusch skusch stusch chusch shusch baus baur baut baum beil beim beben bebel becher besen
beten betet besser beste bestes bester bestem bengel kaut kauf kaum lauf laus maus haus saun staun braun zaun
gaun haun faun neun beun keun meun leun reun deun teun weun zeun feun geun heun jeun veun seu peun cheun sheun
steun skeun treun kreun breun greun fleun gleun pleun bleun kleun schleun schreun schneun streun stau blau grau
schau klau flau glau plau brau krau trau drau skau strau schlau schrau schnau mau lau rau sau tau wau zau fau gau
hau jau vau dau kau bau nau pau chau shau maumau kokos kokon popo pipi mama papa kaka dodo bubu didi bibi titi
fifi kiki lili mimi nini riri sisi wiwi zizi jiji vivi hihi haha hehe hoho bebe pepe tete dada baba nana lala
tata sasa wawa zaza jaja fafa gaga vava rara kuku gugu lulu mumu nunu pupu ruru susu tutu wuwu zuzu fufu juju
vuvu huhu bobo gogo koko lolo momo nono roro soso toto wowo zozo fofo jojo vovo dudu dede gege keke lele meme
nene rere sese wewe zeze fefe jeje veve chacha shasha blablabla lalala nanana hahaha jajaja mamama papapa
bebebe kokoko dododo dududu huhuhu jujuju kukuku lululu mumumu nununu pupupu rururu sususu tututu wuwuwu
zuzuzu fufufu gugugu vuvuvu bibibi dididi gigigi kikiki lilili mimimi ninini pipipi ririri sisisi tititi
wiwiwi zizizi fififi jijiji vivivi hihihi dedede gegege kekeke lelele mememe nenene pepepe rerere sesese
tetete wewewe zezeze fefefer jejeje veveve hehehe bobobo gogogo lololo momomo nonono popopo rororo sososo
tototo wowowo zozozo fofofo jojojo vovovo hohoho kakaka chachacha shashasha brabrabra krikrikri tritriti
glugluglu plaplapla blaat draas glaas graas graat kaat klaas klaat plaas schaam schaas schaat skaas skaat
staas meut staak skaal straal staal schaal schraal schnaal klaar schaar staar straar schraar schnaar
"""


def build_pattern():
    vow = "|".join(sorted(set(VOWELS), key=len, reverse=True))
    ons = "|".join(sorted(ONSETS, key=len, reverse=True))
    cod = "|".join(sorted(set([c for c in CODAS if c] + EXCLAIM_CODAS), key=len, reverse=True))
    syll = f"(?:{ons})(?:{vow})(?:{cod})?"
    return re.compile(f"^(?=.{{{MIN_LEN},}})({syll}){{1,3}}$"), vow


def generatable(word, pat, vow):
    if not pat.match(word):
        return False
    vowels = re.findall(vow, word)
    return len(set(vowels)) == 1


def main():
    pat, vow = build_pattern()
    hits = set()
    for lang, n in LANGS.items():
        try:
            words = top_n_list(lang, n)
        except Exception as exc:  # Sprache ohne Liste
            print(f"übersprungen: {lang} ({exc})", file=sys.stderr)
            continue
        for w in words:
            w = w.strip().lower()
            if len(w) < MIN_LEN or len(w) > 14 or not w.isalpha():
                continue
            if "ngng" in w:
                # Sicherheitsnetz in SimlishPhrase._safe_word(): ein Wort, das
                # "ng" anhängt, darf nie auf der Sperrliste landen.
                continue
            if generatable(w, pat, vow):
                hits.add(w)
    for w in SUPPLEMENT.split():
        w = w.strip().lower()
        if len(w) >= MIN_LEN and w.isalpha() and "ngng" not in w and generatable(w, pat, vow):
            hits.add(w)

    by_letter = defaultdict(list)
    for w in sorted(hits):
        by_letter[w[0]].append(w)

    out = []
    out.append("class_name SimlishAvoid")
    out.append("extends RefCounted")
    out.append("## ============================================================")
    out.append("## SimlishAvoid — Sperrliste des Simlish-Generators (Phase 87)")
    out.append("## ------------------------------------------------------------")
    out.append("## Wörter, die der Generator bauen KÖNNTE (Silbenmuster aus")
    out.append("## SimlishPhrase), die aber in echten Sprachen vorkommen. Der")
    out.append("## Generator würfelt so lange, bis ein Wort nicht auf dieser")
    out.append("## Liste steht — so bedeutet kein Simlish-Wort etwas.")
    out.append("## Quelle: Häufigkeitslisten (wordfreq) für 100+ Sprachen:")
    out.append("##   Deutsch 400.000, Englisch 200.000, Türkisch/Arabisch/Russisch/")
    out.append("##   Polnisch/Französisch/Spanisch/Italienisch/Niederländisch/")
    out.append("##   Kurdisch je 30.000, weitere Sprachen 5.000–10.000 Wörter,")
    out.append("##   plus eine Hand-Ergänzung (Interjektionen, Mundart, Lallwörter).")
    out.append("## Erzeugt mit tools/simlish_avoid_build.py — bei jeder Änderung")
    out.append("## an ONSETS/VOWELS/CODAS in SimlishPhrase neu erzeugen!")
    out.append("## ============================================================")
    out.append("")
    out.append(f"## Anzahl gesperrter Wörter: {len(hits)}")
    for letter in sorted(by_letter):
        out.append(f'const {letter.upper()} := "' + " ".join(by_letter[letter]) + '"')
    out.append("")
    # WICHTIG: Nur Buchstaben aufnehmen, für die es Wörter gibt. Ein Verweis auf
    # eine nicht definierte Konstante (z. B. "A") ist ein Parse-Fehler in Godot,
    # den gdparse NICHT meldet — die Klasse wäre dann zur Laufzeit nicht ladbar.
    letters = sorted(k.upper() for k in by_letter)
    out.append("const CHUNKS := [" + ", ".join(letters) + "]")
    out.append("")
    out.append("static var _set: Dictionary = {}")
    out.append("")
    out.append("")
    out.append("## true, wenn das Wort in einer echten Sprache vorkommt.")
    out.append("static func is_real(word: String) -> bool:")
    out.append("\tif _set.is_empty():")
    out.append("\t\t_build()")
    out.append("\treturn _set.has(word.to_lower())")
    out.append("")
    out.append("")
    out.append("## Anzahl gesperrter Wörter (für Tests/Doku).")
    out.append("static func count() -> int:")
    out.append("\tif _set.is_empty():")
    out.append("\t\t_build()")
    out.append("\treturn _set.size()")
    out.append("")
    out.append("")
    out.append("static func _build() -> void:")
    out.append("\tfor chunk in CHUNKS:")
    out.append("\t\tfor w in (chunk as String).split(\" \", false):")
    out.append("\t\t\t_set[w] = true")
    out.append("")
    with open("scripts/voice/simlish_avoid.gd", "w", encoding="utf-8") as fh:
        fh.write("\n".join(out))
    print(f"{len(hits)} Wörter geschrieben nach scripts/voice/simlish_avoid.gd")


if __name__ == "__main__":
    main()
