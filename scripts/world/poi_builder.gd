class_name POIBuilder
extends RefCounted
## ============================================================
## POIBuilder — Prozedurale POI-Hüllen + Innenräume (Phase 9)
## ------------------------------------------------------------
## Baut aus BerlinPOI-Daten begehbare Orte: Außenhülle mit Tür +
## Leuchtschild, dazu typgerechte Innenräume (Regale, Theken,
## Zellen, Bahnsteige, Gates) aus Code und ausgewählten lizenzierten GLBs.
## ------------------------------------------------------------
## PERFORMANCE (Muster: building-generator MIT, 1 Material/Mesh):
##  * Statische Möbel werden pro Material in EIN Mesh gemergt
##    (SurfaceTool-Buckets) -> ~6-9 Draw Calls pro Innenraum.
##  * Hülle = 2 Meshes (Wand/Dach) + Schildband + Label3D-Schild.
##  * Silhouette für die Ferne = 1 Mesh, 1 Draw Call.
##  * Zug/Flugzeug = gemergte Meshes, Animation nur Transform.
##  * Box-Winding CW via WorldStreamer._append_box (geteilt).
## ============================================================

const WALL_T := 0.3
const DOOR_W := 2.6
const DOOR_H := 2.6


## Außenhülle: begehbare Wände + Dach + Schildband + Namensschild.
## Flughafen bekommt zusätzlich Runway + geparktes Code-Flugzeug.
## Phase 13: Reederei — Tresen, Kartenwand, Rettungsringe, Poller.
## Wie alle Innenräume pro Material gemergt (wenige Draw Calls).
static func _reederei(buckets: Dictionary, size: Vector3) -> Vector3:
	var kz := -size.z * 0.5 + 1.6
	_box(buckets, "deck", Transform3D(Basis(), Vector3(0, 0.55, kz)), Vector3(5.0, 1.1, 1.0))
	_box(buckets, "poi_blue", Transform3D(Basis(), Vector3(0, 2.2, kz - 0.6)), Vector3(4.4, 1.4, 0.15))
	# Rettungsringe (rot) und Poller (dunkel) an der Wand.
	for i in 3:
		var x := -4.0 + float(i) * 4.0
		_box(buckets, "poi_red", Transform3D(Basis(), Vector3(x, 1.9, size.z * 0.5 - 0.5)), Vector3(0.7, 0.7, 0.2))
		_box(buckets, "poi_dark", Transform3D(Basis(), Vector3(x, 0.4, size.z * 0.5 - 1.4)), Vector3(0.4, 0.8, 0.4))
	# Holzstapel / Kisten als Ladung.
	_box(buckets, "wood", Transform3D(Basis(), Vector3(size.x * 0.5 - 2.0, 0.5, 1.0)), Vector3(1.6, 1.0, 1.6))
	return Vector3(0, 0, kz + 1.2)


## Immobilienbüro (Phase 15): Makler-Tresen, "For Sale"-Tafel, Besprechungs-
## tisch mit Objekt-Modellen. Kauf läuft über das PropertySystem am Schild.
static func _immobilien(buckets: Dictionary, size: Vector3, root: Node3D) -> Vector3:
	var kz := -size.z * 0.5 + 1.6
	_box(buckets, "wood", Transform3D(Basis(), Vector3(0, 0.55, kz)), Vector3(4.0, 1.1, 1.0))
	_box(buckets, "poi_green", Transform3D(Basis(), Vector3(0, 2.2, kz - 0.6)), Vector3(3.6, 1.3, 0.15))
	# Besprechungstisch und vier Stühle aus vorhandenen KayKit-Möbel-GLBs.
	var table_skin := SkinLib.get_furniture_skin("fb_table_medium_long", 2.4)
	var chair_skin := SkinLib.get_furniture_skin("fb_chair_A", 0.62)
	if not table_skin.is_empty() and not chair_skin.is_empty():
		var table_transforms: Array[Transform3D] = [Transform3D(Basis(), Vector3(0, 0.0, 2.0))]
		var chair_transforms: Array[Transform3D] = []
		for x in [-0.65, 0.65]:
			chair_transforms.append(Transform3D(Basis(), Vector3(x, 0.0, 0.82)))
			chair_transforms.append(Transform3D(Basis(Vector3.UP, PI), Vector3(x, 0.0, 3.18)))
		_add_poi_multimesh(root, "fb_table_medium_long", table_skin["mesh"], table_transforms)
		_add_poi_multimesh(root, "fb_chair_A", chair_skin["mesh"], chair_transforms)
		# Zwei kleine Objektmodelle auf der Tischplatte.
		_box(buckets, "poi_white", Transform3D(Basis(), Vector3(-0.6, 1.0, 2.0)), Vector3(0.4, 0.4, 0.4))
		_box(buckets, "poi_red", Transform3D(Basis(), Vector3(0.6, 1.0, 2.0)), Vector3(0.4, 0.4, 0.4))
	else:
		# Bisherige Boxmöblierung als Fallback bei fehlenden Quellmodellen.
		_box(buckets, "wood", Transform3D(Basis(), Vector3(0, 0.5, 2.0)), Vector3(2.4, 0.1, 1.2))
		for x in [-1.0, 1.0]:
			_box(buckets, "poi_dark", Transform3D(Basis(), Vector3(x, 0.3, 2.0)), Vector3(0.5, 0.6, 0.5))
		_box(buckets, "poi_white", Transform3D(Basis(), Vector3(-0.6, 0.75, 2.0)), Vector3(0.4, 0.4, 0.4))
		_box(buckets, "poi_red", Transform3D(Basis(), Vector3(0.6, 0.75, 2.0)), Vector3(0.4, 0.4, 0.4))
	return Vector3(0, 0, kz + 1.2)


## Phase 74: Versteck-Innenraum (Bude/Garage/Wohnung/Haus) — kein Tresen,
## kein Personal. Nur ein „Zu verkaufen"-Schild neben der Tür und eine
## Fußmatte. Liefert den Service-Spot (Kauf/Verkauf) direkt an der Tür.
static func _versteck(buckets: Dictionary, size: Vector3) -> Vector3:
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	_box(buckets, "poi_yellow", Transform3D(Basis(), Vector3(hx - 1.6, 1.7, -hz + 0.55)), Vector3(1.4, 0.7, 0.08))
	_box(buckets, "poi_dark", Transform3D(Basis(), Vector3(hx - 1.6, 0.65, -hz + 0.55)), Vector3(0.08, 1.3, 0.08))
	_box(buckets, "poi_dark", Transform3D(Basis(), Vector3(0.0, 0.07, -hz + 0.9)), Vector3(1.6, 0.03, 0.9))
	return Vector3(hx - 1.6, 0, -hz + 1.4)


## Flugplatz-Terminal (Phase 15): Check-in-Tresen, Abflugtafel, Wartebänke,
## Gepäck. Die Startbahn selbst liegt draußen (Airfield-Node).
static func _flugplatz(buckets: Dictionary, size: Vector3, root: Node3D) -> Vector3:
	var kz := -size.z * 0.5 + 1.6
	_box(buckets, "metal", Transform3D(Basis(), Vector3(0, 0.55, kz)), Vector3(6.0, 1.1, 1.0))
	_box(buckets, "poi_dark", Transform3D(Basis(), Vector3(0, 2.4, kz - 0.6)), Vector3(5.0, 1.2, 0.15))
	# Drei Wartesitze aus dem KayKit-Sofa; als statische Wiederholung gebündelt.
	var couch_skin := SkinLib.get_furniture_skin("fb_couch", 2.0)
	if not couch_skin.is_empty():
		var couch_transforms: Array[Transform3D] = []
		for x in [-5.0, 0.0, 5.0]:
			couch_transforms.append(Transform3D(Basis(), Vector3(x, 0.0, 3.0)))
		_add_poi_multimesh(root, "fb_couch", couch_skin["mesh"], couch_transforms)
	else:
		for x in [-5.0, 0.0, 5.0]:
			_box(buckets, "poi_blue", Transform3D(Basis(), Vector3(x, 0.4, 3.0)), Vector3(2.0, 0.5, 0.6))
	_box(buckets, "poi_red", Transform3D(Basis(), Vector3(-3.0, 0.3, 1.0)), Vector3(0.6, 0.6, 0.4))
	_box(buckets, "poi_yellow", Transform3D(Basis(), Vector3(3.0, 0.3, 1.0)), Vector3(0.6, 0.6, 0.4))
	return Vector3(0, 0, kz + 1.2)


