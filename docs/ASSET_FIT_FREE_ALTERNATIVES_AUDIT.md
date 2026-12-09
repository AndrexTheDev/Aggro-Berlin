# Asset-Fit-Audit: freie Alternativen vor prozeduralem Detail

Stand: 2026-12-04 · Branch `arena/d40fa17d-aggro-berlin`

## Ziel und verbindliche Regel

Sichtbar detailreiche Gegenstände werden nicht mehr standardmäßig aus Quadern,
Zylindern oder handgeschriebenen Einzel-Vertices gebaut. Reihenfolge für neue
oder zu ersetzende Komponenten:

1. Bereits eingebundene, lizenzierte Assets und vorhandene Asset-Pipeline prüfen.
2. Freie, passend lizenzierte Alternativen anhand einer Primär-Lizenzquelle,
   Mesh-/Texturinhalt, Achsen, Maßstab, Stil und Einbaukosten recherchieren.
3. Nur bei tatsächlicher Passung ein Asset integrieren. „Kostenlos“ allein ist
   keine Passung; ein unpassender Stil oder eine falsche Bauform wird nicht blind
   übernommen.
4. Wenn kein geeignetes Asset existiert: Detailmodell als reproduzierbaren
   Blender-Python-Workflow bauen, sofern Blender verfügbar ist. Laufzeit-
   Animation, Zustandsübergänge, Streuung und einfache Low-Impact-Hilfsgeometrie
   dürfen prozedural bleiben.
5. Vor Abnahme Lizenz/Credit, Größen-/Draw-Call-Budget, In-Game-Screenshot und
   Funktion (Treffer, Sicht, Kollision bzw. Animation) prüfen.

**Qualitätsmaßstab:** Die Grafik darf sich nicht auf die Aussage „HL2-Features
sind im Code vorhanden“ stützen. Mindestens HL2-artige Material-, Form- und
Detailwirkung muss anhand von repräsentativen Spielbildern bewertet werden.

## Repository-Bestand und Passung

Im Bestand sind 111 GLB-Dateien: 22 Straßen-/Sonderfahrzeug-Modelle plus vier
Radmodelle, 30 Charakter-GLBs, drei Downtown-Gebäude, drei Naturmodelle, 37
Loot-/Möbel-/Kistenmodelle, zwei Props und zehn Waffen-/Attachment-Modelle. Die
Asset-Provenienz liegt in `assets/models/CREDITS.md` und
`assets/models/loot/CREDITS.md`. Der Bestand ist brauchbar, aber kein Beleg, dass
jedes sichtbare Einzelmodell oder jeder Innenraum bereits passt.

