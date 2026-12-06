class_name AttachmentModule
extends Resource
## ============================================================
## AttachmentModule — Ein Waffen-Modul für einen Slot (Phase 3)
## ------------------------------------------------------------
## PERFORMANCE:
##  * Geteiltes Resource aus der ModuleLibrary: eine Definition im RAM,
##    beliebig viele Waffen/Configs referenzieren sie (kein Duplikat).
##  * modifiers: Dictionary stat -> Vector2(mult, add). Keine Strings
##    im Feuer-Hot-Path; WeaponResource berechnet Stats nur bei Bedarf.
##  * mesh_key verweist auf ein gecachtes prozedurales Mesh im Assembler.
##  * craft_components: Rezept für die Werkbank (Cross-Crafting).
## ============================================================

@export var id: String = ""
@export var display_name: String = ""
@export var slot: WeaponResource.Slot = WeaponResource.Slot.RECEIVER
@export var mesh_key: String = ""
@export var mass_add: float = 0.0
@export var modifiers: Dictionary = {}        # stat(String) -> Vector2(mult, add)
@export var ammo_override: int = -1           # -1 = keine Änderung, sonst AmmoType
@export var mag_override: int = -1            # -1 = keine Änderung
@export var description: String = ""
@export var craft_components: Dictionary = {} # component_id(String) -> count(int)
@export var is_base_receiver: bool = false


## Bequemer Konstruktor für die Library (kein Editor-Import nötig).
static func make(p_id: String, p_name: String, p_slot: WeaponResource.Slot, p_mesh: String, p_mass: float, p_mods: Dictionary, p_desc: String = "", p_components: Dictionary = {}) -> AttachmentModule:
	var m := AttachmentModule.new()
	m.id = p_id
	m.display_name = p_name
	m.slot = p_slot
	m.mesh_key = p_mesh
	m.mass_add = p_mass
	m.modifiers = p_mods
	m.description = p_desc
	m.craft_components = p_components
	return m
