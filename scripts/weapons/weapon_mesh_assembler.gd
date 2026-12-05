class_name WeaponMeshAssembler
extends RefCounted
## ============================================================
## WeaponMeshAssembler — Prozeduraler Waffen-Mesh-Zusammenbau (Phase 3)
## ------------------------------------------------------------
## PERFORMANCE:
##  * Meshes (Box/Cylinder) werden EINMALIG gecacht und über ALLE
##    Waffen-Instanzen geteilt (FP-Viewmodel, TP-Hand, Werkbank-Vorschau).
##    -> identische Waffe in Ego & Dritter Person, 0 zusätzlicher VRAM.
##  * Materialien aus MatLib geteilt (gunmetal/grip/accent/glass).
##  * ~7-9 Teile = ~7-9 Draw Calls pro Waffe; Zerlegung = nur Positions-
##    Offset (kein Rebuild, keine Allokation pro Frame).
##  * Waffe zeigt lokal nach -Z, Griff am Ursprung, +Y oben.
## ============================================================

const SLOT_POS := {
	0: Vector3(0, 0, 0),            # RECEIVER
	1: Vector3(0, 0.015, -0.20),    # BARREL
	2: Vector3(0, -0.075, -0.20),   # UNDERBARREL
	3: Vector3(0, -0.14, 0.03),     # MAGAZINE
	4: Vector3(0, 0.095, -0.02),    # SIGHT
	5: Vector3(0, 0.015, -0.42),    # MUZZLE (überschrieben je Lauf)
	6: Vector3(0.055, 0.03, -0.12), # SPECIAL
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
const BARREL_TIP := {"barrel_short": -0.34, "barrel_long": -0.52, "barrel_heavy": -0.46}

# kind, size(x=radius|w, y=len|h, z=d), pos, rot(deg), mat
const PART_DEFS := {
	"recv_pistol": [["box", Vector3(0.07, 0.12, 0.28), Vector3(0, 0, 0), Vector3.ZERO, "gunmetal"], ["box", Vector3(0.06, 0.12, 0.07), Vector3(0, -0.10, 0.09), Vector3(12, 0, 0), "grip"]],
	"recv_rifle": [["box", Vector3(0.08, 0.13, 0.40), Vector3(0, 0, 0), Vector3.ZERO, "gunmetal"], ["box", Vector3(0.06, 0.13, 0.07), Vector3(0, -0.11, 0.12), Vector3(10, 0, 0), "grip"], ["box", Vector3(0.05, 0.08, 0.16), Vector3(0, -0.02, -0.26), Vector3.ZERO, "gunmetal"]],
	"recv_shotgun": [["box", Vector3(0.09, 0.14, 0.38), Vector3(0, 0, 0), Vector3.ZERO, "gunmetal"], ["box", Vector3(0.06, 0.12, 0.07), Vector3(0, -0.10, 0.10), Vector3(10, 0, 0), "grip"]],
	"barrel_short": [["cyl", Vector3(0.022, 0.18, 0), Vector3(0, 0, -0.09), Vector3(90, 0, 0), "gunmetal"]],
	"barrel_long": [["cyl", Vector3(0.02, 0.34, 0), Vector3(0, 0, -0.17), Vector3(90, 0, 0), "gunmetal"]],
	"barrel_heavy": [["cyl", Vector3(0.03, 0.28, 0), Vector3(0, 0, -0.14), Vector3(90, 0, 0), "gunmetal"]],
	"under_grip": [["box", Vector3(0.04, 0.10, 0.05), Vector3(0, -0.05, 0), Vector3.ZERO, "grip"]],
	"under_chainsaw": [["box", Vector3(0.05, 0.06, 0.30), Vector3(0, 0, -0.10), Vector3.ZERO, "accent"], ["box", Vector3(0.02, 0.085, 0.32), Vector3(0, 0, -0.10), Vector3.ZERO, "gunmetal"]],
	"under_flamethrower": [["cyl", Vector3(0.04, 0.22, 0), Vector3(0, -0.02, 0.02), Vector3(90, 0, 0), "accent"], ["cyl", Vector3(0.02, 0.16, 0), Vector3(0, 0.02, -0.16), Vector3(90, 0, 0), "gunmetal"]],
	"mag_standard": [["box", Vector3(0.05, 0.16, 0.09), Vector3(0, -0.08, 0), Vector3.ZERO, "gunmetal"]],
	"mag_extended": [["box", Vector3(0.05, 0.24, 0.09), Vector3(0, -0.12, 0), Vector3.ZERO, "gunmetal"]],
	"mag_drum": [["cyl", Vector3(0.07, 0.05, 0), Vector3(0, -0.10, 0), Vector3(0, 0, 90), "gunmetal"]],
	"tank_fuel": [["cyl", Vector3(0.06, 0.20, 0), Vector3(0, -0.08, 0), Vector3(90, 0, 0), "accent"]],
	"cell_pack": [["box", Vector3(0.06, 0.14, 0.09), Vector3(0, -0.07, 0), Vector3.ZERO, "accent"]],
	"sight_iron": [["box", Vector3(0.02, 0.03, 0.06), Vector3(0, 0.015, 0), Vector3.ZERO, "gunmetal"]],
	"sight_red_dot": [["box", Vector3(0.035, 0.045, 0.06), Vector3(0, 0.02, 0), Vector3.ZERO, "gunmetal"], ["box", Vector3(0.03, 0.03, 0.005), Vector3(0, 0.025, -0.031), Vector3.ZERO, "glass"]],
	"sight_scope": [["cyl", Vector3(0.025, 0.16, 0), Vector3(0, 0.03, 0), Vector3(90, 0, 0), "gunmetal"], ["cyl", Vector3(0.02, 0.01, 0), Vector3(0, 0.03, -0.081), Vector3(90, 0, 0), "glass"]],
	"muzzle_brake": [["cyl", Vector3(0.03, 0.06, 0), Vector3(0, 0, 0), Vector3(90, 0, 0), "gunmetal"]],
	"muzzle_suppressor": [["cyl", Vector3(0.035, 0.14, 0), Vector3(0, 0, -0.05), Vector3(90, 0, 0), "grip"]],
	"muzzle_comp": [["cyl", Vector3(0.028, 0.05, 0), Vector3(0, 0, 0), Vector3(90, 0, 0), "accent"]],
	"spec_bayonet": [["box", Vector3(0.015, 0.04, 0.20), Vector3(0, 0, -0.10), Vector3.ZERO, "gunmetal"]],
	"spec_laser": [["box", Vector3(0.03, 0.03, 0.06), Vector3(0, 0, 0), Vector3.ZERO, "accent"]],
	"spec_gravity": [["cyl", Vector3(0.05, 0.10, 0), Vector3(0, 0, 0), Vector3(90, 0, 0), "accent"], ["cyl", Vector3(0.06, 0.02, 0), Vector3(0, 0, -0.06), Vector3(90, 0, 0), "gunmetal"], ["box", Vector3(0.02, 0.08, 0.02), Vector3(0, 0.06, 0), Vector3.ZERO, "accent"]],
}

static var _mesh_cache: Dictionary = {}


## Baut die Waffe aus den Modulen. explode (0..1) für die Zerlegungs-Ansicht.
static func assemble(weapon: WeaponResource, explode: float = 0.0) -> Node3D:
	var root := Node3D.new()
	root.name = "Weapon"
	var barrel_tip := -0.34
	for slot in [0, 1, 2, 3, 4, 5, 6]:
		if not weapon.modules.has(slot):
			continue
		var m: AttachmentModule = weapon.modules[slot]
		if m == null:
			continue
		if slot == 1:
			barrel_tip = BARREL_TIP.get(m.mesh_key, -0.34)
		var base_pos: Vector3 = SLOT_POS[slot]
		if slot == 5:
			base_pos = Vector3(0, 0.015, barrel_tip)
		var part := _build_part(m.mesh_key)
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


static func _build_part(key: String) -> Node3D:
	var part := Node3D.new()
	var defs: Array = PART_DEFS.get(key, [])
	for def in defs:
		var mi := MeshInstance3D.new()
		mi.mesh = _get_mesh(def[0], def[1])
		mi.material_override = MatLib.get_mat(def[4])
		mi.position = def[2]
		mi.rotation_degrees = def[3]
		part.add_child(mi)
	return part


static func _get_mesh(kind: String, size: Vector3) -> Mesh:
	var key := "%s_%s" % [kind, str(size)]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var mesh: Mesh
	if kind == "box":
		var bm := BoxMesh.new()
		bm.size = size
		mesh = bm
	else:
		var cm := CylinderMesh.new()
		cm.top_radius = size.x
		cm.bottom_radius = size.x
		cm.height = size.y
		cm.radial_segments = 10
		mesh = cm
	_mesh_cache[key] = mesh
	return mesh
