class_name HeatService
extends Node
## ============================================================
## HeatService — Fahndung & Abtauchen (Phase 74)
## ------------------------------------------------------------
## Dünnes System (4 Hz, Gruppe "heat_service") nach dem Muster aus
## docs/RPG_CRIME_ARCHITECTURE.md §3.8:
##  * Sichtlinie der Polizei-NPCs (≤ 5 Raycasts je Tick)
##  * letzte bekannte Position (lkp) — Cops suchen dort, der Pool
##    spawnt um die lkp statt um den Spieler
##  * Täterbeschreibung (Look + Fahrzeug) + Verdacht → Wiedererkennung
##  * Versteck: eigenes Objekt + 5 s ohne Sicht = schnellerer Abbau
## Game liest nur Skalare (heat_seen, heat_lkp …) — kein Node-Lookup
## im Hot-Loop der NPCs.
## ============================================================

const TICK := 0.25

var seen: bool = false
var unseen_s: float = 999.0
var lkp: Vector3 = Vector3.ZERO
var lkp_valid: bool = false
## {look: Array, vehicle: String, confidence: float, district: String, heat: float, day: int}
var description: Dictionary = {}
var suspicion: float = 0.0
var hidden: bool = false
var hide_factor: float = 1.0
var ticks: int = 0

var _timer: float = 0.0
var _lkp_node: Node3D = null
var _ray: PhysicsRayQueryParameters3D = null
var _seen_dist: float = 0.0


func _ready() -> void:
	add_to_group("heat_service")
	# Phase 69/74: strafbare Einnahme in der Öffentlichkeit macht auffällig.
	var ix := get_tree().get_first_node_in_group("intox_system")
	if ix != null and ix.has_signal("dose_taken") and not ix.is_connected("dose_taken", on_dose):
		ix.connect("dose_taken", on_dose)
	_lkp_node = Node3D.new()
	_lkp_node.name = "LKP"
	add_child(_lkp_node)
	_ray = PhysicsRayQueryParameters3D.new()


func _process(delta: float) -> void:
	_timer += delta
	if _timer < TICK:
		return
	var dt := _timer
	_timer = 0.0
	_tick(dt)


func _tick(dt: float) -> void:
	ticks += 1
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		seen = false
		hidden = false
		hide_factor = 1.0
		_publish()
		return
	var ppos := player.global_position
	# Versteck: eigenes Objekt (PropertySystem kennt die Fläche).
	hidden = false
	hide_factor = 1.0
	var ps := get_tree().get_first_node_in_group("property_system")
	if ps != null and ps.has_method("hideout_at"):
		var h: Dictionary = ps.call("hideout_at", ppos)
		if not h.is_empty():
			hidden = true
			hide_factor = float(h.get("factor", 1.0))
	_expire_description()
	var active := Game.wanted_level > 0 or not description.is_empty()
	var now_seen := false
	if active:
		now_seen = _scan_cops(player, ppos)
	if now_seen:
		unseen_s = 0.0
		lkp = ppos
		lkp_valid = true
		_lkp_node.global_position = lkp
		if Game.wanted_level > 0:
			# Cops sehen den Spieler JETZT → Beschreibung nachführen.
			_refresh_description(ppos, 0.25)
	else:
		unseen_s = minf(unseen_s + dt, 999.0)
		if not active:
			lkp_valid = false
	seen = now_seen
	# Verdacht: nur ohne laufende Fahndung (sonst ist der Spieler eh dran).
	if not description.is_empty() and Game.wanted_level == 0:
		if seen:
			var rate := HeatLib.suspicion_rate(
				_similarity(player), _clothing_value(player, "conspicuous"),
				_clothing_value(player, "conceal"),
				BerlinMap.district_name(ppos) == str(description.get("district", "")),
				float(description.get("confidence", 0.0)), _seen_dist, Game.wanted_level)
			suspicion = clampf(suspicion + rate * dt, 0.0, 1.0)
			if suspicion >= 1.0:
				suspicion = 0.0
				Game.raise_heat_to(minf(float(description.get("heat", 20.0)), HeatLib.RECOGNIZE_HEAT_CAP))
				_refresh_description(ppos, 0.25)
				Game.show_hint("Wiedererkannt — die Polizei hat dich im Blick!", 2.5)
		else:
			suspicion = maxf(0.0, suspicion - HeatLib.SUSPICION_DECAY * dt)
	elif Game.wanted_level > 0:
		suspicion = 0.0
	_publish()


