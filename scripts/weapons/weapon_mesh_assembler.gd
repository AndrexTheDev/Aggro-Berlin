class_name WeaponMeshAssembler
extends RefCounted
## ============================================================
## WeaponMeshAssembler — Waffen-Zusammenbau aus ECHTEN GLBs (Phase 52)
## ------------------------------------------------------------
## Alle sichtbaren Teile sind lizenzgeprüfte CC0-Modelle (siehe
## assets/models/CREDITS.md): Receiver = komplette Waffen-GLBs
## (Pistol/SMG/Shotgun/Rifle), Module (Stopfen/Visier/Magazin) =
## Kenney-Blaster-Teile. Module ohne reales Gegenstück (Läufe,
## Unterlauf-Kettensäge, ...) sind REIN STATISTISCH und erzeugen
## KEIN Mesh mehr. Die Waffe zeigt lokal nach -Z, Griff am Ursprung.
## PERFORMANCE: Modelle einmalig geladen (SkinLib-Cache), Mesh-Daten
## geteilt; Draw Calls = Anzahl tatsächlich montierter Module.
## ============================================================

const SLOT_POS := {
	0: Vector3(0, 0, 0),            # RECEIVER
	1: Vector3(0, 0.015, -0.20),    # BARREL (kein Mesh — Stat only)
	2: Vector3(0, -0.075, -0.20),   # UNDERBARREL (kein Mesh — Stat only)
	3: Vector3(0, -0.14, 0.03),     # MAGAZINE
	4: Vector3(0, 0.095, -0.02),    # SIGHT
	5: Vector3(0, 0.015, -0.42),    # MUZZLE (aus Receiver-Länge berechnet)
	6: Vector3(0.055, 0.03, -0.12), # SPECIAL (kein Mesh — Stat only)
}
const SLOT_EXPLODE := {
	0: Vector3(0, 0, 0),
	1: Vector3(0, 0, -1),
	2: Vector3(0, -1, 0),
	3: Vector3(0, -1, 0.2),
	4: Vector3(0, 1, 0),
	5: Vector3(0, 0, -1),
	6: Vector3(1, 0, 0),
}
# Receiver-mesh_key -> (SkinLib-Typ, Länge in Metern)
const RECEIVER_MODELS := {
	"recv_pistol": ["pistol", 0.34],
	"recv_rifle": ["rifle", 0.72],
	"recv_shotgun": ["shotgun", 0.62],
}
# Modul-mesh_key -> Länge des GLB-Teils (für Muzzle-Einpassung)
const MUZZLE_LEN := {
	"muzzle_suppressor": 0.20,
	"muzzle_comp": 0.14,
}


## Baut die Waffe aus den Modulen. explode (0..1) für die Zerlegungs-Ansicht.
static func assemble(weapon: WeaponResource, explode: float = 0.0) -> Node3D:
	var root := Node3D.new()
	root.name = "Weapon"
	# Laufspitze aus dem montierten Receiver ableiten (echte Receiver-Länge).
	var receiver_key := _receiver_key(weapon)
	var half_len: float = RECEIVER_MODELS.get(receiver_key, ["pistol", 0.34])[1] * 0.5
	var barrel_tip := -half_len - 0.02
	for slot in [0, 1, 2, 3, 4, 5, 6]:
		if not weapon.modules.has(slot):
			continue
		var m: AttachmentModule = weapon.modules[slot]
		if m == null:
			continue
		var part := _build_part(m.mesh_key)
		if part == null:
			var empty := Node3D.new()
			empty.name = "slot_%d" % slot
			var base_pos: Vector3 = SLOT_POS[slot]
			if slot == 5:
				base_pos = Vector3(0, 0.015, barrel_tip - 0.02)
			empty.position = base_pos
			empty.set_meta("base_pos", base_pos)
			empty.set_meta("explode_dir", SLOT_EXPLODE[slot])
			root.add_child(empty)
			continue
		var base_pos: Vector3 = SLOT_POS[slot]
		if slot == 5:
			var half: float = float(MUZZLE_LEN.get(m.mesh_key, 0.10)) * 0.5
			base_pos = Vector3(0, 0.015, barrel_tip - half)
		part.name = "slot_%d" % slot
		var dir: Vector3 = SLOT_EXPLODE[slot]
		part.position = base_pos + dir * explode * 0.35
		part.set_meta("base_pos", base_pos)
		part.set_meta("explode_dir", dir)
		root.add_child(part)
	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = Vector3(0, 0.015, barrel_tip - 0.06)
	root.add_child(muzzle)
	return root


## Zerlegungs-Offset animieren (ohne Rebuild): Teile entlang ihrer Achse versetzen.
static func set_explode(root: Node3D, amount: float) -> void:
	for child in root.get_children():
		if child.has_meta("base_pos"):
			var base: Vector3 = child.get_meta("base_pos")
			var dir: Vector3 = child.get_meta("explode_dir")
			child.position = base + dir * amount * 0.35


static func _receiver_key(weapon: WeaponResource) -> String:
	var m: AttachmentModule = weapon.modules.get(0)
	if m == null:
		return ""
	return m.mesh_key


## Liefert den Node für ein Modul oder null (kein reales Gegenstück).
## Es werden AUSSCHLIESSLICH echte CC0-GLBs erzeugt — keine Primitiven.
static func _build_part(key: String) -> Node3D:
	if not _has_skinlib():
		return null
	# Receiver: komplettes Waffen-Modell (SkinLib, gecacht, geteilt).
	var recv: Array = RECEIVER_MODELS.get(key, [])
	if not recv.is_empty():
		return SkinLib.build_receiver_skin(recv[0])
	# Montagemodule (Silencer/Scope/Magazin): Kenney-Blaster-GLBs.
	return SkinLib.build_attachment_skin(key)


static func _has_skinlib() -> bool:
	var main := Engine.get_main_loop()
	return main is SceneTree and (main as SceneTree).root.has_node("SkinLib")