| Bereich | Ist-Zustand im Spiel | Passungsbefund | Vorhandene freie Basis / Recherche | Entscheidung und Priorität |
|---|---|---|---|---|
| Spieler/NPCs | Importierte Scitizia-Figuren plus Rig-/Pose-Code; Ego-Arme und Fingergeometrie prozedural | Figuren-Assets sind vorhanden; Ego-Handdetail ist sichtbar einfacher als ein vollständiges HL2-Viewmodel | Eingebundene CC0-Charaktere; keine externen Animationsclips als kompatible Alternative im Bestand | **P1:** kurzfristig Rig-/Hand- und In-Game-Lesbarkeit prüfen. Animation/IK bleibt prozedural, vollständige Hand-/Waffen-Silhouette bei Gelegenheit als modelliertes Viewmodel ersetzen. |
| Waffen | Kenney-/Quaternius-GLBs; Aufsatzmodule aus realen Meshes, Statistikmodule ohne Mesh | Solide Basis. Fehlende passende Modulmodelle sind besser als sichtbare Platzhalter; statistische Slots werden absichtlich nicht dargestellt | Bereits eingebaute, quelloffen dokumentierte GLBs. Der Waffenladen zeigt jetzt acht Instanzen des vorhandenen Gewehr-GLBs in einem MultiMesh (vier Material-Surfaces statt acht Quader-Stäbe). `phase9_test` prüft Modell, Instanzzahl und Innenraum-Budget. | **Teilweise erledigt:** sichtbare Wandpräsentation ersetzt. Fehlende tatsächlich montierte Module später rollenweise ergänzen; keine Geometrie für unsichtbare Statistiken. |
| Straßenfahrzeuge außen | CC0-GLBs, pro Klasse unterschiedliche Karosserie; separates Rad-/Schadensystem | Modelle sind stärker stilisiert und einfacher als ein HL2-Hero-Fahrzeug. Maßstab, Achsrichtung, Fenster-/Radschaden und Paint-Overrides sind Teil der Passung | Eingebundene Fahrzeuge; alternativ geprüft: `zuujis-cc0/free-game-assets-cars` (siehe Kandidatenprüfung unten) | **P1:** Kandidaten nur rollenweise und mit Achs-/Rad-/Fenster-/Farbtest integrieren. Keine pauschale Flottenersetzung. |
| Auto-Cockpits | `SandboxVehicle._build_passenger_interior()` baut Armaturenbrett, Sitze, Türen und Bedienelemente aus Box-/Torus-Meshes | Sichtbares Detail in einer nahen Ego-Perspektive; klarer Kandidat für echte Innenraumgeometrie | Kandidat aus demselben CC0-Sportwagenmodell enthält `cabin_interior`, ist aber nur für dessen Karosserie passend | **P0:** für die konkrete Sportwagenvariante Asset-Innenraum statt Box-Silhouette testen; generische PKW-Kabine nicht mit fremdem Innenraum überlagern. |
| Flugzeug-/Helikoptercockpits | Instrumente, Panels, Steuerhorn/-knüppel und Rahmen überwiegend Primitive | Nahansicht/Hero-Ansicht, daher nicht als Detail-Prozeduralmodell abnehmen | Im vorhandenen Modellbestand ist kein passendes Flugzeug-/Helikopter-Innenmesh nachgewiesen; GitHub-Repo-Suche lieferte in der abgefragten Suche keinen passenden CC0-Kandidaten | **P0:** gezielte Suche nach kompletter, lizenzierter Cockpit-/Fahrzeugfamilie; andernfalls Blender-Python-Asset aus wiederverwendbaren Instrument-/Panel-Bausteinen. |
| Boot, Motorrad, Tram, Bus und Panzer-Innenansichten | Einfache Helm-/Lenker-/Sitz-/Instrument-Primitiven; einige Außenmodelle bereits vorhanden | Sichtbare, fahrzeugindividuelle Formen; unterschiedliche Maße und Blickachsen verhindern blindes Shared-Asset | Vorhandene Boote/Tram und allgemeine Möbel; kein belegter passender Satz an Fahrerständen | **P1:** Assets pro Familie suchen und einzeln vermessen; nur Animation und Anzeige dynamisch/prozedural aktualisieren. |
| Berliner Alltagsgebäude | `WorldStreamer` baut die Masse der Häuser als Box-Hüllen; `BerlinFacade` ergänzt Dächer, Balkone, Gesimse und Schaufenster prozedural | Für Ferne/LOD tragfähig, in der nahen, begehbaren Stadt zu generisch; kein Ersatz für gezielte Altbau-/Plattenbau-/Industrie-Hero-Meshes | Drei vorhandene Quaternius-Downtown-GLBs sind Landmarken, keine Berliner Wohnblock-/Straßenfassaden. GitHub-Suche nach CC0-GLB-Gebäudekits lieferte keinen ausreichend passenden Treffer | **P0:** typische begehbare Fassaden-/Eckhaus-Assets suchen. Bis dahin Generator nur für LOD und Füllmasse behalten; markante Gebäude als Asset/Blender-Modell. |
| POI- und Safehouse-Innenräume | POIBuilder/SafehouseBuilder mischen zusammengefasste primitive Geometrie mit vorhandenen Loot-/Möbel-GLBs | Viele kleine Interaktionsobjekte sind sinnvoll. Tresen, Werkstattgeräte, Krankenhaus-/Polizeiausstattung und zentrale Möbel wirken derzeit teilweise generisch | KayKit CC0-Möbel/Kisten bereits in `assets/models/loot`; `SafehouseInterior` nutzt vorhandene Möbel-Skins. Im Dönerladen ersetzen `fb_table_small` (3 Instanzen) und `fb_chair_stool` (6 Instanzen) jetzt die neun Tisch-/Bank-Quader; zwei MultiMeshes halten den Zusatz auf zwei Draw-Surfaces. `phase9_test` prüft beide und das 12-Surface-Budget. | **Teilweise erledigt:** nächstes vorhandenes Möbelset für Laden-/Wartebereiche prüfen; Tresen, Werkstattgeräte und Klinik-/Polizeiausstattung brauchen weiterhin passendere Modelle. Interaktions-/Kollisionslogik prozedural lassen. |
| Straßenmöbel, Kleinteile | `BerlinProps`, `PropFactory`, Ampeln und Markierungen enthalten Primitive | Wiederholte Low-Impact-Silhouetten; nicht jede Kiste braucht Hero-Geometrie, aber auffällige Einzelprops schon | Loot-Prop-GLBs und vorhandene Kleinmodelle können wiederverwendet werden | **P2:** häufige/nahe Objekte auf vorhandene Modelle umstellen; geringe LOD-/Gameplay-Helfer weiterhin prozedural. |
| Pflanzen | Quaternius-Bäume/Büsche, PBR-Gras und MultiMesh-Streuung | Asset-basiert und für die Rollen bereits besser geeignet als Kegel/Kugeln | Eingebundene GLBs/CC0-Texturen | **Erfüllt**, manuelles Stil-/LOD-Review bleibt. |
| Oberflächen/Beleuchtung | CC0-PBR-Texturen, prozedurale Fassaden-/Noise-Maps, Day/Night und Emission | PBR-Grundlage vorhanden; Gebäude-Formdetail und Textur-/Meshqualität sind davon getrennte Fragen | ambientCG/KayKit/Quaternius laut bestehender Credits; HDRI nicht für gl_compatibility-Spielruntime vorgesehen | **P1:** Materialien auf repräsentativen In-Game-Bildern prüfen. Fassaden-Noise ist kein Ersatz für profilierte Fenster, Laibungen und echte Dach-/Balkonform. |
| Animationen, Wetter, Zerstörungszustände, Streuung | Zustandsmaschinen, Animationen, Impulse, Partikel-/Decal-Pools und Generatoren in Code | Verhalten ist dynamisch und daten-/zustandsabhängig; Geometrieproceduralität hier oft angemessen | Keine statischen Assets nötig, wo kein festes Detailobjekt sichtbar ist | **Beibehalten:** prozedurales Verhalten und Low-Impact-Effektgeometrie. Sichtbare Hero-Props/Modelle davon getrennt betrachten. |

