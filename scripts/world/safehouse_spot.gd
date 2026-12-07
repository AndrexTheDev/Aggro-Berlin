class_name SafehouseSpot
extends StaticBody3D
## ============================================================
## SafehouseSpot — Bett/Waffenschrank-Interaktion (Phase 26)
## ------------------------------------------------------------
## GTA V Safehouse (Grand Theft Wiki [8][9]): Bett = Speichern +
## Zeit vorspulen (Michael 6 h), bei Fahndung sind die Funktionen
## deaktiviert. Waffenschrank = Munition. Gleicher Mechanismus wie
## POIServicePoint: Layer 32, Greifer-E ruft on_interact().
## PERFORMANCE: 1 Box-Shape, kein Prozess-Tick.
## ============================================================

var kind: String = "bed"


func _init() -> void:
	collision_layer = 32   # interactable
	collision_mask = 0


func _ready() -> void:
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	if kind == "bed":
		bs.size = Vector3(2.3, 1.0, 1.6)
		col.position = Vector3(0, 0.5, 0)
	elif kind == "wardrobe":
		bs.size = Vector3(1.4, 2.1, 0.9)
		col.position = Vector3(0, 1.05, 0)
	elif kind == "tv":
		bs.size = Vector3(0.6, 1.2, 1.6)
		col.position = Vector3(0, 1.3, 0)
	else:
		bs.size = Vector3(1.0, 2.0, 0.7)
		col.position = Vector3(0, 1.0, 0)
	col.shape = bs
	add_child(col)


## Vom Greifer (E) aufgerufen.
func on_interact(player: Node) -> void:
	var p := player as PlayerController
	if p == null:
		return
	if kind == "bed":
		# GTA: Bei Fahndung keine Safehouse-Funktionen [8].
		if Game.wanted_level > 0:
			Game.show_hint("Bei Fahndung kein Schlaf — erst die Polizei abschütteln!", 2.5)
			return
		p.health = 100.0
		# Phase 68: Schlaf heilt auch Verletzungen und füllt die Ausdauer.
		var body := p.get_body_system()
		if body != null:
			body.heal_all()
		# Phase 69: Schlaf lässt Rausch und Kater ausklingen (Toleranz baut
		# sich über die 6 Spielstunden von selbst ab).
		var sober := false
		var ix := get_tree().get_first_node_in_group("intox_system")
		if ix != null and ix.has_method("sleep_off"):
			sober = bool(ix.call("sleep_off"))
		var dn := get_tree().get_first_node_in_group("day_night")
		if dn != null and dn.has_method("advance_hours"):
			dn.call("advance_hours", SafehouseLib.BED_SLEEP_HOURS)
		Game.save_game()
		Game.show_hint("Geschlafen — gespeichert, volle HP, %.0f h weiter%s"
			% [SafehouseLib.BED_SLEEP_HOURS, ", Rausch ausgeschlafen" if sober else ""], 3.0)
	elif kind == "wardrobe":
		# Phase 70: Kleiderschrank-Menü (Slots, Sets, Kauf). Ohne Klamottensystem
		# bleibt der alte Look-Zyklus (Phase 27).
		var cs := p.get_clothing_system()
		if cs != null:
			cs.open_wardrobe()
		else:
			Game.set_outfit(OutfitLib.next_outfit_id(Game.outfit_id))
			Game.save_game()
			Game.show_hint("Kleiderschrank: %s angezogen" % OutfitLib.outfit_name(Game.outfit_id), 2.5)
	elif kind == "tv":
		# Phase 27: TV — Zeitvertreib, 1 h vergeht (Miete/Wochen laufen mit).
		var dn := get_tree().get_first_node_in_group("day_night")
		if dn != null and dn.has_method("advance_hours"):
			dn.call("advance_hours", SafehouseLib.TV_HOURS)
		Game.show_hint("TV geschaut — %.0f h vergangen" % SafehouseLib.TV_HOURS, 2.0)
	else:
		var ws := p.get_weapon_system()
		if ws != null and ws.weapon != null and not ws.weapon.is_manipulator:
			ws.weapon.reload()
			Game.show_hint("Waffenschrank: Magazin aufgefüllt (%d)" % ws.weapon.current_ammo, 2.0)
		else:
			Game.show_hint("Waffenschrank: keine Waffe zum Auffüllen", 2.0)


func get_interact_hint() -> String:
	if kind == "bed":
		return "[E] Bett — schlafen (speichern + 6 h, nur ohne Fahndung)"
	if kind == "wardrobe":
		return "[E] Kleiderschrank — Look: %s" % WardrobeLib.look_name(Game.outfit_id)
	if kind == "tv":
		return "[E] TV — einschalten (1 h Zeitvertreib)"
	return "[E] Waffenschrank — Magazin auffüllen"
