class_name BerlinProps
extends RefCounted
## ============================================================
## BerlinProps — Prozedurale Berliner Straßenmöblierung (Phase 12)
## ------------------------------------------------------------
## Taxonomie aus OSM2World (MIT): bench, bollard, waste_basket,
## street_lamp, bus_stop, fence, vending_machine … — auf Berlin
## übersetzt: Litfaßsäule, BVG-Halt, Ampel, BSR-Tonne, Poller,
## Bauzaun, Parkscheinautomat, Kiosk, Hundekotbeutel-Spender.
## ------------------------------------------------------------
## Alles ist zerstörbar (Kiez-Mod) außer den massiven Kleinigkeiten
## Bank/Poller/Hydrant. Jede Möbelfigur = 1 gemergtes Mesh + wenige
## Box-Collider, Materialien aus MatLib geteilt.
## ------------------------------------------------------------
## PERFORMANCE: 1 Mesh pro Möbelstück (nicht pro Box!). Straßen-
## Chunks bekommen ein hartes Budget (BerlinDetail.prop_budget).
## ============================================================

## Budget-Schalter (perf_probe / schwache Hardware).
static var enabled: bool = true


## Baut ein Möbelstück als (meist) zerstörbare Struktur.
static func build(type: int, id: String) -> Node3D:
	var d := Destructible.new()
	var parts: Array[Dictionary] = []
	var mat := BerlinDetail.prop_material(type)
	match type:
		BerlinDetail.Prop.LITFASS:
			# Litfaßsäule: runder Körper (8 Segmente) auf Sockel.
			for i in 8:
				var a := float(i) / 8.0 * TAU
				parts.append({
					"center": Vector3(cos(a) * 0.62, 1.6, sin(a) * 0.62),
					"size": Vector3(0.55, 3.0, 0.28)})
			parts.append({"center": Vector3(0, 0.15, 0), "size": Vector3(1.7, 0.3, 1.7)})
			parts.append({"center": Vector3(0, 3.2, 0), "size": Vector3(1.7, 0.25, 1.7)})
		BerlinDetail.Prop.BVG_STOP:
			parts.append({"center": Vector3(0, 1.5, 0), "size": Vector3(0.14, 3.0, 0.14)})
			parts.append({"center": Vector3(0, 2.8, 0), "size": Vector3(0.9, 0.9, 0.12)})
			parts.append({"center": Vector3(0, 1.6, 0.05), "size": Vector3(0.5, 0.7, 0.08)})
		BerlinDetail.Prop.AMP:
			parts.append({"center": Vector3(0, 1.7, 0), "size": Vector3(0.16, 3.4, 0.16)})
			parts.append({"center": Vector3(0, 3.3, 0.18), "size": Vector3(0.36, 1.0, 0.34)})
			parts.append({"center": Vector3(0, 2.3, 0.16), "size": Vector3(0.28, 0.5, 0.28)})
		BerlinDetail.Prop.BENCH:
			parts.append({"center": Vector3(0, 0.45, 0), "size": Vector3(2.0, 0.12, 0.55)})
			parts.append({"center": Vector3(0, 0.75, 0.25), "size": Vector3(2.0, 0.6, 0.1)})
			parts.append({"center": Vector3(-0.85, 0.22, 0), "size": Vector3(0.12, 0.44, 0.5)})
			parts.append({"center": Vector3(0.85, 0.22, 0), "size": Vector3(0.12, 0.44, 0.5)})
		BerlinDetail.Prop.BIN:
			parts.append({"center": Vector3(0, 0.55, 0), "size": Vector3(0.62, 1.1, 0.62)})
			parts.append({"center": Vector3(0, 1.14, 0), "size": Vector3(0.7, 0.1, 0.7)})
			parts.append({"center": Vector3(0, 0.2, 0), "size": Vector3(0.16, 0.4, 0.16)})
		BerlinDetail.Prop.BOLLARD:
			parts.append({"center": Vector3(0, 0.45, 0), "size": Vector3(0.22, 0.9, 0.22)})
			parts.append({"center": Vector3(0, 0.92, 0), "size": Vector3(0.3, 0.1, 0.3)})
		BerlinDetail.Prop.BIKE_RACK:
			for i in 3:
				var x := -0.6 + float(i) * 0.6
				parts.append({"center": Vector3(x, 0.45, -0.25), "size": Vector3(0.08, 0.9, 0.08)})
				parts.append({"center": Vector3(x, 0.45, 0.25), "size": Vector3(0.08, 0.9, 0.08)})
				parts.append({"center": Vector3(x, 0.88, 0), "size": Vector3(0.08, 0.08, 0.58)})
		BerlinDetail.Prop.SITE_FENCE:
			# Bauzaun: 2 Pfosten + Gitterfeld (Berlin-Dauerbaustelle).
			parts.append({"center": Vector3(-1.0, 1.0, 0), "size": Vector3(0.1, 2.0, 0.1)})
			parts.append({"center": Vector3(1.0, 1.0, 0), "size": Vector3(0.1, 2.0, 0.1)})
			parts.append({"center": Vector3(0, 1.1, 0), "size": Vector3(2.0, 1.7, 0.06)})
			parts.append({"center": Vector3(-1.0, 0.06, 0), "size": Vector3(0.5, 0.12, 0.7)})
			parts.append({"center": Vector3(1.0, 0.06, 0), "size": Vector3(0.5, 0.12, 0.7)})
		BerlinDetail.Prop.TICKET_MACHINE:
			parts.append({"center": Vector3(0, 0.8, 0), "size": Vector3(0.6, 1.6, 0.4)})
			parts.append({"center": Vector3(0, 1.35, -0.22), "size": Vector3(0.42, 0.4, 0.08)})
		BerlinDetail.Prop.KIOSK:
			parts.append({"center": Vector3(0, 1.2, 0), "size": Vector3(2.4, 2.4, 1.8)})
			parts.append({"center": Vector3(0, 2.55, -0.2), "size": Vector3(2.8, 0.3, 2.2)})
			parts.append({"center": Vector3(0, 1.4, -0.95), "size": Vector3(1.6, 1.0, 0.1)})
		BerlinDetail.Prop.DOG_BAG:
			parts.append({"center": Vector3(0, 0.7, 0), "size": Vector3(0.1, 1.4, 0.1)})
			parts.append({"center": Vector3(0, 1.3, 0), "size": Vector3(0.34, 0.44, 0.24)})
		BerlinDetail.Prop.HYDRANT:
			parts.append({"center": Vector3(0, 0.6, 0), "size": Vector3(0.1, 1.2, 0.1)})
			parts.append({"center": Vector3(0, 1.15, 0), "size": Vector3(0.5, 0.5, 0.08)})
		_:
			parts.append({"center": Vector3(0, 0.5, 0), "size": Vector3(0.6, 1.0, 0.6)})
	d.setup_parts(parts, mat, id)
	d.name = "Prop_%s" % BerlinDetail.prop_name(type).replace(" ", "")
	if not BerlinDetail.prop_destructible(type):
		# Massive Kleinigkeiten bleiben stehen (Budget + Bodenhaftung).
		d.set_meta("indestructible", true)
	return d


## Kontext-Hinweis (falls später interaktiv).
static func hint(type: int) -> String:
	return BerlinDetail.prop_name(type)
