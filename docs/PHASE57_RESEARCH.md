# Phase 57 — Gore/Ragdoll-Politur: zweite Decal-Ebene (Blutpfützen-Pool)

**Stand:** 2026-12-07 · **Branch:** `arena/d40fa17d-aggro-berlin` · **CI:** Run **47733593454** (success, alle Slices inkl. `phase57_test` in Slice f; Erstversuch grün)

## Ausgangslage

Der Gore-Decal-Ring (MultiMesh, `MAX_DECALS := 150`, Ring-Buffer) trug **alles**:
Wand-Splats, Treffer-Tropfen-Spuren (Bleeder), Todes-Splatters — und seit Phase 35/56 auch die
großen, dunklen **Blutpfützen** an Todesstellen. Folgen:

- Pfützen konkurrierten um die gleichen 150 Ring-Slots wie taktische Splats → bei großen
  Schlachten verdrängten Pfützen die Treffer-Blutspritzer (und umgekehrt) statt sich zu stauen.
- Pfützen lagen bei z = 0.02 — genau über den Boden-Splats (z = 0.015/0.02) → Z-Fighting-Risiko
  auf ebenem Boden.
- Todesstellen-Häufung an einem Punkt (Serienmord, Explosionen) blieb unter einem Limit, musste
  aber den Haupt-Ring ohne Sonderbehandlung überschreiben.

Kandidat (3) aus `docs/PHASE38_RESEARCH.md` / `docs/PHASE40_RESEARCH.md`:
**„Gore/Ragdoll-Politur (Decals > 1 Ebene, Blutpfützen-Pool)“**.

## Design

1. **Eigene Pool-Ebene** — `_pool_mm` (eigenes MultiMeshInstance3D, 1 Draw Call), `MAX_BLOOD_POOLS := 24`
   Slots eigener Ring-Buffer (`_pool_index`, `_pools_written`). Gleiche Shader/Blend-Einstellungen
   wie die Splat-Decals, aber z = 0.025 → liegt über beiden bisherigen Höhen, kein Z-Fight.
2. **`spawn_blood_pool()` routet dorthin** (statt in `_decal_mm`) — API und Signatur unverändert;
   Aufrufer (NPC-Tod `npc_dummy.gd`, Spielertod Phase 56) unverändert. Score/Perf-HUD unverändert
   nutzbar; HUD zeigt zusätzlich „Pools n/24“.
3. **Back-Compat `get_decals_written()`** — bleibt die Haupt-Ring-Zählerfunktion (nur Splats);
   neue Getter `get_pools_written()`, `get_pool_index()`, `get_decal_layers()`.
4. **phase35_test** liest jetzt den Pool-Zähler (Re-Route); phase2/phase54 bleiben unverändert
   (schlagen weiterhin nur Splat-Ring-Operationen auf).

## Ehrliche Grenzen

- „Decals > 1 Ebene“ ist hier als **Splat-Ebene + Pool-Ebene** realisiert (zwei blutige
  Render-Schichten; die Bullet-Löcher waren bereits eine dritte, separate MultiMesh-Ebene).
  Wall-Splats liegen weiter auf der Splat-Ebene (bewusst — keine dritte Blut-Plane nötig).
- Pool-Ring überschreibt nach 24 Pfützen die älteste — wie der Haupt-Ring bewusst ein harter
  Ring-Buffer, kein TTL-Fade pro Pfütze.
- Kein neues Decal-Material, kein neuer Shader — Pfützen sehen physikalisch wie Splats aus,
  nur größer/dunkler; künstlerisch war hier bewusst kein Eingriff vorgesehen.
- Ragdoll-Politur im engeren Sinn (Punch-Reactions, fehlende Body-Ebenen) wurde NICHT angefasst —
  Scope war die offene Zeile aus den P38–41-Docs.

## Regressionstest `tests/phase57_test.gd` (Slice f)

- **A** Layer-Isolation: `spawn_blood_pool` erhöht nur `get_pools_written()`; Splatz-Ring-Zähler unverändert.
- **B** Pool-Ring: `MAX_BLOOD_POOLS + 5` Spawns → Index `(start + 29) % 24`; Zähler +29.
- **C** Splatz-Ring unabhängig: 10 `spawn_decal` → Index exakt +10, Pool-Zähler unverändert.
- **D** Überlagerung: 3 Pools am selben Punkt → Ring +3 (keine Schreibkollision).
- **E** `get_decal_layers() >= 2` und `get_perf_line()` enthält „Pools“.

## Δ zum Workflow

- Geänderte Dateien: `scripts/gore/gore.gd` (+ Pool-Ebene, ~35 Zeilen), `tests/phase35_test.gd`
  (Pool-Zähler), `.github/workflows/headless-tests.yml` (Slice f ergänzt).
- 1 neue Testdatei: `tests/phase57_test.gd` + `.tscn`.
- Budget: +1 MultiMesh (1 Draw Call nur wenn Pools geschrieben wurden; 24 Instanzen, Quadrat-Mesh,
  0 neue Texturen). Haupt-Ring unverändert 150.