static func build_shell(p: Dictionary) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "POI"
	body.collision_layer = 1
	body.collision_mask = 0
	var size: Vector3 = p["size"]
	var type := int(p["type"])
	var w := size.x
	var h := size.y
	var d := size.z
	# Wand-Material je Typ (Berlin-Look: Altbau-Späti, Platte-Supermarkt,
	# Metall-Glashalle für Bahnhof/BER, weiße Kachel-Klinik).
	var wall_mat := "facade_alt"
	match type:
		BerlinPOI.Type.SUPERMARKT, BerlinPOI.Type.POLIZEI, BerlinPOI.Type.UBAHNHOF: wall_mat = "facade_platte"
		BerlinPOI.Type.BAHNHOF, BerlinPOI.Type.FLUGHAFEN: wall_mat = "metal"
		BerlinPOI.Type.KRANKENHAUS: wall_mat = "poi_white"
		BerlinPOI.Type.WERKSTATT: wall_mat = "metal"
		BerlinPOI.Type.REEDEREI: wall_mat = "metal"
		BerlinPOI.Type.FLUGPLATZ: wall_mat = "metal"
		BerlinPOI.Type.IMMOBILIEN: wall_mat = "facade_platte"
		BerlinPOI.Type.LAGERHALLE, BerlinPOI.Type.SCHROTTHANDEL: wall_mat = "metal"
		BerlinPOI.Type.APOTHEKE: wall_mat = "poi_white"
	var wall_st := SurfaceTool.new()
	wall_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var roof_st := SurfaceTool.new()
	roof_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_shell(wall_st, roof_st, size)
	var wall_mi := MeshInstance3D.new()
	wall_mi.mesh = wall_st.commit()
	wall_mi.material_override = MatLib.get_mat(wall_mat)
	body.add_child(wall_mi)
	var roof_mi := MeshInstance3D.new()
	roof_mi.mesh = roof_st.commit()
	roof_mi.material_override = MatLib.get_mat("roof")
	body.add_child(roof_mi)
	# Wand-Collider (5 Boxen wie Streamer-Gebäude: hinten/links/rechts/vorne 2).
	_add_col(body, Vector3(0, h * 0.5, d * 0.5 - WALL_T * 0.5), Vector3(w, h, WALL_T))
	_add_col(body, Vector3(-w * 0.5 + WALL_T * 0.5, h * 0.5, 0), Vector3(WALL_T, h, d))
	_add_col(body, Vector3(w * 0.5 - WALL_T * 0.5, h * 0.5, 0), Vector3(WALL_T, h, d))
	var seg := (w - DOOR_W) * 0.5
	_add_col(body, Vector3(-(DOOR_W + seg) * 0.5, h * 0.5, -d * 0.5 + WALL_T * 0.5), Vector3(seg, h, WALL_T))
	_add_col(body, Vector3((DOOR_W + seg) * 0.5, h * 0.5, -d * 0.5 + WALL_T * 0.5), Vector3(seg, h, WALL_T))
	# Schildband in Typfarbe über der Tür (1 Mesh, geteiltes Material).
	var band_st := SurfaceTool.new()
	band_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldStreamer._append_box(band_st, Transform3D(Basis(), Vector3(0, h - 0.7, -d * 0.5 - 0.1)), Vector3(w * 0.9, 1.2, 0.25))
	var band_mi := MeshInstance3D.new()
	band_mi.mesh = band_st.commit()
	band_mi.material_override = MatLib.get_mat(BerlinPOI.sign_mat(type))
	band_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(band_mi)
	# Namensschild (Label3D: Engine rendert Text zur Laufzeit, kein Asset).
	var sign := Label3D.new()
	sign.name = "Sign"
	sign.font = load("res://assets/fonts/Rubik-Bold.ttf")   # Frontend-Text (OFL) — sonst Engine-Font
	sign.text = str(p["name"])
	sign.font_size = 40
	sign.pixel_size = 0.012
	sign.modulate = BerlinPOI.color_for(type)
	sign.outline_modulate = Color(0, 0, 0)
	sign.outline_size = 8
	sign.position = Vector3(0, h - 0.7, -d * 0.5 - 0.28)
	sign.rotation.y = PI   # Schrift zeigt nach außen (-Z, zur Tür).
	body.add_child(sign)
	# Flughafen: Runway + geparktes Flugzeug (beides gemergt, statisch).
	if type == BerlinPOI.Type.FLUGHAFEN:
		_add_airport_extras(body, size)
	return body