## Sichtlinie: jeder Polizei-NPC in Reichweite, im Sichtkegel (oder < 8 m),
## mit freiem Raycast Kopf → Spieler-Brust.
func _scan_cops(player: Node3D, ppos: Vector3) -> bool:
	var night := _is_night()
	var space := player.get_world_3d().direct_space_state
	var chest := ppos + Vector3(0.0, 1.2, 0.0)
	var checked := 0
	for n in get_tree().get_nodes_in_group("npc"):
		var npc := n as NpcAI
		if npc == null or not npc.is_police or npc.is_dead() or npc.in_vehicle:
			continue
		var cpos := npc.global_position
		var to := ppos - cpos
		to.y = 0.0
		var d := to.length()
		if d > HeatLib.VISION_DAY:
			continue
		var ang := 180.0
		if d > 0.01:
			var fwd := npc.global_transform.basis.z   # +Z = Blickrichtung (NpcAI)
			ang = rad_to_deg(acos(clampf(fwd.normalized().dot(to / d), -1.0, 1.0)))
		if not HeatLib.can_see(d, ang, night):
			continue
		checked += 1
		if checked > HeatLib.MAX_COPS:
			break
		_ray.from = cpos + Vector3(0.0, 1.6, 0.0)
		_ray.to = chest
		_ray.exclude = [npc.get_rid()]
		var hit := space.intersect_ray(_ray)
		if hit.is_empty() or hit.get("collider") == player:
			_seen_dist = d
			return true
		var col: Object = hit.get("collider")
		if col is SandboxVehicle and (col as SandboxVehicle).is_driven():
			_seen_dist = d
			return true
		if (hit["position"] as Vector3).distance_to(chest) < 2.0:
			_seen_dist = d
			return true
	return false


## Zeugen in Hör-/Sichtweite einer Straftat: [Cops, Zivilisten].
func witnesses(pos: Vector3, skip: Object = null) -> Vector2i:
	var cops := 0
	var civs := 0
	for n in get_tree().get_nodes_in_group("npc"):
		var npc := n as NpcDummy
		if npc == null or npc == skip or npc.is_dead():
			continue
		if npc.global_position.distance_to(pos) > HeatLib.VISION_DAY:
			continue
		if npc.get("is_police") == true:
			cops += 1
		else:
			civs += 1
	return Vector2i(cops, civs)


## Phase 69/74: strafbare Einnahme laut Substanz-Policy. Cops sehen sie als Straftat
## (+10 Heat), Zivilisten machen den Spieler auffällig (Beschreibung + Verdacht).
## Bei laufender Fahndung ändert die Dosis nichts.
func on_dose(id: String) -> void:
	if not IntoxLib.is_use_illegal(id) or Game.wanted_level > 0:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var pos := player.global_position
	var w := witnesses(pos)
	if w.x >= 1:
		Game.add_crime(10.0, pos, "drugs")
	elif w.y >= 1:
		_refresh_description(pos, 0.0)
		suspicion = clampf(suspicion + 0.25, 0.0, 0.99)


## Heat einer Straftat MIT Zeugen-Faktor (Game.add_crime reicht amount,
## pos und kind hierher). „kill" bleibt +25 (Leichenfund), legt aber wie
## jede Straftat mit Zeugen eine Beschreibung an.
func crime_heat(amount: float, pos: Vector3, kind: String, skip: Object = null) -> float:
	var w := witnesses(pos, skip)
	var out := amount if kind == "kill" else amount * HeatLib.witness_factor(w.x, w.y)
	if w.x >= 1 or w.y >= 1:
		_refresh_description(pos, HeatLib.witness_confidence(w.x, w.y) - 0.5)
		description["district"] = BerlinMap.district_name(pos)
		description["heat"] = clampf(Game.wanted_heat + out, 20.0, 100.0)
	return out


