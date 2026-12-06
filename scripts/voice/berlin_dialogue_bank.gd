class_name BerlinDialogueBank
extends RefCounted
## ============================================================
## BerlinDialogueBank — Datengetriebene Berliner Kiez-Phrasen-Bank
## ------------------------------------------------------------
## Zwei Darstellungsmodi für jede Äußerung (konfigurierbar):
##   * lesbarer Kiez-Klartext   -> field "text"   (immer gefüllt)
##   * optionaler Simlinerisch-
##     Lautschrift-Prefix       -> field "simlish" (Tag + Text)
## Die Sprechblase zeigt standardmäßig beides (Tag klein, Text groß).
## ------------------------------------------------------------
## Determinismus: Gleiche voice_seed + Archetyp + Kontext + Stimmung
## erzeugt IMMER denselben Text, dieselbe Silbenfolge und dieselbe
## geschätzte Dauer (FNV-1a via hash()). Kein Zufall ohne Seed.
## ------------------------------------------------------------
## PERFORMANCE: reine RefCounted-Statik, keine Nodes, keine
## Ressourcen-Loads. build_utterance() ist O(Silben) — Aufruf nur
## beim Äußerungsstart, niemals pro Frame.
## ============================================================

const ARCHETYPE_IDS := [
	"kiez_passant", "spaeti_besitzer", "clubgaenger", "rentner_fenster",
	"polizei_berlin", "ordnungsamt", "kurier_radler",
]
const CONTEXT_IDS := ["traffic", "theft", "spaeti", "weather", "police", "bump", "idle"]
const MOOD_IDS := ["neutral", "genervt", "panisch", "empört", "entspannt", "ansage"]

const CONTEXT_LABEL := {
	"traffic": "VERKEHR", "theft": "DIEBSTAHL", "spaeti": "SPÄTI",
	"weather": "WETTER", "police": "POLIZEI", "bump": "REMPLER", "idle": "KIEZ",
}

## Stimmregister je Archetyp (Basiswerte für SimVoiceEngine).
## base_hz = Grundfrequenz-Zentrum, span_hz = Silben-Wanderung,
## tempo = Silben pro Sekunde (mood-skaliert), grain = Rausch-Anteil,
## pause = Pausenwahrscheinlichkeit nach Silbe, emphasis = Betonungsgrad.
const ARCHETYPE_PROFILE := {
	"kiez_passant": {
		"base_hz": 118.0, "span_hz": 15.0, "tempo": 5.6,
		"grain": 0.34, "pause": 0.17, "emphasis": 0.50,
	},
	"spaeti_besitzer": {
		"base_hz": 132.0, "span_hz": 16.0, "tempo": 6.4,
		"grain": 0.30, "pause": 0.13, "emphasis": 0.60,
	},
	"clubgaenger": {
		"base_hz": 96.0, "span_hz": 11.0, "tempo": 4.4,
		"grain": 0.28, "pause": 0.32, "emphasis": 0.40,
	},
	"rentner_fenster": {
		"base_hz": 170.0, "span_hz": 23.0, "tempo": 5.2,
		"grain": 0.42, "pause": 0.27, "emphasis": 0.90,
	},
	"polizei_berlin": {
		"base_hz": 104.0, "span_hz": 9.0, "tempo": 6.9,
		"grain": 0.22, "pause": 0.09, "emphasis": 0.70,
	},
	"ordnungsamt": {
		"base_hz": 152.0, "span_hz": 12.0, "tempo": 6.1,
		"grain": 0.30, "pause": 0.35, "emphasis": 0.78,
	},
	"kurier_radler": {
		"base_hz": 140.0, "span_hz": 19.0, "tempo": 7.4,
		"grain": 0.40, "pause": 0.07, "emphasis": 0.55,
	},
}