## Innenraum: Boden + typgerechte Möbel (Material-Buckets) + Tresen
## (ServicePoint) + 1 schattenlose Lampe. Life-Spots als Meta für Manager.
static func build_interior(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "POIInterior"
	var size: Vector3 = p["size"]
	var type := int(p["type"])
	var buckets: Dictionary = {}   # Materialname -> SurfaceTool
	# Boden: Kacheln in Läden/Klinik, Beton im Bahnhof, dunkler Bahnsteig.
	var floor_mat := "poi_white"
	match type:
		BerlinPOI.Type.BAHNHOF, BerlinPOI.Type.UBAHNHOF: floor_mat = "concrete"
		BerlinPOI.Type.FLUGHAFEN: floor_mat = "facade_platte"
		BerlinPOI.Type.WERKSTATT: floor_mat = "concrete"
		BerlinPOI.Type.REEDEREI: floor_mat = "deck"
		BerlinPOI.Type.WAFFENLADEN: floor_mat = "wood"
		BerlinPOI.Type.KLAMOTTEN: floor_mat = "wood"
		BerlinPOI.Type.LAGERHALLE, BerlinPOI.Type.SCHROTTHANDEL: floor_mat = "concrete"
	_box(buckets, floor_mat, Transform3D(Basis(), Vector3(0, 0.05, 0)), Vector3(size.x - WALL_T * 2, 0.1, size.z - WALL_T * 2))
	var keeper := Vector3.ZERO
	var spots: Array[Vector3] = []
	var police_life := false
	# Phase 73: Loot-Spots (Typ, lokale Position, Drehung) — der POIManager
	# setzt dort über das LootSystem die Behälter (siehe _spot).
	var loot: Array = []
	match type:
		BerlinPOI.Type.SPAETI:
			keeper = _spaeti(buckets, size, root)
			spots = [Vector3(-2.0, 0, -1.0), Vector3(1.0, 0, 1.5), Vector3(-1.5, 0, 2.0)]
			loot = [_spot("crate_small", -3.6, -3.0), _spot("cabinet", 3.9, -3.2)]
		BerlinPOI.Type.DOENER:
			keeper = _doener(buckets, size, root)
			spots = [Vector3(-3.0, 0, -1.5), Vector3(0.0, 0, -2.0), Vector3(3.0, 0, -1.0)]
			loot = [_spot("fridge", -5.3, 0.5, PI * 0.5), _spot("crate_small", 5.2, -3.3), _spot("cabinet", -5.0, -3.4)]
		BerlinPOI.Type.SUPERMARKT:
			keeper = _supermarkt(buckets, size, root)
			spots = [Vector3(-5.0, 0, 0.0), Vector3(0.0, 0, 2.0), Vector3(5.0, 0, -1.0)]
			loot = [_spot("crate", 9.8, -6.5), _spot("crate_small", 9.9, -5.2),
				_spot("shelf", 9.9, 0.0, PI * 0.5), _spot("cabinet", -9.9, 1.0, PI * 0.5)]
		BerlinPOI.Type.POLIZEI:
			keeper = _polizei(buckets, size, root)
			spots = [Vector3(-4.0, 0, -2.0), Vector3(4.0, 0, -2.0)]
			police_life = true
			loot = [_spot("locker", 8.3, 0.5, -PI * 0.5), _spot("locker", 8.3, 1.4, -PI * 0.5),
				_spot("cabinet", 3.0, 6.3), _spot("safe", -2.0, 6.2)]
		BerlinPOI.Type.BAHNHOF:
			keeper = _bahnhof(buckets, size, false, root)
			spots = [Vector3(-8.0, 0, 0.0), Vector3(0.0, 0, 1.0), Vector3(8.0, 0, 0.0)]
			loot = [_spot("locker", -19.2, -4.0, PI * 0.5), _spot("locker", -19.2, -3.0, PI * 0.5),
				_spot("locker", -19.2, -2.0, PI * 0.5), _spot("crate", 18.5, -9.5),
				_spot("crate_small", 17.2, -10.3), _spot("shelf", 17.5, -3.0, PI * 0.5)]
		BerlinPOI.Type.UBAHNHOF:
			keeper = _bahnhof(buckets, size, true, root)
			spots = [Vector3(-6.0, 0, 0.0), Vector3(0.0, 0, 0.5), Vector3(6.0, 0, 0.0)]
			loot = [_spot("locker", 11.2, -1.5, -PI * 0.5), _spot("locker", 11.2, -0.6, -PI * 0.5),
				_spot("crate", 10.5, -5.0), _spot("shelf", -11.2, 0.8, PI * 0.5)]
		BerlinPOI.Type.KRANKENHAUS:
			keeper = _krankenhaus(buckets, size, root)
			spots = [Vector3(-6.0, 0, 0.0), Vector3(6.0, 0, 0.0)]
			loot = [_spot("cabinet", -11.1, 6.9), _spot("medbox", 11.0, 7.2), _spot("medbox", 9.9, 7.2),
				_spot("fridge", -11.3, 0.0, PI * 0.5)]
		BerlinPOI.Type.FLUGHAFEN:
			keeper = _flughafen(buckets, size, root)
			spots = [Vector3(-12.0, 0, 2.0), Vector3(-4.0, 0, 4.0), Vector3(6.0, 0, 2.0), Vector3(14.0, 0, 4.0)]
			loot = [_spot("locker", 29.2, -6.0, -PI * 0.5), _spot("locker", 29.2, -5.0, -PI * 0.5),
				_spot("locker", 29.2, -4.3, -PI * 0.5), _spot("crate", 27.5, -12.5),
				_spot("crate", 26.2, -12.8), _spot("crate_small", 25.0, -12.6),
				_spot("shelf", -29.0, 6.0, PI * 0.5), _spot("cabinet", -29.0, 8.5, PI * 0.5)]
		BerlinPOI.Type.WERKSTATT:
			keeper = _werkstatt(buckets, size, root)
			spots = [Vector3(-4.0, 0, 1.0), Vector3(4.0, 0, 2.0)]
			loot = [_spot("toolbox", size.x * 0.5 - 3.4, -size.z * 0.5 + 4.0),
				_spot("crate", -size.x * 0.5 + 2.5, 1.5), _spot("barrel", -size.x * 0.5 + 2.2, -3.5),
				_spot("shelf", 0.0, size.z * 0.5 - 1.0)]
		BerlinPOI.Type.REEDEREI:
			keeper = _reederei(buckets, size)
			spots = [Vector3(-4.0, 0, 1.5), Vector3(3.0, 0, 2.0)]
			loot = [_spot("crate", -size.x * 0.5 + 1.0, 4.5), _spot("barrel", -size.x * 0.5 + 0.8, 3.2),
				_spot("toolbox", size.x * 0.5 - 1.2, -3.0), _spot("shelf", 0.0, size.z * 0.5 - 0.7)]
		BerlinPOI.Type.IMMOBILIEN:
			if PropertyLib.is_hideout(str(p["id"])):
				# Phase 74: Versteck — leerer Raum + Kauf-Schild; die Möbel
				# kommen mit dem Kauf (SafehouseInterior). Eine Kiste des
				# Vormieters vorne links (verschwindet beim Kauf).
				keeper = _versteck(buckets, size)
				loot = [_spot("crate_small", -size.x * 0.5 + 0.8, -size.z * 0.5 + 0.8)]
			else:
				keeper = _immobilien(buckets, size, root)
				spots = [Vector3(-3.0, 0, 1.0), Vector3(3.0, 0, 1.5), Vector3(0.0, 0, 2.5)]
				loot = [_spot("cabinet", -size.x * 0.5 + 0.9, size.z * 0.5 - 0.6),
					_spot("crate_small", size.x * 0.5 - 0.7, size.z * 0.5 - 0.7)]
				if size.x >= 16.0:
					loot.append(_spot("shelf", size.x * 0.5 - 0.6, 0.0, PI * 0.5))
					loot.append(_spot("crate", -size.x * 0.5 + 1.0, 0.0))
		BerlinPOI.Type.FLUGPLATZ:
			keeper = _flugplatz(buckets, size, root)
			spots = [Vector3(-6.0, 0, 2.0), Vector3(0.0, 0, 3.0), Vector3(6.0, 0, 2.0)]
			loot = [_spot("locker", size.x * 0.5 - 0.8, 5.0, -PI * 0.5),
				_spot("locker", size.x * 0.5 - 0.8, 6.0, -PI * 0.5),
				_spot("crate", -size.x * 0.5 + 1.0, 6.5), _spot("shelf", 0.0, size.z * 0.5 - 0.7)]
		BerlinPOI.Type.WAFFENLADEN:
			keeper = _waffenladen(buckets, size, root)
			spots = [Vector3(-3.0, 0, 1.0), Vector3(3.0, 0, 1.0)]
			loot = [_spot("locker", 5.0, 5.2), _spot("locker", 4.2, 5.2), _spot("safe", -5.0, 5.2),
				_spot("cabinet", -4.0, 5.3)]
		BerlinPOI.Type.LAGERHALLE:
			keeper = _lagerhalle(buckets, size)
			spots = [Vector3(0, 0, 1.0), Vector3(6.0, 0, 3.0), Vector3(-4.0, 0, -1.0)]
			loot = [_spot("pallet", -11.0, 5.5), _spot("pallet", -9.2, 5.5), _spot("crate", -6.5, 6.3),
				_spot("crate", -5.2, 6.3), _spot("barrel", -3.0, 6.6), _spot("shelf", 2.5, 7.4),
				_spot("shelf", 5.0, 7.4), _spot("toolbox", 12.5, 2.0)]
		BerlinPOI.Type.SCHROTTHANDEL:
			keeper = _schrotthandel(buckets, size)
			spots = [Vector3(0, 0, 0.0), Vector3(3.0, 0, 2.0), Vector3(-3.0, 0, 3.0)]
			loot = [_spot("crate", 4.8, 7.6), _spot("crate", 3.5, 7.7), _spot("pallet", 0.5, 7.3),
				_spot("barrel", -1.6, 8.0), _spot("barrel", -2.6, 8.0), _spot("crate_small", -10.8, 7.6),
				_spot("toolbox", 5.5, -7.6), _spot("shelf", -11.2, 0.5, PI * 0.5)]
		BerlinPOI.Type.TANKSTELLE:
			keeper = _tankstelle(buckets, size, root)
			spots = [Vector3(-2.0, 0, -1.5), Vector3(2.5, 0, -2.5)]
			loot = [_spot("shelf", -6.9, 0.5, PI * 0.5), _spot("fridge", 6.9, -1.5, -PI * 0.5),
				_spot("crate", 6.5, 4.5), _spot("toolbox", 5.5, 5.3), _spot("barrel", -6.5, 5.0)]
		BerlinPOI.Type.APOTHEKE:
			keeper = _apotheke(buckets, size, root)
			spots = [Vector3(-2.0, 0, -1.5), Vector3(2.0, 0, -2.5)]
			loot = [_spot("medbox", 3.2, 3.9), _spot("medbox", 4.0, 3.9), _spot("cabinet", 5.05, 3.8),
				_spot("fridge", 5.3, -1.0, -PI * 0.5), _spot("safe", -5.2, -3.4)]
		BerlinPOI.Type.KLAMOTTEN:
			keeper = _klamotten(buckets, size)
			spots = [Vector3(-1.5, 0, -0.5), Vector3(0.5, 0, 1.0)]
			loot = [_spot("shelf", -3.6, 3.2), _spot("cabinet", -4.0, 0.0, PI * 0.5),
				_spot("crate_small", 4.1, 0.2)]
	# Buckets committen: 1 Mesh + 1 Material pro Bucket (wenige Draw Calls).
	for mat_name in buckets:
		var st: SurfaceTool = buckets[mat_name]
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = MatLib.get_mat(str(mat_name))
		root.add_child(mi)
	# Service-Tresen (E-Interaktion, Layer 32, kein eigenes Mesh).
	var sp := POIServicePoint.new()
	sp.name = "ServicePoint"
	sp.poi_id = str(p["id"])
	sp.position = keeper + Vector3(0, 0, -0.9)
	root.add_child(sp)
	# Eine schattenlose Lampe (Interior-Look, kein Shadow-Update).
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.9, 0.7)
	lamp.light_energy = 1.3
	lamp.omni_range = maxf(size.x, size.z) * 0.75
	lamp.shadow_enabled = false
	lamp.position = Vector3(0, size.y - 0.6, 0)
	root.add_child(lamp)
	# Phase 10: Züge gehören jetzt dem TransitSystem (benutzbar, fahren
	# echte Linien) — kein statischer Zug mehr im Innenraum.
	root.set_meta("keeper_spot", keeper)
	root.set_meta("life_spots", spots)
	root.set_meta("police_life", police_life)
	root.set_meta("loot_spots", loot)
	return root


## Fern-Silhouette: 1 Box + Schildband in Typfarbe (1 Draw Call).
static func build_silhouette(p: Dictionary) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var size: Vector3 = p["size"]
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, size.y * 0.5, 0)), size)
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, size.y - 0.7, -size.z * 0.5 - 0.1)), Vector3(size.x * 0.9, 1.2, 0.25))
	return st.commit()


