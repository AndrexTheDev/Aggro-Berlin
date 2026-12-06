# Phase 45 — HL2-Grafikpaket (2026-12-07)

Ziel (User, 2026-12-07): „Grafik insgesamt systematisch verbessern bis wir
mindestens Half-Life-2-Grafik erreicht haben. Recherchiere freie Assets
wenn angebracht. Repo-Limit ~1 GB sinnvoll ausschöpfen."

## Ausgangslage (vor Phase 45)
- gl_compatibility, 720p, 60 FPS iGPU-Gesetz (kein SSR/SSAO/SDFGI) — intakt.
- Filmic-Tonemap + HL2-Industrie-Ton (Adjustment sat 1.06 / kontrast 1.08),
  Distanz-Fog (Density 0.012, Aerial-Perspective 0.3), MSAA 2x, Aniso 2x,
  2048er 16-bit Directional-Schatten (PCF5), mipmaps + lineare Filter,
  S3TC/BPTC-VRAM-Kompression, voller PBR-Bestand (Phase 34–44).
- Prozeduraler Sky (ProceduralSkyMaterial, HL2-artige Sonnenscheibe).

## Umsetzung (Run: siehe README/CI nach Commit)

| Maßnahme | Datei | Wirkung (HL2-Bezug) |
|---|---|---|
| Aniso 2x → **4x** | `project.godot` | scharfe Fassaden/Ufer in der Weit (Road-/Side-Detail wie HL2-Basis-Look) |
| Debanding **an** | `project.godot` | keine Farbbandstreifen im Himmel/Nebel-Verläufen |
| **HDR-Glow nur für Lampen** (Threshold 1.15, Intensity 0.18, Bloom 0.05) | `safehouse_builder.gd` | warmes Lämpchen-Glühen wie HL2 (nur HDR-Emission > 1.15), kein "alles glowt" |
| **Kino-Vignette** (Layer 9, Laufzeit-Gradient, 1 2D-Draw-Call, kein Asset) | `game.gd::_build_vignette` | HL2-Kinoframe, dunkle Ecken (alpha ≤ 0.38) |
| **phase45_test** (MSAA/Aniso/Debanding, Filmic, Glow-Threshold ≥ 1.0, Fog, Industrie-Ton, iGPU-Gesetz, Vignette-Layer 9) | `tests/phase45_test.gd` (+CI slice f) | Schnellerer Regressionsschutz für den Grafik-Stand |

## Bewusst verworfen (iGPU-Gesetz)
- SSR / SSAO / SDFGI / volumetrischer Fog — verboten (Tests + perf_probe).
- TAA — iGPU-unzulässig teuer + gl_compatibility (MSAA 2x bleibt).
- Voller Screen-Space-Bloom über Threshold 0 — verwäscht HL2-Look.
- Ambient-Source SKY — AMBCOLOR-Keyframes liefern Berlin-Tageszeit-Grade;
  doppelte Himmelsbeiträge würden ihn brechen.
- PCF13 (soft_shadow_filter_quality 2) — PCF5 (Qualität 1) reicht bei
  2048/16-bit-Atlas; auf UHD 620 kein messbarer FPS-Vorteil.

## Assets / 1-GB-Ausnutzung
- **Keine neuen Fremdassets nötig** — HL2 spielt seine Stärken über
  Texture-Filtering, Lichtfarbe, Fog und Composition aus. Repo bleibt bei
  ~40 MB; die 1-GB-GH-Grenze (phase35: `_check_github_budget`) ist der
  verbindliche Rahmen, nicht ein Füllzwang.
- Meshy-AI-Workflow für den Hauptcharakter: siehe Nutzer-Anleitung im
  Chat (2026-12-07) + `assets/models/player/` nach Ablage des GLB;
  Free-Tier-Output = **CC BY 4.0, Attribution Pflicht** (ASSETS.md/CREDITS).

## Verifikation
- CI (Godot 4.7.2, headless): Slice f enthält jetzt `phase45_test`.
- Bestehende Verträge unverletzt (fog ≥ 0.004, sat ≤ 1.1, iGPU-Gesetz).