## Umgesetzte Wiederverwendung und Teststatus

- Der Dönerladen verwendet jetzt drei vorhandene `fb_table_small`-Modelle und
  sechs `fb_chair_stool`-Modelle, gebündelt in zwei Ein-Surface-MultiMeshes.
- Die Waffenladen-Wandregale zeigen acht Instanzen des vorhandenen
  `rifle`-GLBs; das Modell bringt vier Material-Surfaces mit und bleibt in einem
  MultiMesh gebündelt. Ein primitiver Regal-/Asset-Fallback bleibt nur für
  fehlende oder nicht ladbare Quellen aktiv.
- `phase9_test` prüft die Instanzzahlen, Modelle und das 12-Surface-Limit für
  alle POI-Innenräume. Der vollständige Godot-4.7.2-Workflow auf Commit
  `2c74da1` (Run `48287494814`) war erfolgreich; auch `audit` und `perf_probe`
  waren erfolgreich. Der GDScript-Parse- und `git diff --check`-Lauf war sauber.

## Geprüfter externer Kandidat: Sportwagen mit Innenraum

- Repository: [zuujis-cc0/free-game-assets-cars](https://github.com/zuujis-cc0/free-game-assets-cars)
- geprüfter Commit: `774cdecea3f40acc16feb795320acf329f13040c` (2026-11-30)
- Primärnachweise im Repository: `README.md` nennt die sechs GLB-Fahrzeuge
  CC0; `LICENSE.txt` enthält CC0 1.0 Universal; `CREDITS.md` nennt die
  Rechtewidmung des Erstellers. Dateipfad: `models/bluehour/bluehour.glb`.
- Modell-Prüfung: 762.536 Bytes, 24.355 Dreiecke laut GLB-Accessorzählung,
  10 Materialien, keine externen Bildtexturen. Benannte Teile umfassen
  `body_shell`, `glasshouse`, `cabin_interior` und vier separat benannte Räder.
  Das `cabin_interior`-Mesh hat 1.280 Dreiecke. GLB-Accessor-Bounds des
  Gesamtmodells liegen ungefähr bei 2,23 × 1,55 × 4,63 m. Achsenangabe im
  README: Meter, +Z vorwärts, +Y oben, Reifenaufstand y=0; die Sandbox-Fahrzeuge
  verwenden eigene Wheel-Nodes und Kamerakonventionen, daher bleibt die
  Achsenfreigabe offen.
- Visuelle Prüfung: GitHub-Preview zeigt einen glänzenden türkisfarbenen
  Supersportwagen. Geometrie und Innenmesh sind deutlich detaillierter als die
  aktuell verwendete Sports-Klasse; die markante Lackfarbe, moderne Karosserie
  und der Glanz sind aber nicht automatisch passend zum restlichen Berliner
  Fahrzeugmix.
- **Status: geprüft, nicht eingebunden.** Der Download liegt nur im
  ignorierten `.cache/asset_fit_audit/`; er ist kein Projekt-Asset. Vor Einbau
  sind In-Game-Farbgebung, Achse/Lenkrichtung, Radposition, Fenster-Hitzonen,
  Custom-Wheels, Dreieck-/Draw-Call-Kosten und die Cockpitkamera zu vergleichen.
  Die Quelle ist eine mögliche Sportwagen-Alternative, nicht die gesuchte
  Lösung für Sedan, Nutzfahrzeug, Bus, Fluggerät oder Panzer.
- SHA-256 des geprüften GLB: `a16f2a4f03c3cec31262fd47c472a5705e1d58425419bf084ca6f15ae930ee52`.

## Recherchegrenzen und Ergebnis

Die Suche umfasste den Repository-Bestand, vorhandene Lizenz-/Asset-Audits und
GitHub-Repository-Suchen für CC0-Fahrzeuge, Gebäude, Flugzeugmodelle und
Cockpit-Innenräume. Die beiden GitHub-Suchabfragen nach CC0-Gebäude-GLBs und
CC0-Cockpit-GLBs lieferten in dieser Abfrage keine hinreichend passenden
Ergebnisse. Andere freie Katalogseiten (z. B. Sketchfab, Poly Haven,
Quaternius-Webseiten oder BlenderKit) sind aus dieser Sandbox nicht direkt
abrufbar; daraus wird **nicht** geschlossen, dass dort keine passenden Assets
existieren. Neue Quellen müssen mit Lizenz-Primärnachweis vor Übernahme geprüft
werden.

Ein klassisches `blender`-Executable ist in dieser Umgebung nicht installiert.
Das offizielle PyPI-Modul `bpy==4.5.17` (Python 3.11, Linux x86-64) wurde
isoliert installiert; der Import scheitert nur in der interaktiven Sandbox an
`libXrender.so.1`. Derselbe gepinnte Build bestand nach Installation der
Runtime-Bibliotheken den Blender-zu-Godot-Smoke-Test `48289800011` auf Commit
`eab2108` (bpy-Import, `.blend`-Speicherung, GLB-Export, Godot-Import und
Instanziierung). Der vollständige Godot-Regressionstest `48289799922` bestand
ebenfalls. Es wurden noch keine Blender-Modelle für das Spiel erzeugt.
Vorgehen, Pin, Smoke-Test und Workflow sind in
[`HEADLESS_BLENDER_PIPELINE.md`](HEADLESS_BLENDER_PIPELINE.md) dokumentiert.
Ein Asset-Build muss Quelle, Script, Blender-Version, Exportoptionen, Lizenz
und erzeugte GLB gemeinsam dokumentieren.

## Verbindliche Asset-Abnahme

Für jedes neue/ersetzte Hero-Asset werden im Pull-/Änderungsumfang festgehalten:

- Quell-URL, Urheber/Pack, exakte Lizenz/Primärquelle, Abrufdatum, Dateihash,
  Nutzungs-/Weitergabebedingungen und Credits.
- Verwendungsrolle und Szene(n), Zielmaß, Up-/Forward-Achse, Pivot,
  Mesh-/Material-/Texturanzahl, Dreiecke, eingebettete/fehlende Abhängigkeiten.
- Ein In-Game-Bild bei echter Kameradistanz und Tageszeit neben der bisherigen
  Variante. Headless-Tests können Import, Bounds und Zustände prüfen, aber nicht
  Stil, Lesbarkeit, Clipping oder HL2-ähnliche Bildqualität freigeben.
- LOD/Collision-Variante bzw. begründete Vereinfachung; Draw-Call-/RAM-/VRAM-
  Auswirkung am Projektbudget; keine zusätzlichen Shader-/Renderer-Effekte,
  die das iGPU-Gesetz verletzen.
- Bei prozeduraler Ausnahme: warum kein passendes freies Asset gefunden wurde,
  warum Geometrie detailarm/variabel sein muss, und wie das Modell deterministisch
  als Blender-Python-Build reproduzierbar wird.

## Nächste Arbeitsreihenfolge

1. Sportwagen-Kandidat gegen echte Spielaufnahme und Fahrzeugvertrag prüfen;
   nur bei passender Silhouette/Farbe/Physik einbinden.
2. Lizenzierte CC0-Kandidaten für Berliner Altbau/Platte/Industrie und
   vollständige Auto-/Flugzeugcockpits suchen, statt die Generator-Details zu
   immer aufwendigeren Einzelboxen auszubauen.
3. Vorhandene KayKit-/Loot-Assets in sichtbaren POIs systematisch gegen aktuelle
   Primitive stellen und wiederverwenden, bevor neue externe Props gesucht werden.
4. Bei weiterhin fehlenden Hero-Assets wiederverwendbare Blender-Python-Modelle
   für Fassaden-Module und Cockpit-Baugruppen bauen; Laufzeitverhalten weiterhin
   prozedural.
5. Erst danach PBR/LOD/Draw-Call- und HL2-Bildqualitäts-Audit anhand von
   repräsentativen In-Game-Aufnahmen abschließen.