## BVG-Zug (U gelb / S rot): 1 Wagen, 2 Material-Meshes, Transform-Animation.
static func build_train(is_ubahn: bool) -> Node3D:
	var train := Node3D.new()
	train.name = "Train"
	var body_mat := "poi_yellow" if is_ubahn else "poi_red"
	var len := 16.0 if is_ubahn else 20.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 1.7, 0)), Vector3(len, 3.0, 2.6))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = MatLib.get_mat(body_mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	train.add_child(mi)
	# Fensterband + Türen (dunkel, 1 Mesh).
	var dark := SurfaceTool.new()
	dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldStreamer._append_box(dark, Transform3D(Basis(), Vector3(0, 2.2, -1.32)), Vector3(len * 0.9, 1.0, 0.06))
	for i in 4:
		var x := -len * 0.35 + float(i) * len * 0.23
		WorldStreamer._append_box(dark, Transform3D(Basis(), Vector3(x, 1.4, -1.34)), Vector3(1.2, 2.2, 0.05))
	var dmi := MeshInstance3D.new()
	dmi.mesh = dark.commit()
	dmi.material_override = MatLib.get_mat("poi_dark")
	dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	train.add_child(dmi)
	return train


# ------------------------------------------------------------
# Innenraum-Typen (liefern die Keeper-Position = Tresen zurück)
# ------------------------------------------------------------

## Späti: Theke rechts, Regale hinten/links, Kühlschrank, Neonröhre.
static func _spaeti(b: Dictionary, size: Vector3, root: Node3D) -> Vector3:
	var counter := Vector3(size.x * 0.25, 0, -size.z * 0.15)
	_box(b, "wood", Transform3D(Basis(), counter + Vector3(0, 0.55, 0)), Vector3(3.0, 1.1, 0.8))
	_box(b, "poi_dark", Transform3D(Basis(), counter + Vector3(0.8, 1.25, 0)), Vector3(0.5, 0.35, 0.4))   # Kasse
	# Rückwand und linke Wand aus fünf KayKit-Ebenen; die beiden Seitenmodule
	# sind um 90 Grad gedreht und teilen dasselbe maßangepasste Mesh.
	var shelf_skin := SkinLib.get_furniture_skin("fb_shelf_A_big", 2.2)
	if not shelf_skin.is_empty():
		var shelf_transforms: Array[Transform3D] = []
		for i in 3:
			var x := -size.x * 0.3 + float(i) * size.x * 0.22
			for level in 5:
				shelf_transforms.append(Transform3D(Basis(), Vector3(x, float(level) * 0.44, size.z * 0.5 - 0.7)))
		for i in 2:
			var z := -1.1 + float(i) * 2.2
			for level in 5:
				shelf_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-size.x * 0.5 + 0.7, float(level) * 0.44, z)))
		_add_poi_multimesh(root, "fb_shelf_A_big", shelf_skin["mesh"], shelf_transforms)
	else:
		for i in 3:
			var x := -size.x * 0.3 + float(i) * size.x * 0.22
			_shelf(b, Vector3(x, 0, size.z * 0.5 - 0.7), 2.2, 2.0, 0.5)
		_shelf(b, Vector3(-size.x * 0.5 + 0.7, 0, 0), 0.5, 2.0, size.z * 0.6)
	# Kühlschrank (weißer Korpus + Glasfront) rechts.
	_box(b, "poi_white", Transform3D(Basis(), Vector3(size.x * 0.5 - 0.8, 1.1, size.z * 0.2)), Vector3(0.9, 2.2, 2.4))
	_box(b, "glass", Transform3D(Basis(), Vector3(size.x * 0.5 - 1.3, 1.1, size.z * 0.2)), Vector3(0.06, 1.8, 2.0))
	# Neonröhre über der Theke ("Bier hier"-Look, emissive).
	_box(b, "neon", Transform3D(Basis(), counter + Vector3(0, 2.6, 0)), Vector3(2.6, 0.12, 0.12))
	# Bierkästen-Stapel (grün) neben der Theke.
	for i in 3:
		_box(b, "poi_green", Transform3D(Basis(), counter + Vector3(-2.0, 0.2 + float(i) * 0.35, 0.6)), Vector3(0.6, 0.3, 0.4))
	return counter


## Dönerladen: Theke + Spieß hinten, Menüttafel, 3 Tische vorne.
static func _doener(b: Dictionary, size: Vector3, root: Node3D) -> Vector3:
	var counter := Vector3(0, 0, size.z * 0.5 - 1.6)
	_box(b, "metal", Transform3D(Basis(), counter + Vector3(0, 0.55, 0)), Vector3(size.x * 0.6, 1.1, 0.9))
	_box(b, "poi_white", Transform3D(Basis(), counter + Vector3(0, 1.15, 0)), Vector3(size.x * 0.6, 0.1, 1.0))
	# Döner-Spieß: vertikaler Zylinder (Fleischkegel) hinter der Theke.
	var spit := CylinderMesh.new()
	spit.top_radius = 0.25
	spit.bottom_radius = 0.45
	spit.height = 1.4
	spit.radial_segments = 10
	_bucket(b, "accent").append_from(spit, 0, Transform3D(Basis(), counter + Vector3(-1.5, 1.9, 0.6)))
	_box(b, "metal", Transform3D(Basis(), counter + Vector3(-1.5, 1.2, 0.6)), Vector3(0.1, 2.4, 0.1))   # Spießstange
	# Menütafel (dunkel) + Grillplatte.
	_box(b, "poi_dark", Transform3D(Basis(), Vector3(1.8, 2.4, counter.z + 0.8)), Vector3(2.4, 1.2, 0.1))
	_box(b, "poi_dark", Transform3D(Basis(), Vector3(1.5, 1.2, counter.z + 0.2)), Vector3(1.2, 0.08, 0.7))
	# Die Gastraum-Tische/-Stühle sind statische Wiederholobjekte: echte,
	# bereits lizenzierte KayKit-GLBs als zwei Multimeshes statt neun Boxen.
	# Das spart Modell-Bastelei und hält den Mehrbedarf bei zwei Draw Calls.
	var table_skin := SkinLib.get_furniture_skin("fb_table_small", 1.2)
	var stool_skin := SkinLib.get_furniture_skin("fb_chair_stool", 0.45)
	if not table_skin.is_empty() and not stool_skin.is_empty():
		var table_transforms: Array[Transform3D] = []
		var stool_transforms: Array[Transform3D] = []
		for i in 3:
			var x := -size.x * 0.3 + float(i) * size.x * 0.3
			var table_z := -size.z * 0.2
			table_transforms.append(Transform3D(Basis(), Vector3(x, 0.0, table_z)))
			for side in [-1.0, 1.0]:
				stool_transforms.append(Transform3D(Basis(), Vector3(x + side * 0.42, 0.0, table_z - 0.72)))
		_add_poi_multimesh(root, "fb_table_small", table_skin["mesh"], table_transforms)
		_add_poi_multimesh(root, "fb_chair_stool", stool_skin["mesh"], stool_transforms)
	else:
		# Lizenzierte Asset-Datei fehlt/ist nicht ladbar: kompatibler LOD-Fallback.
		for i in 3:
			var x := -size.x * 0.3 + float(i) * size.x * 0.3
			_box(b, "wood", Transform3D(Basis(), Vector3(x, 0.75, -size.z * 0.2)), Vector3(1.2, 0.08, 0.8))
			_box(b, "metal", Transform3D(Basis(), Vector3(x, 0.37, -size.z * 0.2)), Vector3(0.12, 0.74, 0.12))
			_box(b, "wood", Transform3D(Basis(), Vector3(x, 0.45, -size.z * 0.2 - 0.8)), Vector3(1.2, 0.08, 0.35))
	return counter


static func _add_poi_multimesh(root: Node3D, model_name: String, mesh: Mesh, transforms: Array[Transform3D]) -> void:
	if mesh == null or transforms.is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = "POIAsset_%s" % model_name
	instance.multimesh = multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(instance)


