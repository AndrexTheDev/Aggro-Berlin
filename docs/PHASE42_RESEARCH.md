# Phase 42 — „Assets im Detail" — Abschlussdokument

**Stand:** 2026-12-07 · Branch `arena/d40fa17d-aggro-berlin` · Head `843ce49` + README-Docs-Commit
**Verifiziert:** CI Runs `47686032122` (Vegetation) / `47687489938` (Downtown-Tower) — alle Jobs grün,
Validate exit=0, 0 ERRORs / 2 gewollte WARNs (Safehouse/Player 0,9 %; POIManager StaticBody3D@1061 3,9 %).
**Bestand:** Assets tracked ≈ **29 MB** (Ziel **< 1 GB** seit 2026-12-07 ✔, Dateigrößen < 25 MB ✔, LFS nicht nötig).

## A. Was gemacht wurde (eine sichtbare Detail-Schicht, keine Mechanik-Änderung)

| Block | Inhalt | Dateien |
|---|---|---|
| UI-Icons (10, CC0) | Pause-Tabs Karte/Statistik, KiezFon (Header + Kontakte/Aufträge/Börse), HUD-Polizei-Abzeichen, Mission-Passed-Burst, KiezFon-Tag/Nacht-Icon, Vollkarten-POIs Polizei/Klinik, Auftragsziel-Pin | `assets/ui/icons/` (~44 KB), `scripts/ui/ui_icons.gd` |
| Weiche Gore-Partikel | Laufzeit-generierter smoothstep-Gradient statt harter Quads (Blut/Funken/Rauch) | `scripts/gore/gore.gd` |
| SoundLib Clip 16 | `ui_click` (Pause/KiezFon-Tick, 35 ms, −14 dB) — zweitrangig: Audio-Runde ist am Projektende | `scripts/core/sound_lib.gd`, `sound.gd` |
| Vegetation (CC0) | Quaternius q-nature150 (pinetree-1, commontree-1, bush-1; ~314 KB) statt Kegel/Kugeln — MultiMesh-Pipeline unverändert (1 Draw Call pro Art), Farben als Vertex-Color gebacken, prozeduraler Fallback bleibt | `assets/models/nature/`, `scripts/world/vegetation_lib.gd` |
| Potsdamer Platz (CC0) | 3 Quaternius-Downtown-Tower (~20 MB, self-contained verifiziert mit echten Bytes) als Gruppe um das prozedurale Wahrzeichen (nur LOD0, `POTSDAMER_PLATZ`-Chunk) | `assets/models/buildings/`, `scripts/world/downtown_cluster.gd`, `world_streamer.gd` |

Bewusst **nichts** davon ist neue Gameplay-Mechanik; alle Funktionen (Pause, KiezFon, Save, Vegetation,
Welt-Streaming) sind unverändert — CI-Contract-Tests (P11, P20, P38, P40) grün.

## B. Systematisch abgelehnt (GitHub-API, Lizenz am Datei-/Repo-Stand geprüft)

| Kandidat | Grund |
|---|---|
| Kenney-Touhid-Repack (ambulance/firetruck/tram/watercraft/building/prop k-*) | Durchgehend **externe `Textures/colormap.png`** (im Repack nicht enthalten) → Würfel/untexturiert; Phase 33/35/42 gleiche Ursache. Touhid-Kenney-Fundus grundsätzlich unbrauchbar |
| Quaternius `q-stylized-nature-*` | 2,4–2,8 MB; JSON ohne meshes/materials geparst → inkonsistent |
| Quaternius `q-trees-*` | ~30 KB, deutlich primitiver als q-nature150 (Stil-Match schlecht) |
| ambientCG `facade`-1K-Sets (CC0, geprüft) | Fenster-Emission der Mats passt nicht zur Berlin-Nachtfenster-Logik (MatLib); 1K ohne Berlin-Motiv; PBR-Bestand (plaster/brick/concrete 512²) deckt ab |
| Emergency-GLBs (Ambulanz/Feuerwehr) | Keine self-contained CC0-Fundstellen → Services bleiben prozedural (dokumentierte offene Lücke) |
| VFX-Sprites, Musik, Straßen-Props (q-street-*) | Keine verwertbare/passende Quelle bzw. Wiring-Aufwand ohne Nutzen (User: überspringen) |
| `progress`-Icon auf Pause-Tab vs. Mission-Passed | absichtlich gleiches Motiv (Erfolgs-Burst) — Konsistenz vor Diversität |

## C. Ehrliche Einordnung

- **Verifiziert:** Lizenz (ATTRIBUTION.md/LICENSE, CC0-1.0), Self-contained-Status (mit den echten Bytes
  via git-blobs-API; die Contents-API liefert bei >1 MB `encoding=none` — früher fälschlich 0-Byte-
  "Downloads"), GLB-JSON-Anzahl Meshes/Tris/Mats, CI-import, Parse-Status aller Dateien, Contract-Tests.
- **Nicht verifiziert:** wie die Bausteine **im laufenden Spiel** wirken (headless kein Hör-/Sehtest):
  Kronen-Stile der q-nature150-Modelle, Potsdamer-Platz-Silhouette vs. die prozeduralen Boxen,
  Sänfte/Schatten-Wucht der drei Tower, Icon-Gout in Ihrem HUD. Bitte einmal selbst spielen.
- **Einschränkung:** der Potsdamer-Platz-Cluster lädt ~12 MB Texturen beim ersten Betreten des
  Chunks (LOD0) — ein einmaliger Hitch; akzeptabel für den Nutzer-beschlossenen 20-MB-Rahmen.
- Berlin bleibt **prozedural**; die Tower sind das erste echte Ausnahme-Cluster (entscheidene Ausnahme,
  User-Order 2026-12-07).

## D. Offene Entscheidungen (unverändert nötig)

1. **Validate blockierend?** (aktuell non-blocking, 2 gewollte WARNs akzeptieren?)
2. **PR nach `main`** — nur mit Ihrem expliziten OK.
3. **Audio-Runde am Projektende** (ausdrücklich gewünscht): SoundLib ggf. CUE-Aufstockung, Hörtests.
4. **Icon-Stil**: gemaltes Garten-Motiv passt evtl. nicht zu Ihrem HUD-Geschmack — im Zweifel austauschbar.
