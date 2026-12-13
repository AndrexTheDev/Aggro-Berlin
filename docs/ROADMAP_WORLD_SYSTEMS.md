# Roadmap — requested world and gameplay systems

This roadmap records the remaining scope from the world-development request. A phase is
not complete until its implementation, focused headless tests, and in-game/performance
checks exist. Current baseline: Phases 88–90 are CI-verified; Phase 90 adds sparse procedural
ruins, wrecks and a treehouse.

## Completed / in progress

### Phase 90 — world landmarks

Industrial ruins and wrecked cars plus rare forest treehouses, using deterministic,
cache-versioned chunk data and streamed low-cost static geometry. See
[`PHASE90_WORLD_PROPS.md`](PHASE90_WORLD_PROPS.md).

## Requested world-expansion work

The adult Berlin/Brandenburg expansion request, the repository audit and its ordered
substance/combat/story/wildlife plan are tracked in
[`REQUESTED_WORLD_EXPANSION_ROADMAP.md`](REQUESTED_WORLD_EXPANSION_ROADMAP.md). New free assets
remain gated on source, license, technical and packaging verification.

## Ordered remaining work

### Phase 91 — NPC animation quality and coverage

**First increment implemented:** locomotion state hysteresis for the GLB rig, so variable
speed samples around Idle/Walk/Run boundaries do not repeatedly restart/blend the wrong
base clip. The thresholds are explicit and the sitting-exit check uses the walk-entry
threshold. Focused checks are in `tests/phase91_test.gd`; see
[`PHASE91_NPC_LOCOMOTION.md`](PHASE91_NPC_LOCOMOTION.md). Godot CI run
[48118455946](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48118455946)
passed on Godot 4.7.2.

**Remaining audit scope:** prioritize natural locomotion (start/stop, turns, strafing,
slopes), upper-body action overlays, combat/reactions, interaction and seated/vehicle
states, transition blending, foot planting and look-at. Expand captured/procedural clips
only where the rig supports them; do not claim GTA V parity. Acceptance should include
catalog/clip integrity tests, state-transition tests, representative rig playback checks
and a measured animation CPU/frame budget at the target NPC population. The combined
Godot/headless-Blender/2D-signage inventory, tool assignment, hardware budgets and proposed
first batch are tracked in
[`ANIMATION_ASSET_PIPELINE_ROADMAP.md`](ANIMATION_ASSET_PIPELINE_ROADMAP.md); inventory and
folder scaffolding are in place, implementation remains gated on reviewing the batch plan.

### Phase 92 — slow-motion special ability

**First playable increment implemented:** Q toggles a brief bullet-time window with a
0.25-second smooth ramp-in, 3-second hold at 0.35 simulation scale, 0.30-second ramp-out,
and a 10-second cooldown. The `SlowMotion` autoload centralizes time-scale ownership and
uses unscaled time for the ability lifecycle. Pause, blocking menus/cutscenes and player
death prevent activation; context changes restore normal time. `phase92_test` covers
activation, transitions, cooldown and cleanup. See [`PHASE92_SLOW_MOTION.md`](PHASE92_SLOW_MOTION.md).

**Remaining:** profile physics/NPC behavior at minimum scale; verify audio/UI behavior and
scene-change cleanup; decide whether charge is progression-based; add accessibility and
multiplayer policy before calling the ability complete.

### Phase 93 — complete weather system

**First playable increment implemented:** deterministic six-game-hour weather profiles
(clear, cloud, rain, fog, storm), 12-second transitions, day/night sky/light/fog blends,
quality-budgeted rain particles and save/load state. Focused checks are in
`tests/phase93_test.gd` (CI slice `x`); see [`PHASE93_WEATHER.md`](PHASE93_WEATHER.md).

**Remaining:** render/profile on the target GL Compatibility low-spec setup; verify roof
ray behavior with streamed geometry and complete interior/zone compatibility; add wet
surfaces, wind, lightning/audio and weather-aware vehicle/pedestrian behavior as separate
budgeted increments. Snow is not included in the current Berlin visual/material design.
Keep the clear-weather baseline free of weather overhead.

### Phase 94 — online co-op foundation and playable slice

First inventory current single-player authority, persistent state, missions, vehicles,
NPCs and chunk streaming. Define transport, server authority, player identity, session
lifecycle, movement/state replication, prediction/interpolation, ownership, late join,
reconnect, host loss, anti-cheat boundaries and save conflicts before building gameplay
features on top. Deliver a two-client vertical slice in a small area, then expand
interactions/missions/world persistence. Acceptance requires headless host/client tests,
latency/loss simulation, disconnect/rejoin and authority/security checks, as well as
network and server CPU/bandwidth budgets. Do not advertise online co-op as implemented
until this end-to-end work is verified.

### Phase 95 — spatial audio: workshop-first slice

Initial room research and the first implementation are complete. The covered workshop hall
has an `AcousticSpace` volume, an `InteriorSFX` route and a wet-only `InteriorReverb` send;
exterior 3D audio is gradually low-passed and reduced while the player is inside. The open
courtyard stays exterior, and UI/radio/music/Master are not filtered. `phase95_test` is
registered in CI slice `y`. See [`ACOUSTIC_SPACES_RESEARCH.md`](ACOUSTIC_SPACES_RESEARCH.md).