## Supermarkt: 3 Regalreihen, Kühlwand hinten, 2 Kassen vorne.
static func _supermarkt(b: Dictionary, size: Vector3, root: Node3D) -> Vector3:
	var checkout := Vector3(-size.x * 0.25, 0, -size.z * 0.5 + 1.8)
	for k in 2:
		var x := checkout.x + float(k) * 3.0
		_box(b, "metal", Transform3D(Basis(), Vector3(x, 0.5, checkout.z)), Vector3(2.2, 1.0, 0.8))
		_box(b, "poi_dark", Transform3D(Basis(), Vector3(x + 0.7, 1.2, checkout.z)), Vector3(0.5, 0.35, 0.4))
	# Modulregale aus KayKit Furniture Bits; sieben 2-m-Segmente je Reihe,
	# vier Ebenen übereinander, alle 84 Wiederholungen in einem MultiMesh.
	var shelf_skin := SkinLib.get_furniture_skin("fb_shelf_A_big", 2.0)
	var shelf_transforms: Array[Transform3D] = []
	for row in 3:
		var z := -size.z * 0.15 + float(row) * size.z * 0.22
		if not shelf_skin.is_empty():
			for segment in 7:
				var x := -6.0 + float(segment) * 2.0
				for level in 4:
					shelf_transforms.append(Transform3D(Basis(), Vector3(x, float(level) * 0.43, z)))
		else:
			_shelf(b, Vector3(0, 0, z), size.x * 0.7, 1.8, 0.7)
		# Waren-Blöcke bleiben kleine prozedurale Deko, gebündelt nach Material.
		for i in 6:
			var x := -size.x * 0.3 + float(i) * size.x * 0.12
			var ware: String = ["poi_red", "poi_yellow", "poi_green"][i % 3]
			_box(b, ware, Transform3D(Basis(), Vector3(x, 1.95, z)), Vector3(0.5, 0.3, 0.4))
	if not shelf_skin.is_empty():
		_add_poi_multimesh(root, "fb_shelf_A_big", shelf_skin["mesh"], shelf_transforms)
	# Kühlwand an der Rückseite.
	_box(b, "poi_white", Transform3D(Basis(), Vector3(0, 1.2, size.z * 0.5 - 0.7)), Vector3(size.x * 0.8, 2.4, 0.8))
	_box(b, "glass", Transform3D(Basis(), Vector3(0, 1.2, size.z * 0.5 - 1.15)), Vector3(size.x * 0.75, 1.9, 0.06))
	# Einkaufswagen (Metallkorb) neben den Kassen.
	_box(b, "metal", Transform3D(Basis(), checkout + Vector3(-2.2, 0.5, 0.8)), Vector3(0.7, 0.6, 0.9))
	return checkout


## Polizeistation: Empfangstresen, 2 Zellen mit Gitterstäben, Schreibtische.
static func _polizei(b: Dictionary, size: Vector3, root: Node3D) -> Vector3:
	var desk := Vector3(0, 0, -size.z * 0.15)
	_box(b, "poi_blue", Transform3D(Basis(), desk + Vector3(0, 0.6, 0)), Vector3(4.0, 1.2, 1.0))
	_box(b, "poi_white", Transform3D(Basis(), desk + Vector3(0, 1.25, 0)), Vector3(4.0, 0.1, 1.1))
	# Zellen hinten links/rechts: Gitterstäbe + CC0-Einzelbett als Pritsche.
	var bed_skin := SkinLib.get_furniture_skin("fb_bed_single_A", 1.12)
	var bed_transforms: Array[Transform3D] = []
	for side in [-1.0, 1.0]:
		var cx: float = side * size.x * 0.3
		var cz := size.z * 0.5 - 2.0
		for i in 5:
			var x: float = cx - 1.5 + float(i) * 0.75
			_box(b, "metal", Transform3D(Basis(), Vector3(x, 1.3, cz - 1.5)), Vector3(0.08, 2.6, 0.08))
		_box(b, "metal", Transform3D(Basis(), Vector3(cx, 2.6, cz - 1.5)), Vector3(3.2, 0.1, 0.1))
		bed_transforms.append(Transform3D(Basis(), Vector3(cx, 0.0, cz)))
	if not bed_skin.is_empty():
		_add_poi_multimesh(root, "fb_bed_single_A", bed_skin["mesh"], bed_transforms)
	else:
		for transform in bed_transforms:
			_box(b, "wood", Transform3D(Basis(), transform.origin + Vector3(0, 0.4, 0)), Vector3(2.0, 0.15, 0.8))
	# Schreibtische + Aktenschränke links.
	_box(b, "wood", Transform3D(Basis(), Vector3(-size.x * 0.3, 0.75, 0.5)), Vector3(1.6, 0.08, 0.9))
	_box(b, "metal", Transform3D(Basis(), Vector3(-size.x * 0.5 + 0.8, 1.0, 0)), Vector3(0.8, 2.0, 1.6))
	# Blaulicht-Streifen über dem Empfang (emissive-Look via lamp).
	_box(b, "poi_blue", Transform3D(Basis(), desk + Vector3(0, 2.8, 0)), Vector3(3.0, 0.15, 0.15))
	return desk


## Phase 31: Ammu-Nation — Verkaufstresen + Waffenregale an den Wänden,
## Munitionskisten, Schutzwesten-Ständer. Alles gemergt (wenige Draw Calls).
static func _waffenladen(b: Dictionary, size: Vector3, root: Node3D) -> Vector3:
	var desk := Vector3(0, 0, -size.z * 0.2)
	_box(b, "wood", Transform3D(Basis(), desk + Vector3(0, 0.6, 0)), Vector3(4.5, 1.2, 1.0))
	_box(b, "poi_dark", Transform3D(Basis(), desk + Vector3(0, 1.25, 0)), Vector3(4.5, 0.1, 1.1))
	# Waffenregale links/rechts; Regal bleibt Code, ausgestellte Waffen kommen
	# aus dem bereits lizenzierten Waffen-GLB statt aus dünnen Balken-Quadern.
	var display_transforms: Array[Transform3D] = []
	for side in [-1.0, 1.0]:
		var wx: float = side * (size.x * 0.5 - 0.7)
		_box(b, "wood", Transform3D(Basis(), Vector3(wx, 1.3, 0)), Vector3(0.3, 2.4, size.z * 0.7))
		for i in 4:
			var wz := -size.z * 0.25 + float(i) * size.z * 0.16
			display_transforms.append(Transform3D(Basis(), Vector3(wx - side * 0.25, 1.4, wz)))
	var rifle_skin := SkinLib.build_weapon_skin("rifle")
	var rifle_mesh: Mesh = null
	if rifle_skin != null:
		var rifle_visual := rifle_skin.get_node_or_null("Body") as MeshInstance3D
		if rifle_visual != null:
			rifle_mesh = rifle_visual.mesh
	if rifle_mesh != null:
		_add_poi_multimesh(root, "rifle_display", rifle_mesh, display_transforms)
	else:
		# Fallback nur bei fehlendem/ladefehlerhaftem Asset.
		for transform in display_transforms:
			_box(b, "poi_dark", transform, Vector3(0.12, 0.12, 0.9))
	if rifle_skin != null:
		rifle_skin.free()
	# Munitionskisten hinter dem Tresen.
	for i in 3:
		var bx := -1.5 + float(i) * 1.5
		_box(b, "rust", Transform3D(Basis(), Vector3(bx, 0.35, -size.z * 0.5 + 1.0)), Vector3(0.9, 0.7, 0.7))
	# Schutzwesten-Ständer (2 Torso-Formen) vorne.
	for side in [-1.0, 1.0]:
		_box(b, "poi_dark", Transform3D(Basis(), Vector3(side * 3.0, 1.0, size.z * 0.25)), Vector3(0.6, 1.2, 0.35))
		_box(b, "metal", Transform3D(Basis(), Vector3(side * 3.0, 0.3, size.z * 0.25)), Vector3(0.15, 0.6, 0.15))
	return desk


## Bahnhof/U-Bahn: Bahnsteigkante + Gleisbett hinten, Bänke, Tafel, Ticketschalter.
static func _bahnhof(b: Dictionary, size: Vector3, is_ubahn: bool, root: Node3D) -> Vector3:
	var counter := Vector3(-size.x * 0.35, 0, -size.z * 0.5 + 1.6)
	_box(b, "wood", Transform3D(Basis(), counter + Vector3(0, 0.6, 0)), Vector3(2.6, 1.2, 0.9))
	_box(b, "poi_dark", Transform3D(Basis(), counter + Vector3(0.6, 1.35, 0)), Vector3(0.5, 0.35, 0.4))
	# Bahnsteigkante (gelbe Warnlinie) + Gleisbett (dunkel, abgesenkt).
	var track_z := size.z * 0.5 - 2.2
	_box(b, "poi_yellow", Transform3D(Basis(), Vector3(0, 0.12, track_z - 1.4)), Vector3(size.x * 0.9, 0.06, 0.3))
	_box(b, "poi_dark", Transform3D(Basis(), Vector3(0, 0.02, track_z)), Vector3(size.x * 0.95, 0.08, 2.6))
	# Schienen (2 Metallstreifen).
	_box(b, "metal", Transform3D(Basis(), Vector3(0, 0.1, track_z - 0.7)), Vector3(size.x * 0.95, 0.08, 0.1))
	_box(b, "metal", Transform3D(Basis(), Vector3(0, 0.1, track_z + 0.7)), Vector3(size.x * 0.95, 0.08, 0.1))
	# Drei statische Wartesofas; je Bahnhofstyp ein gebündeltes MultiMesh.
	var couch_skin := SkinLib.get_furniture_skin("fb_couch", 2.0)
	if not couch_skin.is_empty():
		var couch_transforms: Array[Transform3D] = []
		for i in 3:
			var x := -size.x * 0.25 + float(i) * size.x * 0.25
			couch_transforms.append(Transform3D(Basis(), Vector3(x, 0.0, 0.5)))
		_add_poi_multimesh(root, "fb_couch", couch_skin["mesh"], couch_transforms)
	else:
		# Bisherige Bank-Boxen als Fallback, falls das Asset nicht ladbar ist.
		for i in 3:
			var x := -size.x * 0.25 + float(i) * size.x * 0.25
			_box(b, "wood", Transform3D(Basis(), Vector3(x, 0.45, 0.5)), Vector3(2.0, 0.1, 0.5))
			_box(b, "metal", Transform3D(Basis(), Vector3(x - 0.8, 0.22, 0.5)), Vector3(0.1, 0.44, 0.4))
			_box(b, "metal", Transform3D(Basis(), Vector3(x + 0.8, 0.22, 0.5)), Vector3(0.1, 0.44, 0.4))
	# Abfahrtstafel (dunkel) über dem Bahnsteig.
	_box(b, "poi_dark", Transform3D(Basis(), Vector3(0, size.y - 1.6, track_z - 1.6)), Vector3(6.0, 1.2, 0.15))
	# U-Bahn: weiße Kachel-Innenwände (BVG-Untergrund-Look).
	if is_ubahn:
		_box(b, "poi_white", Transform3D(Basis(), Vector3(0, size.y * 0.5, size.z * 0.5 - WALL_T - 0.05)), Vector3(size.x - 1.0, size.y - 0.5, 0.08))
		_box(b, "poi_yellow", Transform3D(Basis(), Vector3(0, size.y * 0.55, -size.z * 0.5 + WALL_T + 0.05)), Vector3(size.x * 0.5, 0.8, 0.08))
	return counter


