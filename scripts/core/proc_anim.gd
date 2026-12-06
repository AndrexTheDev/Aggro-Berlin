class_name ProcAnim
extends RefCounted
## ============================================================
## ProcAnim — Prozedurale Animation & IK (Phase 2)
## ------------------------------------------------------------
## PERFORMANCE:
##  * Feder-Dämpfer = 2 Multiplikationen pro Achse pro Frame.
##    KEIN AnimationPlayer, keine Tracks, keine Keyframe-Assets.
##  * Two-Bone-IK analytisch (Kosinussatz) statt iterativem CCD:
##    O(1), keine Schleifen, keine Allokationen im Hot-Path.
##  * Spring-Objekte werden EINMAL pro Gelenk erzeugt und wiederverwendet
##    (Pooling) -> keine GC-Spikes durch per-Frame-Objekte.
##  * Look-At gewichtet + geclampt: 1 Quaternion-Slerp, kein Skelett-Update.
## ============================================================


## Kritisch gedämpfter Feder-Dämpfer (Skalar). Einmal anlegen, dann update().
class Spring:
	extends RefCounted
	var value: float = 0.0
	var vel: float = 0.0
	var stiffness: float = 90.0
	var damping: float = 14.0

	func _init(k: float = 90.0, d: float = 14.0) -> void:
		stiffness = k
		damping = d

	func update(target: float, delta: float) -> float:
		# Halb-implizites Euler: stabil bei 60 Hz, keine Allocation.
		vel += ((target - value) * stiffness - vel * damping) * delta
		value += vel * delta
		return value


## Feder-Dämpfer für Vector3 (z. B. Aim-Offset, Kamera-Shake, Lean).
class SpringV3:
	extends RefCounted
	var value: Vector3 = Vector3.ZERO
	var vel: Vector3 = Vector3.ZERO
	var stiffness: float = 90.0
	var damping: float = 14.0

	func _init(k: float = 90.0, d: float = 14.0) -> void:
		stiffness = k
		damping = d

	func update(target: Vector3, delta: float) -> Vector3:
		vel += ((target - value) * stiffness - vel * damping) * delta
		value += vel * delta
		return value


## Analytische Two-Bone-IK (Schulter->Ellbogen->Hand).
## upper/lower sind Pivot-Nodes, deren lokale -Y-Achse den Knochen entlang zeigt.
## target_global = Zielposition der Hand, pole_global = Beuge-Ebene (z. B. vorne/unten).
## a/b = Knochenlängen. Setzt globale Rotationen; Positionen bleiben unangetastet.
static func two_bone_ik(upper: Node3D, lower: Node3D, target_global: Vector3, pole_global: Vector3, a: float, b: float) -> void:
	var shoulder := upper.global_position
	var to_target := target_global - shoulder
	var dist := clampf(to_target.length(), absf(a - b) + 0.01, a + b - 0.01)
	if dist < 0.001:
		return
	var dir := to_target / maxf(to_target.length(), 0.0001)
	var pole_dir := pole_global - shoulder
	# Beuge-Achse senkrecht zur Zielrichtung in der Pole-Ebene.
	var axis := dir.cross(pole_dir)
	if axis.length_squared() < 0.000001:
		axis = dir.cross(Vector3.UP)
		if axis.length_squared() < 0.000001:
			axis = Vector3.RIGHT
	axis = axis.normalized()
	# Kosinussatz: Winkel zwischen Zielrichtung und Oberarm.
	var cos_a := clampf((a * a + dist * dist - b * b) / (2.0 * a * dist), -1.0, 1.0)
	var angle := acos(cos_a)
	var upper_dir := dir.rotated(axis, angle)
	# Beugung zur Pole-Seite wählen (damit Ellbogen nicht "falsch herum" knickt).
	if upper_dir.dot(pole_dir) < dir.rotated(axis, -angle).dot(pole_dir):
		upper_dir = dir.rotated(axis, -angle)
	var elbow := shoulder + upper_dir * a
	var lower_dir := (target_global - elbow).normalized()
	# Quaternion(from, to) richtet die lokale -Y-Achse auf den Knochen aus.
	upper.global_transform.basis = Basis(Quaternion(Vector3.DOWN, upper_dir))
	lower.global_transform.basis = Basis(Quaternion(Vector3.DOWN, lower_dir))


## Gewichteter, geclampter Look-At (Kopf/Augen folgen Ziel).
## node zeigt mit -Z nach vorne; yaw/pitch werden relativ zur Bind-Pose begrenzt.
static func look_at_weighted(node: Node3D, target_global: Vector3, weight: float, max_yaw: float = 1.0, max_pitch: float = 0.6) -> void:
	var parent := node.get_parent_node_3d()
	if parent == null:
		return
	var local_target := parent.to_local(target_global)
	var dir := local_target - node.position
	if dir.length_squared() < 0.0001:
		return
	var desired := Basis.looking_at(dir.normalized(), Vector3.UP)
	var euler := desired.get_euler(EULER_ORDER_YXZ)
	euler.y = clampf(euler.y, -max_yaw, max_yaw)
	euler.x = clampf(euler.x, -max_pitch, max_pitch)
	euler.z = 0.0
	var q := Basis.from_euler(euler, EULER_ORDER_YXZ).get_rotation_quaternion()
	node.quaternion = node.quaternion.slerp(q, clampf(weight, 0.0, 1.0))


## Winkel-Dämpfung (kürzester Weg, kein 360°-Überschlag).
static func damp_angle(current: float, target: float, speed: float, delta: float) -> float:
	var diff := wrapf(target - current, -PI, PI)
	return current + diff * clampf(speed * delta, 0.0, 1.0)
