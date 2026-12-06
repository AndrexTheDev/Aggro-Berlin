class_name PhysicsMatLib
extends RefCounted
## ============================================================
## PhysicsMatLib — Geteilte PhysicsMaterial-Bibliothek (Phase 36)
## ------------------------------------------------------------
## Source-$surfaceprop-Parität (Valve Developer Community [1][2]):
## Source/HL2 (Havok) verdrahtete Reibung/Elastizität/Dichte an einen
## Materialnamen (Flesh, Metal, Wood, Concrete, Rubber, Glass,
## Plastic, Ice …) statt überall magische Zahlen zu streuen. Diese
## Bibliothek bildet dieselben Kategorien mit PhysicsMaterial ab.
## ------------------------------------------------------------
## Hinweis zur Kombination: Godot 4 bietet (anders als Godot 3/Bullet)
## KEINE konfigurierbare friction_combine_mode-Enum (siehe
## docs/PHASE22_RESEARCH.md, „Reibungs-Falle"). Der Jolt-Kontakt
## kombiniert die Oberflächen standardmäßig über die Material-Werte
## der beteiligten Körper; die Presets sind daher kalibriert gegen
## Bodenkontakt (Reifen/Haut/Holz gegen Welt) und als RELATIVE
## Skala zu lesen, nicht als absolute Konstanten.
## ------------------------------------------------------------
## iGPU/PERFORMANCE: PhysicsMaterial-Ressourcen werden EINMAL erzeugt
## und geteilt (Referenz-Zählung des Engine-Caches) — keine
## per-Body-Allokation, keine Simulationskosten, nur Kontakt-Konstanten.
## ============================================================

const PRESETS: Array[String] = [
        "asphalt", "concrete", "plaster", "brick", "wood", "metal", "glass",
        "plastic", "rubber", "grass", "dirt", "flesh", "ice", "default",
]

static var _cache: Dictionary = {}


## Geteiltes Material für einen Oberflächentyp. Unbekannter Name -> "default".
static func get_material(kind: String) -> PhysicsMaterial:
	var key := kind.to_lower()
	if _cache.has(key):
		return _cache[key]
	var m := PhysicsMaterial.new()
	match key:
		"asphalt":  m.friction = 0.92; m.bounce = 0.02
		"concrete": m.friction = 0.86; m.bounce = 0.03
		"plaster":  m.friction = 0.74; m.bounce = 0.04
		"brick":    m.friction = 0.78; m.bounce = 0.05
		"wood":     m.friction = 0.62; m.bounce = 0.09
		"metal":    m.friction = 0.38; m.bounce = 0.18
		"glass":    m.friction = 0.22; m.bounce = 0.28
		"plastic":  m.friction = 0.55; m.bounce = 0.22
		"rubber":   m.friction = 1.10; m.bounce = 0.55
		"grass":    m.friction = 0.80; m.bounce = 0.00
		"dirt":     m.friction = 0.75; m.bounce = 0.00
		"flesh":    m.friction = 0.95; m.bounce = 0.02
		"ice":      m.friction = 0.06; m.bounce = 0.05
		_:
			key = "default"
			m.friction = 0.70
			m.bounce = 0.05
	_cache[key] = m
	return m


## Alle vordefinierten Namen (für Tests/Werkzeuge).
static func preset_names() -> Array[String]:
	return PRESETS.duplicate()


## Reibung eines Presets (Kurzform für Assertions).
static func friction_of(kind: String) -> float:
	return get_material(kind).friction


## Sprungkraft eines Presets (Kurzform für Assertions).
static func bounce_of(kind: String) -> float:
	return get_material(kind).bounce
