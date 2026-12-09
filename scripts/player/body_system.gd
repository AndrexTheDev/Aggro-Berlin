class_name BodySystem
extends Node
## ============================================================
## BodySystem — Körperzustand des Spielers (Phase 68)
## ------------------------------------------------------------
## 4-Hz-Tick, keine Per-Frame-Arbeit. Hält Ausdauer (Land),
## Verletzungen, Blutung, Schmerzmittel und liefert die
## Modifikatoren, die PlayerController/WeaponSystem abfragen.
## Die Schwimm-Ausdauer (Phase 13) bleibt unangetastet.
## PERFORMANCE: 1 Node, 1 Label (nur sichtbar, wenn etwas ist),
## keine Physik, keine Allokation im Tick.
## ============================================================

const TICK := 0.25

var stamina: float = BodyLib.STAMINA_MAX
var exhausted: bool = false
## Verletzungen: Array von {region: String, kind: int, sev: float}.
var injuries: Array = []
var painkiller_s: float = 0.0
## Phase 70 (Klamotten): Kältestress-Faktor auf die Ausdauer-Regen (1 = keiner).
var cold_factor: float = 1.0
## Phase 70 (Klamotten): Kältestress 0..1 (Zittern, ab 0,75 Unterkühlung).
var cold_stress: float = 0.0
## Phase 70 (Klamotten): Beweglichkeits-Faktor (1 = neutral).
var mobility: float = 1.0
## Phase 69 (Rausch): Schmerzdämpfung 0..1.
var relief: float = 0.0
## Phase 69 (Rausch): Skalare aus dem IntoxSystem (1 Hz).
var intox_speed: float = 0.0       # Tempo-Offset (±0,15)
var intox_regen: float = 1.0       # Faktor auf den Ausdauer-Regen
var intox_cost: float = 1.0        # Faktor auf die Ausdauer-Kosten
var intox_spread: float = 0.0      # Offset auf die Waffen-Streuung
var intox_melee: float = 1.0       # Faktor auf den Nahkampf-Schaden
var intox_status: String = ""      # HUD-Zeile („Rausch: Speed · Kater 0:32")

var _rest_s: float = 0.0
var _acc: float = 0.0
var _ticks: int = 0
var _player: PlayerController = null
var _canvas: CanvasLayer = null
var _label: Label = null


func _ready() -> void:
	add_to_group("body_system")
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_build_hud()


func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 11
	add_child(_canvas)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color(0.95, 0.8, 0.6))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_label.add_theme_constant_override("outline_size", 3)
	# Rechts neben der Minimap (x 12..192, y 524..704), unten.
	_label.position = Vector2(204, 672)
	_label.visible = false
	_canvas.add_child(_label)


func _physics_process(delta: float) -> void:
	_acc += delta
	if _acc < TICK:
		return
	var step := _acc
	_acc = 0.0
	force_tick(step)