## Beschreibung anlegen/auffrischen. gain = Konfidenz-Zuwachs (0,25 je
## Sichtung); conceal (Tarnung) senkt die Konfidenz.
func _refresh_description(where: Vector3, gain: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var look: Array = []
	if player != null and player.has_method("get_clothing_system"):
		var cs: Object = player.call("get_clothing_system")
		if cs != null and cs.has_method("look_signature"):
			look = cs.call("look_signature")
	var conceal := _clothing_value(player, "conceal") if player != null else 0.0
	if description.is_empty():
		Game.tutorial_hint("description")
	var base := 0.5 if description.is_empty() else maxf(float(description.get("confidence", 0.0)), 0.5)
	var conf := clampf(base + gain, 0.0, 1.0) * (1.0 - 0.4 * clampf(conceal, 0.0, 1.0))
	description = {
		"look": look,
		"vehicle": _vehicle_sig(),
		"confidence": conf,
		"district": BerlinMap.district_name(where),
		"heat": maxf(float(description.get("heat", 0.0)), Game.wanted_heat),
		"day": _day(),
	}


func _similarity(player: Node3D) -> float:
	var look: Array = []
	if player.has_method("get_clothing_system"):
		var cs: Object = player.call("get_clothing_system")
		if cs != null and cs.has_method("look_signature"):
			look = cs.call("look_signature")
	var sim := HeatLib.similarity(look, description.get("look", []))
	return sim * HeatLib.vehicle_factor(str(description.get("vehicle", "")), _vehicle_sig())


func _clothing_value(player: Node3D, method: String) -> float:
	if player != null and player.has_method("get_clothing_system"):
		var cs: Object = player.call("get_clothing_system")
		if cs != null and cs.has_method(method):
			return float(cs.call(method))
	return 0.0


## Signatur des gefahrenen Wagens („id|rrggbb"), "" = zu Fuß.
func _vehicle_sig() -> String:
	for n in get_tree().get_nodes_in_group("vehicle"):
		var v := n as SandboxVehicle
		if v != null and v.is_driven():
			return "%s|%s" % [v.vehicle_id, v.paint_color.to_html(false)]
	return ""


func _is_night() -> bool:
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn != null and dn.has_method("get_hour"):
		return HeatLib.is_night(float(dn.call("get_hour")))
	return false


func _day() -> int:
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn != null and dn.has_method("get_day"):
		return int(dn.call("get_day"))
	return 0


func _expire_description() -> void:
	if description.is_empty():
		return
	if _day() - int(description.get("day", _day())) >= HeatLib.DESCRIPTION_DAYS:
		clear_description()


## Liegt eine Täterbeschreibung vor?
func has_description() -> bool:
	return not description.is_empty()


## Täterbeschreibung löschen (Kleiderschrank, Bestechung, Verhaftung).
func clear_description() -> void:
	description = {}
	suspicion = 0.0


## Alles zurücksetzen (Wanted gelöscht: Bestechung/Verhaftung/Tests).
func clear_all() -> void:
	clear_description()
	seen = false
	unseen_s = 999.0
	lkp_valid = false
	hidden = false
	hide_factor = 1.0
	_publish()


func _publish() -> void:
	Game.heat_seen = seen
	Game.heat_lkp = lkp
	Game.heat_lkp_valid = lkp_valid
	Game.heat_lkp_node = _lkp_node if lkp_valid else null
	Game.heat_hidden = hidden and unseen_s >= HeatLib.SEEN_HIDE_DELAY
	Game.heat_hide_factor = hide_factor


## „Abgetaucht" im eigenen Versteck (für HUD/Tests).
func is_hidden() -> bool:
	return Game.heat_hidden


## HUD-Zeile: „GESUCHT: … · VERDACHT 3/5 · VERSTECK ×2".
func hud_text() -> String:
	var parts: Array[String] = []
	if not description.is_empty():
		if float(description.get("confidence", 0.0)) >= 0.5:
			parts.append("GESUCHT: " + HeatLib.describe(description.get("look", []), str(description.get("vehicle", ""))))
		else:
			parts.append("GESUCHT: unbekanntes Aussehen")
	if suspicion > 0.02 and Game.wanted_level == 0:
		parts.append("VERDACHT %d/5" % clampi(int(round(suspicion * 5.0)), 0, 5))
	if Game.heat_hidden and Game.wanted_level > 0:
		parts.append("VERSTECK ×%d" % int(round(Game.heat_hide_factor)))
	return "  ·  ".join(parts)


# ------------------------------------------------------------
# Persistenz + Test-API
# ------------------------------------------------------------

func get_save_data() -> Dictionary:
	return {
		"description": description.duplicate(true),
		"suspicion": suspicion,
		"lkp": [lkp.x, lkp.y, lkp.z],
		"lkp_valid": lkp_valid,
	}


func load_save_data(d: Dictionary) -> void:
	if typeof(d) != TYPE_DICTIONARY:
		return
	var desc: Variant = d.get("description", {})
	description = desc if desc is Dictionary else {}
	suspicion = clampf(float(d.get("suspicion", 0.0)), 0.0, 1.0)
	var raw: Variant = d.get("lkp", [])
	if raw is Array and (raw as Array).size() == 3:
		lkp = Vector3(float(raw[0]), float(raw[1]), float(raw[2]))
	lkp_valid = d.get("lkp_valid", false) == true
	seen = false
	unseen_s = 999.0
	_publish()


## Einen Tick erzwingen (Tests): dt in Sekunden.
func force_tick(dt: float = TICK) -> void:
	_tick(dt)
