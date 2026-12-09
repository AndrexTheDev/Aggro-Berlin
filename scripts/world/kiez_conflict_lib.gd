class_name KiezConflictLib
extends RefCounted
## ============================================================
## KiezConflictLib — Kiez-Konflikt: Regeln + Mathe (Phase 76)
## ------------------------------------------------------------
## Wöchentliches Ereignis: zwei Fraktionen prügeln sich in einem
## Bezirk, in dem beide präsent sind. Der Spieler kann sich
## einmischen (eine Seite unterstützen) — der Ausgang verschiebt
## Ruf (±15/∓10) und Kiez-Kontrolle (±0,05).
## Reine Daten/Mathe, keine Nodes — headless testbar
## (docs/RPG_CRIME_ARCHITECTURE.md §3.1, §9 AP 9).
## ============================================================

## Ab dieser Präsenz kann eine Fraktion in einem Bezirk mitreden (zweite Seite).
## Bewusst niedriger als FactionLib.PRESENCE_MIN (0,2 = „eigener Kiez"), sonst
## gäbe es nur einen einzigen Bezirk mit zwei Fraktionen (Neukölln).
const RIVAL_MIN := 0.1
## Abstand zwischen zwei Konflikten (Spieltage).
const INTERVAL_DAYS := 7
## So lange dauert ein Konflikt, bevor er ohne Eingreifen entschieden wird.
const DURATION_DAYS := 3
## Mitglieder je Seite (2 + 2 NPCs, aus dem Pool).
const MEMBERS := 2
## Schaden eines Faustschlags im Konflikt (NPC gegen NPC).
const BRAWL_DAMAGE := 9.0
## Schlag-Frequenz (s).
const BRAWL_COOLDOWN := 1.0
## Die unterstützte Seite schlägt härter zu.
const SUPPORT_BUFF := 1.5
## Ab dieser Distanz wird der Konflikt auf der Karte markiert.
const DISCOVER_RADIUS := 60.0
## Ab dieser Distanz wird der Konflikt simuliert (Kampf nur in der Nähe).
const ACTIVE_RADIUS := 70.0
## Ruf: unterstützte Seite gewinnt / verliert.
const REP_WIN_SUPPORTED := 15.0
const REP_LOSE_SUPPORTED := -10.0
## Ohne Eingreifen: der Sieger gewinnt trotzdem etwas Boden.
const REP_WIN_ALONE := 5.0
const REP_LOSE_ALONE := -5.0
## Kontroll-Verschiebung im Bezirk (Sieger +, Verlierer −).
const CONTROL_SHIFT := 0.05


## Bezirke, in denen mindestens zwei Fraktionen präsent sind.
static func districts(control: Dictionary = {}) -> Array[String]:
	var out: Array[String] = []
	for district in FactionLib.PRESENCE.keys():
		if FactionLib.factions_in(str(district), control, RIVAL_MIN).size() >= 2:
			out.append(str(district))
	return out


## Konflikt auswürfeln: {"district", "a", "b"} oder {} (kein Kandidat).
## Der Bezirk des Spielers wird dreifach gewichtet (man erlebt ihn eher).
static func pick(control: Dictionary, rng: RandomNumberGenerator, player_district: String = "") -> Dictionary:
	var pool := districts(control)
	if pool.is_empty():
		return {}
	var weights: Array[float] = []
	var total := 0.0
	for d in pool:
		var w := 3.0 if d == player_district else 1.0
		weights.append(w)
		total += w
	var roll := rng.randf() * total
	var district := pool[pool.size() - 1]
	for i in pool.size():
		roll -= weights[i]
		if roll <= 0.0:
			district = pool[i]
			break
	var present := FactionLib.factions_in(district, control, RIVAL_MIN)
	# Reihenfolge nach Präsenz: a = stärkere Seite.
	present.sort_custom(func(x: String, y: String) -> bool:
		return FactionLib.live_presence(control, district, x) > FactionLib.live_presence(control, district, y))
	return {"district": district, "a": present[0], "b": present[1]}


## Zufälliger Punkt im Bezirk (bis 35 % der halben Ausdehnung um das Zentrum).
## Bezirksrechtecke überlappen (Gropiusstadt steckt in Neukölln, Mitte in
## Kreuzberg) und district_name() liefert den ersten Treffer — deshalb wird
## gewürfelt, bis der Punkt wirklich im genannten Bezirk liegt.
static func spot_in(district: String, rng: RandomNumberGenerator) -> Vector3:
	for d in BerlinMap.DISTRICTS:
		if str(d[5]) == district:
			var cx := float(d[0])
			var cz := float(d[1])
			for i in 12:
				var ox := rng.randf_range(-0.35, 0.35) * float(d[2])
				var oz := rng.randf_range(-0.35, 0.35) * float(d[3])
				var p := Vector3(cx + ox, 0.1, cz + oz)
				if BerlinMap.district_name(p) == district:
					return p
			return Vector3(cx, 0.1, cz)   # Bezirksmitte
	return Vector3.ZERO


## Reststärke einer Seite (Summe der Lebenspunkte, 0 = am Boden).
static func strength(healths: Array) -> float:
	var sum := 0.0
	for h in healths:
		sum += maxf(0.0, float(h))
	return sum


## Ausgang: Ruf- und Kontroll-Änderungen für beide Seiten.
## supported: "" | a | b — die Seite, die der Spieler unterstützt hat.
static func resolve(supported: String, winner: String, a: String, b: String) -> Dictionary:
	var loser := b if winner == a else a
	var helped := supported != "" and supported == winner
	var win_rep := REP_WIN_SUPPORTED if helped else REP_WIN_ALONE
	var lose_rep := REP_LOSE_SUPPORTED if supported != "" else REP_LOSE_ALONE
	return {
		"rep": {winner: win_rep, loser: lose_rep},
		"control": {winner: CONTROL_SHIFT, loser: -CONTROL_SHIFT},
		"helped": helped,
	}


## Statuszeile für HUD/KiezFon.
static func title(district: String, a: String, b: String) -> String:
	return "Kiez-Konflikt %s: %s vs. %s" % [district, FactionLib.short_of(a), FactionLib.short_of(b)]