## Stimmungs-Modulation: Tonhöhe, Tempo, Dynamik, Anstubser (Prefix).
const MOOD_TUNING := {
	"neutral":   {"pitch_shift": 1.00, "tempo_mul": 1.00, "dyn": 1.00, "prefix": ""},
	"genervt":   {"pitch_shift": 0.96, "tempo_mul": 1.10, "dyn": 1.30, "prefix": "Ey, "},
	"panisch":   {"pitch_shift": 1.22, "tempo_mul": 1.30, "dyn": 1.65, "prefix": "EY! "},
	"empört":    {"pitch_shift": 1.08, "tempo_mul": 0.97, "dyn": 1.55, "prefix": ""},
	"entspannt": {"pitch_shift": 0.92, "tempo_mul": 0.84, "dyn": 0.70, "prefix": ""},
	"ansage":    {"pitch_shift": 0.88, "tempo_mul": 0.74, "dyn": 0.55, "prefix": ""},
}

## Rahmen-Farben für Stimmungen (Sprechblasen-Tag).
const MOOD_COLOR := {
	"neutral":   Color(0.66, 0.74, 0.82),
	"genervt":   Color(1.00, 0.72, 0.32),
	"panisch":   Color(1.00, 0.38, 0.32),
	"empört":    Color(1.00, 0.55, 0.16),
	"entspannt": Color(0.52, 0.90, 0.55),
	"ansage":    Color(0.52, 0.78, 1.00),
}

## Simlinerisch-Silbenbausteine nach Vokalklasse. Diphthonge separat.
const SIMLISH_POOLS := {
	"a":  ["na", "da", "ba", "ka", "pa", "ma", "ta", "ra"],
	"e":  ["ne", "de", "be", "ke", "pe", "me", "te", "re"],
	"i":  ["ni", "di", "bi", "ki", "pi", "mi", "ti", "ri"],
	"o":  ["no", "do", "bo", "ko", "po", "mo", "to", "ro"],
	"u":  ["nu", "du", "bu", "ku", "pu", "mu", "tu", "ru"],
	"ei": ["nei", "dei", "bei", "kei", "mei", "tei"],
	"au": ["nau", "dau", "bau", "kau", "mau", "tau"],
	"eu": ["neu", "deu", "beu", "keu", "meu"],
}
## Berliner Silben-Anker für den fallenden Ausklang.
const SIMLISH_ANCHORS := ["wa", "ey", "icke"]

