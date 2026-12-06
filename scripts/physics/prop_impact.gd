class_name PropImpact
extends Node
## ============================================================
## PropImpact — HL2-Physgun-Impacts (Autoload "PropImpact")
## ------------------------------------------------------------
## In Half-Life 2 ist das Physik-Objekt selbst eine Waffe: ein
## geworfenes Fass/eine Kiste zerlegt NPC, Gasflasche oder Glas.
## Schaden ∝ kinetischem Impuls, erst ab Wurfgeschwindigkeit.
## ------------------------------------------------------------
## PERFORMANCE (iGPU-Gesetz):
##  * NUR 5 s-Sensus? Nein: Gruppen-Scan auf 0,5 s, EIN Körper
##    pro Treffer, kein Dauer-Raycast, keine zusätzlichen
##    RigidBodies/Joints — nur ein body_entered-Callback pro
##    Kontakt und eine Division.
##  * Vom Spieler gehaltene Körper (gravity_scale == 0, gesetzt von
##    PhysicsGrabber in _grab) lösen KEINEN Schaden aus.
##  * Gas-Kettenreaktion = bereits vorhandene GasBottle.apply_damage
##    (eine Call-Site), keine eigene Explosionslogik.
##  * Schadensgeometrie-Regel: nur NPCs + Gasflaschen (has_method
##    apply_damage), keine Welt/Strukturen.
## ============================================================

const SCAN_INTERVAL := 0.5
## Unterhalb dieser Geschwindigkeit (m/s) krachen Props nur — kein Schaden.
const MIN_IMPACT_SPEED := 7.0
## damage = (speed − MIN) · mass · FACTOR  (HL2-ähnliche Impuls-Skala).
const DAMAGE_FACTOR := 0.35   # 25 kg Fass @ 12 m/s ⇒ ≈ 44 Schaden
const MIN_DAMAGE := 5.0
const MAX_DAMAGE := 150.0
const SCAN_MAX_NEW := 64       # Körper pro Scan anbinden deckeln

var _timer: float = 0.0
var _wired: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("prop_impact_system")


func _process(delta: float) -> void:
	_timer += delta
	if _timer < SCAN_INTERVAL:
		return
	_timer = 0.0
	var wired_now := 0
	for body in get_tree().get_nodes_in_group("props"):
		var rb := body as RigidBody3D
		if rb == null or not is_instance_valid(rb):
			continue
		if rb.has_meta("impact_wired"):
			continue
		rb.set_meta("impact_wired", true)
		if not rb.body_entered.is_connected(_on_prop_body_enter):
			rb.body_entered.connect(_on_prop_body_enter.bind(rb))
		wired_now += 1
		if wired_now >= SCAN_MAX_NEW:
			break
	_wired += wired_now


func _on_prop_body_enter(other: Node, body: RigidBody3D) -> void:
	if other == null or not is_instance_valid(other):
		return
	# Vom Greifer gehaltene Körper lösen keinen Schaden aus (gravity_scale == 0).
	if body.gravity_scale == 0.0:
		return
	var speed := body.linear_velocity.length()
	if speed < MIN_IMPACT_SPEED:
		return
	if not other.has_method("apply_damage"):
		return
	# Nur NPCs + Gasflaschen (HL2: Prop knackt Mensch/Flasche, nicht die Welt).
	var is_npc: bool = other is Node3D and (other as Node3D).is_in_group("npc")
	var is_gas: bool = other is GasBottle
	if not is_npc and not is_gas:
		return
	var damage := clampf((speed - MIN_IMPACT_SPEED) * body.mass * DAMAGE_FACTOR,
		MIN_DAMAGE, MAX_DAMAGE)
	var dir := body.linear_velocity.normalized() if speed > 0.01 else Vector3.FORWARD
	if dir.length_squared() < 0.5:
		dir = (other as Node3D).global_position - body.global_position
		if dir.length_squared() < 0.5:
			dir = Vector3.FORWARD
		dir = dir.normalized()
	other.call("apply_damage", damage, body.global_position, dir,
		"prop", true)
