class_name MissionCatalog
extends RefCounted
## ============================================================
## MissionCatalog — Auftragstypen und fester Auftragskatalog
## ------------------------------------------------------------
## Aus MissionSystem ausgelagert (2026-12-07, Audit „Monolith“): das Enum
## Type und die elf festen Auftraege an festen Berlin-Orten. Keine
## Abhaengigkeiten, kein Zufall — MissionSystem liest beides direkt.
## ============================================================


enum Type { DELIVERY, TARGET, SABOTAGE, ESCAPE }

## Feste Aufträge an festen Berlin-Orten (kein Zufalls-Generator).
static var CATALOG: Array[Dictionary] = [
	{
		"id": "delivery_oberbaum", "title": "Kiez-Lieferung", "type": Type.DELIVERY,
		"cash": 350,
		"district": "Friedrichshain", "pos": Vector3(430, 0, 210), "radius": 12.0,
		"reward": {"scrap_metal": 4, "electronics": 1},
		"desc": "Fahr mit einem Wagen zur Oberbaumbrücke.",
	},
	{
		"id": "delivery_berlin_route", "title": "Berliner Kurierfahrt", "type": Type.DELIVERY,
		"cash": 500,
		"district": "Mitte", "pos": Vector3(40, 0, -20), "radius": 12.0,
		"route": [Vector3(40, 0, -20), Vector3(90, 0, 60), Vector3(150, 0, 120)],
		"reward": {"scrap_metal": 3, "electronics": 2},
		"desc": "Fahr mit einem Wagen alle drei Halte in Mitte ab.",
	},
	{
		"id": "target_rathaus", "title": "Schulden eintreiben", "type": Type.TARGET,
		"cash": 500,
		"district": "Mitte", "pos": Vector3(90, 0, 60), "radius": 10.0,
		"reward": {"scrap_metal": 3, "gear": 2},
		"desc": "Schalte das Ziel am Roten Rathaus aus.",
	},
	{
		"id": "sabotage_schoeneweide", "title": "Brache sprengen", "type": Type.SABOTAGE,
		"cash": 650,
		"district": "Oberschöneweide", "pos": Vector3(980, 0, 700), "radius": 14.0,
		"reward": {"fuel_tank": 2, "barrel_scrap": 3},
		"desc": "Zerstöre drei Gasflaschen in der Industriebrache.",
	},
	{
		"id": "escape_safehouse", "title": "Aus dem Kiez fliehen", "type": Type.ESCAPE,
		"cash": 400,
		"district": "Kreuzberg", "pos": Vector3(0, 0, 0), "radius": 14.0,
		"reward": {"electronics": 2, "cell": 1},
		"desc": "Wanted abbauen und zurück zum Safehouse.",
	},
	{
		"id": "delivery_turm", "title": "Turm-Bote", "type": Type.DELIVERY,
		"cash": 300,
		"district": "Mitte", "pos": Vector3(40, 0, -20), "radius": 12.0,
		"reward": {"lens": 1, "spring": 2},
		"desc": "Fahr mit einem Wagen zum Fernsehturm.",
	},
	{
		"id": "target_checkpoint", "title": "Checkpoint säubern", "type": Type.TARGET,
		"cash": 550,
		"district": "Kreuzberg", "pos": Vector3(-40, 0, 360), "radius": 10.0,
		"reward": {"chain": 1, "scrap_metal": 4},
		"desc": "Schalte das Ziel am Checkpoint Charlie aus.",
	},
	# Phase 71: Fraktions-Aufträge — erscheinen erst ab min_rep bei der Fraktion.
	{
		"id": "links_flugblaetter", "title": "Flugblätter verteilen", "type": Type.DELIVERY,
		"cash": 300, "faction": "links", "min_rep": 20.0,
		"district": "Kreuzberg", "pos": Vector3(-40, 0, 360), "radius": 12.0,
		"reward": {"scrap_metal": 2, "electronics": 1},
		"desc": "Fahr mit einem Wagen zum Checkpoint Charlie und verteile die Flugblätter.",
	},
	{
		"id": "neo_kiezrunde", "title": "Kiez-Runde gehen", "type": Type.DELIVERY,
		"cash": 350, "faction": "neo", "min_rep": 20.0,
		"district": "Marzahn", "pos": Vector3(1056, 0, -224), "radius": 12.0,
		"reward": {"gear": 2, "scrap_metal": 3},
		"desc": "Fahr die Kiez-Runde in Marzahn ab.",
	},
	{
		"id": "klan_schutzgeld", "title": "Schutzgeld kassieren", "type": Type.TARGET,
		"cash": 600, "faction": "klan", "min_rep": 20.0,
		"district": "Neukölln", "pos": Vector3(288, 0, 800), "radius": 10.0,
		"reward": {"chain": 1, "cell": 1},
		"desc": "Treib die Schutzgeld-Schuld in Neukölln ein.",
	},
	{
		"id": "klan_spree", "title": "Ware über die Spree", "type": Type.DELIVERY,
		"cash": 900, "faction": "klan", "min_rep": 60.0,
		"district": "Oberschöneweide", "pos": Vector3(980, 0, 700), "radius": 14.0,
		"reward": {"electronics": 3, "cell": 2},
		"desc": "Bring die Ware zur Industriebrache an der Spree.",
	},
]