## Charité: Empfang, 4 Betten, rotes Kreuz, Sichtschutz.
static func _krankenhaus(b: Dictionary, size: Vector3, root: Node3D) -> Vector3:
	var desk := Vector3(0, 0, -size.z * 0.5 + 2.0)
	_box(b, "poi_white", Transform3D(Basis(), desk + Vector3(0, 0.6, 0)), Vector3(3.5, 1.2, 1.0))
	# Rotes Kreuz an der Rückwand (2 Boxen).
	_box(b, "poi_red", Transform3D(Basis(), Vector3(0, size.y * 0.6, size.z * 0.5 - WALL_T - 0.1)), Vector3(1.6, 0.5, 0.1))
	_box(b, "poi_red", Transform3D(Basis(), Vector3(0, size.y * 0.6, size.z * 0.5 - WALL_T - 0.1)), Vector3(0.5, 1.6, 0.1))
	# Vier statische Betten aus dem vorhandenen, CC0-lizenzierten KayKit-GLB.
	# Der medizinische Ablauf/Kollisionen bleiben unabhängig davon in Godot.
	var bed_skin := SkinLib.get_furniture_skin("fb_bed_single_A", 1.12)
	if not bed_skin.is_empty():
		var bed_transforms: Array[Transform3D] = []
		for side in [-1.0, 1.0]:
			for i in 2:
				var x: float = side * size.x * 0.3
				var z := -size.z * 0.1 + float(i) * size.z * 0.3
				bed_transforms.append(Transform3D(Basis(), Vector3(x, 0.0, z)))
		_add_poi_multimesh(root, "fb_bed_single_A", bed_skin["mesh"], bed_transforms)
	else:
		# Kompatibler visueller Fallback, falls die CC0-Quelldatei fehlt.
		for side in [-1.0, 1.0]:
			for i in 2:
				var x: float = side * size.x * 0.3
				var z := -size.z * 0.1 + float(i) * size.z * 0.3
				_box(b, "metal", Transform3D(Basis(), Vector3(x, 0.35, z)), Vector3(1.0, 0.3, 2.1))
				_box(b, "poi_white", Transform3D(Basis(), Vector3(x, 0.6, z)), Vector3(0.95, 0.2, 2.0))
				_box(b, "poi_white", Transform3D(Basis(), Vector3(x, 0.75, z - 0.8)), Vector3(0.7, 0.12, 0.4))
	# Sichtschutz (weiße Vorhang-Box zwischen den Betten).
	_box(b, "poi_white", Transform3D(Basis(), Vector3(0, 1.2, size.z * 0.15)), Vector3(0.08, 2.2, size.z * 0.5))
	return desk


## BER: Check-in-Reihe, Security-Gates, Gate-Schild, Duty-Free-Regal, Bänke.
static func _flughafen(b: Dictionary, size: Vector3, root: Node3D) -> Vector3:
	var checkin := Vector3(-size.x * 0.3, 0, -size.z * 0.5 + 3.0)
	for i in 4:
		var x := checkin.x + float(i) * 3.5
		_box(b, "poi_white", Transform3D(Basis(), Vector3(x, 0.6, checkin.z)), Vector3(2.6, 1.2, 1.0))
		_box(b, "poi_dark", Transform3D(Basis(), Vector3(x, 1.5, checkin.z + 0.3)), Vector3(1.0, 0.6, 0.1))   # Monitor
	# Security-Gates (Metallbögen) in der Mitte.
	for i in 2:
		var x := -2.0 + float(i) * 4.0
		_box(b, "metal", Transform3D(Basis(), Vector3(x - 0.7, 1.2, 0)), Vector3(0.2, 2.4, 0.6))
		_box(b, "metal", Transform3D(Basis(), Vector3(x + 0.7, 1.2, 0)), Vector3(0.2, 2.4, 0.6))
		_box(b, "metal", Transform3D(Basis(), Vector3(x, 2.5, 0)), Vector3(1.6, 0.2, 0.6))
	# Duty-Free-Regal rechts + Wartesofas aus KayKit Furniture Bits.
	_shelf(b, Vector3(size.x * 0.35, 0, 2.0), 4.0, 2.0, 0.6)
	var couch_skin := SkinLib.get_furniture_skin("fb_couch", 2.6)
	if not couch_skin.is_empty():
		var couch_transforms: Array[Transform3D] = []
		for i in 3:
			var x := -8.0 + float(i) * 8.0
			couch_transforms.append(Transform3D(Basis(), Vector3(x, 0.0, size.z * 0.5 - 3.0)))
		_add_poi_multimesh(root, "fb_couch", couch_skin["mesh"], couch_transforms)
	else:
		# Kompatibler visueller Fallback, falls die Quelldatei fehlt.
		for i in 3:
			var x := -8.0 + float(i) * 8.0
			_box(b, "metal", Transform3D(Basis(), Vector3(x, 0.45, size.z * 0.5 - 3.0)), Vector3(3.0, 0.1, 0.6))
	# Gate-Schild (dunkle Tafel).
	_box(b, "poi_dark", Transform3D(Basis(), Vector3(0, size.y - 2.5, size.z * 0.5 - 1.0)), Vector3(8.0, 1.4, 0.15))
	return checkin


# ------------------------------------------------------------
# Flughafen-Extras (Runway + Code-Flugzeug, Teil der Hülle)
# ------------------------------------------------------------

static func _add_airport_extras(body: StaticBody3D, size: Vector3) -> void:
	# Runway: langer Asphaltstreifen hinter dem Terminal (+Z).
	var runway := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(150.0, 22.0)
	runway.mesh = pm
	runway.material_override = MatLib.get_mat("asphalt")
	runway.position = Vector3(0, 0.02, size.z * 0.5 + 26.0)
	runway.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(runway)
	# Mittellinie (weiße Balken, 1 Mesh).
	var line_st := SurfaceTool.new()
	line_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var x := -60.0 + float(i) * 16.0
		WorldStreamer._append_box(line_st, Transform3D(Basis(), Vector3(x, 0.04, size.z * 0.5 + 26.0)), Vector3(6.0, 0.02, 0.5))
	var line_mi := MeshInstance3D.new()
	line_mi.mesh = line_st.commit()
	line_mi.material_override = MatLib.get_mat("poi_white")
	line_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(line_mi)
	# Geparktes Flugzeug: Rumpf (Zylinder liegend) + Flügel + Leitwerk, gemergt.
	var plane_st := SurfaceTool.new()
	plane_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fus := CylinderMesh.new()
	fus.top_radius = 1.6
	fus.bottom_radius = 1.6
	fus.height = 24.0
	fus.radial_segments = 12
	var lying := Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(24.0, 2.2, size.z * 0.5 + 26.0))
	plane_st.append_from(fus, 0, lying)
	WorldStreamer._append_box(plane_st, Transform3D(Basis(), Vector3(24.0, 2.0, size.z * 0.5 + 26.0)), Vector3(4.0, 0.35, 26.0))   # Flügel
	WorldStreamer._append_box(plane_st, Transform3D(Basis(), Vector3(34.0, 4.5, size.z * 0.5 + 26.0)), Vector3(2.0, 5.0, 0.4))   # Leitwerk
	var plane_mi := MeshInstance3D.new()
	plane_mi.mesh = plane_st.commit()
	plane_mi.material_override = MatLib.get_mat("poi_white")
	body.add_child(plane_mi)


