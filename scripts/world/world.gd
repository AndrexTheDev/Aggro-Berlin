extends Node3D
## ============================================================
## World — Open-World-Wurzel (Phase 4): Safehouse + Chunk-Streamer.
## ------------------------------------------------------------
## PERFORMANCE:
##  * Safehouse liefert die EINE Sonne + das Environment (kein Doppel-Licht).
##  * Nur Kamera-Reichweite + Nebel-Dichte werden für die Open World
##    angepasst (Fog-Horizont verdeckt die 600-m-Streaming-Grenze).
##  * Der Streamer übernimmt die gesamte restliche Welt prozedural.
## ============================================================


func _ready() -> void:
	# Host-only co-op avatar roster; offline/single-player remains a no-op.
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	var coop_roster := CoopPlayerRoster.new()
	coop_roster.name = "CoopPlayerRoster"
	coop_roster.setup(CoopSession, self, player)
	add_child(coop_roster)
	# Kamera-Reichweite für Open World (Streaming bis ~600 m + Fog).
	if player != null and player.get_camera() != null:
		player.get_camera().far = 700.0
	# Nebel leichter als im Safehouse, damit die Ferne sichtbar bleibt,
	# aber die Streaming-Grenze im Fog-Horizont verschwindet.
	for we in find_children("*", "WorldEnvironment", true, false):
		we.add_to_group(GraphicsSettings.GROUP_ENV)  # Phase 78
		var env: Environment = (we as WorldEnvironment).environment
		if env != null:
			# Phase 35 (HL2-Look): etwas mehr Distanz-Haze + aerial perspective
			# für atmosphärische Tiefe (Streaming-Grenze bleibt im Fog verborgen).
			env.fog_enabled = true
			env.fog_density = 0.0042
			env.fog_aerial_perspective = 0.6
	# Schatten-Distanz der Sonne für Open World erhöhen (weiterhin 2 Cascades, 2048²).
	for sun in find_children("*", "DirectionalLight3D", true, false):
		sun.add_to_group(GraphicsSettings.GROUP_LIGHT)  # Phase 78
		(sun as DirectionalLight3D).directional_shadow_max_distance = 120.0
	# Phase 5: gepoolte NPCs + Raycast-Wheel-Fahrzeuge in der Welt.
	var pool := NpcPool.new()
	pool.name = "NpcPool"
	add_child(pool)
	var kiez_ids := ["kiez_wagen_1", "kiez_wagen_2"]
	var kiez_idx := 0
	for vp in [Vector3(9, 0.6, 9), Vector3(-7, 0.6, 13)]:
		var v := SandboxVehicle.new()
		v.position = vp
		# Phase 11: feste ID -> Tuning-Upgrades überleben Save/Load.
		v.vehicle_id = kiez_ids[kiez_idx]
		v.set_meta("validation_category", "vehicle")
		kiez_idx += 1
		add_child(v)
	# Phase 36: SUV + Sportwagen (CC0-Quaternius-Skins) — Berliner Straßenleben.
	var suv := SandboxVehicle.new()
	suv.position = Vector3(12, 0.6, 11)
	suv.vehicle_id = "kiez_suv"
	suv.set_meta("validation_category", "vehicle")
	add_child(suv)
	var sport := SandboxVehicle.new()
	sport.position = Vector3(-12, 0.6, 7)
	sport.vehicle_id = "kiez_sport"
	sport.set_meta("validation_category", "vehicle")
	add_child(sport)
	# Phase 16: Motorrad im Kiez (Kurvenneigung + Wheelie).
	var bike := SandboxBike.new()
	bike.position = Vector3(5, 0.6, 15)
	bike.vehicle_id = "kiez_bike"
	bike.set_meta("validation_category", "vehicle_2wheeler")
	add_child(bike)
	# Phase 6: Verkehr + Polizei-Eskalation (Verfolgung/Straßensperren).
	var traffic := TrafficManager.new()
	traffic.name = "TrafficManager"
	add_child(traffic)
	# Phase 9: Begehbare Berliner Orte (Späti/Döner/Bahnhof/BER …) mit Leben.
	var pois := POIManager.new()
	pois.name = "POIManager"
	add_child(pois)
	# Phase 89: Story-Kontakte als sichtbare, raycast-interagierbare Welt-NPCs.
	var world_story := WorldStorySystem.new()
	world_story.name = "WorldStorySystem"
	add_child(world_story)
	# Phase 10: Tag/Nacht + Himmel, benutzbare Bahnen, Gang, Waffenrad.
	var day_night := DayNight.new()
	day_night.name = "DayNight"
	add_child(day_night)
	# Phase 93: deterministic weather state and bounded, quality-scaled precipitation.
	var weather := WeatherSystem.new()
	weather.name = "WeatherSystem"
	add_child(weather)
	# Phase 69: Rausch & Kater — Kurven (1 Hz), Toleranz, Kamera-/Farb-FX.
	var intox := IntoxSystem.new()
	intox.name = "IntoxSystem"
	add_child(intox)
	var transit := TransitSystem.new()
	transit.name = "TransitSystem"
	add_child(transit)
	var gang := GangSystem.new()
	gang.name = "GangSystem"
	add_child(gang)
	# Phase 13: Spree befahrbar — Bootsverleih + Ausflugsschiffe.
	var boats := BoatService.new()
	boats.name = "BoatService"
	add_child(boats)
	var ferries := FerryTraffic.new()
	ferries.name = "FerryTraffic"
	add_child(ferries)
	var wheel := WeaponWheel.new()
	wheel.name = "WeaponWheel"
	add_child(wheel)
	# Phase 98: Controller-Utility-Radial — bestätigt Aktionen erst nach Auswahl.
	var utility_wheel := UtilityWheel.new()
	utility_wheel.name = "UtilityWheel"
	add_child(utility_wheel)
	# Phase 15: Luft & Eigentum — Flugplatz mit Flugzeug, Immobilien.
	var airfield := Airfield.new()
	airfield.name = "Airfield"
	add_child(airfield)
	var props := PropertySystem.new()
	props.name = "PropertySystem"
	add_child(props)
	# Phase 74: Fahndung & Abtauchen — Sichtlinie, letzte bekannte Position,
	# Täterbeschreibung + Verdacht (4 Hz, ≤ 5 Raycasts je Tick).
	var heat := HeatService.new()
	heat.name = "HeatService"
	add_child(heat)
	# Phase 16: Straße & Zufall — BVG-Busse, Taxi, Zufalls-Events.
	var buses := TransitBus.new()
	buses.name = "TransitBus"
	add_child(buses)
	var taxi := TaxiService.new()
	taxi.name = "TaxiService"
	add_child(taxi)
	var events := RandomEventSystem.new()
	events.name = "RandomEventSystem"
	add_child(events)
	# Phase 76: Kiez-Konflikt — wöchentliches Ereignis (1 Hz, 2 + 2 NPCs).
	var conflict := KiezConflictSystem.new()
	conflict.name = "KiezConflictSystem"
	add_child(conflict)
	# Phase 17: Hubschrauber & Luftmissionen — Flugschule am Tempelhofer Feld.
	var flight_school := FlightSchool.new()
	flight_school.name = "FlightSchool"
	add_child(flight_school)
	# Phase 18: Rennen, Garagen & Rettungsdienst.
	var race := RaceSystem.new()
	race.name = "RaceSystem"
	add_child(race)
	var garage := GarageSystem.new()
	garage.name = "GarageSystem"
	add_child(garage)
	var medic := MedicService.new()
	medic.name = "MedicService"
	add_child(medic)
	# Phase 19: Feuerwehr-Nebenjob (Wasserkanone, Stufen, Zeitlimit).
	var fire := FireService.new()
	fire.name = "FireService"
	add_child(fire)
	# Phase 20: Parks beleben + Kriminalität (12 größte Parks + Görli).
	var parks := ParkSystem.new()
	parks.name = "ParkSystem"
	add_child(parks)
	# Phase 21: Nebenjobs — Vigilante (Polizei) + Taxi-Schicht (Fahrer).
	# Renn-Serien + Jahreszeiten laufen in RaceSystem/DayNight/SeasonLib.
	var vigilante := VigilanteService.new()
	vigilante.name = "VigilanteService"
	add_child(vigilante)
	var taxi_job := TaxiJob.new()
	taxi_job.name = "TaxiJob"
	add_child(taxi_job)
	# Phase 22: Kiez-Warstock (Panzer + bewaffnetes Boot, Kauf/Lieferung).
	var warstock := WarStock.new()
	warstock.name = "WarStock"
	add_child(warstock)
	# Phase 23: Schiene & Ordnung — BVG-Tram M10 + Abschleppdienst.
	# (Polizei-Straßensperren/Nagelstreifen laufen im TrafficManager.)
	var tram_line := TramLine.new()
	tram_line.name = "TramLine"
	add_child(tram_line)
	var tow := TowService.new()
	tow.name = "TowService"
	add_child(tow)
	# Phase 24: Luft & Coup — Polizei-Heli (ab 3★), Kurier-Job, Endgame-Heist.
	var police_air := PoliceAir.new()
	police_air.name = "PoliceAir"
	add_child(police_air)
	var courier := CourierService.new()
	courier.name = "CourierService"
	add_child(courier)
	var heist := HeistService.new()
	heist.name = "HeistService"
	add_child(heist)
	# Phase 25: Eskalation & Chrom — SEK ab 4★, Kiez-Spedition (Anhänger).
	# (Low-Grip/Reifenrauch laufen in SandboxVehicle/Tuning, Safehouse-
	# Upgrades im PropertySystem.)
	var noose := NooseManager.new()
	noose.name = "NooseManager"
	add_child(noose)
	var trailer := TrailerService.new()
	trailer.name = "TrailerService"
	add_child(trailer)
	# Phase 26: Wasser & Zuflucht — Boots-Spedition. (Tränengas läuft im
	# NooseManager, Neon/Felgen in SandboxVehicle/Tuning, Safehouse-
	# Innenräume im PropertySystem.)
	var boat_haul := BoatHaulService.new()
	boat_haul.name = "BoatHaulService"
	add_child(boat_haul)
	# Phase 27: Verhaftung/Busted (tickt nur bei Wanted ≥1).
	var arrest := ArrestService.new()
	arrest.name = "ArrestService"
	add_child(arrest)
	# Phase 28: Verwahrstelle (eingezogene Wagen, €250 / Klauen = 2★).
	var impound := ImpoundService.new()
	impound.name = "ImpoundService"
	add_child(impound)
	# Phase 29: Gewahrsam & Profil — Asservatenkammer + Criminal-Profile.
	var confiscation := ConfiscationService.new()
	confiscation.name = "ConfiscationService"
	add_child(confiscation)
	var profile_sys := ProfileSystem.new()
	profile_sys.name = "ProfileSystem"
	add_child(profile_sys)
	# Phase 72: Beute & Hehlerei — 6 Abgabeorte, Kurs/Sättigung, Aufpasser.
	var fence := FenceSystem.new()
	fence.name = "FenceSystem"
	add_child(fence)
	# Phase 73: Beute — Container in Innenräumen, Leichen, zerstörte Kisten.
	var loot := LootSystem.new()
	loot.name = "LootSystem"
	add_child(loot)
	# Phase 31: Metropole — Börse (LCN/BAWSAQ) + belebte Fern-Crowd.
	var stocks := StockService.new()
	stocks.name = "StockService"
	add_child(stocks)
	var crowd := CrowdSystem.new()
	crowd.name = "CrowdSystem"
	add_child(crowd)
	# Phase 11: Vollkarte/Telefon/Story/Tuning sind Autoloads (überall da).
	# Gespeicherte Fahrzeug-Upgrades auf die Kiez-Wagen anwenden.
	Game.apply_vehicle_upgrades()
	# Phase 7: Spielstand laden (Position/HP/Inventar/Wanted) — Berlin bleibt.
	if Game.load_game():
		Game.show_hint("Spielstand geladen — willkommen zurück in Berlin", 2.5)
	else:
		Game.show_hint(
			"Willkommen in Berlin — P: KiezFon (Murat anrufen) | N: Karte | F5 speichern", 4.5
		)

	# Phase 80: Benzin-/Alkoholspuren (legen, anzünden, löschen).
	var trails := TrailSystem.new()
	trails.name = "TrailSystem"
	add_child(trails)
	# Phase 78: Grafik-Einstellungen anwenden, sobald die Welt steht.
	Game.apply_graphics()
