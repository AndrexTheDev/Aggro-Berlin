# GTA5-Abgleich — SPREE-SANDBOX (Stand Phase 35)

Systematischer Soll/Ist-Abgleich: jedes GTA5-Kernsystem, wie es sich in
**Berlin** wiederfindet. Ziel: ein vollwertiger GTA-Klon, nur halt Berlin.
Legende: ✅ umgesetzt · 🟡 teilweise · ⬜ geplant (Folgephase).

## Open World & Stadt
| GTA5 | SPREE-SANDBOX (Berlin) | Status |
|---|---|---|
| Los Santos + Blaine County | Berlin + Brandenburger Umland, feste Karte („Berlin bleibt Berlin") | ✅ |
| Stadtviertel mit Identität | 20 Bezirke (Kreuzberg, Mitte, Marzahn, Grunewald …) | ✅ |
| Wahrzeichen | 9 Code-Modelle (Fernsehturm, Tor, Reichstag, Dom, Siegessäule, Funkturm, Rathaus, Oberbaumbrücke, Checkpoint) | ✅ |
| Begehbare Läden/Orte | 18 POIs: Späti, Döner, Supermarkt, Polizei, Bahnhof, U-Bahn, BER, Charité, **2 Tuning-Werkstätten** — Innenräume + Leben | ✅ |
| Straßennetz + Verkehr | Rasterstraßen + Markierungen + Laternen, TrafficManager (6+2 KI-Autos) | ✅ |
| Tag/Nacht-Zyklus | 48 min = 24 h, Sonne wandert, Himmel/Fog/Ambient, Nacht-Fenster leuchten | ✅ |
| Wasser/Flüsse | Spree-Mäander + Landwehrkanal + Wannsee/Müggelsee — **befahrbar und beschwimmbar**, Wellen-Shader, Strömung, Sohle, Treibende Trümmer | ✅ |
| Vollkarte (Pause-Map) | Minimap + **Vollkarte** (`N`-Overlay und Pause-Tab „Karte"): Bezirke mit Namen, Gewässer, Wahrzeichen, POIs, Spielerpfeil, Auftragsziel, Legende, Hover-Ortsname; Overlay passt sich an den Viewport an, Zoomen/Verschieben bleibt mit Marker-Hit-Testing synchron (Phase 97); Lesbarkeit bei kleinen Fenstern noch in Prüfung | 🟡 |
| Realistischer Maßstab | **Phase 20:** dokumentierter Faktor 1:4 horizontal / 1:2,6 vertikal (`ScaleLib`); Wahrzeichen maßstäblich korrigiert (Fernsehturm 368→141 m, Funkturm 147→56 m, Dom 114→44 m, Siegessäule 67→26 m), kleine Strukturen 1:1; ~3 km Kern ↔ ~12 km reale Innenstadt | ✅ |
| Terrain / Höhen | **Phase 20:** Berlin flach (~34 m üNN), Kern/Straßen/Wasser eben; Wald/Parks mit maßstäblichen Hügeln (Teufelsberg 120→33 m, Müggelberg 115→31 m, Kreuzberg 66→12 m) als begehbare/fahrbare Heightmap, Kantenglättung gegen Klippen | ✅ |
| Vegetation | **Phase 20:** Kiefern/Laubbäume/Büsche/Gras als MultiMesh (1 Draw Call für hunderte), dichter im Wald, gemischt in Parks, auf Terrain-Höhe, deterministisch gestreut | ✅ |
| Große Parks | **Phase 20:** die **12 größten Berliner Parks** (Tempelhofer Feld 300 ha, Tiergarten 210 ha, Wuhlheide 166 ha, Gärten der Welt 100 ha, Britzer 90 ha, Treptower 88 ha, Rehberge 78 ha, Schlosspark Charlottenburg 55 ha, Friedrichshain 52 ha, Hasenheide 50 ha, Botanischer 43 ha, Schönholzer Heide 35 ha) + Görlitzer Park; Rasen/Wege/Bänke/Laternen/Teiche/Schilder | ✅ |
| Parks belebt | **Phase 20:** Jogger/Gassigeher/Familien/Radfahrer (Tageszeit-Mix) in allen Parks, eigenes NPC-Recycling (kollidiert nicht mit NpcPool), nur der aktive Park in Nähe detailliert | ✅ |
| Realistische Kriminalität | **Phase 20:** echte PKS-Zahlen 2024 pro Park (`ParkLib`), Index aus Taten/ha normiert (Görli 936=100, Tiergarten 48=sehr niedrig); Dealer/Polizei/Überfall-Events index-skaliert; Görli kbO + nachts 22–6 geschlossen; Überfall vereiteln +€80; HUD Parkname+Kriminalstufe; Persistenz | ✅ |
| Jahreszeiten (Park-Seasons) | **Phase 21:** 32-Tage-Jahr (8 Tage/Jahreszeit, Tag 0 = Frühling/Mo), `SeasonLib` färbt Laub/Busch/Gras/Rasen (Frühling frisch, Sommer satt, Herbst Laubwechsel, Winter kahl/bereift; Kiefern immergrün), Zivil-Dichte je Saison; KiezFon-Uhr zeigt Tag+Jahreszeit; DayNight-Tageszähler persistiert | ✅ |
| Weitere Grünanlagen | **Phase 21:** **Mauerpark** (15 ha, 207 Taten 2024 → Index 21; Flohmarkt So 10–18 ganzjährig, Bearpit-Karaoke Sommer-So ab 15, Amphitheater, Hinterlandmauer mit Graffiti) + **Viktoriapark** (12,8 ha, 25 Taten → Index 3; begehbare Kreuzberg-Kuppel 10 m, Wasserfall real 24→9 m Betrieb Apr–Okt 9–21/Winter aus, Felsen/Teich, Schinkel-Nationaldenkmal) — echte PKS, Specials nur im aktiven Park | ✅ |

## Spieler & Bewegung
| GTA5 | SPREE-SANDBOX | Status |
|---|---|---|
| Ego-/Third-Person | Hybrid-Controller, `V` Umschalten | ✅ |
| Vollständige Gamepad-Steuerung | Phase 98 läuft: Xbox-standardisierte Kernbelegung für Bewegung/Kamera zu Fuß, Trigger, Kernbuttons sowie Pause/Karte/Telefon/Missionsmenü; Phone/Pause/Missionsliste haben Startfokus, Phone/Pause Bumper-Tabwechsel, Waffenrad LB+Rechter-Stick; Vollkarte mit fokussiertem LS/D-Pad-Pan, LT/RT-Zoom, Y-Zentrierung und Kartenfokus beim Öffnen der Schnellkarte; Fahrzeugkamera nun rechts-Stick-Look auf Auto/Bike/Tram/Boot/Flugzeug/Heli plus Maus+Stick am Panzer (synthetisch phase11/22 abgedeckt, Workspace-Headlesslauf ausstehend); Utility-Radial erste On-Foot-/Fahrzeugaktionen (Hold D-Pad-down/RS/RT/B) vorhanden, erweiterte Sonderaktionen/restliche Menüs, Remapping, Prompts und Hardwaretests offen | 🟡 |
| Sprinten/Ducken/Springen | Shift/C/Space + Mantling (Klettern) | ✅ |
| Nahkampf | Tritt `F` (Impuls + Schaden) | ✅ |
| Greifen/Physik | HL2-Greifer (E/LMB/RMB/Rad) — Sandbox-Extra | ✅ |
| Gesundheit/Respawn | 100 HP, Respawn 2 s, Charité heilt | ✅ |
| Schwimmen/Tauchen | **Automatischer Übergang**, Shift schneller (Ausdauer), `C` tauchen, invertierte Unterwasser-Steuerung, **blaue Luftleiste**, Lungenkapazität als Stat (+5 s je 20 %), Ertrinken, Ausstieg am Ufer, Waffen unter Wasser gesperrt, Untertauchen senkt Fahndung | ✅ |
| Fallschirm | Manuell öffnen (`F`), 0,9 s Öffnungszeit, Mindesthöhe 12 m, Freifall lenkbar, Flare (`Shift`), Einweg, kappbar, durch Beschuss zerstörbar, Wasserlandung gnädiger — **dazu Fallschaden, der vorher fehlte** | ✅ |

## Waffen & Kampf
| GTA5 | SPREE-SANDBOX | Status |
|---|---|---|
| Waffenrad (Tab halten) | Radiales Waffenrad, Mauswahl, Loslassen rüstet | ✅ |
| Waffen-Inventar | Waffen-Locker (max 8), serialisiert + persistiert | ✅ |
| Waffen anpassen | Werkbank: 7 Slots, 24 Module, Tuning, Cross-Crafting. **Phase 35: Koexistenz mit Skins — Standard-Waffen = Low-Poly-Skin, Werkbank-veränderte Waffen = modularer Assembler (sichtbare Aufsätze, `is_customized`), beide mit Muzzle; phase3 PASS** | ✅ |
| Ammu-Nation (Waffenladen) | **Phase 31: 2 Filialen (Mitte, Neukölln), E-Menü mit 4 Waffen (Pistole €550 / MP €1200 / Pump €1500 / AK €2500), Munition €24 (füllt Magazin), Schutzweste €250. Gekaufte Waffen = „owned" → Weapon-Locker (recoverbar). Rüstung absorbiert 50 % des Schadens (100 → 0.5), bei Busted/Wasted konfisziert (GTA Ammu-Nation)** | ✅ |
| Munition/Nachladen | Magazin + `R`, Ammo-HUD oben rechts | ✅ |
| Fäuste | Slot 0 im Rad (Waffe ablegen) | ✅ |
| Deckungssystem | `Q` andocken, entlanggleiten, niedrige Deckung ducken, Peek/Blindfeuer, Übersteigen, Cover-to-Cover — **zerstörbar** (Vanquish) | ✅ |
| Ziel-Assist | Kegel 14°, getrennter Sichtstrahl, `X` Zielwechsel, 3 Stärken (aus/sanft/stark), persistiert | ✅ |
| Granaten/Wurfobjekte | `H` halten = Bogen-Vorschau, Loslassen = Wurf, Abbruch, Zünder 3 s, Explosion carve't Deckung; Kauf + Persistenz. Dazu Physik-Wurf (Greifer) + Gasflaschen | ✅ |
| Gore/Blut/Ragdolls | Treffer-Wunden-Shader (max 12), Blut-Decals (MultiMesh-Ring 150), Gliedmaßen-Abtrennung (`sever` + Caps), Ragdoll-LOD, GPU-Partikel-Pool (one-shot). **Phase 35: Gore+ — varied Blut-Splats (Rotation/Jitter) + Blutpfützen an Todesstellen (`spawn_blood_pool`); komplettes System verifiziert (phase2 PASS: IK/Gore/Ragdoll/Decals/Partikel/Explosion)** | ✅ |
| Zerstörbare Umgebung (Red Faction) | **Geo-Mod (Kiez-Mod): prozedurale Voxel-Zellen + `carve` (Waffen-Ray/Explosion → Zellen entfernen), 48 Trümmer-Physik-Pool, 7+ Strukturen pro Chunk, 21 Strukturen gesamt. Phase 35 verifiziert (phase12 PASS: Carve/Trümmer/Strukturen/Waffen-Ray)** | ✅ |

## Polizei & Wanted
| GTA5 | SPREE-SANDBOX | Status |
|---|---|---|
| 5-Sterne-Wanted | 5 Sterne (aktiv gold/rot, inaktiv grau), Heat-System | ✅ |
| Polizei-Eskalation | NpcPool-Polizei + TrafficManager-Verfolgung/Ramm/Sperren. **Phase 23: Sperren GTA-getreu ab 3★, Chance 12/18/30 % je Stufe (Wurf alle 6 s), 2 quer gestellte Polizeiautos bei 3★ / 4 bei 4–5★ + 3 Barrieren + Nagelstreifen; Reifen platzen → Tempo ×0,45 + Lenk-Zug, Panzer/Tram immun**. **Phase 24: Polizei-Heli (Police Maverick) ab 3★ — kreist 26 m/40 m über Spieler, nachts Suchscheinwerfer, Feuer nach 2,5 s Spotlight-Lock (Bewegen bricht Lock), 2 Schützen à 7 Schaden, 2. Heli ab 5★, abschießbar (RPG=1 Treffer) → Trudeln + Explosion + Wanted, Rückzug bei <3★/Transit/unter Wasser**. **Phase 25: SEK/NOOSE ab 4★ — 1 dunkelgrüner SEK-Wagen + 2 gepanzerte Officer (Body Armor ×0.4 Schaden = 2.5× HP, Taktik-Helm), Carbine 12 Schaden/0.6 s/28 m, ab 5★ 2 Teams (2 Wagen + 4 Officer), Ersatz für Gefallene, Rückzug bei <4★/Transit/unter Wasser (GTA NOOSE TRU)**. **Phase 26: Tränengas bei Verschanzung — Spieler in Deckung + Officer ≤20 m + 8 s Cooldown → Wolke (0.5 s Zünder, 4 m Radius, 6 s Leben, 3 Schaden/0.5 s, Deckung wird zwangsweise verlassen), max 2 Wolken à 1 Mesh, Rückzug räumt ab (GTA Tear Gas)**. **Phase 27: Verhaftung/Busted — 1★-Cops schießen nicht mehr (halten an, „hold at gunpoint"); zu Fuß 1–2★ + Officer ≤3 m + Stillstand → 3-s-Countdown → Busted; im Wagen nach 60 s Verfolgung OHNE Cop-Treffer + Streifenwagen ≤10 m + Stillstand → Busted; jeder Cop-Treffer resettet die Verfolgungsuhr (Game.police_hurt). Busted = Kaution €100×Level (gedeckelt), Munition konfisziert, Respawn nächstes Revier, HP 100, Wanted weg; NOOSE verhaftet nie (GTA Busted)**. **Phase 28: Verwahrstelle/Impound — bei Busted wird der gefahrene Wagen zur Verwahrstelle (Hof neben Wache Mitte) gebracht + eingefroren; Auslösen am Schalter €250 (kein Wanted) oder selbst klauen (ins Auto steigen) → sofort 2★ (GTA-Online-LSPD-Impound-Regel); 1 Wagen gleichzeitig, Snapshot persistiert**. **Phase 29: Criminal-Profile (GTA VI) — 5 Stufen Professional/Hardened/Violent/Psycho/Irredeemable (Schwellen 0/40/90/150/220), misst WIE Verbrechen begangen werden (Cop-Kill +15, Zivilist +10, Cop-Treffer +2), separat vom Wanted + persistent (überlebt Busted), sauberer Decay −1/s nach 10 s Karenz, ab 220 Irredeemable permanent; steuert Polizei-Tödlichkeit (Prof/Hard schießt ab 2★, Violent+ ab 1★) und Verhaftbarkeit (ab Psycho keine Verhaftung/kein Ergeben, Polizei schießt sofort). Busted konfisziert die Waffe in der Hand → Asservatenkammer der nächsten Wache (E, €150, Ammo bleibt weg). Ergeben (Y): Fäuste + Stillstand + Officer ≤4 m + 1–2★ + ≤Violent + kein Cop-Treffer → sofort Busted ohne Eskalation (GTA VI Surrender)**. **Phase 30: Justiz & Bewährung — Bewährung nach Busted (90 s sauber bleiben → Criminal-Profile −10; Rückfall/Wanted >0 widerruft sofort, HUD Slot 690, persistiert; kein Heat-/Bail-Malus). Widerstand/Resisting Arrest (GTA IV/V/VI): loslaufen während des Festnahme-Countdowns bricht ihn ab, erhöht aber die Fahndung um +1★ (Bandmitte, decay-robust, 2-s-Cooldown, nur zu Fuß). Rehabilitation/Sozialstunden auf der Wache (E-Menü, €80): Criminal-Profile −20 + 2 Spielstunden; Irredeemable permanent → verweigert** | ✅ |
| Wanted abbauen | **Phase 23: stufenabhängiger Decay 30/45/60/75/90 s pro Stern (GTA-V-Tabelle)**, Flucht-Auftrag, Polizei-Bestechung (€300) | ✅ |
| Verhaftung (Busted) | **Phase 27: ArrestService** — Stillstand-Verhaftung zu Fuß (1–2★, Officer ≤3 m) und im Wagen (60 s Verfolgung ohne Cop-Treffer + ≤10 m), 3-s-Countdown mit HUD, Kaution €100×Level, Munition weg, Revier-Respawn (3 Berliner Wachen), Statistik persistiert (GTA: Busted = nächste Station + Bail + Ammo/Armor konfisziert) | ✅ |
| Verbrechen melden | NPC-Tod/Explosion/Schuss → Heat + danger_event | ✅ |

## Missionen & Story
| GTA5 | SPREE-SANDBOX | Status |
|---|---|---|
| Aufträge mit Zielen | 11 feste Aufträge, 4 Typen (Lieferung/Ziel/Sabotage/Flucht), inkl. Mehrstopp-Kurierroute | ✅ |
| Missionsmenü | `M`, Liste mit Bezirk/Typ/Belohnung, Minimap-Ziel | ✅ |
| „Mission Passed"-Screen | Goldener Titel + Belohnung + RESPEKT, blendet ein/aus | ✅ |
| Cash-Belohnung | €300–650 pro Auftrag + Komponenten | ✅ |
| Auftragsketten/Story-Charaktere | **3 Kiez-Bosse** (Murat/Ronny/Jenny) mit je 2 Kapiteln = die 6 Aufträge als Kette; Anruf → Briefing-Cutscene → Auftrag → nächstes Kapitel | ✅ |
| Heists (Setup → Finale → Payout) | **Phase 24: „Der Große Kiez-Coup"** — KiezFon „Lasse" (Planungsbrett), Unlock nach 6 Story-Aufträgen. **3 Setups** (Fluchtwagen ins Versteck / Bohrer+Masken Werkstatt / KaDeWe ausgucken) → **Finale** (KaDeWe-Juwelier-Etage = Jewel Store Job, Tresor bohren 6 s → Beute → 4★ → Flucht Versteck). Payout **€50000 × 85 %** (Crew-Cut 3×5 %) = €42500, **Elite +€5000** (<5 min + lebendig), Fahndung verfällt, Replay nach 1 Tag Cooldown (GTA-V-Heist-Struktur) | ✅ |
| Cutscenes (Letterbox + Untertitel) | Kinobalken, Sprecher + deutsche Dialog-Untertitel (Simlinerisch sekundär), **Kamerafahrt** (wide/close/low), `E` weiter, Auto-Advance, Kamera-Rückgabe | ✅ |
| Story-Fortschritt persistiert | `story_progress` pro Kontakt im Spielstand | ✅ |
| Zufalls-Events | **Überfall/Tramper/Panne/Bike-Diebstahl/Geldtransporter** auf den Straßen, blauer/roter Blip, Auslösung durch Annäherung, Einweg pro Typ + Persistenz; Überfall zurückgeben (€120, kein Wanted) vs. behalten (€600 + Wanted); **Bike-Diebstahl** (€200, kein Wanted), **Geldtransporter** (€1500 + Wanted 2) | ✅ |
| Street-Races | **AVUS-Kiez-Rundkurs** (8 geordnete Tore, kein Abkürzen), Einfahrt-Start im Auto/Bike, Countdown, Start-Sprung-Strafe (+5s), Zeitmessung, Gold/Silber/Bronze nach Zeit (€1000/600/300), Bestzeit persistiert, Abort bei Aussteigen/Zeitlimit. **Phase 19: 2 Runden, 2 KI-Gegner (Transform-animiert), Platzierung + €500 Sieg-Bonus, Medaillen für 2 Runden (95/120/150s), Siege persistiert** | ✅ |
| Renn-Serien | **Phase 21:** Championat über **3 wählbare Kurse** (AVUS-Kiez-Ring, Tempelhof-Sprint, Tiergarten-Runde) via KiezFon „Renn-Serie"; Punkte je Platz (10/6/3), nach 3 Rennen Champion (≥20 Punkte) +€1500 sonst €300 Teilnahme, Reset; jedes Startfeld hat ein Schild; ohne Serie bleibt der Kiez-Kurs (P18/P19-kompatibel), Serien-Fortschritt persistiert | ✅ |
| Rettungsdienst (Paramedic) | **Rettungsleitstelle** im KiezFon: RTW spawnt + Fahrer steigt ein, Patient abholen (blau, +20s Zeitbonus) → Charité liefern, Belohnung **50×Level²**, jede Stufe weiter weg, Fehlschlag bei Timeout/Aussteigen (zurück auf Stufe 1), Statistik persistiert | ✅ |
| Feuerwehr (Firefighter) | **Feuerwehr-Leitstelle** im KiezFon: roter Wagen (mit Leiter) spawnt + Fahrer steigt ein, **Wasserkanone per LMB halten** löscht nächstes Feuer in 20 m (blauer Strahl), pro Feuer +12s Zeitbonus, Stufen mit mehr Feuern, Belohnung **50×(Stufe+1)²** (€200/450/800…8450), Fehlschlag bei Timeout/Aussteigen, Statistik persistiert. Flammen = prozedurale emissive Kegel (keine Partikel/Lichter). **Phase 22: Feuer breiten sich alle 8 s aus (bevorzugt auf Fahrzeuge, Brand wandert mit + brennt nach 30 s aus, max. 2 Generationen/12 Feuer), Rauch-Säule als 1-Mesh-Quad-Säule (weiterhin keine Partikel/Lichter)**. **Phase 27: Funktionale Drehleiter (LadderLib) — Taste L schaltet Stufe 0–3 durch (telescoping Mesh am LFW), jede Stufe +2.5 m Sprüh-Höhe und +4 m Reichweite (20→24→28→32 m), löscht weiter entfernte/höher gelegene Herde; ersetzt die starre Leiter-Deko** | ✅ |
| Polizei-Nebenjob (Vigilante) | **Phase 21:** KiezFon „Polizei-Revier" → Polizeiwagen (Blaulicht) spawnt + Fahrer steigt ein, **fliehendes Verbrecher-Auto** (rot, Transform-animiert) jagen, im Fang-Radius (10 m, 2 s) halten = verhaftet; **12 Stufen**, Belohnung **50×n²** (€50…7200) + €2000 Legend-Bonus nach Stufe 12, Zeitlimit sinkt/Tempo steigt, Aussteigen=Abbruch, Fail→Reset Stufe 1, Statistik persistiert (GTA Vice City) | ✅ |
| Taxi-Nebenjob (Fahrgast-Bewertung) | **Phase 21:** KiezFon „Taxi-Schicht" → du **fährst** das Taxi (beige), Fahrgast abholen→Ziel liefern; Fahrpreis nach Distanz, **Trinkgeld wächst mit Serie** (Deckel 10), **1–5 Sterne** aus Restzeit+Schaden (Crashes), gute Fahrt (≥4) hält Serie/schlechte (≤2) bricht sie, Aussteigen=Schichtende, Fahrten/Serie/Ø-Sterne/Verdienst persistiert (GTA V Taxi Work) | ✅ |
| Abschlepp-Nebenjob (Towing/Pulling Favors) | **Phase 23:** KiezFon „Abschleppdienst Kreuzberg" → oranger Abschleppwagen, rückwärts an Pannenwagen (≤6,5 m, langsam) = eingehakt (folgt eingefroren), Abgabe **Werkstatt Kreuzberg** bei Stillstand, Belohnung **50×(Stufe+1)²** (€200/450/800…), Haken löst bei >12 m/s, Aussteigen=Abbruch, Statistik persistiert (Tonya-Rezept). **Phase 28: Seilwinde (WinchLib) — LMB halten zieht das Pannenauto aus ≤15 m mit 4 m/s heran (Kabel-Mesh), bis es in Haken-Reichweite (6,5 m) ist und automatisch greift; echtes Heranziehen statt nur Hinterherfahren** | ✅ |
| Anhänger (Tow Hitch/Trailer) | **Phase 25: Kiez-Spedition** — KiezFon „Kiez-Spedition" → Cargo-Anhänger (neue Fahrzeuggattung, 2 Draw Calls), beliebigen Wagen rückwärts ≤4 m bei ≤3 m/s = automatisch eingehängt (GTA Tow Hitch), folgt kinematisch 5,5 m, Fracht zur blauen Zone bei Stillstand → **40×(L+1)²** (€160/360/640…), Aussteigen hängt ab (Job läuft weiter), Ruck >16 m/s reißt Haken ab, Zeitlimit 120+20 s/Level, Statistik persistiert | ✅ |
| Bootstrailer (GTA 6 Hitch) | **Phase 26: Boots-Spedition** — KiezFon „Boots-Spedition" → Trailer mit Boot (Boot auf Trailer **nicht besteigbar**, GTA-6-Regel), Wagen hängen ≤4 m/≤3 m/s, zur blauen Wasserzone (≤14 m/Stillstand) → Boot zu Wasser (frei fahrbar), zurück an Trailer ≤7 m/≤2 m/s = aufgeladen (**Zwei-Wege-System**), gelbe Depotzone Reederei Treptow ≤9 m → **60×(L+1)²** (€240/540/960…), Zeit 150+25 s/Level, Aussteigen hängt ab (Job läuft), Statistik persistiert | ✅ |
| Kurier-Nebenjob (Courier/Pizza Boy) | **Phase 24:** KiezFon „Kiez-Kurier" → gelbes Moped + Paket-Rack, Pakete in gelbe Ringe liefern (einfahren <16 m/s), **4 Level** (3/4/5/6 Ziele, 3/5/5/10 min), **20-s-Absteige-Karenz**, Zahlung = Zeitbonus + €100/Restpaket, nach Level 4 **Depot-Asset €2000/Tag** am grünen Ring abholen (GTA-SA-Courier-Rezept), Statistik persistiert | ✅ |
| Bootsverleih/Charter | **2 Reederei-POIs** (Hafen Treptow, Friedrichshagen): Boot mieten €250, Charterbescheinigung €400, Lieferung €150 | ✅ |

## Gang / Crew
| GTA5 (bzw. SA) | SPREE-SANDBOX | Status |
|---|---|---|
| Gangmitglieder rekrutieren | `G` auf Zivilist → bis zu 3 Mitglieder | ✅ |
| Folgen in Formation | FOLLOW-Modus, Formation hinter dem Spieler | ✅ |
| Kämpfen für Spieler | Gemeinsames Ziel: Polizei bei Wanted + markierte Feinde | ✅ |
| Entlassen | `G` auf Mitglied → entlassen | ✅ |
| Gang-Icons im HUD | 3 grüne Punkte an der Minimap-Oberkante | ✅ |
| Crew im Fahrzeug | Mitglieder steigen mit ein, sitzen sichtbar auf Sitzen, fahren mit und steigen beim Ausstieg wieder aus (folgen dann); nach Schnellreise teleporten sie hinter den Spieler | ✅ |

## Öffentliche Verkehrsmittel
| GTA5 | SPREE-SANDBOX | Status |
|---|---|---|
| Zug/Metro benutzbar | U8 + S-Bahn: echte Linien, halten, Türen, Ein-/Aussteigen `E`. **Phase 23: Tram M10 als fahrbare Schiene — 3.072-m-Schleife, 8 Stationen (Hauptbahnhof/Warschauer Str. …), KI bremst + hält 4 s, `E` kapert die Tram (W/S entlang Schiene), unzerstörbar + Crush-Zone wie GTA-Metro** | ✅ |
| Fahrt mit Kamera | Spieler an Zug gekoppelt, Welt streamt mit | ✅ |
| Fahrpreis | €4 (U) / €5 (S) beim Einsteigen, Sperre bei zu wenig Geld | ✅ |
| Schnellreise | Bahnhof/U-Bahn/BER-Menü (€4/5/89), bei Fahndung 4+ gesperrt | ✅ |
| Bus/Taxi | **BVG-Bus** (M41/100): feste Haltestellen, Tür-Interlock, Ein-/Aussteigen `E`, Fahrkarte €2; **Taxi** (KiezFon „Taxi-Zentrale"): fährt vor, Skip-Trip ans POI, Distanz-Fahrpreis (€3 + €2/km), Pleite-Sperre | ✅ |
| Flughafen-Flug | BER-Schnellreise ✅; **steuerbares Flugzeug ✅** (Auftrieb/Stall/Selbstaufrichtung, Startlauf, Fahrwerk, Absprung, Crash); **Hubschrauber ✅** (Kollektiv/Zyklisch/Heckrotor, Schwebeflug, Selbst-Nivellierung, Absprung, Landung/Crash) | ✅ |
| Flugschule / Sprungmissionen | **Rundflug** (5 Ringe durchfliegen, Flugzeug oder Heli, €800) + **Präzisionssprung** (Freifall → Schirm → Matte, Gold/Silber/Bronze nach Distanz) am Tempelhofer Feld, persistiert | ✅ |

## Fahrzeuge
| GTA5 | SPREE-SANDBOX | Status |
|---|---|---|
| Autos fahren/Einsteigen | Raycast-Wheel-Fahrzeug, Drift, Federung, `E` Einsteigen | ✅ |
| KI-Verkehr | TrafficManager Spurfolge/Despawn | ✅ |
| Polizei-Fahrzeuge | POLICE-Modus, Verfolgung, Ramm, Lichtdach | ✅ |
| Fahrzeug-Upgrades/Lackierung | **Kiez-Customs** (2 Werkstätten, `E` am Tresen): Motor 3 Stufen (+25 % Schub/Stufe, €400/900/1800), Panzerung 2 Stufen (+250 kg, €600/1400), **8 Lackfarben** (€150), Original-Lack gratis. **Phase 24: Panzerfeste Reifen (Bulletproof Tires) €4000 — immun gegen Nagelstreifen/Kugeln/Feuer (GTA-V-Preis), Reifen-Reparatur €150 bei Platzer, im Upgrade-Block persistiert**. **Phase 25: Low-Grip-Reifen €500 (GTA Online LS Car Meet) — halbiert Hinterachs-Haftung (Drift), Reifenrauch in 9 Farben €1000–2500 (GTA Tire Smoke) — Burnout bei Handbremse+Tempo, Drift-Rauch bei Low-Grip+Lenkung, 1 Mesh/Wagen (kein GPU-Partikel), beide persistiert**. **Phase 26: Neon-Unterboden (Kit €1500 + Farbe €650, 8 Farben, GTA-V-Preise) — 1 emissives Quad, KEIN echtes Licht (iGPU); Felgen-Kategorien Sport €800/Chrome €1200/Offroad €1000/Lowrider €900/Serie gratis (GTA-Felgen-Typen, kosmetisch + Offroad-Radius), statisch geteilte Materialien, beide im Upgrade-Block persistiert**. **Phase 27: Xenon-Scheinwerfer €650 (8 Farben = Neon, 2 emissive Quads vorn in 1 Mesh, KEIN Licht) + Wunschkennzeichen €600 (GTA-Online-Preis; Text A–Z/0–9/Space max 8 Zeichen, sanitize, weiße Platte + Label3D hinten), beide im Upgrade-Block persistiert**. **Phase 28: Lowrider-Hydraulik (GTA Benny's) — 3 Stufen Standard €3000/Custom €7000/Competition €15000, B tippen = Hop (Aufwärts-Impuls), B halten + WASD = Tilt (Drehimpuls), höhere Stufe = stärker, KEIN Top-Speed-Effekt, im Upgrade-Block persistiert** | ✅ |
| Mechaniker holt Auto | Kalle im KiezFon liefert Personal-Wagen zum Spieler (€200); Werkstatt-Menü liefert ihn vor die Tür | ✅ |
| Upgrades persistiert | pro `vehicle_id` im Spielstand, beim Laden wieder aufgetragen | ✅ |
| Motorräder/Boote/Flugzeuge/Helis | **Boote ✅** (4-Ponton-Auftrieb, Ruder, Ein-/Ausstieg, Tempolimit/Charter/Nachtverbot, 2 Ausflugsschiffe mit Vorfahrt); **Flugzeug ✅** (Flugplatz Tempelhof, Startbahn 09); **Motorrad ✅** (Kurvenneigung θ=atan(v²/(g·r)), Selbstaufrichtung, Wheelie, sichtbarer Fahrer, Ein-/Ausstieg, Abwurf bei Crash); **Hubschrauber ✅** (Helipad Tempelhof, Kollektiv/Zyklisch/Heckrotor, Schwebeflug bei ~53%, Selbst-Nivellierung, Rotor-Meshes, Absprung, weiche/harte Landung) | ✅ |
| Garage / Hangar (Fahrzeuge speichern) | **Kiez-Garage** im KiezFon: parkendes Fahrzeug einlagern (Snapshot Typ/ID/Upgrades/Lack bzw. Zustand + despawn), herausholen mit vollem Zustand, **6 Slots**, kein KI-Verkehr, Roster persistiert. **Phase 19: auch Hubschrauber + Flugzeuge (Hangar), durchsucht zusätzlich Gruppe `plane`** | ✅ |
| Panzer (Rhino) | **Phase 22: Kiez-Warstock** (KiezFon): Rhino €250.000, Lieferung vor den Spieler, Besitz persistiert + kostenlose Ersatzlieferung. 12 t, ~43 km/h, **Maus-Zielen** (Turm/Rohr folgen der Kamera konvergent), **LMB = Explosivgranate** (70 m/s gerade Linie, Radius 8 m, Nachladen 2,5 s), **Ketten zermalmen Autos** (Impuls + Brand mit 30-s-Ausbrennen) und plätten Fußgänger (Area-Crush-Zone), **95 % Kugelschutz / 2–4 Explosionstreffer** | ✅ |
| Bewaffnete Boote (Weaponized Dinghy/Predator) | **Phase 22:** Bug-MG-Turm (±45° Arc, 1 Mesh), **LMB-Hitscan** aus der Helm-Kamera mit Distanz-Abfall, **Überhitzung nach 13 Schüssen → 3 s Sperre** (Predator-Rezept), Fahrleistung identisch zur Basis (40 PS). WarStock-Kauf €90.000 oder Reederei-Miete €650 (Charter nötig) | ✅ |

## HUD / UI (GTA5-Layout)
| GTA5 | SPREE-SANDBOX | Status |
|---|---|---|
| Minimap unten links | ✅ mit Health-Balken (grün) + Gang-Icons | ✅ |
| Geld oben rechts (grün) | €-Anzeige, Signal-aktualisiert | ✅ |
| Börse / Aktienmarkt (LCN/BAWSAQ) | **Phase 31: KiezFon-Tab „Börse" — 8 Ticker an 2 Börsen (LCN offline/missionsgetrieben, BAWSAQ volatiler), Mean-Reversion + Noise, Missions-Schock (Gewinner +18 % / Verlierer −14 %, GTA-Lester-Rezept), Kauf/Verkauf (+1/−1 je Ticker), Depot-Wert-Kopf, Kurse + Portfolio persistiert (GTA V LCN/BAWSAQ)** | ✅ |
| Wanted-Sterne oben rechts | 5 Sterne, Farb-Eskalation | ✅ |
| Waffe + Munition oben rechts | Waffenname + Ammo/Zellen | ✅ |
| Gebietsname unten rechts | Bezirks-Popup, blendet bei Wechsel ein/aus | ✅ |
| Auftragsziel über Minimap | Objective-Label unten links | ✅ |
| Pause-Menü mit Stats | Geld/Aufträge/Gang/Spielzeit/Ort | ✅ |
| Telefon (Pfeil hoch) | **KiezFon** (`P`, unten rechts): Tabs Kontakte/Aufträge, Spielzeit-Uhr, Anruf → Cutscene/Service, **Auftrag direkt annehmen** | ✅ |
| Einstellungen-Menü | Pause-Tab „Einstellungen": Sensitivitäts-Slider + Invert-Y-Checkbox, **im Spielstand persistiert** | ✅ |
| Pause-Menü mit Tabs | `Esc` → Karte / Statistik / Einstellungen (GTA5-Tab-Leiste) | ✅ |

## Grafik
| GTA5 | SPREE-SANDBOX (iGPU-Budget) | Status |
|---|---|---|
| Texturierte Fassaden | Fenster-Raster + Normal-Maps + Nacht-Emission (Altbau/Platte) | ✅ |
| Materialien mit Tiefe | Normal-Maps auf Beton/Asphalt/Backstein/Putz. **Phase 32: echte CC0-Albedo+Normal-Maps (256²/128²) auf allen natürlichen Oberflächen (Asphalt/Beton/Backstein/Putz/Holz/Metall/Rost/Gras/Dach/Flussbett/Boot/Waffen/Vegetation), geteilt, Runtime-Load, ~391 KB Repo, 0 neue Draw Calls** | ✅ |
| Freie Textur-Assets (CC0) | **Phase 32: 14 kachelbare CC0-1.0-Maps aus `andrewnakas/skate-base-cc0-pack` fest im Repo (`assets/textures/` + CREDITS.md), Colour 256² (128-Farb-Palette, kein Dithering) + Normal 128², Budget < 420 KB; GDScript bleibt 100 % eigen** | ✅ |
| PBR-Texturen (Roughness/Metallic) | **Phase 34: scan-basierte ambientCG-CC0-PBR-Maps für Asphalt/Beton/Backstein/Putz/Metall + Parkwege. Phase 35 (HL2): auf 512² Albedo/Normal + 256² Roughness gehoben, Holz-Set mit AO-Map ergänzt (20 PNGs ~5,1 MB, `assets/textures/pbr/` + CREDITS.md). Realistischer Glanz + Crevice-Tiefe, geteilt → 0 neue Draw Calls, iGPU-sicher** | ✅ |
| HL2-Grafikziel (Normal/Specular/AO/HDR) | **Phase 35: Half-Life-2/Source-Look iGPU-sicher angenähert — 512²-Normal-Maps + vertieftes Relief, Roughness/Metallic (Phong-artige breite Highlights), AO-Map (≈ baked Radiosity), Sky-Reflections auf Metall (= $envmap-Cubemap), FILMIC-Tonemapping + entsättigter Industrie-Ton (sat 1.06/Kontrast 1.08), Distanz-Fog (0.0042). Kein Echtzeit-GI/SSR/SSAO. Detail-Recherche docs/PHASE35_RESEARCH.md** | ✅ |
| Hauptcharakter-Skin | **Phase 35: skulpturaler, nicht-blockiger Hero-Körper (gerundete Limbs, Ei-Kopf mit Gesicht, Hände/Stiefel) statt Boxen, Stoff-/Haut-Normal-Relief. Geteiltes 10-Bone-HumanoidRig bleibt → Gore/Outfit/Aim-IK/Ragdoll unverändert. CC0-GLB-Kandidaten (Polygonal Mind 100 Avatars) für Voll-Modell dokumentiert** | ✅ |
| Low-Poly-Modelle (Menschen/Waffen/Fahrzeuge) | **Phase 33: 8 CC0-1.0-GLBs (Kenney/Quaternius, `Touhid-HZ/shooter-asset-library`) fest im Repo (`assets/models/` + CREDITS.md, ~825 KB). SkinLib lädt zur Laufzeit (GLTFDocument), merged zu 1 Mesh + Vertex-Color-Baking (1 Draw Call/Modell), normalisiert aufs Spiel. Fahrzeuge: Karosserie-Skin (Sedan/Polizei/Taxi), Collider/Räder/Physik/Paint bleiben. Menschen: Crowd-MultiMesh-Mesh (120 Passanten). Waffen: FP/TP-Skin mit Muzzle (Pistole/MP/Pump/AK), Werkbank bleibt modular** | ✅ |
| Fahrzeug-Modelle (Karosserie) | **Phase 33: echte Low-Poly-Karosserien statt 2-Box-Körper; Wunsch-Lack tönt das Vertex-Material, Standard-Lack zeigt die Modell-Lackierung; Polizei-Livery im Modell** | ✅ |
| Realistische Menschen (keine Blocky) | **Phase 34: 4 realistische, durchgehende Scitizia-Menschen (CC0-1.0, `kayquer/scitizia-pessoas-64`, ~1,2k Tris, eingebettete 256×512-PNG-Textur, Männer/Frauen/Alt/Jung) ersetzen die Kenney-Blocky-Figur. Animationen gestrippt (~695 KB), SkinLib-Textur-Pfad (UV+Textur bleiben), Crowd = 4 MultiMesh-Varianten (1 Draw Call/Variante), 120 Passanten Round-Robin. Assets gesamt 2,40 MiB < 4-MiB-Budget** | ✅ |
| Himmel + Sonne | ProceduralSkyMaterial, Tag/Nacht-Farben. **Phase 34: schärfere Sonnenscheibe (sun_angle_max 8, sun_curve 0.06) + besserer Boden-Horizont, rein visuell (kein neues Licht/Post-Prozess)** | ✅ |
| Kantenglättung | 2× MSAA + 4× Aniso + lineare Mipmaps | ✅ |
| Straßendetails | Mittelstrich-Dashes + Laternen (emissiv). **Phase 31: Bordsteine (Concrete, 1 Mesh/Chunk), weiße Spurkanten, Zebrastreifen an Kreuzungen, Street-Props (Hydrant/Bank/Mülleimer/Fahrradständer/Kübel) — statische Merge-Geometrie, 0 Per-Frame-Kosten** | ✅ |
| Fußgänger-Belebung | **Phase 31: Tagesplan-Dichte (Nacht 0.30 / Tag 0.80 / Rush 1.00, Rush 7–10 + 16–19 Uhr) für NpcPool (Cap 16) + TrafficManager (Cap 10); 120 Fern-Passanten (Schatten aus, 4 Hz, Ring 40–120 m). **Phase 34: 4 realistische Scitizia-Varianten in 4 MultiMeshes (1 Draw Call/Variante, Round-Robin) statt einer Blocky-Figur — lebendige Vielfalt.** Berlin füllt sich zur Rush-Hour, leert sich nachts** | ✅ |
| Farb-Punch | Tonemap FILMIC + Sättigung 1.12 / Kontrast 1.05 | ✅ |
| Echte GI/SSR | ⬜ (auf iGPU verboten — bewusste Stil-Entscheidung) | ⬜ |

## Persistenz & Ökonomie
| GTA5 | SPREE-SANDBOX | Status |
|---|---|---|
| Spielstand | `user://save.bin`, Autosave 30 s + Pause + Close + F5/F9 | ✅ |
| Geld verdienen/ausgeben | Aufträge/Shops/Bestechung/Heilung/Fahrkarten/**Tuning/Wagenlieferung** | ✅ |
| Inventar persistiert | Komponenten + Waffen-Locker + Spielzeit + **Story-Fortschritt + Fahrzeug-Upgrades + Einstellungen** | ✅ |
| Immobilien kaufen | **8 Objekte** mit „Zu verkaufen“-Schild, Kaufpreis/Wochenrate/Break-even im Menü, automatische Wochenmiete, Verwahrlosung + Instandhaltung, Safehouse-Respawn, Verkauf zu 60 %. **Phase 19: Werkstatt-Besitz gibt −25 % Tuning-Rabatt bei Kiez-Customs (Motor/Panzerung/Lack), im Menü angezeigt + automatisch abgezogen**. **Phase 22: Hangar-Kauf spawnt persönlichen Heli + Flieger direkt vor dem Tor (Verkauf entfernt sie, Besitz wird geladen); 2 neue Werkstätten — Havel-Schrauber Spandau (€58k) + Platten-Schmiede Marzahn (€54k) — neben den Tuning-Buden, geben automatisch den Rabatt**. **Phase 25: Safehouse-Upgrades am Makler (GTA-Online-Mansion-Rezept) — Garage €8000 (Personal-Wagen am Safehouse, zieht bei Wechsel mit), Waffenkammer €12000 (Magazin-Refill), Sanitätsstation €6000 (volle Heilung); Benefits in 8 m Nähe mit 30 s Cooldown, Verkauf entfernt Upgrades, persistiert**. **Phase 26: Safehouse-Innenräume — aktives Safehouse wird im begehbaren POI-Raum möbliert: Bett (E) = heilen + speichern + 6 h Zeit vorspulen (GTA Michael), bei Fahndung blockiert; Waffenschrank (E) = Magazin voll; advance_hours schaltet echte Zeit vor (Miete korrekt), Wechsel/Verkauf räumt Möbel ab, Besitz wird geladen**. **Phase 27: Kleiderschrank (E) = Kiez-Look wechseln (Standard/Blau/Rot/Grau/Grün, geteiltes Material auf Player-Rig, NPCs unberührt, persistiert) + TV (E) = 1 h Zeitvertreib (advance_hours, Miete korrekt); Möbel in bestehenden 3 Buckets, 2 neue Spots**. **Phase 28: Deko-Paket €4500 am Makler (GTA-Online-Interior-Stil) — Wandbilder, Topfpflanzen, Teppich + emissive Stehlampe (kein Licht), wird im möblierten Innenraum ergänzt, nur bei Besitz + aktivem Safehouse, persistiert** | ✅ |

## Fazit
Die Anwendung ist ein **spielbarer GTA-Klon auf Berlin-Basis**: Open World mit
bezirksidentität, begehbaren Orten, Verkehr, Polizei/Wanted, Aufträge mit
„Mission Passed", Waffenrad + Werkbank, **benutzbaren Bahnen**, **Gang-Rekrutierung (3)**,
**Vollkarte + KiezFon + Pause-Tabs**, **Fahrzeug-Tuning**, **Story-Cutscenes**
und GTA5-HUD-Layout — alles bei 60-FPS-iGPU-Budget und 100 % prozeduralem Code.
**Phase 11 hat geschlossen:** Vollkarte, Telefon-UI, Einstellungen-Panel,
Story-Charaktere/Auftragsketten, Cutscene-Kamera, Fahrzeug-Upgrades/Lackierung.

**Phase 12 hat geschlossen:** Red-Faction-artige Zerstörung (Kiez-Mod)
und Berliner Detailgrad (Ortsteile, benannte Straßen, Dächer/Balkone,
Straßenmöbel, 6 Wahrzeichen, 8 POIs).

**Phase 13 hat geschlossen:** Schwimmen/Tauchen mit Luft/Lunge/Ertrinken,
befahrbare Gewässer mit Ponton-Booten, Berliner Schifffahrtsregeln
(Tempolimit, Fahrrinne, Charterbescheinigung, Nachtverbot, Vorfahrt der
Ausflugsschiffe), Reederei/Bootsverleih, treibende Trümmer — und die
fehlende Boden-Kollision der offenen Welt.

**Phase 14 hat geschlossen:** Kampf-Feel — Deckungssystem mit
Peek/Blindfeuer, Cover-to-Cover und **zerstörbarer** Deckung (Verzahnung
mit dem Kiez-Mod aus Phase 12), Ziel-Assist mit getrenntem Sichtstrahl
und einstellbarer Stärke, Granaten mit geteilter Flugrechnung für
Vorschau und echten Wurf. Deckung blockiert NPC-Schüsse **physikalisch**
statt über Trefferchancen — der bestehende Raycast der NPC-KI macht das
gratis, und der Test beweist es mit einem Kontrollschuss.

**Phase 15 hat geschlossen:** Luft & Eigentum — steuerbares Flugzeug mit
echter Aerodynamik (Auftrieb, Strömungsabriss, Selbstaufrichtung durch
Widerstand hinter dem Schwerpunkt), Flugplatz mit Startbahn, Absprung in
den Freifall, Fallschirm mit Öffnungszeit/Mindesthöhe/Flare/Einweg-Regel,
Landeprognose aus derselben Rechnung — und sechs kaufbare Immobilien mit
Wochenmiete, Verwahrlosung und Safehouse-Funktion.

**Phase 16 hat geschlossen:** Straße & Zufall — Motorrad mit echter
Kurvenneigung (θ=atan(v²/(g·r)), eine Wahrheit in `BikeLib` für Physik und
HUD) plus Wheelie und Selbstaufrichtung, befahrbare BVG-Busse mit
Haltestellen/Tür-Interlock/Fahrpreis, Taxi-Zentrale im KiezFon mit
Distanz-Fahrpreis und Skip-Trip, Zufalls-Events (Überfall mit
zurückgeben-vs-behalten-Moralwahl, Tramper, Panne) als Einweg pro Typ mit
Persistenz — und die Gang-Crew fährt jetzt sichtbar im Fahrzeug mit.

**Phase 17 hat geschlossen:** Hubschrauber & Luftmissionen — ein
Hubschrauber mit echter Rotor-Physik (Kollektiv für Auftrieb, Schwebeflug
bei ~53 %, Zyklisch für Horizontalflug, Heckrotor fürs Gieren,
Selbst-Nivellierung), Auftrieb **zentral** angegriffen damit er nicht
unkontrolliert rollt; eine **Flugschule** am Tempelhofer Feld mit Rundflug
(5 Ringe, Flugzeug oder Heli) und Präzisionssprung (Freifall → Schirm →
Matte, Gold/Silber/Bronze nach Distanz zum Zentrum); zwei neue
Zufalls-Events (**Bike-Diebstahl** €200 ohne Fahndung, **Geldtransporter**
€1500 + Fahndung 2). Heli und Ringe streamen nur in Nähe / nur im Kurs,
das Helipad wird von der Chunk-Bebauung freigehalten.

**Phase 18 hat geschlossen:** Rennen, Garagen & Rettungsdienst — ein
**AVUS-Street-Race** mit 8 geordneten Checkpoints (kein Abkürzen),
Einfahrt-Start im Auto/Bike, Countdown, Start-Sprung-Strafe, Zeitmessung
und Gold/Silber/Bronze-Medaillen mit persistenter Bestzeit; eine
**Kiez-Garage** (6 Slots) zum Einlagern/Herausholen persönlicher
Autos/Bikes mit erhaltenen Upgrades/Lack; und ein **Paramedic-
Rettungsdienst** (Krankenwagen + Patient abholen → Charité, Belohnung
50×Level², Zeitlimit, Fehlschlag bei Timeout/Aussteigen). Tore, RTW und
Patient sind nur bei Aktivität geladen; das einzige immer präsente
P18-Objekt ist das AVUS-Schild.

**Phase 19 hat geschlossen:** Feuerwehr, KI-Rennen & Hangar-Garage — ein
**Firefighter-Nebenjob** (roter Feuerwehrwagen, Wasserkanone per LMB,
prozedurale emissive Flammen ohne Partikel/Lichter, Zeitbonus pro Feuer,
Stufen mit Belohnung 50×(Stufe+1)², Fehlschlag bei Timeout/Aussteigen);
**KI-Rennen** mit 2 Runden, 2 Transform-animierten Gegnern, Platzierung und
€500 Sieg-Bonus (Medaillen jetzt für 2 Runden); die **Hangar-Garage** lagert
auch Hubschrauber und Flugzeuge ein (durchsucht die Gruppe `plane`); und
**Werkstatt-Besitz** gibt −25 % Tuning-Rabatt. Feuerwehrwagen, Flammen,
Wasserstrahl und KI-Gegner existieren nur bei Aktivität — Phase 19 fügt
**keine einzige** immer geladene Surface hinzu (+0,3 MB RAM / +2 Nodes).

**Phase 20 hat geschlossen:** Realistischer Maßstab, Terrain, Vegetation &
Parks — ein **dokumentierter Kartenmaßstab** (1:4 horizontal, 1:2,6 vertikal)
mit maßstäblich korrigierten Wahrzeichen; **Terrain** mit flachem Kern und
maßstäblichen Hügeln in Wald/Parks (Teufelsberg/Müggelberg/Kreuzberg) als
begehbare Heightmap mit Kantenglättung; **Vegetation** (Kiefer/Laubbaum/Busch/
Gras) als MultiMesh; die **12 größten Berliner Parks + Görlitzer Park** mit
echter PKS-Kriminalität 2024 (Index aus Taten/ha), Belebung (Jogger/Gassi/
Familien/Radler), index-skalierten Dealern/Polizei/Überfall-Events und Görli
als kbO (nachts geschlossen). Nur der aktive Park in Nähe wird detailliert;
Terrain/Vegetation streamen mit den Chunks. Details in `docs/PHASE20_RESEARCH.md`.

**Phase 21 hat geschlossen:** Nebenjobs, Renn-Serien, Jahreszeiten & neue Parks —
ein **Vigilante-Polizei-Nebenjob** (12 Stufen, 50×n², Verbrecher jagen/verhaften,
Aussteigen=Fail) und ein **Taxi-Fahrer-Nebenjob** (Fahrgäste abholen/liefern,
1–5 Sterne aus Zeit+Schaden, Trinkgeld-Serie); ein **Renn-Serien-Championat**
über 3 wählbare Kurse (Punkte 10/6/3, Champion-Bonus); **Jahreszeiten** (32-Tage-
Jahr, Laubwechsel/Gras-Färbung, Saison-Dichte) und zwei neue Parks mit echter
PKS 2024: **Mauerpark** (Flohmarkt So + Bearpit-Karaoke Sommer-So + Hinterlandmauer)
und **Viktoriapark** (begehbare Kreuzberg-Kuppel mit saisonalem Wasserfall Apr–Okt
+ Schinkel-Nationaldenkmal). Jobs/Serien/Specials sind nur im Einsatz aktiv,
Jahreszeiten färben nur geteilte Materialien. Details in `docs/PHASE21_RESEARCH.md`.

**Wichtigster Bestandsfund:** Der Spieler hatte **keinen Fallschaden**.
Ein Sturz vom Hochhaus war folgenlos, ein Fallschirm damit reine Dekoration.
Phase 15 baut zuerst den Fallschaden und dann den Schirm als dessen Antwort;
der Test beweist beides (Sturz ohne Schirm kostet HP, mit Schirm nicht).

**Phase 22 hat geschlossen:** Panzer, bewaffnetes Boot, Immobilien-Ausbau &
Feuer-Ausbreitung — der **Rhino** über den neuen KiezFon-Kontakt „Kiez-Warstock"
(Explosivgranate mit Maus-Zielen, Ketten-Crush mit Fahrzeug-Brand, 95 % Kugel-
schutz, Besitz + Ersatzlieferung); das **bewaffnete Boot** (Bug-MG mit ±45°-Arc,
Hitscan, Überhitzung nach 13 Schüssen — Kauf oder Reederei-Miete); der
**Immobilien-Ausbau** (Hangar-Kauf stellt persönlichen Heli + Flieger vor das
Tor, 2 neue Werkstätten mit P19-Rabatt, Katalog 8 Objekte); die **Feuer-
Ausbreitung** (alle 8 s im Einsatz, bevorzugt auf Fahrzeuge, max. 2 Generationen
/ 12 Feuer, Rauch-Säule als 1-Mesh-Quad-Säule ohne Partikel/Lichter, Fahrzeug-
Brände brennen nach 30 s aus). Leerlauf-Delta: **±0 Surfaces/Dreiecke/Shapes**,
+8 Nodes/+0,5 MB. Details in `docs/PHASE22_RESEARCH.md`.

**Wichtigster Bestandsfund (Phase 22):** `Gore._process` wies eine **befreite
Leiche einer typisierten Node-Variablen** zu (SCRIPT ERROR, sobald ein NPC per
queue_free statt Pool-Respawn verschwand) — jetzt Variant + is_instance_valid.
Außerdem: kinematic NPC-Kapseln, die in einer 12-t-Box klemmen, erzeugten
**Depenetrations-Spikes bis 500 m/s** — der Panzer plättet Fußgänger deshalb
über eine Area-Crush-Zone statt über Körperkontakt.

**Phase 23 hat geschlossen:** Tram/Polizei-Vertiefung/Abschleppdienst —
**Tram M10** (fahrbare 3.072-m-Schleife, 8 Stationen, KI-Bremsen + 4 s Halt,
kapern mit E, unzerstörbar + Crush), **Sperren ab 3★** (12/18/30 % Chance,
2/4 Polizeiautos, Nagelstreifen mit Reifenplatzer ×0,45 + Lenk-Zug,
Panzer/Tram immun), **stufenabhängiger Wanted-Decay** (30–90 s/Stern) und
**Abschleppdienst** (Haken + Werkstatt-Abgabe, 50×(L+1)², Statistik im Save).
Tests: phase23_test **PASS (19 Checks)**, Voll-Regression **23/23**,
Welt-Smoke EXIT 0. Leerlauf-Delta: **+5 Surfaces / +648 Dreiecke / +2 Shapes**,
+17 Nodes / +0,6 MB. Details in `docs/PHASE23_RESEARCH.md`.

**Wichtigster Technik-Fund (Phase 23):** `AnimatableBody3D.sync_to_physics =
true` verwirft Transform-Setzung außerhalb des Physik-Ticks (Tram blieb bei
(0,0,0)) — mit `false` steht die Tram sofort korrekt und schiebt RigidBodies
weiter über die Bewegungs-Delta-Geschwindigkeit. Und: statisch typisierte
Test-Variablen nie mit `is` gegen unverwandte Klassen prüfen (Parse Error).

**Phase 24 hat geschlossen:** Luft & Coup — **Polizei-Heli-Verfolgung**
(Police Maverick ab 3★, Orbit + Spotlight-Lock 2,5 s, 2 Schützen, 2. Heli
ab 5★, abschießbar → Trudeln + Wanted, Rückzug bei <3★), **panzerfeste
Reifen** (Bulletproof Tires €4000, Nagelstreifen-immun, Reparatur €150),
**Kiez-Kurier** (4 Level GTA-SA-Courier, 20-s-Karenz, Depot-Asset €2000/Tag)
und **Endgame-Heist „Der Große Kiez-Coup"** (3 Setups → KaDeWe-Finale,
Crew-Cut 15 %, Payout €42500 + Elite €5000, Unlock 6 Story-Aufträge).
Tests: phase24_test **PASS (20 Checks)**, Voll-Regression **24/24**,
Welt-Smoke EXIT 0. Leerlauf-Delta: **±0 Surfaces/Dreiecke/Shapes**,
+24 Nodes/+0,9 MB (drei Manager, alles andere spawnt bei Bedarf).
Details in `docs/PHASE24_RESEARCH.md`.

**Wichtigster Technik-Fund (Phase 24):** Godot 4.7.2 verlangt im
globalen Klassen-Cache pro Eintrag **`is_abstract` + `is_tool`** — ohne
diese Felder überspringt `script_language.cpp` jeden Eintrag (alle
globalen Klassen fehlen → Parse-Error-Kaskade). Und: Headless-Tests teilen
`user://` — ein Test-Save verfälscht die Perf-Probe (Spieler am Versteck
statt Default-Spawn → +70 Surfaces Streaming-Varianz). Save vor Messung löschen.

**Phase 25 hat geschlossen:** Eskalation & Chrom — **SEK/NOOSE ab 4★**
(1 Team = Wagen + 2 gepanzerte Officer, Body Armor 2.5× HP, Carbine
12/0.6 s, 5★ 2 Teams, Rückzug <4★), **Drift-Tuning** (Low-Grip €500 halbiert
Haftung, Reifenrauch 9 Farben €1000–2500 als 1-Mesh-Burnout), **Anhänger**
(Kiez-Spedition: Tow Hitch ≤4 m/≤3 m/s, kinematisches Folgen, Abgabe
40×(L+1)², Abhängen jederzeit) und **Safehouse-Upgrades** (Garage €8000/
Waffenkammer €12000/Sanitätsstation €6000, Benefits 8 m/30 s Cooldown).
Tests: phase25_test **PASS (24 Checks)**, Voll-Regression **25/25**,
Welt-Smoke EXIT 0. Leerlauf-Delta: **±0 Surfaces/Dreiecke/Shapes**,
+7 Nodes/+0,4 MB (zwei Manager, alles andere spawnt bei Bedarf).
Details in `docs/PHASE25_RESEARCH.md`.

**Wichtigster Technik-Fund (Phase 25):** Gore belebt Leichen nach 40 s
wieder (`respawn()` im Corpse-TTL) — eigene Einheiten außerhalb des Pools
(SEK-Officer) müssen **vor** dem TTL entfernt werden (20 s), sonst
respawnt ein Zombie-SEK mit zurückgesetztem Armor. Und: RigidBody3D hat
kein `get_slide_collision_count()` (das ist CharacterBody3D) — Crash-
Erkennung läuft über `body_entered` wie beim TowService.

**Phase 26 hat geschlossen:** Wasser & Zuflucht — **SEK-Tränengas**
(Deckung + Officer ≤20 m → Wolke 4 m/6 s, 3 DoT/0.5 s, Deckung zwangsweise
verlassen, max 2), **Neon-Unterboden** (Kit €1500 + Farbe €650, 8 Farben,
1 Quad kein Licht) + **Felgen-Kategorien** (5 Stile €800–1200, geteilte
Materialien), **Boots-Spedition** (GTA-6-Hitch: Boot auf Trailer nicht
besteigbar, Launch an der Spree, Zwei-Wege-Aufladen, Depot Reederei
Treptow, 60×(L+1)²) und **Safehouse-Innenräume** (Bett heilt/speichert/
6 h vor — bei Fahndung blockiert, Waffenschrank lädt nach).
Tests: phase26_test **PASS (23 Checks, 0 Errors)**, Voll-Regression
**26/26**, Welt-Smoke EXIT 0. Leerlauf-Delta: **±0 Surfaces/Dreiecke/
Shapes**, +4 Nodes/+0,5 MB (BoatHaulService, alles andere bei Bedarf).
Details in `docs/PHASE26_RESEARCH.md`.

**Wichtigster Technik-Fund (Phase 26):** PropertyLib-Dicts haben kein
`size` — die Gebäude-Geometrie steht in BerlinPOI.CATALOG (gleiche ID);
Möbel-Positionen brauchen BerlinPOI.by_id (oder size-Fallback). Und:
`global_position` vor Tree-Entry ist ungültig (Position wird verworfen)
— CollisionShapes lokal positionieren. `Array[T].pop_front()` gibt
Variant zurück (explizit typisieren). Bett-Schlaf braucht ein echtes
`advance_hours` (_elapsed += …), denn set_hour wrappt modulo 24 und
würde die Wochenmiete über Mitternacht zurückdrehen.

**Phase 27 hat geschlossen:** Gesetz & Scheinwerfer — **Verhaftung/Busted**
(1★ hält an statt schießen; zu Fuß 1–2★ + Officer ≤3 m + Stillstand, im
Wagen 60 s Verfolgung ohne Cop-Treffer + ≤10 m + Stillstand → 3-s-Countdown;
Kaution €100×Level, Munition konfisziert, nächstes Revier, HP 100, Wanted
weg; Cop-Treffer resettet die Uhr), **Xenon-Scheinwerfer** (€650, 8 Farben,
2 Emissive-Quads kein Licht) + **Wunschkennzeichen** (€600, A–Z/0–9/Space
max 8, Label3D), **Kleiderschrank/TV im Safehouse** (4 Kiez-Looks als
geteiltes Material, TV = 1 h) und **Feuerwehr-Drehleiter** (G schaltet
Stufe 0–3, +2.5 m Höhe/+4 m Reichweite pro Stufe).
Tests: phase27_test **PASS (17 Checks, 0 Errors)**, Voll-Regression
**27/27**, Welt-Smoke EXIT 0. Leerlauf-Delta: **±0 Surfaces/Dreiecke/
Shapes**, +3 Nodes/+0,4 MB (ArrestService + HUD, alles andere bei Bedarf).
Details in `docs/PHASE27_RESEARCH.md`.

**Wichtigster Technik-Fund (Phase 27):** `SandboxVehicle.get_speed()` ist
`linear_velocity.length()` (3D) — Federungs-Bounce nach dem Spawn zählt
als Bewegung; für „Stillstand" (Verhaftung) die **horizontale** Geschwindigkeit
nutzen. Verfolgungsuhr und Tick-Akkumulator müssen **getrennte** Variablen
sein (sonst verfälscht die Rest-Subtraktion die 60-s-Bedingung). FireService
besprüht nur seine eigene `_fires`-Liste — ein frei in die Welt gesetztes
Feuer wird nie getroffen. `Game.get_save_data()` existiert nicht (save_game
schreibt direkt) — Roundtrip-Tests lesen die Datei via StreamPeerBuffer.

**Phase 28 hat geschlossen:** Ordnung & Chrom — **Verwahrstelle/Impound**
(Busted → Wagen eingezogen, €250 auslösen oder klauen = 2★, Hof neben
Wache Mitte, Snapshot persistiert), **Lowrider-Hydraulik** (3 Stufen
€3000/7000/15000, B = Hop, B+WASD = Tilt, kein Top-Speed-Effekt),
**Abschlepp-Seilwinde** (LMB zieht Pannenauto aus ≤15 m heran → Haken)
und **Safehouse-Deko** (€4500: Bilder/Pflanzen/emissive Lampe).
Tests: phase28_test **PASS (16 Checks, 0 Errors)**, Voll-Regression
**28/28**, Welt-Smoke EXIT 0. Leerlauf-Delta: **±0 Surfaces/Dreiecke/
Shapes**, +3 Nodes/+0,2 MB (ImpoundService + HUD, alles andere bei Bedarf).
Details in `docs/PHASE28_RESEARCH.md`.

**Wichtigster Technik-Fund (Phase 28):** Der Wanted-Decay setzt sofort
ein — ein Klauen-Heat von exakt 40 (Grenze des 2★-Bands) fällt in 10
Frames auf 39.9 → int(39.9/20)=1★. Deshalb Heat **50** (Mitte des Bands
40–60, ~22 s Puffer). Und: `_drive_player` hat keinen delta-Parameter
(Hydraulik nutzt `get_physics_process_delta_time()`); Deko-Kauf muss den
Interior erst freigeben, da `_refresh_interior` bei gleichem property_id
early-returnt. **P27-Korrektur:** Die Drehleiter-Taste ist **L**
(landing_gear), nicht G — Doku/Code-Kommentare berichtigt.

**Phase 29 hat geschlossen:** Gewahrsam & Profil — **Criminal-Profile**
(GTA VI: 5 Stufen, persistent, Irredeemable ab 220 permanent, steuert
Polizei-Tödlichkeit + Verhaftbarkeit), **Waffen-Beschlagnahmung +
Asservatenkammer** (Busted → Waffe in der Hand weg, €150 an der nächsten
Wache, 1 Waffe, persistiert) und **Ergeben/Surrender** (Y: Fäuste +
Stillstand + Officer ≤4 m + 1–2★ + ≤Violent + kein Cop-Treffer → sofort
Busted). Kosmetik (Metallic/Flip-Lack, Reifendruck, Garage-Umbau, mehr
Deko) bewusst zurückgestellt. Tests: phase29_test **PASS (24 Checks,
0 Errors)**, Voll-Regression **29/29**, Welt-Smoke EXIT 0. Leerlauf-Delta:
**±0 Surfaces/Dreiecke/Shapes**, +4 Nodes/+0,2 MB (2 Services + HUD,
EvidenceSpot nur bei konfiszierter Waffe). Details in
`docs/PHASE29_RESEARCH.md`.

**Wichtigster Technik-Fund (Phase 29):** `is_police` ist ein
NpcAI-Export, nicht im Basis-NpcDummy — `bool(get("is_police"))` crasht
bei nackten Dummys mit „Nonexistent 'bool' constructor" und bricht
`die()` still ab (kein Ragdoll). Null-sicher lesen: `var pol: Variant =
get("is_police"); pol != null and bool(pol)`. Und: der Clean-Decay läuft
auch zwischen Test-Frames — exakte Punkte-Asserts brauchen deterministische
Unterdrückung (`_last_crime_time` in die Zukunft setzen), sonst driften
65 → 64.8.

**Phase 30 hat geschlossen:** Justiz & Bewährung — **Bewährung** (nach
Busted 90 s sauber bleiben → Profil −10; Rückfall widerruft sofort, HUD,
persistiert; kein Heat-/Bail-Malus → keine Regression), **Widerstand/
Resisting Arrest** (loslaufen im Festnahme-Countdown → +1★, 2-s-Cooldown,
nur zu Fuß) und **Rehabilitation/Sozialstunden** (Wache-Menü €80 → Profil
−20 + 2 h; Irredeemable gesperrt). GTA-getreu: Gefängnis bleibt ein Ort,
kein erzwungenes Jail-Interior [2]; Bewährung/Widerstand/Sozialstunden als
Spielsystem. Tests: phase30_test **PASS (21 Checks, 0 Errors, erster Lauf)**,
Voll-Regression **30/30**, Welt-Smoke EXIT 0. Leerlauf-Delta: **±0 Surfaces/
Dreiecke/Shapes**, +1 Node/+0,1 MB (Bewährungs-HUD-Label). Details in
`docs/PHASE30_RESEARCH.md`.

**Wichtigster Technik-Fund (Phase 30):** Bewährung darf **keinen Heat-/
Bail-Multiplikator** haben — P27/P29-Tests prüfen zwei Verhaftungen
hintereinander mit exakten Heat-/Geld-Asserts; ein Multiplikator würde sie
brechen. Deshalb ist Bewährung eine reine Status-/Bonus-Mechanik (Profil
−10 bei Erfolg, Widerruf bei Rückfall). Der Profil-Decay muss in exakten
Tests deterministisch unterdrückt bleiben (`_last_crime_time` in die
Zukunft), und Widerstand wird über die **horizontale** Speed erkannt
(Federungs-/Gravitations-Bounce zählt nicht, wie schon bei der Festnahme).

**Offene GTA5-Details für Phase 31:** weitere Fahrzeuggattungen (Flak,
Zug-Waggons, Boot-Anhänger-Rampe), Story-Ausbau (mehr Kontakte/Kapitel),
Tuning-Vertiefung (Reifendruck, Lack-Metallic/Flip, Neon-Animation),
Immobilien-Vertiefung (mehr Deko-Stufen, Garage-Umbau, Safehouse-
Erweiterung), Justiz-Vertiefung (Gefängnis-Interior als Ort, Durchsuchung
zu Fuß), echte GI/SSR bleibt auf iGPU bewusst ⬜.
Bewusst nicht umgesetzt (iGPU-Gesetz): echte GI/SSR/SDFGI.
