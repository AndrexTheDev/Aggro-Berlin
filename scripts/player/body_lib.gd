class_name BodyLib
extends RefCounted
## ============================================================
## BodyLib — Körperzustand: Ausdauer, Verletzungen, Blutung (Phase 68)
## ------------------------------------------------------------
## Reine Daten + Mathe, keine Nodes — headless testbar.
## Verletzungen sind regionenweise Datensätze {region, kind, sev};
## alles, was der Spieler spürt (Tempo, Ziel-Sway, Nahkampf, Regen),
## leitet sich aus EINER Wahrheit ab: der Verletzungsliste.
## Die Schwimm-Ausdauer (Phase 13) bleibt unangetastet.
## ============================================================

const REGIONS: Array[String] = ["kopf", "torso", "arm_l", "arm_r", "bein_l", "bein_r"]
enum Kind { PRELLUNG, BLUTUNG }

const REGION_NAMES := {
	"kopf": "Kopf", "torso": "Rumpf",
	"arm_l": "linker Arm", "arm_r": "rechter Arm",
	"bein_l": "linkes Bein", "bein_r": "rechtes Bein",
}

# --- Verletzungen ---
const MAX_PER_REGION := 2
## Schaden, ab dem überhaupt eine Verletzung entsteht.
const INJURY_THRESHOLD := 12.0
## Schadensspanne bis Schwere 1,0 (12 → 72 Schaden).
const SEVERITY_SPAN := 60.0
const MAX_SEVERITY := 1.0
const HEAD_BRUISE_FACTOR := 1.3
## Natürliche Heilung: Schwere pro Sekunde (≈ 2 min real je 1,0).
const HEAL_PER_SEC := 0.008
const REST_FACTOR := 2.5          # stehend + Ausdauer > 50
const SAFEHOUSE_FACTOR := 4.0     # im eigenen Versteck
const HEAL_EPS := 0.02            # darunter gilt die Verletzung als geheilt
const LIMP_AT := 0.3              # Bein-Schwere, ab der das Gangbild hinkt

# --- Blutung ---
const BLEED_DPS := 1.2            # HP/s je Schwere 1,0
const BLEED_DPS_MAX := 2.0
## Blutung entzieht nie unter diese Grenze — kein Billig-Tod.
const BLEED_FLOOR := 10.0

# --- Natürliche HP-Regen (das Basisspiel hatte keine) ---
const HP_REGEN := 0.5             # HP/s
const HP_REGEN_CAP := 60.0        # mit Verletzungen
const HP_REGEN_STAMINA := 50.0

# --- Mittel ---
const PAINKILLER_TIME := 90.0
const RELIEF_MAX := 0.7           # stärkste Linderung: Verletzungs-Mali × 0,3
const BANDAGE_HEAL := 0.35

# --- Ausdauer (Land) ---
const STAMINA_MAX := 100.0
const COST_SPRINT := 9.0          # pro Sekunde
const COST_JUMP := 5.0
const COST_KICK := 7.0
const COST_MANTLE := 4.0
const REGEN_STAND := 16.0         # pro Sekunde
const REGEN_WALK := 11.0
const REGEN_DELAY := 0.8          # s Karenz nach Belastung
const EXHAUST_RECOVER := 30.0     # ab hier endet „erschöpft"
const EXHAUST_SPEED := 0.85
const EXHAUST_MELEE := 0.7
const EXHAUST_SWAY := 0.15

# --- Wirkung der Verletzungen ---
const MIN_SPEED_FACTOR := 0.70
const LEG_SPEED := 0.30           # je Bein-Schwere 1,0
const TORSO_SPEED := 0.05
const SPRINT_COST_LEG := 0.5      # Sprint-Kosten +50 % je Bein-Schwere 1,0
const SWAY_ARM := 0.25
const SWAY_HEAD := 0.30
const MELEE_ARM := 0.20
const TORSO_REGEN := 0.30
const BLEED_REGEN := 0.6

## Phase 70: Kältestress (Klamotten) — Zittern, Unterkühlung.
const COLD_REGEN := 0.5           # Ausdauer-Regen ×(1 − 0,5·Stress)
const COLD_SWAY := 0.12           # zusätzlicher Ziel-Sway bei Stress 1,0
const COLD_DRAIN_AT := 0.75       # ab hier kostet es HP
const COLD_DPS := 0.3
const COLD_HP_FLOOR := 60.0       # nie darunter, nie tödlich


