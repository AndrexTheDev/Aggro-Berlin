class_name FactionSystem
extends Node
## ============================================================
## FactionSystem — Kiez-Ruf + Kontroll-Vektor (Phase 71)
## ------------------------------------------------------------
## Ereignisgetrieben (0 Hz im Normalbetrieb): change() wird von
## NpcAI (Treffer/Tod), MissionSystem (Aufträge) und KiezFon
## (Wiedergutmachung) gerufen. Kein Timer, kein Per-Frame, kein
## Zeitverfall — Ruf ist eine Entscheidungsbilanz.
## PERFORMANCE: 1 Node, keine Signale im Baum, keine Allokation
## im Spielbetrieb außer bei echten Ruf-Änderungen.
## ============================================================

signal rep_changed(id: String, rep: float, delta: float, reason: String)

var rep: Dictionary = {}
var control: Dictionary = {}
var last_reason: String = ""


func _ready() -> void:
	add_to_group("faction_system")
	rep = FactionLib.default_rep()
	control = FactionLib.default_control()


func get_rep(id: String) -> float:
	return float(rep.get(id, 0.0))


func get_tier(id: String) -> int:
	return FactionLib.tier(get_rep(id))


func get_tier_name(id: String) -> String:
	return FactionLib.tier_name(get_rep(id))


## Ruf ändern — eine Wahrheit: jeder Aufrufer geht hierüber.
## spill = false: nur die eigene Fraktion (Wiedergutmachung, Look, Abbruch).
func change(id: String, delta: float, reason: String = "", spill: bool = true) -> void:
	if not FactionLib.IDS.has(id) or absf(delta) < 0.0001:
		return
	var deltas: Dictionary = FactionLib.apply_change(rep, id, delta) if spill else {id: delta}
	for f in FactionLib.IDS:
		var d := float(deltas.get(f, 0.0))
		if absf(d) < 0.0001:
			continue
		rep[f] = FactionLib.clamp_rep(get_rep(f) + d)
		rep_changed.emit(f, get_rep(f), d, reason if f == id else "%s (Spillover)" % reason)
	last_reason = reason


func on_member_hit(id: String, killed: bool) -> void:
	if killed:
		change(id, float(FactionLib.DELTA["killed"]), "Fraktionsmitglied getötet")
	else:
		change(id, float(FactionLib.DELTA["injured"]), "Fraktionsmitglied verletzt")


func on_mission_done(id: String) -> void:
	change(id, float(FactionLib.DELTA["mission_done"]), "Fraktions-Auftrag erfüllt")


func on_mission_aborted(id: String) -> void:
	change(id, float(FactionLib.DELTA["mission_aborted"]), "Fraktions-Auftrag abgebrochen", false)


## „Wiedergutmachung" (€ 1.500): +25, aber nie über Neutral (0).
func can_make_amends(id: String) -> bool:
	return FactionLib.IDS.has(id) and get_rep(id) <= FactionLib.TIER_UNERWUENSCHT


func make_amends(id: String) -> bool:
	if not can_make_amends(id):
		return false
	if not Game.spend_money(FactionLib.MAKE_AMENDS_COST):
		Game.show_hint("Wiedergutmachung kostet € %d — zu wenig Geld" % FactionLib.MAKE_AMENDS_COST, 1.8)
		return false
	var before := get_rep(id)
	var target := minf(0.0, before + float(FactionLib.DELTA["make_amends"]))
	change(id, target - before, "Wiedergutmachung", false)
	Game.show_hint("Wiedergutmachung bei %s — der Kiez vergisst nicht, aber er verzeiht." % FactionLib.name_of(id), 2.4)
	return true


## Look-Resonanz im Kiez (einmal je Begegnung): eigener Stil +1,
## Erzrivalen-Stil −2. Nur im eigenen Kiez der Fraktion.
func note_look(id: String, district: String, look_style: String) -> void:
	if live_presence(district, id) < FactionLib.PRESENCE_MIN:
		return
	if look_style == FactionLib.style_of(id):
		change(id, float(FactionLib.DELTA["look_own"]), "Eigener Stil im Kiez", false)
	elif look_style == FactionLib.style_of(FactionLib.arch_rival(id)):
		change(id, float(FactionLib.DELTA["look_rival"]), "Rivalen-Stil im Kiez", false)


func live_presence(district: String, id: String) -> float:
	return FactionLib.live_presence(control, district, id)


func dominant(district: String) -> String:
	return FactionLib.dominant(district, control)


## Preis-Faktor in Läden des Bezirks (dominante Fraktion + eigener Ruf).
func price_factor_for(district: String) -> float:
	var f := dominant(district)
	if f == "":
		return 1.0
	return FactionLib.shop_factor(get_rep(f))


func reaction_for(id: String, district: String, night: bool, look_style: String, provoked: bool) -> int:
	var own_kiez := live_presence(district, id) >= FactionLib.PRESENCE_MIN
	return FactionLib.reaction(get_rep(id), own_kiez, night, look_style,
		FactionLib.style_of(id), FactionLib.style_of(FactionLib.arch_rival(id)), provoked)


func shift_control(district: String, id: String, delta: float) -> void:
	FactionLib.shift_control(control, district, id, delta)


# ------------------------------------------------------------
# Persistenz (Game-Block „phase71")
# ------------------------------------------------------------

func get_save_data() -> Dictionary:
	return {"rep": rep.duplicate(), "control": control.duplicate(true)}


## Leerer Block (alter Spielstand) -> nichts überschreiben.
func load_data(d: Dictionary) -> void:
	if d.is_empty():
		return
	var r: Variant = d.get("rep", {})
	if r is Dictionary:
		var src: Dictionary = r
		for id in FactionLib.IDS:
			if src.has(id):
				rep[id] = FactionLib.clamp_rep(float(src[id]))
	var c: Variant = d.get("control", {})
	if c is Dictionary:
		var districts: Dictionary = c
		for district in districts.keys():
			var row: Variant = districts[district]
			if not (row is Dictionary):
				continue
			var src_row: Dictionary = row
			var dst := {}
			for id in FactionLib.IDS:
				dst[id] = clampf(float(src_row.get(id, 0.0)), 0.0, 1.0)
			control[str(district)] = dst
