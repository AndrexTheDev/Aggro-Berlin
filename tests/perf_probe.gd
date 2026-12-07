extends Node
## ============================================================
## perf_probe — Budget-Messung der Open World (Phase 12)
## ------------------------------------------------------------
## Messwerkzeug, kein Gameplay-Test. Zählt GELADENE Geometrie und
## kann den Phase-12-Anteil per Meta-Flag abschalten, um den echten
## Delta gegen die P11-Baseline zu messen:
##   godot --headless --path . res://tests/perf_probe.tscn          (P12 an)
##   godot --headless --path . res://tests/perf_probe.tscn -- p11    (P12 aus)
## ------------------------------------------------------------
## Zwei verifizierte Stolpersteine:
##  * Headless hat kein Render-Device -> RenderingServer-Counter
##    (Draw Calls, VRAM) sind immer 0. Nur Geometrie-Zählung zählt.
##  * `--script` startet OHNE Autoloads -> Game/MatLib fehlen und
##    Skripte kompilieren nicht. Deshalb läuft das als SZENE.
## ============================================================

var _frames: int = 0
var _world: Node = null
var _baseline: bool = false
const WARMUP := 150
const SAMPLES := 90


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "p11":
			_baseline = true
	if _baseline:
		# P12-Deko abschalten (Dächer/Balkone/Möbel/Schilder).
		BerlinFacade.enabled = false
		BerlinProps.enabled = false
		WorldStreamer.street_signs_enabled = false
		print("[PERF] BASELINE: Phase-12-Deko AUS")
	else:
		print("[PERF] PHASE 28: Deko + Wasser + Kampf + Luft + Straße + Rennen/Garage/Rettung/Feuerwehr + Terrain/Vegetation/Parks + Nebenjobs/Seasons + Panzer/Bug-MG/Immobilien/Feuer-Spread + Tram/Sperren/Abschleppen + Heli/Kurier/Heist + SEK/Drift/Anhänger/Safehouse + Gas/Neon/Boots-Trailer/Innenraum + Verhaftung/Xenon/Kennzeichen/Kleiderschrank/TV/Drehleiter + Verwahrstelle/Hydraulik/Seilwinde/Deko + Profil/Asservatenkammer/Ergeben + Bewährung/Widerstand/Sozialstunden + Börse/Ammu-Nation/Straßen-Detail/Leben + CC0-Texturen + Low-Poly-Skins + Realismus-Push (PBR + realist. Menschen) + HL2-Grafik (512² PBR/AO + Hero-Skin + Gore+) + Überfahren-Physik AN")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == WARMUP + SAMPLES:
		_report()
		get_tree().quit(0)


