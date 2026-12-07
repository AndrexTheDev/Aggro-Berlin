class_name Grenade
extends RigidBody3D
## ============================================================
## Grenade — Wurfgeschoss mit Zünder (Phase 14)
## ------------------------------------------------------------
## Startgeschwindigkeit kommt aus GrenadeLib.launch_velocity — exakt
## dieselbe Formel, die die Bogen-Vorschau zeichnet. Abpraller nutzen
## GrenadeLib.bounce_velocity.
## ------------------------------------------------------------
## Explosion läuft über das bestehende Gore.explode, das wiederum
## Destruction.carve aufruft (Phase 12): Granaten reißen Löcher in
## Mauern und zerstören damit Deckung (Vanquish-Prinzip).
## ------------------------------------------------------------
## PERFORMANCE: 1 Mesh (geteiltes Material), 1 Kugel-Shape,
## Schatten aus. Max. 4 gleichzeitig (GrenadeSystem).
## ============================================================

var _fuse: float = GrenadeLib.FUSE_TIME
var _bounces: int = 0
var _thrown_by: Node3D = null
var _exploded: bool = false


func _init() -> void:
	mass = 0.45
	collision_layer = 4
	collision_mask = 1 | 4 | 16
	continuous_cd = true          # kleine schnelle Kugel tunnelt sonst
	contact_monitor = true
	max_contacts_reported = 3
	linear_damp = 0.12
	angular_damp = 0.4


func _ready() -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.09
	sm.height = 0.18
	sm.radial_segments = 8
	sm.rings = 5
	mi.mesh = sm
	mi.material_override = MatLib.get_mat("gunmetal")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var col := CollisionShape3D.new()
	var ss := SphereShape3D.new()
	ss.radius = 0.09
	col.shape = ss
	add_child(col)   # direkt am Body (Phase-12-Lehre)
	body_entered.connect(_on_body_entered)


func launch(from: Vector3, dir: Vector3, thrower: Node3D, power: float = 1.0) -> void:
	global_position = from
	_thrown_by = thrower
	linear_velocity = GrenadeLib.launch_velocity(dir, power)
	angular_velocity = Vector3(4.0, 6.0, 2.0)


func _physics_process(delta: float) -> void:
	if _exploded:
		return
	_fuse -= delta
	if _fuse <= 0.0:
		explode()


func _on_body_entered(body: Node) -> void:
	if _exploded:
		return
	_bounces += 1
	if _bounces > GrenadeLib.MAX_BOUNCES:
		# Nach dem letzten Abpraller liegen bleiben und weiter zünden.
		linear_velocity *= 0.2
		return
	var n := Vector3.UP
	if body is Node3D:
		# Normale aus der Kontaktfläche wäre genauer; für ein Wurfgeschoss
		# reicht die Hoch-Achse plus Dämpfung (billig, stabil).
		linear_velocity = GrenadeLib.bounce_velocity(linear_velocity, n)


func explode() -> void:
	if _exploded:
		return
	_exploded = true
	# Gore.explode kümmert sich um Schaden, Funken, Rauch UND
	# Destruction.carve — eine Quelle für alle Explosionen.
	Gore.explode(global_position, GrenadeLib.BLAST_RADIUS, GrenadeLib.BLAST_FORCE, 80.0, true)   # Phase 71: Spieler-Granate
	Game.emit_danger(global_position, true)
	queue_free()


func get_fuse_left() -> float:
	return _fuse


func is_exploded() -> bool:
	return _exploded
