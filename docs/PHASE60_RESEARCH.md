# Phase 60 — Polizei-ANGRIFF: GTA-gerechte Zielwahl (Bewaffnete zuerst)

**Stand:** 2026-12-07 · **CI:** Run **47735652279** (success, alle Slices inkl. `phase60_test`)

## Ausgangslage
`NpcAI._tick_angriff()` zielte hartcodiert den Spieler an — GTA-fremd: Cops ohne bewaffnete
Alternative schießen den Spieler an, statt Feuergefechte zwischen sich und Bewaffneten zu
priorisieren (Cops vs. Gang).

## Umsetzung
- Neu `_pick_police_target() -> Node3D`:
  bewaffnete Bedrohung (NPC `is_gang` und `state == ANGRIFF`, ≤ 45 m, gültig & valide) bevorzugt;
  sonst Fallback Spieler (unverändert).
- `_tick_angriff()` nutzt dieses Ziel für Bewegung/Aim/Engagement (NOOSE-Logik unverändert).
- `_shoot_player()` → `_shoot_at(target)`: generischer `apply_damage`-Aufruf (Spieler wie NPCs);
  Schuss-Ray-Maske `1|2|8` (NPC-Ebene aufgenommen; `collider == target`-Check bleibt —
  Fremd-NPCs in der Sichtlinie blockieren weiterhin, kein Friendly-Fire).

## Ehrliche Grenzen
- „Bewaffnet“ = Gang im ANGRIFF-State (der einzige bewaffnete NPC-Typ im Projekt).
- Kein SEK-Sonderfall — NOOSE nutzt dieselbe Zielwahl (gewollt: SEK greift bewaffnete Ziele zuerst an).
- Headless prüft Auswahllogik distanz-/state-/reichweiten-basiert, keine Gefechts-Simulation.

## Regressionstest `tests/phase60_test.gd` (Slice f)
(A) Ohne Bewaffnete → Spieler; (B) zwei ANGRIFF-Gangs → näherer (8 m) vor Spieler;
(C) > 45 m → Spieler; (D) Schuss-Ray enthält NPC-Ebene.
