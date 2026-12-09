# Phase 68 — Körperzustand: Ausdauer, Verletzungen, Blutung (Research)

Stand: 2026-12-07 · Branch `arena/d40fa17d-aggro-berlin` · AP 1 des RPG-/Kriminalitäts-Entwurfs
(`docs/RPG_CRIME_ARCHITECTURE.md`, Nutzer-Entscheidung „MVP zuerst").

## 1. Ziel

Treffer und Stürze sollen nachvollziehbar wirken (humpeln, schlechter zielen, Blutung), Ausdauer
soll Sprint/Prügel/Sprünge kosten, und alles soll mit Zeit, Ruhe oder einfachen Mitteln wieder
abklingen — düster, aber **nicht zu bestrafend** (Leitplanken in `RPG_CRIME_ARCHITECTURE.md` §6).

## 2. Vorhanden vs. neu

| Vorhanden (unverändert) | Neu (Phase 68) |
|---|---|
| `player.health` 0–100, `Game.armor`, `apply_damage(amount, hit_pos, dir, type, can_dismember)` mit den Typen bullet/ram/fall/crash/explosion/kick/drown | `BodyLib` (reine Mathe) + `BodySystem` (4-Hz-Node, Gruppe `body_system`) |
| Schwimm-Ausdauer (`_swim_stamina`, Phase 13) — **bleibt getrennt** | Land-Ausdauer 0–100 mit Kosten, Regen, Erschöpfungs-Hysterese |
| Treffer-Stun (`_hit_stun`), Ragdoll-Tod, Respawn | Verletzungen pro Region (6) und Art (Prellung/Blutung), Blutung mit Untergrenze |
| Bett (6 h, volle HP), Sanitätsstation, Krankenhaus (€40/€120) | Bett/Sanitätsstation/Komplettbehandlung heilen auch Verletzungen; Verbandszeug/Schmerzmittel im Späti/Supermarkt; natürliche HP-Regen |
| Waffen-Streuung (`spread`) | Verletzungs-/Erschöpfungs-Sway multipliziert die Streuung |

## 3. Datenmodell

```gdscript
# BodyLib (scripts/player/body_lib.gd)
const REGIONS: Array[String] = ["kopf", "torso", "arm_l", "arm_r", "bein_l", "bein_r"]
enum Kind { PRELLUNG, BLUTUNG }
# Verletzung: {"region": String, "kind": int, "sev": float}   sev ∈ (0, 1]
```

- `severity_for(amount)`: 0 unter 12 Schaden, sonst `clamp((amount − 12) / 60, 0.1, 1.0)`.
- `region_for(type, local)`: Sturz/Kollision → Bein (Seite nach x), Ram → Bein/Rumpf, Tritt → Rumpf/Kopf,
  Kugel/Explosion → Region des Trefferpunkts (Kopf > 1,5 m, Rumpf 0,9–1,5 m, Arme ab |x| > 0,28 m, sonst Bein).
- `kind_for(type)`: Kugel/Explosion → Blutung, alles andere → Prellung; Kopfprellung ×1,3.
- `add_injury`: gleiche Art in derselben Region verschmilzt (Summe, Deckel 1,0), max. 2 Einträge je Region
  (die schwächste wird verdrängt).

## 4. Regeln

| Thema | Regel |
|---|---|
| Tempo | `1 − 0,30 × Bein − 0,05 × Rumpf`, erschöpft ×0,85, Klamotten-Faktor; **nie unter 70 %** |
| Sprint | 9 Ausdauer/s (×(1 + 0,5 × Bein)); bei 0 Ausdauer kein Sprint, bis 30 wieder erreicht sind |
| Sprung / Tritt / Mantle | 5 / 7 / 4 Ausdauer |
| Regen | 16/s stehend, 11/s gehend, 0,8 s Karenz nach Belastung; ×(1 − 0,3 × Rumpf), ×0,6 bei Blutung |
| Ziel-Sway | `+0,25 × Arm + 0,30 × Kopf` (+0,15 erschöpft) → Waffen-Streuung ×(1 + Sway), Kamera-Sinus |
| Nahkampf | ×(1 − 0,20 × Arm), erschöpft ×0,7 (für Phase 75 vorbereitet) |
| Blutung | `1,2 HP/s` je Schwere 1,0, gedeckelt 2,0; **entzieht nie unter 10 HP**; heilt nicht von selbst |
| Heilung | 0,008 Schwere/s (≈ 2 min real je 1,0), in Ruhe ×2,5, im Versteck ×4; Blutung nur mit Verband |
| HP-Regen | 0,5 HP/s ohne Blutung und mit Ausdauer > 50; Deckel 60 mit Verletzung, 100 ohne |
| Verband (`N`, rebindbar) | Blutung −0,35 je Verband (ab 0,02 gestillt), verbraucht „bandage" |
| Schmerzmittel (`B`, rebindbar) | 90 s: alle Verletzungs-Mali ×0,3, verbraucht „painkiller" |
| Tod / Verhaftung | Körperzustand wird zurückgesetzt (keine bleibenden Schäden) |

## 5. Integration

- `scripts/player/body_lib.gd`, `scripts/player/body_system.gd` (neu).
- `player_controller.gd`: erzeugt `BodySystem` als Kind; Sprint-Gate, Tempo-Faktor, Ausdauer-Kosten
  (Sprint/Sprung/Mantle/Tritt), `apply_damage` → `BodySystem.on_hit`, Humpel-Gangbild, Kamera-Sway,
  Reset bei Respawn/Verhaftung.
- `weapon_system.gd`: Streuung ×(1 + `aim_sway`).
- `safehouse_spot.gd`: Bett heilt Verletzungen + Ausdauer. `property_system.gd`: Sanitätsstation versorgt
  Verletzungen. `poi_service.gd`: Komplettbehandlung heilt Verletzungen; Verbandszeug €8 / Schmerzmittel €12
  in Späti und Supermarkt.
- `game.gd`: Save-Block `phase68` (`SAVE_VERSION` bleibt 1; alte Spielstände laden mit Defaults).
- `tests/phase68_test.gd` + `.tscn`, Workflow-Slice `g` (`phase68_test phase70_test phase71_test phase72_test`).

## 6. Tests

`phase68_test`: Schwere-/Regionen-/Verschmelzungs-/Heil-Mathe, alle Modifikatoren inkl. Untergrenzen,
Ausdauer-Hysterese, Integration (Sturz → Beinverletzung + Humpeln, Kugel → Blutung −0,56 HP/s,
Untergrenze 10 HP, Verband, Schmerzmittel, natürliche Heilung, HP-Regen-Deckel, HUD, Save-Roundtrip,
Verhaftungs-Reset, Bett, Sanitätsstation, Save-Key `phase68`). Für Determinismus hält der Test den
4-Hz-Tick an und ruft `force_tick()` direkt auf.

## 7. Grenzen / Offen

- Rausch und Kater (Phase 69) docken an `relief`, `cold_factor` und `mobility` an — Felder existieren,
  sind aber neutral (1,0 / 0,0).
- Kältestress und Beweglichkeit kommen mit den Klamotten (Phase 70).
- Balance-Werte sind Startwerte; Feel = Spieltest (Nutzer).

## 8. Quellen

- `docs/RPG_CRIME_ARCHITECTURE.md` §3.4, §4.4, §6 (Entwurf und Leitplanken).
- Bestehende Systeme: `scripts/player/player_controller.gd`, `scripts/player/weapon_system.gd`,
  `scripts/world/{safehouse_spot,property_system,poi_service}.gd`, `scripts/core/game.gd`.