## Phase 11: Kiez-Customs — Hebebühne, Werkzeugwagen, Reifenstapel,
## Lackierkabine und Empfangstresen (alles gemergt, keine Assets).
static func _werkstatt(b: Dictionary, size: Vector3, root: Node3D) -> Vector3:
	var desk := Vector3(-size.x * 0.32, 0, -size.z * 0.5 + 2.0)
	_box(b, "metal", Transform3D(Basis(), desk + Vector3(0, 0.6, 0)), Vector3(3.2, 1.2, 1.0))
	_box(b, "poi_cyan", Transform3D(Basis(), desk + Vector3(0, 1.25, 0)), Vector3(3.2, 0.1, 1.1))
	# Hebebühne in der Hallenmitte: 4 Pfosten + 2 Auffahrschienen.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(b, "poi_cyan", Transform3D(Basis(), Vector3(sx * 2.2, 1.6, sz * 2.6 + 1.0)), Vector3(0.3, 3.2, 0.3))
	for sx in [-1.0, 1.0]:
		_box(b, "metal", Transform3D(Basis(), Vector3(sx * 1.1, 0.55, 1.0)), Vector3(0.7, 0.16, 5.4))
	# Werkzeugwagen als vorhandener KayKit-Schrank; Werkbank bleibt variabel.
	var tool_cabinet := SkinLib.get_furniture_skin("fb_cabinet_small", 1.2)
	if not tool_cabinet.is_empty():
		var cabinet_transforms: Array[Transform3D] = [Transform3D(Basis(), Vector3(size.x * 0.34, 0.0, 0.0))]
		_add_poi_multimesh(root, "fb_cabinet_small", tool_cabinet["mesh"], cabinet_transforms)
	else:
		_box(b, "poi_red", Transform3D(Basis(), Vector3(size.x * 0.34, 0.6, 0.0)), Vector3(1.4, 1.2, 0.8))
	_box(b, "wood", Transform3D(Basis(), Vector3(size.x * 0.36, 0.9, size.z * 0.3)), Vector3(2.4, 0.12, 1.0))
	_box(b, "metal", Transform3D(Basis(), Vector3(size.x * 0.36, 0.45, size.z * 0.3)), Vector3(2.2, 0.8, 0.9))
	# Reifenstapel (4 Ringe aus Boxen, billig) hinten links.
	for i in 3:
		var y := 0.2 + float(i) * 0.34
		_box(b, "boots", Transform3D(Basis(), Vector3(-size.x * 0.36, y, size.z * 0.32)), Vector3(1.1, 0.3, 1.1))
	# Lackierkabine hinten rechts: Rahmen + cyan Lichtband.
	_box(b, "poi_white", Transform3D(Basis(), Vector3(size.x * 0.3, 1.5, size.z * 0.5 - 1.6)), Vector3(5.0, 3.0, 0.15))
	_box(b, "poi_cyan", Transform3D(Basis(), Vector3(size.x * 0.3, 3.1, size.z * 0.5 - 1.6)), Vector3(5.0, 0.2, 0.4))
	# Ölflecken/Bodenmarkierung (dunkles Band vor der Bühne).
	_box(b, "poi_dark", Transform3D(Basis(), Vector3(0, 0.11, -size.z * 0.2)), Vector3(6.0, 0.02, 0.4))
	return desk


# ------------------------------------------------------------
# Phase 73: Loot-Orte (die Beute selbst setzt das LootSystem als
# Container an die Loot-Spots — hier nur die "leere" Halle)
# ------------------------------------------------------------

## Loot-Spot: Containertyp, lokale Position (x, z) im Innenraum, Drehung.
static func _spot(ctype: String, x: float, z: float, rot: float = 0.0) -> Dictionary:
	return {"type": ctype, "pos": Vector3(x, 0.0, z), "rot": rot}


## Lagerhalle: kleiner Bürotresen vorne links, Hallenlampen, gelbe
## Bodenmarkierung der Ladezone. Paletten/Kisten/Fässer/Regale = Loot.
static func _lagerhalle(b: Dictionary, size: Vector3) -> Vector3:
	var desk := Vector3(-size.x * 0.5 + 4.0, 0, -size.z * 0.5 + 2.5)
	_box(b, "metal", Transform3D(Basis(), desk + Vector3(0, 0.55, 0)), Vector3(3.0, 1.1, 0.9))
	_box(b, "poi_yellow", Transform3D(Basis(), desk + Vector3(0, 1.15, 0)), Vector3(3.0, 0.1, 1.0))
	_box(b, "poi_dark", Transform3D(Basis(), desk + Vector3(0.8, 1.35, 0)), Vector3(0.5, 0.35, 0.4))   # Kasse
	for i in 3:
		var x := -size.x * 0.3 + float(i) * size.x * 0.3
		_box(b, "lamp", Transform3D(Basis(), Vector3(x, size.y - 1.0, 0)), Vector3(3.0, 0.15, 0.5))
	for sx in [-1.0, 1.0]:
		var side: float = sx
		_box(b, "poi_yellow", Transform3D(Basis(), Vector3(side * size.x * 0.32, 0.11, size.z * 0.5 - 3.4)), Vector3(0.2, 0.02, 5.0))
	return desk


## Schrotthandel: Wellblechhalle mit Bürotresen, Schrottberg hinten
## rechts, Kranbahn unter dem Dach. Kisten/Fässer/Paletten = Loot.
static func _schrotthandel(b: Dictionary, size: Vector3) -> Vector3:
	var desk := Vector3(-size.x * 0.5 + 4.0, 0, -size.z * 0.5 + 2.5)
	_box(b, "rust", Transform3D(Basis(), desk + Vector3(0, 0.55, 0)), Vector3(3.0, 1.1, 0.9))
	_box(b, "poi_yellow", Transform3D(Basis(), desk + Vector3(0, 1.15, 0)), Vector3(3.0, 0.1, 1.0))
	_box(b, "rust", Transform3D(Basis(), Vector3(size.x * 0.5 - 3.0, 0.6, size.z * 0.5 - 2.0)), Vector3(4.0, 1.2, 3.0))
	_box(b, "metal", Transform3D(Basis(), Vector3(size.x * 0.5 - 3.4, 1.6, size.z * 0.5 - 1.8)), Vector3(2.0, 0.8, 1.6))
	_box(b, "poi_dark", Transform3D(Basis(), Vector3(size.x * 0.5 - 2.4, 2.3, size.z * 0.5 - 2.2)), Vector3(1.0, 0.6, 1.0))
	_box(b, "poi_yellow", Transform3D(Basis(), Vector3(0, size.y - 1.2, 0)), Vector3(size.x - 2.0, 0.4, 0.5))
	_box(b, "lamp", Transform3D(Basis(), Vector3(0, size.y - 1.6, 0)), Vector3(2.0, 0.15, 0.5))
	return desk


## Tankstelle: Shop mit Kassentresen hinten, Zigarettenregal dahinter,
## Kaffeeautomat. Regal/Kühlschrank/Kiste = Loot.
static func _tankstelle(b: Dictionary, size: Vector3, root: Node3D) -> Vector3:
	var counter := Vector3(0, 0, size.z * 0.5 - 2.6)
	_box(b, "poi_red", Transform3D(Basis(), counter + Vector3(0, 0.55, 0)), Vector3(5.0, 1.1, 0.9))
	_box(b, "poi_white", Transform3D(Basis(), counter + Vector3(0, 1.15, 0)), Vector3(5.0, 0.1, 1.0))
	_box(b, "poi_dark", Transform3D(Basis(), counter + Vector3(-1.4, 1.3, 0)), Vector3(0.5, 0.35, 0.4))   # Kasse
	_box(b, "poi_dark", Transform3D(Basis(), counter + Vector3(1.5, 1.4, 0.1)), Vector3(0.6, 0.6, 0.5))  # Kaffeeautomat
	# Vier KayKit-Regalspalten, je fünf Ebenen, als ein MultiMesh.
	var shelf_skin := SkinLib.get_furniture_skin("fb_shelf_A_big", 1.8)
	var shelf_transforms: Array[Transform3D] = []
	var shelf_z := size.z * 0.5 - 0.6
	if not shelf_skin.is_empty():
		for segment in 4:
			var x := -2.7 + float(segment) * 1.8
			for level in 5:
				shelf_transforms.append(Transform3D(Basis(), Vector3(x, float(level) * 0.39, shelf_z)))
		_add_poi_multimesh(root, "fb_shelf_A_big", shelf_skin["mesh"], shelf_transforms)
	else:
		_shelf(b, Vector3(0, 0, shelf_z), size.x * 0.5, 2.0, 0.4)
	var cols: Array[String] = ["poi_yellow", "poi_red", "poi_green", "poi_blue"]
	for i in 4:
		var x := -size.x * 0.18 + float(i) * size.x * 0.12
		_box(b, cols[i], Transform3D(Basis(), Vector3(x, 1.4, shelf_z)), Vector3(0.5, 0.3, 0.3))
	return counter