## Ein Tick (auch direkt aus Tests aufrufbar).
func force_tick(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
		if _player == null:
			return
	if _player.is_dead():
		return
	var h_speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	var moving := h_speed > 0.5
	# --- Ausdauer: Regen nach Karenz, Erschöpfung mit Hysterese ---
	var rest_before := _rest_s
	_rest_s = maxf(0.0, _rest_s - delta)
	var regen_dt := delta - rest_before
	if regen_dt > 0.0:
		var rate := BodyLib.regen_rate(moving) * BodyLib.stamina_regen_factor(injuries, effective_relief()) * cold_factor * intox_regen
		stamina = BodyLib.clamp_stamina(stamina + rate * regen_dt)
	exhausted = BodyLib.exhausted_at(stamina, exhausted)
	# --- Verletzungen heilen (Blutung nur mit Verband) ---
	var factor := 1.0
	if not moving and stamina > BodyLib.HP_REGEN_STAMINA:
		factor = BodyLib.REST_FACTOR
	if in_safehouse():
		factor = BodyLib.SAFEHOUSE_FACTOR
	injuries = BodyLib.heal_step(injuries, delta, factor, false)
	# --- Blutung: entzieht HP, aber nie unter BLEED_FLOOR ---
	var dps := BodyLib.bleed_dps(injuries)
	if dps > 0.0 and _player.health > BodyLib.BLEED_FLOOR:
		_player.health = maxf(BodyLib.BLEED_FLOOR, _player.health - dps * delta)
	# --- Unterkühlung (Klamotten): kostet HP, aber nie unter 60 ---
	if cold_stress >= BodyLib.COLD_DRAIN_AT and _player.health > BodyLib.COLD_HP_FLOOR:
		_player.health = maxf(BodyLib.COLD_HP_FLOOR, _player.health - BodyLib.COLD_DPS * delta)
	# --- Natürliche HP-Regen (nur ohne Blutung, nur mit Ausdauer, nicht unterkühlt) ---
	if cold_stress < BodyLib.COLD_DRAIN_AT and not BodyLib.has_bleeding(injuries) \
			and stamina > BodyLib.HP_REGEN_STAMINA:
		var cap := 100.0 if injuries.is_empty() else BodyLib.HP_REGEN_CAP
		if _player.health < cap:
			_player.health = minf(cap, _player.health + BodyLib.HP_REGEN * delta)
	if painkiller_s > 0.0:
		painkiller_s = maxf(0.0, painkiller_s - delta)
	_ticks += 1
	_update_hud()


## Ausdauer ausgeben (Sprint, Sprung, Tritt, Mantle).
func spend(amount: float) -> void:
	if amount <= 0.0:
		return
	# Phase 69: Rausch senkt/erhöht die Ausdauer-Kosten (nie negativ).
	stamina = BodyLib.clamp_stamina(stamina - amount * intox_cost)
	_rest_s = BodyLib.REGEN_DELAY
	if stamina <= 0.0:
		exhausted = true


func can_sprint() -> bool:
	return not exhausted


## Linderung: Schmerzmittel (1,0) oder Rausch (Phase 69).
func effective_relief() -> float:
	return maxf(relief, 1.0 if painkiller_s > 0.0 else 0.0)


func speed_factor() -> float:
	return BodyLib.speed_factor(injuries, exhausted, mobility, effective_relief()) * (1.0 + intox_speed)


func sprint_cost_factor() -> float:
	return BodyLib.sprint_cost_factor(injuries)


func aim_sway() -> float:
	return BodyLib.aim_sway(injuries, exhausted, effective_relief()) + BodyLib.cold_sway(cold_stress)


func melee_factor() -> float:
	return BodyLib.melee_factor(injuries, exhausted, effective_relief()) * intox_melee


## Phase 69: Faktor auf die Waffen-Streuung (Rausch: ±).
func spread_factor() -> float:
	return 1.0 + intox_spread


func limp_amount() -> float:
	return BodyLib.limp(injuries)


## Treffer aus PlayerController.apply_damage → Verletzung ableiten.
func on_hit(amount: float, type: String, hit_pos: Vector3) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var local := _player.global_transform.affine_inverse() * hit_pos
	var inj := BodyLib.injury_for_hit(amount, type, local)
	if inj.is_empty():
		return
	injuries = BodyLib.add_injury(injuries, inj)
	_update_hud()
	Game.tutorial_hint("injury")


## Im eigenen Versteck? (Heilung ×4)
func in_safehouse() -> bool:
	if _player == null or not is_inside_tree():
		return false
	var ps := get_tree().get_first_node_in_group("property_system")
	if ps == null or not ps.has_method("get_safehouse_position"):
		return false
	var sp: Vector3 = ps.call("get_safehouse_position")
	return sp != Vector3.ZERO and _player.global_position.distance_to(sp) <= SafehouseLib.BENEFIT_RADIUS


## Alles heilen (Bett, Krankenhaus-Komplettbehandlung, Sanitätsstation).
func heal_all() -> void:
	injuries = []
	stamina = BodyLib.STAMINA_MAX
	exhausted = false
	_rest_s = 0.0
	_update_hud()


## Zurücksetzen (Respawn, Verhaftung).
func reset() -> void:
	heal_all()
	painkiller_s = 0.0
	# Phase 69: Rausch-Skalare gehören zum Körperzustand (IntoxSystem
	# schreibt sie nach Respawn/Verhaftung neu).
	relief = 0.0
	intox_speed = 0.0
	intox_regen = 1.0
	intox_cost = 1.0
	intox_spread = 0.0
	intox_melee = 1.0
	intox_status = ""


## Verband anlegen: Blutung −BANDAGE_HEAL (ab HEAL_EPS gestillt).
func use_bandage() -> bool:
	if not BodyLib.has_bleeding(injuries):
		Game.show_hint("Keine Blutung — Verband nicht nötig", 1.5)
		return false
	if not Game.consume_components({"bandage": 1}):
		Game.show_hint("Kein Verbandszeug — Späti oder Supermarkt", 1.8)
		return false
	for i in injuries.size():
		var inj: Dictionary = injuries[i]
		if int(inj["kind"]) == BodyLib.Kind.BLUTUNG:
			inj["sev"] = maxf(0.0, float(inj["sev"]) - BodyLib.BANDAGE_HEAL)
			injuries[i] = inj
	injuries = BodyLib.purge(injuries)
	if BodyLib.has_bleeding(injuries):
		Game.show_hint("Verband angelegt — Blutung schwächer, noch nicht gestillt", 1.8)
	else:
		Game.show_hint("Verband angelegt — Blutung gestillt", 1.8)
	_update_hud()
	return true


## Schmerzmittel: Verletzungs-Mali ×0,3 für PAINKILLER_TIME Sekunden.
func use_painkiller() -> bool:
	if not Game.consume_components({"painkiller": 1}):
		Game.show_hint("Keine Schmerzmittel — Späti oder Supermarkt", 1.8)
		return false
	painkiller_s = BodyLib.PAINKILLER_TIME
	Game.show_hint("Schmerzmittel — Verletzungen wirken %.0f s lang schwächer" % BodyLib.PAINKILLER_TIME, 1.8)
	_update_hud()
	return true


func _unhandled_input(event: InputEvent) -> void:
	if Game.input_blocked():
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		if k.physical_keycode == KEY_T:
			use_bandage()
		elif k.physical_keycode == KEY_Z:
			use_painkiller()


func hud_text() -> String:
	var parts: Array[String] = []
	if exhausted:
		parts.append("Erschöpft — Ausdauer %d %%" % int(round(stamina)))
	elif stamina < BodyLib.STAMINA_MAX * 0.98:
		parts.append("Ausdauer %d %%" % int(round(stamina)))
	var inj := BodyLib.label_for(injuries)
	if inj != "":
		parts.append(inj)
	if cold_stress >= BodyLib.COLD_DRAIN_AT:
		parts.append("Unterkühlt — wärmere Klamotten!")
	elif cold_stress > 0.25:
		parts.append("Frieren")
	if painkiller_s > 0.0:
		parts.append("Schmerzmittel %d s" % int(ceil(painkiller_s)))
	if intox_status != "":
		parts.append(intox_status)
	if BodyLib.has_bleeding(injuries) and int(Game.components.get("bandage", 0)) > 0:
		parts.append("[T] Verband")
	elif not injuries.is_empty() and painkiller_s <= 0.0 and int(Game.components.get("painkiller", 0)) > 0:
		parts.append("[Z] Schmerzmittel")
	return " · ".join(parts)


func _update_hud() -> void:
	if _label == null:
		return
	var txt := hud_text()
	_label.visible = txt != ""
	_label.text = txt


func get_status_label() -> Label:
	return _label


func get_tick_count() -> int:
	return _ticks


func get_save_data() -> Dictionary:
	return {
		"stamina": stamina,
		"exhausted": exhausted,
		"injuries": injuries.duplicate(true),
		"painkiller": painkiller_s,
	}


func load_data(d: Dictionary) -> void:
	stamina = BodyLib.clamp_stamina(float(d.get("stamina", BodyLib.STAMINA_MAX)))
	exhausted = bool(d.get("exhausted", false))
	injuries = []
	var raw: Variant = d.get("injuries", [])
	var saved: Array = raw if raw is Array else []
	for e in saved:
		var inj: Dictionary = e
		if inj.has("region") and inj.has("kind") and inj.has("sev"):
			injuries = BodyLib.add_injury(injuries, {
				"region": str(inj["region"]),
				"kind": int(inj["kind"]),
				"sev": float(inj["sev"]),
			})
	painkiller_s = maxf(0.0, float(d.get("painkiller", 0.0)))
	_rest_s = 0.0
	_update_hud()
