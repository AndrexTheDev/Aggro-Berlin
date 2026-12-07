# Phase 62 — Fleisch-Cap am abgetrennten GLB-Teil (Schnittkante)

**Stand:** 2026-12-07 · **CI:** Run **47736714772** (success, alle Slices inkl. `phase62_test`)

## Ausgangslage
`docs/PHASE55_PHYSICS_RAGDOLL_RESEARCH.md` §Bekannte Grenzen: „Schnittkante offen:
Vertex-Partition ≫ planare Schnittebene → jagged Edge, von beiden Seiten sichtbar“. Der
Stumpf bekam bereits in P55 einen Fleisch-/Knochen-Cap (`_add_stump_cap`) — das isoliert
abgeworfene **Teil** blieb jedoch innen hohl/zackig.

## Umsetzung
- `Gore.spawn_part()` gibt jetzt den Pool-Body zurück und leert darin vorhandene
  `CutCap`-Kindknoten bei jeder Wiederverwendung (Pool-Ring MAX_PARTS=12).
- Neu `Gore.add_cut_cap(body, radius)`: doppelseitige Fleisch-Scheibe
  (CylinderMesh radius≥0,02, 12 Segmente, `CULL_DISABLED`, 45-%-Abdunkelung des Flesh-Materials,
  liegendes `CutCap` am Knochen-Ursprung der `part_xf`-Ebene — genau dort, wo der Vertex-Cut
  liegt). Replace-Semantik (niemals Cap-Stapel).
- Verdrahtet in NPC-Sever (`npc_dummy._sever_limb`) und Spieler-Sever (`player_controller._try_sever_limb`);
  Radius konservativ `0.42 × min(aabb_x, aabb_z)`, Clipping 0,02–0,12 m.

## Ehrliche Grenzen
- Ersetzt nicht den Vertex-Cut (jagged Edge an der Silhouette bleibt — das bräuchte
  planaren Mesh-Boolean, in GDScript ohne Zusatzbibliothek unverhältnismäßig).
- Radius-Heuristik: bei stark unrunden Querschnitten kann die Scheibe leicht zurückgesetzt
  wirken (Halbtransparenz nicht implementiert).
- Headless prüft nur die Baum-/Material-Invarianten (Cap vorhanden, beidseitig, Replace) —
  kein Bildvergleich.

## Regressionstest `tests/phase62_test.gd` (Slice f)
(A) `add_cut_cap` am Knoten: genau 1 `CutCap` (CylinderMesh, radius>0, sichtbar);
(B) Replace-Semantik (2× Aufruf → weiter 1 Cap); (C) Material `CULL_DISABLED`;
(D) End-to-End Spieler-Arm-Sever: gespawntes Teil trägt den Cap (Pool-Zugriff `Gore.get_part`).