## Schwere einer Verletzung aus der Schadenshöhe (0 = keine).
static func severity_for(amount: float) -> float:
	if amount < INJURY_THRESHOLD:
		return 0.0
	return clampf((amount - INJURY_THRESHOLD) / SEVERITY_SPAN, 0.1, MAX_SEVERITY)


## Getroffene Region aus Schadenstyp + Trefferpunkt in Spieler-Lokal-
## koordinaten (Ursprung = Füße, Blick = -Z, links = -X).
static func region_for(type: String, local: Vector3) -> String:
	match type:
		"fall", "crash":
			return "bein_l" if local.x < 0.0 else "bein_r"
		"ram":
			if local.y < 0.9:
				return "bein_l" if local.x < 0.0 else "bein_r"
			return "torso"
		"kick":
			return "kopf" if local.y > 1.5 else "torso"
	if local.y > 1.5:
		return "kopf"
	if local.y >= 0.9:
		if absf(local.x) > 0.28:
			return "arm_l" if local.x < 0.0 else "arm_r"
		return "torso"
	return "bein_l" if local.x < 0.0 else "bein_r"


## Art der Verletzung: Kugel/Explosion bluten, alles andere prellt.
static func kind_for(type: String) -> int:
	return Kind.BLUTUNG if (type == "bullet" or type == "explosion") else Kind.PRELLUNG


## Verletzung für einen Treffer ({} = keine).
static func injury_for_hit(amount: float, type: String, local: Vector3) -> Dictionary:
	if type == "drown":
		return {}
	var sev := severity_for(amount)
	if sev <= 0.0:
		return {}
	var kind := kind_for(type)
	var region := region_for(type, local)
	if region == "kopf" and kind == Kind.PRELLUNG:
		sev = minf(MAX_SEVERITY, sev * HEAD_BRUISE_FACTOR)
	return {"region": region, "kind": kind, "sev": sev}


## Verletzung in die Liste einpflegen: gleiche Art in derselben Region
## verschmilzt (Schwere addiert, gedeckelt), max. MAX_PER_REGION je Region.
static func add_injury(list: Array, inj: Dictionary) -> Array:
	if inj.is_empty():
		return list
	var region := str(inj["region"])
	var kind := int(inj["kind"])
	var sev := float(inj["sev"])
	for i in list.size():
		var e: Dictionary = list[i]
		if str(e["region"]) == region and int(e["kind"]) == kind:
			e["sev"] = minf(MAX_SEVERITY, float(e["sev"]) + sev)
			list[i] = e
			return list
	var count := 0
	var weakest := -1
	var weakest_sev := MAX_SEVERITY + 1.0
	for i in list.size():
		var e2: Dictionary = list[i]
		if str(e2["region"]) == region:
			count += 1
			if float(e2["sev"]) < weakest_sev:
				weakest_sev = float(e2["sev"])
				weakest = i
	if count >= MAX_PER_REGION:
		if weakest >= 0 and sev > weakest_sev:
			list[weakest] = inj
		return list
	list.append(inj)
	return list


## Geheilte Einträge (Schwere <= HEAL_EPS) entfernen.
static func purge(list: Array) -> Array:
	var keep: Array = []
	for e in list:
		var inj: Dictionary = e
		if float(inj["sev"]) > HEAL_EPS:
			keep.append(inj)
	return keep


## Heil-Schritt: Schwere sinkt mit der Zeit. Blutung heilt NICHT von
## selbst (nur mit Verband/Krankenhaus/Bett).
static func heal_step(list: Array, delta: float, factor: float, treat_bleed: bool) -> Array:
	var keep: Array = []
	for e in list:
		var inj: Dictionary = e
		if int(inj["kind"]) == Kind.BLUTUNG and not treat_bleed:
			keep.append(inj)
			continue
		inj["sev"] = float(inj["sev"]) - HEAL_PER_SEC * factor * delta
		if float(inj["sev"]) > HEAL_EPS:
			keep.append(inj)
	return keep


## Schwere-Summe einer Region (optional nur einer Art), gedeckelt auf 1,0.
static func region_sev(list: Array, region: String, kind: int = -1) -> float:
	var sum := 0.0
	for e in list:
		var inj: Dictionary = e
		if str(inj["region"]) == region and (kind < 0 or int(inj["kind"]) == kind):
			sum += float(inj["sev"])
	return minf(sum, MAX_SEVERITY)


static func max_sev(list: Array, regions: Array) -> float:
	var best := 0.0
	for r in regions:
		best = maxf(best, region_sev(list, str(r)))
	return best