## Apotheke: HV-Tresen, Arzneiregale an der Rückwand, grünes Kreuz.
## Sanitätskästen/Schrank/Kühlschrank/Tresor = Loot.
static func _apotheke(b: Dictionary, size: Vector3, root: Node3D) -> Vector3:
	var counter := Vector3(0, 0, size.z * 0.5 - 2.9)
	_box(b, "poi_white", Transform3D(Basis(), counter + Vector3(0, 0.55, 0)), Vector3(4.0, 1.1, 0.9))
	_box(b, "poi_red", Transform3D(Basis(), counter + Vector3(0, 0.75, -0.46)), Vector3(4.0, 0.2, 0.04))
	_box(b, "poi_dark", Transform3D(Basis(), counter + Vector3(1.2, 1.3, 0)), Vector3(0.5, 0.35, 0.4))   # Kasse
	# Drei Regalmodule mit fünf KayKit-Ebenen je Einheit, in einem MultiMesh.
	var shelf_skin := SkinLib.get_furniture_skin("fb_shelf_A_big", 2.2)
	var shelf_transforms: Array[Transform3D] = []
	var shelf_z := size.z * 0.5 - 0.6
	for i in 3:
		var x := -size.x * 0.3 + float(i) * size.x * 0.22
		if not shelf_skin.is_empty():
			for level in 5:
				shelf_transforms.append(Transform3D(Basis(), Vector3(x, float(level) * 0.44, shelf_z)))
		else:
			_shelf(b, Vector3(x, 0, shelf_z), 2.2, 2.0, 0.4)
	if not shelf_skin.is_empty():
		_add_poi_multimesh(root, "fb_shelf_A_big", shelf_skin["mesh"], shelf_transforms)
	_box(b, "poi_green", Transform3D(Basis(), Vector3(0, size.y - 1.0, size.z * 0.5 - WALL_T - 0.1)), Vector3(1.2, 0.35, 0.1))
	_box(b, "poi_green", Transform3D(Basis(), Vector3(0, size.y - 1.0, size.z * 0.5 - WALL_T - 0.1)), Vector3(0.35, 1.2, 0.1))
	return counter


## Klamottenladen (Phase 77): Kasse hinten rechts, Kleiderstange an der
## Rückwand + an der linken Wand, Umkleide mit Vorhang vorne rechts,
## Spiegel an der Umkleidewand, Neon über der Kasse.
static func _klamotten(b: Dictionary, size: Vector3) -> Vector3:
	var counter := Vector3(size.x * 0.25, 0, size.z * 0.5 - 1.6)
	_box(b, "wood", Transform3D(Basis(), counter + Vector3(0, 0.55, 0)), Vector3(3.0, 1.1, 0.8))
	_box(b, "poi_dark", Transform3D(Basis(), counter + Vector3(0.8, 1.25, 0)), Vector3(0.5, 0.35, 0.4))   # Kasse
	_rack(b, Vector3(-0.9, 0, size.z * 0.5 - 0.65), 2.6, true)
	_rack(b, Vector3(-size.x * 0.5 + 0.7, 0, -2.2), 1.6, false)
	# Umkleide (vorne rechts): Trennwand entlang Z, Vorhang halb offen,
	# Spiegel auf der Ladenseite. Keine Collider — der Laden bleibt begehbar.
	var ux := size.x * 0.5 - 1.9          # x der Trennwand
	var uz := -size.z * 0.5 + 0.45        # knapp hinter der Vorderwand
	var cw := size.x * 0.5 - WALL_T - ux  # Breite der Kabine bis zur Außenwand
	_box(b, "poi_white", Transform3D(Basis(), Vector3(ux, 1.1, uz + 0.95)), Vector3(0.08, 2.2, 1.9))
	_box(b, "poi_violet", Transform3D(Basis(), Vector3(ux + cw * 0.225, 1.05, uz + 1.9)), Vector3(cw * 0.45, 2.0, 0.05))
	_box(b, "glass", Transform3D(Basis(), Vector3(ux - 0.06, 1.2, uz + 0.95)), Vector3(0.04, 1.6, 0.8))
	_box(b, "neon", Transform3D(Basis(), counter + Vector3(0, 2.6, 0)), Vector3(2.6, 0.12, 0.12))
	return counter


## Kleiderstange: Stange auf zwei Füßen + hängende Teile in wechselnden
## Farben. along_x = Stange läuft entlang X, sonst entlang Z.
static func _rack(b: Dictionary, pos: Vector3, length: float, along_x: bool) -> void:
	var cols: Array[String] = ["poi_red", "poi_blue", "poi_yellow", "poi_white", "poi_green", "poi_violet"]
	var dir := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	var bar := Vector3(length, 0.05, 0.05) if along_x else Vector3(0.05, 0.05, length)
	_box(b, "metal", Transform3D(Basis(), pos + Vector3(0, 1.75, 0)), bar)
	for s in [-1.0, 1.0]:
		_box(b, "metal", Transform3D(Basis(), pos + dir * (float(s) * length * 0.5) + Vector3(0, 0.875, 0)), Vector3(0.05, 1.75, 0.05))
	var n := int(length / 0.32)
	for i in n:
		var along := -length * 0.5 + 0.2 + float(i) * (length - 0.4) / float(maxi(1, n - 1))
		var g := Vector3(0.06, 0.9, 0.44) if along_x else Vector3(0.44, 0.9, 0.06)
		_box(b, cols[i % cols.size()], Transform3D(Basis(), pos + dir * along + Vector3(0, 1.25, 0)), g)


# ------------------------------------------------------------
# Merge-Helfer (Material-Buckets, CW-Boxen, Regal-Baukasten)
# ------------------------------------------------------------

static func _bucket(b: Dictionary, mat_name: String) -> SurfaceTool:
	if not b.has(mat_name):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		b[mat_name] = st
	return b[mat_name]


static func _box(b: Dictionary, mat_name: String, xf: Transform3D, size: Vector3) -> void:
	WorldStreamer._append_box(_bucket(b, mat_name), xf, size)


## Regal: 2 Seitenwände + 3 Böden + Rückwand (Holz/Metall-Look).
static func _shelf(b: Dictionary, pos: Vector3, w: float, h: float, d: float) -> void:
	_box(b, "wood", Transform3D(Basis(), pos + Vector3(-w * 0.5, h * 0.5, 0)), Vector3(0.08, h, d))
	_box(b, "wood", Transform3D(Basis(), pos + Vector3(w * 0.5, h * 0.5, 0)), Vector3(0.08, h, d))
	for i in 3:
		_box(b, "wood", Transform3D(Basis(), pos + Vector3(0, 0.3 + float(i) * h * 0.33, 0)), Vector3(w, 0.06, d))
	_box(b, "wood", Transform3D(Basis(), pos + Vector3(0, h * 0.5, d * 0.5 - 0.04)), Vector3(w, h, 0.06))


## Hülle: 4 Wände mit Türöffnung (-Z) + Dach (CW wie Streamer).
static func _shell(wall_st: SurfaceTool, roof_st: SurfaceTool, size: Vector3) -> void:
	var w := size.x
	var h := size.y
	var d := size.z
	var hc := Vector3(0, h * 0.5, 0)
	WorldStreamer._append_box(wall_st, Transform3D(Basis(), hc + Vector3(0, 0, d * 0.5 - WALL_T * 0.5)), Vector3(w, h, WALL_T))
	WorldStreamer._append_box(wall_st, Transform3D(Basis(), hc + Vector3(-w * 0.5 + WALL_T * 0.5, 0, 0)), Vector3(WALL_T, h, d))
	WorldStreamer._append_box(wall_st, Transform3D(Basis(), hc + Vector3(w * 0.5 - WALL_T * 0.5, 0, 0)), Vector3(WALL_T, h, d))
	var seg := (w - DOOR_W) * 0.5
	WorldStreamer._append_box(wall_st, Transform3D(Basis(), hc + Vector3(-(DOOR_W + seg) * 0.5, 0, -d * 0.5 + WALL_T * 0.5)), Vector3(seg, h, WALL_T))
	WorldStreamer._append_box(wall_st, Transform3D(Basis(), hc + Vector3((DOOR_W + seg) * 0.5, 0, -d * 0.5 + WALL_T * 0.5)), Vector3(seg, h, WALL_T))
	WorldStreamer._append_box(wall_st, Transform3D(Basis(), Vector3(0, DOOR_H + (h - DOOR_H) * 0.5, -d * 0.5 + WALL_T * 0.5)), Vector3(DOOR_W, h - DOOR_H, WALL_T))
	WorldStreamer._append_box(roof_st, Transform3D(Basis(), Vector3(0, h - WALL_T * 0.5, 0)), Vector3(w, WALL_T, d))


static func _add_col(body: StaticBody3D, pos: Vector3, size: Vector3) -> void:
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	col.position = pos
	body.add_child(col)