## Phrasen: Archetyp -> Kontext -> Zeilen (Berliner Schnauze, Klartext).
const LINES := {
	"kiez_passant": {
		"traffic": [
			"Ick steh hier seit ‘ner halben Stunde, wa!",
			"Schon wieda SEV oder wat?!",
			"Dit is ja hier wie an der Avus — nüscht läuft!",
			"Alter, dit geht ja schneller in Stettin.",
			"Dit ham wa doch gar nich verabredet!",
		],
		"theft": [
			"Ey! Is dit dein Wagen oder wat?!",
			"Hier wird geklaut, sag ick ma vorsichtshalber!",
			"Wartet, der lüppt den Wagen!",
			"Mensch, sowat ham wa hier selten erlebt.",
		],
		"spaeti": [
			"Einen Astra, bitte. Und Mach schnell, wa?",
			"Dit geht fix, ick will nur ‘n Bier.",
			"Is der Späti heut wieder bis Mitternacht offen?",
			"Kasse klemmt? Sage nur: Späti eben.",
		],
		"weather": [
			"Dit is doch keen Wetter, dit is ‘ne Zumutung.",
			"Regen in Berlin — wen überrascht dit noch?",
			"17 Grad und grauer Himmel. Klassik.",
			"Dit macht ‘s wieder, wa, die graue Suppe.",
		],
		"police": [
			"Nanu? Die Wackelmänner sind aber flink heut.",
			"Ick zahl keene Miete für Stress, ick zahl für Ruhe.",
			"Hamse wieder wen verhaftet? Bestimmt keen Berliner.",
			"Polizei — da lass ick lieber dit Handy stecken.",
		],
		"bump": [
			"Ey, kiek uff de Straße, wa!",
			"Dit war knapp — Atze, dit reicht!",
			"Ick sach: Vorsicht, wa?!",
			"Nicht mal ‘nen Meter Abstand? Dit gibt ‘n Kratzer!",
		],
		"idle": [
			"Diesen Kiez hier, dit is mein Klassenzimmer.",
			"Dit Leben hier, dit is ‘n Abenteuer.",
			"Glück gehabt, Atze — dit war knapp.",
			"Berlin, dit is wie ‘ne Bockwurst: außen hart, innen weich.",
			"Dit wird schon, wa — dit wird dit werden.",
		],
	},
	"spaeti_besitzer": {
		"traffic": [
			"Verkehr überall — aber mein Späti läuft trotzdem durch!",
			"Dit Lieferauto kommt wieder zu spät, ich schwör ‘s!",
			"Der Stau is mein einziger Konkurrent, wa!",
			"Immer her mit den Kunden, egal wie dit Wetter!",
		],
		"theft": [
			"Nicht den Rotwein — den hat Mehmet noch nich bezahlt!",
			"Ey! Mein Lager! Der nimmt schon wieder ‘ne Flasche mit!",
			"Gleich ruf ick die 110!",
			"Raus mit dir — dit ham wir heut noch nich gebraucht!",
		],
		"spaeti": [
			"Herzlich willkommen! Alles frisch seit heute Früh!",
			"Kann ick dir helfen? Noch ‘n Bier dazu?",
			"Immer wieder gern, mein Freund!",
			"Dit Wetter? Dit Bier is kalt, dit Wetter egal!",
		],
		"weather": [
			"Bei dem Wetter sind alle durstig — perfekt für mich!",
			"Regen is mein bester Verkäufer heut!",
			"Dit Wetter bringt wenigstens Kundschaft!",
			"Komm rein, erst warm werden, dann quatschen!",
		],
		"police": [
			"Ach die? Die sind auch immer da, wenn ‘s regnet.",
			"Polizei im Kiez — dit is Tradition hier, wa?",
			"Noch ‘ne Kontrolle? Ick hab ehrlich gewerkelt, immer!",
			"Wenn die kommen, is alles paletti im Laden.",
		],
		"bump": [
			"Vorsicht, Jungs — dit is mein Laden hier!",
			"Ey! Nit solche Sprünge vor meine Tür!",
			"Dit gibt Kratzer auf ‘m Asphalt — und auf ‘n Nerven!",
			"Langsam, wa! Sonst kracht ‘s noch in meine Auslage!",
		],
		"idle": [
			"Späti Mehmet — dit is Berlin pur, wa?",
			"Immer gern, immer offen — dit is mein Leben.",
			"Hier kommt jeder mal vorbei, dit is mein Stolz!",
			"Kiez-Liebe, dit is der Grund, weshalb ick noch hier bin.",
		],
	},
	"clubgaenger": {
		"traffic": [
			"…wo bin ick hier… seit wann rollt hier Verkehr?",
			"Zeche? …Nu ja, dit zieht vorbei wie ‘n schlechter DJ.",
			"Ick fahr heut eh nur Bahn, wa.",
			"Brockt dit noch, dass die Bahn überhaupt fährt?",
		],
		"theft": [
			"Nene… dit Auto gehört mir… glaub ick wenigstens.",
			"Fahrn wa… dit passiert dem noch nich zweimal.",
			"…Hä? Wer klaut hier denn jetzt, dit bin ja wohl ick?",
			"Ick steh hier nur rum, wa. Nützt nüscht.",
		],
		"spaeti": [
			"Dit is mein sechster Späti-Besuch heut, wa?",
			"‘N Bier… zwei Bier… drei Bier — zähl nit nach, wa!",
			"Morning beer, Atze. Prost und Peace.",
			"Dit war noch offen? Dit rettet mir dit Leben grade!",
		],
		"weather": [
			"Grau? Alle Farben in Berlin sind grau nach Mitternacht.",
			"Dit Wetter passt zu dem Kater.",
			"Dancen wa heut auch bei Regen? Klar, wa!",
			"Son Nacht macht keinen Unterschied — da is immer Nacht.",
		],
		"police": [
			"Polizei… *gähn* …bestimmt wieder ‘ne Panoramakontrolle.",
			"Respekt, Streife… ick sag nüscht.",
			"…Wat? Ick war nur am Telefonieren, wa!",
			"Dit hier? Dit war doch gar nichts, wa!",
		],
		"bump": [
			"*gähn* …Sorry, Atze. Dit kommt vom vielen Tanzen.",
			"Dit war Absicht? Nee, dit war der Boden… dit Asphalt hier.",
			"Zeche reibt den Gehweg, wa. Pass auf!",
			"Der Boden hier is… rutschig. Sehr rutschig.",
		],
		"idle": [
			"Berlin by night, Atze — dit is better than sleep.",
			"Love is in the air — or is it smoke?",
			"Diesen Kiez bei Nacht, dit vergisst man nie.",
			"ZzZ… warte… dit war mein letzter Tanz, wa.",
		],
	},
	"rentner_fenster": {
		"traffic": [
			"Dit geht ja so nicht mit dem Verkehr hier!",
			"Früher war dit alles wieder besser!",
			"Rammt hier schon wieder jeder gegen jeder?!",
			"Ick ruf gleich mal das Ordnungsamt oder wat!",
		],
		"theft": [
			"Neeeein! Dit hab ick doch schon von unten gesehen!",
			"Dit is Diebstahl, merken Sie sich das!",
			"Dit ham wa 1956 schon erlebt, dit hier!",
			"Die Polizei müsste dit längst wissen — klauen!",
		],
		"spaeti": [
			"Schon wieder Späti-Besucher um Mitternacht — dit ken ick!",
			"Naa, dit hat sich ja hier wieder angestaut!",
			"Dit ham wir früher ooch schon gehabt, nur leiser.",
			"Früher hat man wenigstens noch geklingelt!",
		],
		"weather": [
			"Früher hatten wir richtige Jahreszeiten!",
			"Dit war früher Schnee bis April — sach ick Ihnen!",
			"Dit is ja gar keen Wetter, dit is ‘ne Zumutung!",
			"Dit Wetter hier macht den Körper weich!",
		],
		"police": [
			"Die sollten mal bei mir am Balkon vorbeikommen — dit stört hier!",
			"Polizei? Endlich mal was getan heut!",
			"Früher war die Polizei da, wenn man sie brauchte!",
			"Dit hier, dit is schon viel zu spät für Ordnung!",
		],
		"bump": [
			"Ey! Platz da, ihr Halbstarken!",
			"Dit gibt ‘nen Sturz! Dit is klar wie Klärwerk!",
			"Schon wieder ‘ner, der dit nich gelernt hat!",
			"Seit wann läuft man denn so?! Dit bedeutet Sturz!",
		],
		"idle": [
			"Dit ham wa halb so schlimm hier früher!",
			"Dit Leben hier is heut zutage verrückt!",
			"Ick hab dit alles schon dreimal gesehen!",
			"Seit 1973 wohn ick hier — dit war mal Acker!",
		],
	},
	"polizei_berlin": {
		"traffic": [
			"Kontrolle! Unterlagen bitte.",
			"Fahrn wa mal ran — dit is ‘ne Routinekontrolle.",
			"Weiter so — aber sach ick dir: anhalten!",
			"Dit Schild hier, dit war klar lesbar, wa?",
		],
		"theft": [
			"Hände weg! Polizei!",
			"Dit Fahrzeug is gemeldet — aussteigen, langsam!",
			"Raus mit den Händen aus den Taschen!",
			"Dit war ‘n ganz schlechter Einfall, wa?",
		],
		"spaeti": [
			"Schließen Sie bitte ab — die Party is vorbei.",
			"Keine Diskussion — Feierabend für alle.",
			"Ladenschluss is Ladenschluss, dit is Gesetz.",
			"Alles paletti hier? Dit war ‘ne kurze Frage.",
		],
		"weather": [
			"Wetter? Nu, dit spielt keine Rolle bei der Arbeit.",
			"Regen oder nicht — Ordnung muss sein.",
			"Dit Wetter macht keine Pause. Ick auch nicht.",
			"Bei Regen sind ‘se alle drinnen. Dit kommt mir recht.",
		],
		"police": [
			"Hier Streife 3-12 — alles ruhig.",
			"Melden: Kontrolle durchgeführt.",
			"Dienst ist Dienst, wa? Alles klar.",
			"Berlin bleibt Berlin — aber ruhig, wa?",
		],
		"bump": [
			"Auseinander! Alle weg hier!",
			"Kein Rempeln — dit reicht!",
			"Dit war jetzt das letzte Mal, wa?",
			"Ruhig bleiben, Atze. Dit reicht.",
		],
		"idle": [
			"Berlin is unser Kiez. Verstanden?",
			"Ruhig bleiben, wa?",
			"Dit hier is mein Revier, ick kenn dit.",
			"Alles im Rahmen, wa? Dit bleibt so.",
		],
	},
	"ordnungsamt": {
		"traffic": [
			"Dit hier is ‘ne Fußgängerzone, verstehen Sie?!",
			"Dit Knöllchen kommt nächste Woche. Mit Post.",
			"Dit is kein Witz — dit is die Parkraummarkierung!",
			"Dit Halteverbot hier, dit war doch klar lesbar!",
		],
		"theft": [
			"Diebstahl! Ick notiere alles! Alles!",
			"Kennzeichnen Sie sich aus! Sofort!",
			"Ordnungswidrigkeit, Diebstahl und Parkverletzung — dit notiere ick!",
			"Dit ham wa hier nich geduldet, und dit bleibt so!",
		],
		"spaeti": [
			"Ladenschluss um 22 Uhr — dit is Gesetz!",
			"Sortiment muss verzollt werden, wa!",
			"Dit Plakat hier, dit is zu laut. Weg damit!",
			"Feuerwerk? Dit is nur mit Genehmigung! Ende!",
		],
		"weather": [
			"Dit Schirmgestänge hier — ohne Genehmigung, dit gibt ‘s nich!",
			"Regen is kein Grund für Sondergenehmigungen!",
			"Dit Wetter interessiert mich nicht — dit Formular schon!",
			"Auch bei Regen gilt dit Halteverbot!",
		],
		"police": [
			"Kollegen! Seht her — dit ham wir uns gedacht!",
			"Wir koordinieren mit der Polizei!",
			"Dit is Sache des Ordnungsamts — und dit wissen die auch!",
			"Formular C ausfüllen, bitte!",
		],
		"bump": [
			"Rempeln?! Dit is es! Zettel! Ausfüllen!",
			"Dit Fall war vorhersehbar, dit steht so im Gesetz!",
			"Dit ham wir jetzt schriftlich — dit gibt ‘n Verwarnung!",
			"Dit is kein Spielplatz hier, dit is ‘ne Zone!",
		],
		"idle": [
			"Dit Schild hier — klar lesbar, wa?",
			"Ick bin hier der Ordnungsrahmen!",
			"Dit Regelwerk, dit is mein Lebensinhalt!",
			"Dit Formular A, dit kenn ick auswendig!",
		],
	},
	"kurier_radler": {
		"traffic": [
			"Links vorbei, rechts vorbei — los los los!",
			"Dit Lieferfenster is gleich zu — jede Minute zählt!",
			"Dit Fahrrad is schneller als jeder Stau!",
			"Achtung! Kurier! Space! Space!",
		],
		"theft": [
			"Nicht mein Fahrrad! Ick muss liefern!",
			"Dit hier is mein Arbeitsplatz, wa!",
			"Hände weg! Dit gehört dem Kurierdienst!",
			"Ick hab keine Zeit für dit hier!",
		],
		"spaeti": [
			"Nur ‘n Wasser, sonst nüscht! Bin gleich wieder weg!",
			"Zwei Minuten — dann muss ick weiter!",
			"Bestellung für nebenan, dit is dringend!",
			"Hydrierung, bevor dit hm wird!",
		],
		"weather": [
			"Schweiß is mein Parfum!",
			"Regen? Kein Problem — dafür hab ick Wechselkleidung!",
			"Dit Wetter macht mich nur schneller!",
			"Son Wetter, dit kennt ick! Dit bin ick gewohnt!",
		],
		"police": [
			"Kein Grund mich anzuhalten — dit Paket is dringend!",
			"Streife? Ick fahr nur — ick fahr nur!",
			"Dit war nur ein Knöllchen — ick fahr weiter!",
			"Dit is ein Notfall — dit is ein Notfall!",
		],
		"bump": [
			"Vorsicht, Vorsicht, Vorsicht! Kurier!",
			"Rechts vor ick! Dit kenn ick doch!",
			"Spoiler alert: dit war knapp!",
			"Kein Problem, ick bin praktisch schon weg!",
		],
		"idle": [
			"Lieferung in neun Minuten, wa? Rekord!",
			"Diesen Kiez kreuz und quer — dit kenn ick!",
			"Dit is mein Sprint, dit Fahrrad hier!",
			"Berlin von oben und unten — dit kenn ick!",
		],
	},
}