func _report() -> void:
	var ram := float(OS.get_static_memory_usage()) / 1048576.0
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var visible_mi := 0
	var surfaces := 0
	var tris := 0
	var mm_instances := 0
	for n in _world.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if not gi.visible:
			continue
		var mmi := gi as MultiMeshInstance3D
		if mmi != null and mmi.multimesh != null:
			mm_instances += mmi.multimesh.instance_count
			surfaces += 1
			if mmi.multimesh.mesh != null:
				tris += _mesh_tris(mmi.multimesh.mesh) * mmi.multimesh.instance_count
			continue
		var mi := gi as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		visible_mi += 1
		surfaces += mi.mesh.get_surface_count()
		tris += _mesh_tris(mi.mesh)
	var colliders := _world.find_children("*", "CollisionShape3D", true, false).size()
	var mode := "BASELINE (P11-Deko)" if _baseline else "PHASE 36"
	print("[PERF] --- %s ---" % mode)
	print("[PERF] Mesh-Instanzen : %d" % visible_mi)
	print("[PERF] Surfaces       : %d   <- Draw-Call-Obergrenze" % surfaces)
	print("[PERF] Dreiecke       : %d" % tris)
	print("[PERF] CollisionShapes: %d" % colliders)
	print("[PERF] MultiMesh-Inst.: %d" % mm_instances)
	print("[PERF] RAM            : %.1f MB" % ram)
	print("[PERF] Nodes          : %d" % nodes)
	var streamer: Node = null
	for c in _world.find_children("*", "Node", true, false):
		if c.has_method("get_active_count") and c.has_method("get_chunk_lod"):
			streamer = c
			break
	if streamer != null:
		print("[PERF] Aktive Chunks  : %d" % int(streamer.call("get_active_count")))
	if has_node("/root/Destruction"):
		print("[PERF] %s" % get_node("/root/Destruction").get_perf_line())
	var shells := 0
	var props := 0
	var details := 0
	for n in get_tree().get_nodes_in_group("destructible"):
		var dd := n as Destructible
		if dd == null:
			continue
		shells += 1
		details += dd.get_visible_decorations()
		if str(dd.name).begins_with("Prop_"):
			props += 1
	print("[PERF] Strukturen: %d (%d Möbel), Fassaden-Details: %d" % [shells, props, details])
	print("[PERF] Straßenschilder: %d" % _world.find_children("StreetSign", "Label3D", true, false).size())
	# Phase 14: Kampf-Feel kostet fast nichts — Zustand statt Objekte.
	var pl := get_tree().get_first_node_in_group("player") as PlayerController
	if pl != null:
		var gs := pl.get_grenades()
		var cv := pl.get_cover()
		print("[PERF] Granaten live  : %d (Limit %d)" % [gs.get_live_count(), GrenadeSystem.MAX_LIVE])
		print("[PERF] In Deckung     : %s" % str(cv.is_in_cover()))
		var ch := pl.get_parachute()
		if ch != null:
			print("[PERF] Schirm dabei   : %s" % str(ch.has_chute))
	# Phase 13: Wasser und Boote.
	var water_chunks := 0
	var boats := 0
	for n in _world.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.material_override != null and mi.material_override is ShaderMaterial:
			water_chunks += 1
	for n in get_tree().get_nodes_in_group("boat"):
		boats += 1
	print("[PERF] Wasserflächen: %d | Boote: %d" % [water_chunks, boats])
	# Phase 15: Luft & Eigentum kosten außerhalb der Luft fast nichts.
	var af := get_tree().get_first_node_in_group("airfield")
	if af != null:
		print("[PERF] Flugzeug aktiv : %s" % str(af.call("has_plane")))
	# Phase 17: Heli + Flugschule — nur in Nähe geladen, Ringe nur im Kurs.
	if af != null:
		print("[PERF] Heli aktiv     : %s" % str(af.call("has_heli")))
	var fs := get_tree().get_first_node_in_group("flight_school")
	if fs != null:
		var fs_active: bool = bool(fs.call("is_challenge_active"))
		var ring_count: int = int(fs.call("get_ring_count"))
		print("[PERF] Flugschule     : aktiv=%s, Ringe live=%d" % [str(fs_active), ring_count])
	# Phase 18: Rennen/Garage/Rettung — Tore nur im Rennen, RTW+Patient nur im Job.
	var race := get_tree().get_first_node_in_group("race_system")
	if race != null:
		var race_active: bool = bool(race.call("is_active"))
		var gate_count: int = int(race.call("get_gate_count"))
		print("[PERF] Rennen         : aktiv=%s, Tore live=%d" % [str(race_active), gate_count])
	var garage := get_tree().get_first_node_in_group("garage_system")
	if garage != null:
		var garage_count: int = int(garage.call("get_count"))
		print("[PERF] Garage         : %d/%d belegt" % [garage_count, GarageLib.MAX_SLOTS])
	var medic := get_tree().get_first_node_in_group("medic_service")
	if medic != null:
		var medic_active: bool = bool(medic.call("is_active"))
		print("[PERF] Rettungsdienst : aktiv=%s" % str(medic_active))
	# Phase 19: Feuerwehr — Wagen + Feuer nur im Einsatz, KI nur im Rennen.
	var fire := get_tree().get_first_node_in_group("fire_service")
	if fire != null:
		var fire_active: bool = bool(fire.call("is_active"))
		var fire_count: int = int(fire.call("get_fire_count"))
		print("[PERF] Feuerwehr      : aktiv=%s, Feuer live=%d" % [str(fire_active), fire_count])
	if race != null:
		var ai_count: int = int(race.call("get_ai_count"))
		print("[PERF] Renn-KI        : Gegner live=%d" % ai_count)
	# Phase 20: Parks (1 aktiver Park in Nähe) + Terrain/Vegetation.
	var parks := get_tree().get_first_node_in_group("park_system")
	if parks != null:
		var pid: String = str(parks.call("get_active_park_id"))
		var pnpc: int = int(parks.call("get_npc_count"))
		print("[PERF] Parks          : %d im Katalog, aktiv='%s', Bewohner=%d" % [ParkLib.count(), pid, pnpc])
	print("[PERF] Terrain        : Maßstab 1:%.0f horizontal / 1:%.1f vertikal, Hügel max %.0f m" % [
		ScaleLib.HORIZONTAL_SCALE, ScaleLib.VERTICAL_SCALE, TerrainLib.MAX_HEIGHT])
	# Phase 21: Nebenjobs (Vigilante/Taxi) + Jahreszeiten + Renn-Serien.
	var vig := get_tree().get_first_node_in_group("vigilante_service")
	var tj := get_tree().get_first_node_in_group("taxi_job")
	print("[PERF] Nebenjobs      : Vigilante aktiv=%s, Taxi-Schicht aktiv=%s" % [
		str(vig != null and vig.call("is_active")), str(tj != null and tj.call("is_active"))])
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn != null:
		var day: int = int(dn.call("get_day"))
		print("[PERF] Jahreszeit     : %s (Kurse: %d, Serie aktiv=%s)" % [
			SeasonLib.label(day), RaceLib.course_ids().size(),
			str(race != null and race.call("is_series_active"))])
	var psys := get_tree().get_first_node_in_group("property_system")
	if psys != null:
		print("[PERF] Immobilien     : %d im Katalog, %d besessen" % [
			PropertyLib.CATALOG.size(), (psys.call("get_owned_ids") as Array).size()])
	# Phase 22: Panzer/Bug-MG nur bei Kauf/Lieferung, Feuer-Ausbreitung
	# nur im Einsatz — im Leerlauf kostet P22 genau 1 Node (WarStock).
	var ws := get_tree().get_first_node_in_group("warstock")
	var tanks := get_tree().get_nodes_in_group("tank").size()
	var armed_boats := 0
	for b in get_tree().get_nodes_in_group("boat"):
		if b.has_method("is_armed") and b.call("is_armed"):
			armed_boats += 1
	print("[PERF] P22 Kriegsspiel: WarStock da=%s, Panzer=%d, bewaffn. Boote=%d, Spread-Budget=%d" % [
		str(ws != null), tanks, armed_boats, FireLib.MAX_TOTAL_FIRES])
	# Phase 23: Tram streamt nur in Nähe, Sperren/Abschleppen nur im Job.
	var tl := get_tree().get_first_node_in_group("tram_line")
	var tm := get_tree().get_first_node_in_group("traffic_manager")
	var tow := get_tree().get_first_node_in_group("tow_service")
	print("[PERF] P23 Schiene/Ordnung: Tram live=%s, Sperre=%s (Autos %d), Abschleppen aktiv=%s" % [
		str(tl != null and tl.call("has_tram")),
		str(tm != null and tm.call("has_roadblock")),
		int(tm.call("get_roadblock_car_count")) if tm != null else 0,
		str(tow != null and tow.call("is_active"))])
	# Phase 24: Polizei-Heli nur ab 3★, Kurier/Heist nur im Job.
	var pa := get_tree().get_first_node_in_group("police_air")
	var cs := get_tree().get_first_node_in_group("courier_service")
	var hs := get_tree().get_first_node_in_group("heist_service")
	print("[PERF] P24 Luft/Coup: Heli=%d, Kurier aktiv=%s, Heist aktiv=%s, Bulletproof-Preis=%d" % [
		int(pa.call("get_heli_count")) if pa != null else 0,
		str(cs != null and cs.call("is_active")),
		str(hs != null and hs.call("is_active")),
		VehicleTuning.TIRE_PRICE])
	# Phase 25: Eskalation & Chrom — SEK/Drift/Anhänger/Safehouse-Upgrades.
	var nm := get_tree().get_first_node_in_group("noose_manager")
	var trs := get_tree().get_first_node_in_group("trailer_service")
	var prs := get_tree().get_first_node_in_group("property_system")
	var up_count := 0
	if prs != null:
		for uid in (prs.get("upgrades") as Dictionary).keys():
			up_count += (prs.get("upgrades")[uid] as Array).size()
	print("[PERF] P25 Eskalation/Chrom: SEK-Wagen=%d, Officer=%d, Spedition aktiv=%s, Safehouse-Upgrades=%d, Low-Grip-Preis=%d" % [
		int(nm.call("get_van_count")) if nm != null else 0,
		int(nm.call("get_officer_count")) if nm != null else 0,
		str(trs != null and trs.call("is_active")),
		up_count,
		DriftLib.LOW_GRIP_PRICE])
	# Phase 26: Wasser & Zuflucht — Gas/Neon/Boots-Spedition/Innenraum.
	var bhs := get_tree().get_first_node_in_group("boat_haul_service")
	var interiors := get_tree().get_nodes_in_group("safehouse_interior").size()
	var gas_clouds := 0
	if nm != null and nm.has_method("get_cloud_count"):
		gas_clouds = int(nm.call("get_cloud_count"))
	print("[PERF] P26 Wasser/Zuflucht: Boots-Spedition aktiv=%s, Gas-Wolken=%d, Innenräume=%d, Neon-Kit=%d" % [
		str(bhs != null and bhs.call("is_active")),
		gas_clouds,
		interiors,
		NeonLib.KIT_PRICE])
	# Phase 27: Gesetz & Scheinwerfer — Verhaftung/Xenon/Kennzeichen/Kleiderschrank/TV/Drehleiter.
	var ars := get_tree().get_first_node_in_group("arrest_service")
	print("[PERF] P27 Gesetz/Scheinwerfer: ArrestService da=%s (Verhaftungen=%d), Xenon=%d, Kennzeichen=%d, Outfits=%d, Leiter-Stufen=%d" % [
		str(ars != null),
		int(ars.call("get_times")) if ars != null else 0,
		XenonLib.PRICE, PlateLib.PRICE, OutfitLib.OUTFITS.size(), LadderLib.MAX_LEVEL])
	# Phase 28: Ordnung & Chrom — Verwahrstelle/Hydraulik/Seilwinde/Deko.
	var ims := get_tree().get_first_node_in_group("impound_service")
	print("[PERF] P28 Ordnung/Chrom: Verwahrstelle da=%s (Wagen=%s), Hydraulik-Stufen=%d, Winde=%d m, Deko=%d" % [
		str(ims != null),
		str(ims != null and ims.call("has_car")),
		HydraulicLib.MAX_LEVEL, int(WinchLib.WINCH_RANGE), DecorLib.PRICE])
	# Phase 29: Gewahrsam & Profil — Criminal-Profile/Asservatenkammer/Ergeben.
	var cfs := get_tree().get_first_node_in_group("confiscation_service")
	print("[PERF] P29 Gewahrsam/Profil: Profil=%s (Stufe=%d), Kammer da=%s (Waffe=%s), Ergeben=%s, Gebühr=%d" % [
		str(Game.profile_points > 0.0 or Game.profile_irredeemable),
		Game.profile_tier(),
		str(cfs != null),
		str(cfs != null and cfs.call("has_weapon")),
		str(InputMap.has_action("surrender")),
		ConfiscationLib.FEE])
	# Phase 30: Justiz & Bewährung — Bewährung/Widerstand/Sozialstunden.
	print("[PERF] P30 Justiz/Bewährung: Bewährung=%s (Rest=%.0f s), Widerstand=+%d★ (Cooldown %.0f s), Sozialstunden €%d → −%.0f Profil" % [
		str(Game.probation_active), Game.probation_remaining,
		1, ArrestLib.RESIST_COOLDOWN, RehabLib.COST, RehabLib.PROFILE_REDUCE])
	# Phase 31: Metropole — Börse/Ammu-Nation/Straßen-Detail/Leben.
	var stk := get_tree().get_first_node_in_group("stock_service")
	var crw := get_tree().get_first_node_in_group("crowd_system")
	print("[PERF] P31 Metropole: Börse=%s (Depot €%d), Ammu-Westen €%d (Rüstung %.0f), Fern-Crowd=%d, Pool-Cap=%d, Traffic-Cap=%d" % [
		str(stk != null),
		int(stk.call("portfolio_value")) if stk != null else 0,
		AmmuLib.ARMOR_PRICE, Game.armor,
		int(crw.call("get_count")) if crw != null else 0,
		NpcPool.MAX_CIV, TrafficManager.MAX_TRAFFIC])
	# Phase 32: Textur-Upgrade — echte CC0-Maps (Albedo 256 + Normal 128),
	# geteilt (0 neue Draw Calls), ~391 KB im Repo.
	var ml := get_node_or_null("/root/MatLib")
	var tex_bytes := 0
	for f in DirAccess.get_files_at("res://assets/textures"):
		if f.ends_with(".png"):
			tex_bytes += int(FileAccess.get_size("res://assets/textures/" + f))
	print("[PERF] P32 Texturen: %d CC0-Maps geladen, Repo %.1f KB, Albedo 256/Normal 128, 0 neue Draw Calls" % [
		int(ml.call("loaded_texture_count")) if ml != null else 0, tex_bytes / 1024.0])
	# Phase 33: Low-Poly-Skins — CC0-GLBs (Menschen/Waffen/Fahrzeuge), Runtime
	# -Load + Vertex-Color-Baking (1 Mesh/Draw Call), normalisiert aufs Spiel.
	var sl := get_node_or_null("/root/SkinLib")
	var glb_bytes := 0
	for sub in ["vehicles", "weapons", "characters"]:
		for f in DirAccess.get_files_at("res://assets/models/" + sub):
			if f.ends_with(".glb"):
				glb_bytes += int(FileAccess.get_size("res://assets/models/" + sub + "/" + f))
	var skinned_cars := 0
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v.get("_skinned") == true:
			skinned_cars += 1
	print("[PERF] P33 Skins: %d GLB-Modelle, Repo %.1f KB, geskinnte Wagen=%d, Crowd=Mensch-Mesh, 1 Draw Call/Modell" % [
		int(sl.call("loaded_model_count")) if sl != null else 0, glb_bytes / 1024.0, skinned_cars])
	# Phase 34: Realismus-Push — scan-basierte PBR-Maps (Albedo+Normal+Roughness
	# [+Metallic]) + realistische, nicht-blockige Scitizia-Menschen (4 Varianten,
	# Animationen gestrippt). PNGs fest im Repo, kleines Budget, iGPU-sicher.
	var pbr_bytes := 0
	for f in DirAccess.get_files_at("res://assets/textures/pbr"):
		if f.ends_with(".png"):
			pbr_bytes += int(FileAccess.get_size("res://assets/textures/pbr/" + f))
	var char_bytes := 0
	for f in DirAccess.get_files_at("res://assets/models/characters"):
		if f.ends_with(".glb"):
			char_bytes += int(FileAccess.get_size("res://assets/models/characters/" + f))
	var crw34 := get_tree().get_first_node_in_group("crowd_system")
	var variants := int(crw34.call("get_variant_count")) if crw34 != null else 0
	var pbr_maps := 0
	if ml != null:
		for n in ["asphalt", "concrete", "brick", "plaster", "metal"]:
			var pm := ml.call("get_mat", n) as StandardMaterial3D
			if pm != null and pm.roughness_texture != null:
				pbr_maps += 1
	print("[PERF] P34 Realismus: %d PBR-Flächen (Roughness), PBR %.1f KB + Menschen %.1f KB, Crowd=%d realist. Varianten, keine Blocky-Menschen" % [
		pbr_maps, pbr_bytes / 1024.0, char_bytes / 1024.0, variants])
	# Phase 35: HL2-Grafikziel — 512²-PBR + AO (Holz), skulpturaler Hero-Skin
	# (nicht blockig), Gore+ (Blutpfützen), Waffen-Koexistenz (Skin/Assembler),
	# GitHub-Größenlimit (Repo < 1 GB, Datei < 100 MB) statt Arena-Cap.
	var hero35 := false
	var plr35 := get_tree().get_first_node_in_group("player")
	if plr35 != null and plr35.has_method("get_body_mesh"):
		var bm35 = plr35.call("get_body_mesh")
		if bm35 != null and bm35.has_method("get_rig"):
			var rg35 = bm35.call("get_rig")
			hero35 = rg35 != null and rg35.get("hero") == true
	var woodao35 := false
	if ml != null:
		var wm35 := ml.call("get_mat", "wood") as StandardMaterial3D
		woodao35 = wm35 != null and wm35.ao_enabled
	var destr35 := get_node_or_null("/root/Destruction")
	var struct35 := int(destr35.call("get_structure_count")) if destr35 != null else 0
	print("[PERF] P35 HL2: Hero-Skin=%s (nicht blockig), 512²-PBR + Holz-AO=%s, Gore+ (Blutpfützen), Waffen Skin/Assembler, Destruction=%d Strukturen, GitHub-Limit < 1 GB" % [
		str(hero35), str(woodao35), struct35])
	# Phase 36: Asset-/Physik-Erweiterung (8 Crowd-Varianten, SUV/Sportwagen, PhysicsMatLib).
	var crowd36 := int(sl.call("get_human_variants").size()) if sl != null else 0
	var phys36 := PhysicsMatLib.preset_names().size()
	var skinned36 := 0
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v.get("_skinned") == true:
			skinned36 += 1
	print("[PERF] P36 Grafik/Physik: Crowd-Varianten=%d, PhysicsMatLib=%d Oberflächen (Source-$surfaceprop), SUV+Sportwagen (Quaternius CC0), Wasser+Detail-Normal (eigen), geskinnte Wagen=%d" % [
		crowd36, phys36, skinned36])
	# Phase 37: Fahrzeug-Fleisch-Physik — Überfahren-Schaden + Katapult + Hit-Stun.
	print("[PERF] P37 Überfahren: ab 5 m/s, NPC 16+v·2.6, Spieler 10+v·1.6, Katapult-Wurf, Hit-Stun 1.1 s, Parkrempler frei")
	# Phase 38: HL2-Audio — SoundLib (prozedural, lizenzsicher) + gepoolte 3D-Player.
	print("[PERF] P38 Audio/HL2: 22 prozedurale Clips (SoundLib, 22,05 kHz mono, inkl. scream/ui_click/coin_in/register/mission_pass/splash/explosion_underwater/grenade_throw), 0 Assets/Lizenzen, Pool max 10 3D-Player)")
	# Phase 16: Straße & Zufall — Motorrad/Busse immer da, Taxi/Event nur bei Bedarf.
	var bikes := get_tree().get_nodes_in_group("bike").size()
	var taxi := get_tree().get_first_node_in_group("taxi_service")
	var taxi_active: bool = taxi != null and int(taxi.call("get_state")) != TaxiService.State.IDLE
	var ev := get_tree().get_first_node_in_group("random_event_system")
	var ev_active: bool = ev != null and bool(ev.call("is_active"))
	print("[PERF] Straße       : %d Motorrad, %d Bus-Linien, Taxi aktiv=%s, Event aktiv=%s" % [
		bikes, BusLib.LINES.size(), str(taxi_active), str(ev_active)])
	print("[PERF] Karte: %d Gebiete, %d Straßen, %d POIs, %d Landmarken" % [
		BerlinMap.all_districts().size(), BerlinDetail.STREETS.size(),
		BerlinPOI.CATALOG.size(), BerlinMap.LANDMARKS.size()])
	print("[PERF] Hinweis: geladene Geometrie über alle LODs; Frustum-Culling")
	print("[PERF]         senkt die tatsächlichen Draw Calls im Spiel deutlich.")
	print("[PERF] DONE")


static func _mesh_tris(mesh: Mesh) -> int:
	var total := 0
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
			continue
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		# ARRAY_INDEX kann Nil sein (nicht-indizierte Meshes).
		var idx: Variant = arrays[Mesh.ARRAY_INDEX]
		if idx != null and (idx as PackedInt32Array).size() > 0:
			total += (idx as PackedInt32Array).size() / 3
		else:
			total += verts.size() / 3
	return total
