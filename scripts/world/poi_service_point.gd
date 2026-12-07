class_name POIServicePoint
extends StaticBody3D
## ============================================================
## POIServicePoint — E-interagierbarer Tresen/Automat (Phase 9).
## ------------------------------------------------------------
## Gleicher Mechanismus wie die Werkbank: Der PhysicsGrabber
## raycastet auf Layer 32 (interactable) und ruft on_interact().
## Der Punkt öffnet das POI-Menü (Shop/Service/Schnellreise).
## ------------------------------------------------------------
## PERFORMANCE: 1 Box-Shape, kein Mesh (Tresen steckt im Interior-
## Merge), kein Prozess-Tick. Interaktion nur bei Spieler-E.
## ============================================================

var poi_id: String = ""


## Layer schon bei .new() setzen (Tests prüfen vor Tree-Entry).
func _init() -> void:
	collision_layer = 32   # interactable
	collision_mask = 0


func _ready() -> void:
	add_to_group("poi_service_point")
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.8, 1.4, 1.0)
	col.shape = bs
	col.position = Vector3(0, 0.7, 0)
	add_child(col)


## Vom Greifer (E) aufgerufen: POI-Menü öffnen.
func on_interact(_player: Node) -> void:
	# Phase 11: Tuning-Werkstatt hat ein eigenes Menü (Fahrzeug-Upgrades).
	var p := BerlinPOI.by_id(poi_id)
	if not p.is_empty() and int(p["type"]) == BerlinPOI.Type.WERKSTATT:
		var tune := get_tree().get_first_node_in_group("vehicle_tuning")
		if tune != null and tune.has_method("open_for"):
			tune.call("open_for", poi_id)
		return
	var svc := get_tree().get_first_node_in_group("poi_service")
	if svc != null and svc.has_method("open_for"):
		svc.call("open_for", poi_id)


## Kontext-Hinweis für den Greifer (statt generischem "[E] Benutzen").
func get_interact_hint() -> String:
	var p := BerlinPOI.by_id(poi_id)
	if p.is_empty():
		return "[E] Benutzen"
	match int(p["type"]):
		BerlinPOI.Type.SPAETI: return "[E] Späti — Einkaufen / Kasse knacken"
		BerlinPOI.Type.DOENER: return "[E] Döner bestellen"
		BerlinPOI.Type.SUPERMARKT: return "[E] Supermarkt — Einkaufen"
		BerlinPOI.Type.POLIZEI: return "[E] Polizeistation — Bestechen / Handeln"
		BerlinPOI.Type.BAHNHOF: return "[E] Bahnhof — Fahrkarte & Schnellreise"
		BerlinPOI.Type.UBAHNHOF: return "[E] U-Bahn — Fahrkarte & Schnellreise"
		BerlinPOI.Type.FLUGHAFEN: return "[E] BER — Check-in & Schnellreise"
		BerlinPOI.Type.IMMOBILIEN: return "[E] Zu verkaufen — Objekt ansehen / kaufen"
		BerlinPOI.Type.FLUGPLATZ: return "[E] Flugplatz — Schirm & Briefing"
		BerlinPOI.Type.KRANKENHAUS: return "[E] Charité — Behandlung"
		BerlinPOI.Type.WERKSTATT: return "[E] Kiez-Customs — Motor / Lack / Panzerung"
		BerlinPOI.Type.REEDEREI: return "[E] Reederei — Boot mieten / Charter / Lieferung"
		BerlinPOI.Type.WAFFENLADEN: return "[E] Ammu-Nation — Waffen / Munition / Schutzweste"
		BerlinPOI.Type.LAGERHALLE: return "[E] Lagerhalle — Hallenmeister"
		BerlinPOI.Type.SCHROTTHANDEL: return "[E] Schrotthandel — Schrotthändler"
		BerlinPOI.Type.TANKSTELLE: return "[E] Tankstelle — Einkaufen / Kasse knacken"
		BerlinPOI.Type.APOTHEKE: return "[E] Apotheke — Einkaufen / Kasse knacken"
		BerlinPOI.Type.KLAMOTTEN: return "[E] Klamottenladen — Klamotten kaufen / anprobieren"
	return "[E] Benutzen"