## ------------------------------------------------------------
## Öffentliche API
## ------------------------------------------------------------

static func archetype_ids() -> Array:
	return ARCHETYPE_IDS.duplicate()

static func context_ids() -> Array:
	return CONTEXT_IDS.duplicate()

static func mood_ids() -> Array:
	return MOOD_IDS.duplicate()

static func archetype_profile(archetype: String) -> Dictionary:
	if ARCHETYPE_PROFILE.has(archetype):
		return (ARCHETYPE_PROFILE[archetype] as Dictionary).duplicate()
	return (ARCHETYPE_PROFILE["kiez_passant"] as Dictionary).duplicate()

static func mood_tuning(mood: String) -> Dictionary:
	if MOOD_TUNING.has(mood):
		return (MOOD_TUNING[mood] as Dictionary).duplicate()
	return (MOOD_TUNING["neutral"] as Dictionary).duplicate()

static func mood_color(mood: String) -> Color:
	return MOOD_COLOR.get(mood, MOOD_COLOR["neutral"])


## Haupt-Einstieg: baut eine vollständige Äußerung (Klartext + Tag +
## Silben + Dauer-Schätzung). custom_text != "" schlägt die Bank
## (Stimmungs-Prefix wird dann NICHT vorangestellt — so steht der
## Text GENAU so in der Blase, wie der Aufrufer ihn vorgibt).
static func build_utterance(archetype: String, context: String, mood: String,
		voice_seed: int, custom_text: String = "") -> Dictionary:
	var arch := archetype if ARCHETYPE_PROFILE.has(archetype) else "kiez_passant"
	var ctx := context if CONTEXT_IDS.has(context) else "idle"
	var md := mood if MOOD_TUNING.has(mood) else "neutral"

	var rng := RandomNumberGenerator.new()
	rng.seed = utterance_seed(voice_seed, arch, ctx, md)

	var seed_text := custom_text.strip_edges()
	var mood_cfg := mood_tuning(md)
	var text: String
	if seed_text.is_empty():
		var lines: Array = (LINES[arch] as Dictionary)[ctx]
		text = lines[int(rng.randf() * float(lines.size()))]
		var prefix := str(mood_cfg.get("prefix", ""))
		if not prefix.is_empty():
			text = prefix + text
	else:
		text = seed_text

	var syllables := _simlish_for(text, rng)
	var tag := "-".join(syllables)
	var tempo := float(archetype_profile(arch).get("tempo", 5.6)) \
		* float(mood_cfg.get("tempo_mul", 1.0))
	var duration := estimate_duration(syllables.size(), tempo)

	return {
		"archetype": arch,
		"context": ctx,
		"mood": md,
		"text": text,
		"simlish": "[%s] • „%s“" % [tag, text],
		"simlish_tag": tag,
		"syllables": syllables,
		"syllable_count": syllables.size(),
		"duration": duration,
		"pitch_scale": float(mood_cfg.get("pitch_shift", 1.0)),
		"tempo": tempo,
		"accent": mood_color(md),
		"bubble_tag": "%s · %s · %s" % [
			str(CONTEXT_LABEL.get(ctx, "KIEZ")),
			md.to_upper(),
			tag],
	}


