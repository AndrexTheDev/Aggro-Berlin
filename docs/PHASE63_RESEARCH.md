# Phase 63 — Fahrzeug-Suspension-Tuning (Feel, GTA-nah)

**Stand:** 2026-12-07 · **CI:** Run **47737127121** (success, alle Slices inkl. `phase63_test`)

## Ausgangslage
`docs/PHASE38/39/40/41` führten seit P38 als Kandidat: „Fahrzeug-Suspension-Tuning
(`sandbox_vehicle.gd` L192ff / `sandbox_bike.gd` L70ff) — Feel-Tuning, keine headless
Verifikation.“ Werte waren Engine-Defaults (Auto 40.0, Bike 55.0, Dämpfung 0.5/0.6).

## Umsetzung (konservatives GTA-Read, Achsspreizung)
**Auto** (`SandboxVehicle`): Front (Lenkung) 40→**45**, Heck (Antrieb) 40→**55**
— steiferes Heck reduziert Wallow/nachlaufendes Wanken, leichte Rotations-Neutrale statt
Untersteuer-Einheitsfront; `damping_relaxation` 0.6→**0.65** (kein Nachschwingen nach
Bodenwellen), `damping_compression` 0.5→**0.55** (Einzugsschlag gedeckelt).
Unverändert: wheel_rest_length 0.25, travel 0.25, max_force 6000, GRIP_SLIP, Rollen/Lenkung.

**Motorrad** (`SandboxBike`): vorne 55→**60**, hinten 55→**65** (Heck stabilisiert den
Antrieb), Dämpfung 0.5/0.6→**0.55/0.65**. Unverändert: Friction 3.0/3.2, max_force 4000.

## Warum diese Zahlen
Godot/Jolt-Einheiten sind nicht 1:1 N/m (Engine-Skalen-Konvention); die Referenzpunkte sind
empirie-nah (Engine-Defaults = funktionierend) — die Spreizung ist bewusst klein (±5/10),
damit Diffs reviewbar bleiben und Phase 36/37 (SUV/Sportwagen, Überfahren) nicht kippen.
**Feel ist headless nicht abnehmbar** — Abnahme = Spieltest; dieser Stand ändert nur
Konstanten, kein Verhalten-Inventar.

## Regressionsschutz `tests/phase63_test.gd` (Slice f)
(A) Auto: 4 Wheels; vorne 2×45 Lenkung / hinten 2×55 Antrieb; Dämpfung 0.55/0.65;
rest/travel/max_force unverändert. (B) Bike: 60/65 + Dämpfung 0.55/0.65 + Rollen unverändert.
Kein Feel-Check — bewusst nur Werte-Invarianten.