static func leg_sev(list: Array) -> float:
	return max_sev(list, ["bein_l", "bein_r"])


static func arm_sev(list: Array) -> float:
	return max_sev(list, ["arm_l", "arm_r"])


static func head_sev(list: Array) -> float:
	return region_sev(list, "kopf")


static func torso_sev(list: Array) -> float:
	return region_sev(list, "torso")


static func has_bleeding(list: Array) -> bool:
	for e in list:
		var inj: Dictionary = e
		if int(inj["kind"]) == Kind.BLUTUNG and float(inj["sev"]) > HEAL_EPS:
			return true
	return false


static func total_severity(list: Array) -> float:
	var sum := 0.0
	for e in list:
		var inj: Dictionary = e
		sum += float(inj["sev"])
	return sum


## Blutung: HP pro Sekunde (gedeckelt).
static func bleed_dps(list: Array) -> float:
	var sum := 0.0
	for e in list:
		var inj: Dictionary = e
		if int(inj["kind"]) == Kind.BLUTUNG:
			sum += float(inj["sev"])
	return minf(BLEED_DPS_MAX, sum * BLEED_DPS)


## Linderung (0..1) → Faktor für alle Verletzungs-Mali (1 = voll).
static func malus_scale(relief: float) -> float:
	return 1.0 - RELIEF_MAX * clampf(relief, 0.0, 1.0)


static func speed_factor(list: Array, exhausted: bool, mobility: float = 1.0, relief: float = 0.0) -> float:
	var scale := malus_scale(relief)
	var f := 1.0 - (LEG_SPEED * leg_sev(list) + TORSO_SPEED * torso_sev(list)) * scale
	if exhausted:
		f *= EXHAUST_SPEED
	return maxf(MIN_SPEED_FACTOR, f * mobility)


## Zusätzlicher Ziel-Sway durch Frieren.
static func cold_sway(stress: float) -> float:
	return COLD_SWAY * clampf(stress, 0.0, 1.0)


static func sprint_cost_factor(list: Array) -> float:
	return 1.0 + SPRINT_COST_LEG * leg_sev(list)


## Zusätzliche Waffen-Streuung (Faktor auf die Basis-Streuung).
static func aim_sway(list: Array, exhausted: bool, relief: float = 0.0) -> float:
	var s := (SWAY_ARM * arm_sev(list) + SWAY_HEAD * head_sev(list)) * malus_scale(relief)
	if exhausted:
		s += EXHAUST_SWAY
	return s


static func melee_factor(list: Array, exhausted: bool, relief: float = 0.0) -> float:
	var f := 1.0 - MELEE_ARM * arm_sev(list) * malus_scale(relief)
	if exhausted:
		f *= EXHAUST_MELEE
	return f


static func stamina_regen_factor(list: Array, relief: float = 0.0) -> float:
	var f := 1.0 - TORSO_REGEN * torso_sev(list) * malus_scale(relief)
	if has_bleeding(list):
		f *= BLEED_REGEN
	return maxf(0.2, f)


## Humpel-Gangbild: 0 = normal, sonst Bein-Schwere ab LIMP_AT.
static func limp(list: Array) -> float:
	var l := leg_sev(list)
	return l if l >= LIMP_AT else 0.0


## Kurztext für das HUD ("" = unverletzt).
static func label_for(list: Array) -> String:
	if list.is_empty():
		return ""
	var parts: Array[String] = []
	if has_bleeding(list):
		parts.append("Blutung")
	if limp(list) > 0.0:
		parts.append("Humpeln")
	elif leg_sev(list) > 0.0:
		parts.append("Bein verletzt")
	if arm_sev(list) > 0.0:
		parts.append("Arm verletzt")
	if head_sev(list) > 0.0:
		parts.append("Kopfverletzung")
	if parts.is_empty():
		parts.append("Prellung")
	return ", ".join(parts)


## --- Ausdauer ---
static func clamp_stamina(value: float) -> float:
	return clampf(value, 0.0, STAMINA_MAX)


static func regen_rate(moving: bool) -> float:
	return REGEN_WALK if moving else REGEN_STAND


## Erschöpfung mit Hysterese: fällt auf 0, endet erst bei EXHAUST_RECOVER.
static func exhausted_at(stamina: float, was_exhausted: bool) -> bool:
	if was_exhausted:
		return stamina < EXHAUST_RECOVER
	return stamina <= 0.0