## Dauer-Schätzung für N Silben bei gegebenem Tempo (Finite-garantiert,
## niemals NaN). Etwas großzügiger als der Engine-Render (Angriff/Ausklang).
static func estimate_duration(syllable_count: int, tempo: float) -> float:
	tempo = clampf(tempo, 0.5, 20.0)
	var n := maxi(syllable_count, 1)
	var per := clampf(0.37 / tempo, 0.085, 0.42)
	var dur := float(n) * per + float(maxi(n - 1, 0)) * 0.018
	return clampf(dur, 0.30, 9.0)


## Deterministischer Seed aus (voice_seed, Archetyp, Kontext, Stimmung).
static func utterance_seed(voice_seed: int, archetype: String,
		context: String, mood: String) -> int:
	return hash("bb:%d:%s:%s:%s" % [voice_seed, archetype, context, mood])


## ------------------------------------------------------------
## Simlinerisch-Lautschrift (intern + für Tests)
## ------------------------------------------------------------

## Erzeugt die Simlish-Silbenliste zu einem Klartext. Heuristik:
## Vokalgruppen je Wort, Diphthonge ei/au/eu, Klassenzuordnung,
## 30 % Chance auf den Berliner Fall-Anker "wa" am Ende.
static func simlish_syllables(text: String, seed: int = 0) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("simlish:%d:%s" % [seed, text])
	return _simlish_for(text.to_lower(), rng)

