class_name ParkSign
extends StaticBody3D
## ============================================================
## ParkSign — Park-Schild (Phase 20). Zeigt Name + Kriminalitätsstufe
## (echte PKS-Daten via ParkLib). E zu Fuß = Info. Prozedural, kein Asset.
## ============================================================


func _ready() -> void:
	if not has_meta("park_id"):
		return


func on_interact(_player: Node) -> void:
	var p := ParkLib.by_id(str(get_meta("park_id", "")))
	if p.is_empty():
		return
	var info := "%s · %.0f ha · Kriminalität: %s (Index %d/100)" % [
		str(p["name"]), float(p["ha"]), ParkLib.crime_label(p), ParkLib.crime_index(p)]
	if bool(p["kbo"]):
		info += " · kbO (Polizei kontrolliert verdachtsunabhängig)"
	if bool(p["night_closed"]):
		info += " · nachts 22–6 Uhr geschlossen"
	Game.show_hint(info, 5.0)


func get_interact_hint() -> String:
	var p := ParkLib.by_id(str(get_meta("park_id", "")))
	if p.is_empty():
		return "[E] Park-Info"
	return "[E] %s (Info)" % str(p["name"])
