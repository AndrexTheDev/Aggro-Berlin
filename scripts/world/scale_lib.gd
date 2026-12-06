class_name ScaleLib
extends RefCounted
## ============================================================
## ScaleLib — EINE Maßstabs-Wahrheit (Phase 20)
## ------------------------------------------------------------
## Die Karte ist ein komprimiertes Berlin (GTA-Konvention: Distanzen
## komprimiert, Höhen maßstäblich, Figuren/Fahrzeuge lebensgroß 1:1).
## EIN dokumentierter Faktor für alles:
##   HORIZONTAL_SCALE = 4.0  → 1 Spiel-m = 4 reale m (Flächen 1/16)
##   VERTICAL_SCALE   = 2.6  → Höhe = real / 2,6 (Fernsehturm 368→141,5)
## Reine Statik für headless Tests. Quellen: Wikipedia „Geography of
## Berlin"/„Liste der höchsten Bauwerke", berlin.de, tip-berlin.de.
## ============================================================

const HORIZONTAL_SCALE := 4.0
const VERTICAL_SCALE := 2.6
## Berlin-Datum (üNN) — der flache Kern liegt auf Spiel-Höhe 0.
const BERLIN_DATUM := 34.0


## Reale Distanz (m) → Spiel-Distanz (m).
static func to_game_distance(real_m: float) -> float:
	return real_m / HORIZONTAL_SCALE


## Reale Fläche (ha) → Spiel-Fläche (m²). 1 ha = 10000 m², Fläche 1/16.
static func real_ha_to_game_m2(ha: float) -> float:
	return ha * 10000.0 / (HORIZONTAL_SCALE * HORIZONTAL_SCALE)


## Spiel-Fläche (m²) → reale Fläche (ha).
static func game_m2_to_real_ha(m2: float) -> float:
	return m2 * HORIZONTAL_SCALE * HORIZONTAL_SCALE / 10000.0


## Reale Höhe (m) → Spiel-Höhe (m).
static func to_game_height(real_m: float) -> float:
	return real_m / VERTICAL_SCALE


## Reale Erhebung (üNN) → Spiel-Höhe über Datum (0 im Kern).
static func elevation_to_game(ue_nn: float) -> float:
	return maxf(0.0, (ue_nn - BERLIN_DATUM) / VERTICAL_SCALE)


## Seitenlänge eines quadratischen Parks aus realer Hektar-Fläche.
static func park_side_from_ha(ha: float) -> float:
	return sqrt(real_ha_to_game_m2(ha))


## Reale Höhen der Wahrzeichen (m) — Quelle Wikipedia/tip-berlin.
## Reihenfolge = BerlinMap.LM-Enum.
static var REAL_HEIGHTS := {
	0: 368.0,   # FERNSEHTURM
	1: 26.0,    # BRANDENBURGER_TOR (Quadriga)
	2: 47.0,    # REICHSTAG (Kuppel)
	3: 114.0,   # DOM
	4: 67.0,    # SIEGESSAEULE
	5: 146.8,   # FUNKTURM
	6: 74.0,    # RATHAUS (Turm)
	7: 43.0,    # OBERBAUMBRUECKE (Türme)
	8: 5.0,     # CHECKPOINT (Häuschen)
	9: 30.0,    # OLYMPIASTADION
	10: 3.6,    # EASTSIDE_GALLERY (Mauer)
	11: 103.0,  # POTSDAMER_PLATZ (Kollhoff-Tower)
	12: 18.0,   # TEMPELHOFER_FELD (Terminal, flach)
	13: 30.0,   # SCHLOSS_CHARLOTTENBURG
	14: 46.0,   # BIERPINSEL
}


## Soll-Höhe einer Landmarke im Spiel (real / VERTICAL_SCALE).
static func landmark_height(lm_type: int) -> float:
	return to_game_height(float(REAL_HEIGHTS.get(lm_type, 30.0)))


## Y-Skalierungsfaktor Ist→Soll für Meshes/Silhouetten. Kleine Strukturen
## (<8 m Ist) bleiben 1:1. Wird auf LOD0-Meshes und LOD1-Silhouetten angewandt.
static func landmark_scale_ratio(lm_type: int) -> float:
	var ist := float(_IST_HEIGHTS.get(lm_type, 0.0))
	if ist < 8.0:
		return 1.0
	return landmark_height(lm_type) / ist


## Audit: reale Höhe, Soll-Spiel-Höhe, Ist-Spiel-Höhe je Landmarke.
## Ist-Werte = die ursprünglichen Collider-Höhen vor Phase 20.
static var _IST_HEIGHTS := {
	0: 140.0, 1: 24.0, 2: 26.0, 3: 32.0, 4: 50.0, 5: 100.0, 6: 24.0,
	7: 32.0, 8: 5.0, 9: 26.0, 10: 4.0, 11: 60.0, 12: 18.0, 13: 24.0, 14: 46.0,
}


static func landmark_audit() -> Array:
	var out: Array = []
	for t in REAL_HEIGHTS.keys():
		out.append({
			"type": int(t),
			"real": float(REAL_HEIGHTS[t]),
			"soll": landmark_height(int(t)),
			"ist": float(_IST_HEIGHTS.get(t, 0.0)),
		})
	return out


## Reale Erhebungen Berlins (üNN) für das Terrain. Quelle berlin.de/Wikipedia.
static var ELEVATIONS := {
	"kreuzberg": 66.0,        # Viktoriapark, höchste natürliche Erhebung im Zentrum
	"teufelsberg": 120.1,     # Grunewald, Trümmerberg (2013 neu vermessen)
	"mueggelberg": 115.4,     # Köpenick, höchste natürliche Erhebung
	"ahrensfelder": 114.5,    # Marzahn/Hellersdorf, Trümmerberg
	"mont_klamott": 60.0,     # Volkspark Friedrichshain, Trümmerberg
	"drachenberg": 99.0,      # Grunewald, kleine Schwester des Teufelsbergs
}