static func _simlish_for(text: String, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	var words := text.to_lower().split(" ", false)
	for w in words:
		var groups := _vowel_groups(w)
		if groups.is_empty():
			continue
		var count := clampi(groups.size(), 1, 3)
		for i in count:
			var cls := _classify(groups[mini(i, groups.size() - 1)])
			var pool: Array = SIMLISH_POOLS.get(cls, SIMLISH_POOLS["a"])
			out.append(pool[int(rng.randf() * float(pool.size()))])
	if out.is_empty():
		out.append("nah")
	if rng.randf() < 0.30:
		out[out.size() - 1] = SIMLISH_ANCHORS[int(rng.randf() * float(SIMLISH_ANCHORS.size()))]
	return out

static func _vowel_groups(word: String) -> Array:
	var groups: Array = []
	var cur := ""
	var in_v := false
	var vowels := "aäeioöuüy"
	for i in word.length():
		var c := word[i]
		var is_v := vowels.contains(c)
		if is_v:
			if in_v:
				cur += c
			else:
				cur = c
				in_v = true
		elif in_v:
			groups.append(cur)
			cur = ""
			in_v = false
	if in_v:
		groups.append(cur)
	return groups

static func _classify(group: String) -> String:
	var g := group
	if g.begins_with("ei") or g.begins_with("ai") or g.begins_with("ey"):
		return "ei"
	if g.begins_with("au"):
		return "au"
	if g.begins_with("eu") or g.begins_with("äu"):
		return "eu"
	var c := g.substr(0, 1)
	match c:
		"a", "ä":
			return "a"
		"e":
			return "e"
		"i", "y":
			return "i"
		"o", "ö":
			return "o"
		"u", "ü":
			return "u"
		_:
			return "a"