**Remaining:** run genuine street/workshop listening comparisons, tune the starting DSP
values and profile low-spec audio CPU/pop behavior. Then add only geometry-backed apartment
and hall zones. Streamed dressing-only interiors must not be treated as sealed; deliberate
echo-delay remains a later, selective effect rather than a default on footsteps.

### Phase 96 — contextual player taunts and NPC reactions (in progress)

The remappable taunt action, authored dialogue, first faction/police reactions and gesture
input are implemented. NPC reactions now require an unobstructed world/prop/NPC/vehicle
sightline; faction/gang NPCs warn once before escalating on a second valid insult within
12 seconds. Civilian response tone now uses the existing personality pride value (calm for
low pride, more assertive for high pride) without causing aggression. Insults are ignored
while NPCs are in non-idle FSM states, seated, or lassoed; these blocked attempts do not
consume cooldown or escalation counts. Insult reach is shared between the player ray and NPC
validation (18 m), with civilian tone tiers for close (<4.5 m), conversational (4.5–9 m),
and distant (9–18 m) interactions; low pride remains calm and high pride is assertive only
within 9 m. Phase 96 tests cover occlusion, active-state gating, range,
distance/profile tones, cooldown, escalation-window expiry and no direct wanted/health change
from the gesture. Persistent gesture/NPC subtitles and NPC voice volume controls are now
available, including immediate mute at zero; generated Simlish stays separate from authored
German meaning. Broader temperament-specific stages, readable third-person gesture acceptance
and manual camera-distance review remain open. Reuse the existing `NpcAI`, `FactionLib`, voice, `provoked` and animation systems; do
not create a parallel NPC FSM. No new asset is assumed. Full plan and acceptance criteria:
[`PHASE96_INSULT_SYSTEM_PLAN.md`](PHASE96_INSULT_SYSTEM_PLAN.md).

### Phase 97 — HUD, map and menu refinement (in progress)

**Implemented increments:** the `N` overlay fits the current viewport, preserves its aspect
ratio and reserves space for help; it shares the pause-menu map. The full map now supports
bounded mouse-wheel zoom (anchored at the pointer) and click-drag pan, and hover/hit-testing
uses the same transform as rendering. `phase11_test` covers 1280×720 and 640×360 fit
calculations, zoom bounds, pointer-anchor preservation, world/screen round-trip, marker
hit-testing after pan/zoom and the live overlay size.

**Remaining:** run the Godot headless slice and inspect map legend/marker readability at small
sizes; audit HUD/map/menu safe areas, text scaling, keyboard/controller focus and pause/input
semantics. Keep existing map data and controls stable unless the audit and regression tests
justify a change. No external assets are needed for these increments.

### Phase 98 — complete Xbox controller support (in progress)

Baseline audit found 40 existing InputMap actions with no Joypad events, plus keyboard-only
project overrides for `ui_accept`/`ui_cancel` and several
direct-key UI/gameplay commands outside InputMap. Godot 4.7.2 supplies D-Pad/left-stick
navigation defaults and focusable Buttons, but no proven menu start-focus or end-to-end flow.
First increments now freeze player movement under every centralized input-blocked UI state,
make phone dismissal/navigation event-based, add `ui_cancel` handling for active menus, and
bind Xbox-standard core buttons/triggers plus left/right sticks to existing InputMap actions
without removing keyboard/mouse controls. `phase11_test` checks those events, synthetic
on-foot camera look and focused regressions; GDScript parsing passes, but Godot headless and
physical Xbox 360/One verification are still pending. Pause/phone set an initial focus and use bumpers to switch
tabs; the mission list now sets its first action as focus, and the weapon wheel supports LB-hold
plus right-stick selection/release-to-equip. The full map now supports focused left-stick/D-pad
panning, LT/RT zoom, Y recentering and focus on quick-map open, with synthetic regression coverage.
Initial focus for remaining menus, extended utility actions, remapping and end-to-end menu support
remain open. The first UtilityWheel now exposes common foot actions and context-specific vehicle
actions (exit, landing gear, ladder, hydraulics), with D-Pad-down hold / RS select / RT confirm / B
cancel. A shared VehicleCameraLook drives right-stick look on cars, bikes, boats, tram and aircraft;
the tank retains its mouse path and adds stick yaw/pitch. GamepadService tracks the last meaningful
input source and joypad hotplug metadata with a drift threshold. Synthetic radial and source checks
are in phase11, vehicle look in phase11/22. Godot headless validation of this workspace increment
remains pending. The architecture plan uses native InputMap and
a narrow device/context service; no third-party plugin is needed. Scope includes
keyboard/mouse preservation, Xbox 360/Xbox One mapping, remapping, UI navigation, prompts and
physical hardware tests. Research, source/license findings, draft GTA-V-inspired control
matrix and acceptance criteria: [`PHASE98_CONTROLLER_SUPPORT_PLAN.md`](PHASE98_CONTROLLER_SUPPORT_PLAN.md).

## Compatibility and performance rules

- Keep chunk generation deterministic and change `GEN_VERSION` when generated content
  changes; do not change layout seeds without an explicit migration decision.
- Keep expensive NPC animation, weather visuals, and network updates budgeted and
  distance/quality-aware; profile before raising active-world density.
- Preserve existing single-player behavior behind no-op/disabled feature defaults until
  each phase passes its focused test suite.
