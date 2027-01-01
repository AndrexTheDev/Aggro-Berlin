# Roadmap — requested world and gameplay systems

This roadmap records the remaining scope from the world-development request. A phase is
not complete until its implementation, focused headless tests, and in-game/performance
checks exist. Current baseline: Phases 88–90 are CI-verified; Phase 90 adds sparse procedural
ruins, wrecks and a treehouse.

## Completed / in progress

### Phase 90 — world landmarks

Industrial ruins and wrecked cars plus rare forest treehouses, using deterministic,
cache-versioned chunk data and streamed low-cost static geometry. A post-sync Jolt
placement queue now snaps Phase-90 features and audits LOD0/1 vegetation. `phase110_test`
passed in Godot 4.7.2 CI run `49730252757` (commit `b29404c`), including ruin, wreck,
treehouse, orientation and LOD0/1 eligibility fixtures. Visual inspection and broader
prop coverage remain pending. See
[`PHASE90_WORLD_PROPS.md`](PHASE90_WORLD_PROPS.md).

## Requested world-expansion work

The adult Berlin/Brandenburg expansion request, the repository audit and its ordered
substance/combat/story/wildlife plan are tracked in
[`REQUESTED_WORLD_EXPANSION_ROADMAP.md`](REQUESTED_WORLD_EXPANSION_ROADMAP.md). New free assets
remain gated on source, license, technical and packaging verification.

## Ordered remaining work

### Phase 91 — NPC animation quality and coverage

**Headless increments implemented:** locomotion state hysteresis for the GLB rig, so variable
speed samples around Idle/Walk/Run boundaries do not repeatedly restart/blend the wrong
base clip; and an NPC-pool reset fix that restores the locomotion mode to Idle, avoiding a
stale `stop_run` overlay on a stationary reused rig. Focused checks in `tests/phase91_test.gd`
cover thresholds, transition overlays, sitting exit, and Run → reset → Idle; see
[`PHASE91_NPC_LOCOMOTION.md`](PHASE91_NPC_LOCOMOTION.md). The latest full Godot 4.7.2
headless run `50671882108` on commit `597e3d4` passed all 40 test-matrix jobs, including
Phase 91 slice `v`.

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
death prevent activation; context changes restore normal time. The Phase 92 regression now
covers blocked activation (phone, pause, death, disabled), disable-during-effect cleanup,
transitions, cooldown, interruption cleanup and a real scene-change abort through
`SceneTree.scene_changed`. See [`PHASE92_SLOW_MOTION.md`](PHASE92_SLOW_MOTION.md).

**Remaining:** profile physics/NPC behavior at minimum scale; verify audio/UI behavior;
decide whether charge is progression-based; add accessibility and multiplayer policy before
calling the ability complete.

### Phase 93 — complete weather system

**First playable increment implemented:** deterministic six-game-hour weather profiles
(clear, cloud, rain, fog, storm), 12-second transitions, day/night sky/light/fog blends,
quality-budgeted rain particles and save/load state. Focused checks in `tests/phase93_test.gd`
(CI slice `x`) cover a collidable-roof ray fixture as well as state/budget contracts; actual
streamed-roof and interior-zone compatibility remains open. See
[`PHASE93_WEATHER.md`](PHASE93_WEATHER.md).

**Remaining:** render/profile on the target GL Compatibility low-spec setup; verify roof
ray behavior with streamed geometry and complete interior/zone compatibility; add wet
surfaces, wind, lightning/audio and weather-aware vehicle/pedestrian behavior as separate
budgeted increments. Snow is not included in the current Berlin visual/material design.
Keep the clear-weather baseline free of weather overhead.

### Phase 94 — online co-op foundation and playable slice

**Selected design and verified service slices:** host-authoritative listen server, direct ENet
(port forwarding acceptable), per-player progression in a shared world, reusable mission trigger
and session termination on host loss. `CoopSessionService` handles ENet lifecycle, validated
trigger requests, bounded movement intents and sequenced host/guest position snapshots.
`CoopPlayerRoster` is integrated into `World`: it binds the host player, spawns host-side
collision-aware guest proxies and removes them on disconnect/session end. `PlayerController` forwards normalized,
horizontal movement intent only while connected; its offline path remains unchanged. The host
moves the guest proxy at a capped rate and sends sequenced 10 Hz snapshots. The client
interpolates host proxies and authoritative guest corrections. Phase-94 headless tests cover
loopback, range and duplicate rejection, separate progress, spawn/reconnect cleanup, movement
sequence/rate validation, a versioned reliable roster/position snapshot for up to three peers,
join/disconnect roster refresh, rejection of stale/incompatible/malformed payloads and fresh resynchronization after reconnect,
snapshot correction and stale-snapshot rejection. Client movement and mission requests remain gated until
that initial state validates. The deterministic
snapshot schedule covers delayed delivery, a missing update, jittered delivery and late reordered
packet rejection with bounded interpolation. A second test routes the live loopback ENet client through a bidirectional deterministic UDP
relay in three 20-second profiles: mild (1-in-15 loss, 8–120 ms scheduled delay), moderate
(1-in-9 loss, 8–140 ms), and heavy (1-in-7 loss, 20–160 ms). Host targets cycle every two
seconds. Counters require observed loss, delay, reordering and bytes in both directions for
every profile; checks include at least eight settled targets, p95 convergence ≤1.5 s, p95
steady-state error ≤0.1 m, final error ≤0.15 m, bounded sampled steps, movement input and
peer/proxy continuity. Mean/p95/max process-frame and bidirectional relay-byte-rate metrics are
emitted as JSON. Actions runs 52828086510, 52828110328, 53020135488, 53027519935,
53035060645, 53036604599 and 53038493871 each passed three repetitions on both `ubuntu-latest`
and `ubuntu-22.04`; the latest also checked host-selected slot bounds, persistence and reconnect
restore. Across seven samples, group p95 convergence medians span 400–850 ms and within-group
ranges span 366–1250 ms. This confirms CI repeatability on both images, but convergence scatter is not a
production budget basis. The latest run's JSON metrics and the verified sample summaries are documented
in [`PHASE94_COOP_FOUNDATION.md`](PHASE94_COOP_FOUNDATION.md). These are localhost diagnostics,
not production budget gates or general Internet-path results. See
[`PHASE94_COOP_FOUNDATION.md`](PHASE94_COOP_FOUNDATION.md) and
[`PHASE94_COOP_AUTHORITY_PROPOSAL.md`](PHASE94_COOP_AUTHORITY_PROPOSAL.md).

**Collision-aware host motion, gravity, jump and nominal movement modes implemented:** each
guest proxy is a host-owned `CharacterBody3D` with a capsule collider. Horizontal input and
project-default gravity run through `move_and_slide()`; jump edges are accepted only while
grounded and subject to a 300 ms host cooldown. Clients forward bounded walk/sprint/crouch
modes; host ground/air acceleration and nominal speed caps match `PlayerController` (4.2/7/2
m/s; 14/3.5 m/s²). The Phase-94 Godot 4.7.2 headless CI slice passes wall-blocking, gravity,
landing, grounded/airborne jump and movement-mode ramp/cap checks. Local stamina/injury modifiers,
crouch shape and jump buffer/coyote/mantle behavior remain local-only. A reliable initial
player-roster/position snapshot is validated at join; it does not carry campaign state or later
roster changes. Host-managed guest trigger progress now uses a separate versioned co-op file and
restores on reconnect. The safehouse board is wired into the HUD/menu, but stable cross-device
identity, catalog-mission replication and host-save recovery remain open.

**Still not a playable/production co-op slice:** bidirectional impairment has been exercised
only through a deterministic localhost relay; real-world network paths and sustained quality
measurements remain open. Client prediction and movement modifiers/world interactions are not
fully aligned. Six repeated-sweep runs per runner (three repetitions each) now exist on both
`ubuntu-latest` and `ubuntu-22.04`, with machine-readable inputs and aggregate summaries retained
for 30 days per run. Observed p95 convergence spans 367–1250 ms across individual repetition
ranges; this is useful harness coverage, not enough to define production budgets. A versioned,
reliable initial-state message now carries the complete current roster and positions for up to
three peers; joins and disconnects refresh already connected guests. Host-managed isolated guest
profiles persist accepted triggers across reconnects, and the F8 lobby panel provides direct
host/join and host-side assignment among eight stable slots. Clients cannot pick slots. The host
now accepts two simultaneous guests, with live CI covering three-peer bootstrap, existing-guest
roster refresh, unique slot assignment and removal after disconnect. Repeat Actions run
`53062345284` passed both Phase-94 jobs (`164310128988`, `164310128747`) and aggregate
`164313406252`. The safehouse mission-board request is now connected to `MissionSystem`: hosts
register the trigger, both peers see accepted/rejected status in HUD/menu, and unrelated trigger
IDs are ignored. The host binds the board trigger to `delivery_berlin_route`, checks that its
mission system can accept it, and the confirmed result starts that mission locally on both peers.
Full run `53126182472` passed Phase-94 jobs `164512221660` (`ubuntu-latest`) and
`164512221702` (`ubuntu-22.04`) with aggregate `164514005978`. Assignment remains manual and unauthenticated; full campaign-state replication and online-play
hardening remain absent. The pending follow-up keeps this same mission and adds ordered,
per-peer host validation for the route stops plus a host-resolved cash/component payload sent only
to the activating peer. The guest applies the confirmed reward locally. Vehicle state is still
not replicated. Full Actions run `53214635958` passed, including Phase-94 soak jobs `164791140384`
(`ubuntu-latest`) and `164791140413` (`ubuntu-22.04`) plus aggregate `164793965289`. The Phase-94
regression checks owner disconnect cleanup, retry after reconnect and rejection of malformed
mission reward payloads. Next, decide whether vehicle-driving evidence should become
host-authoritative before expanding the mission boundary; keep host-save recovery/profile identity
bounded before broader persistence. Do not advertise online co-op as implemented until the
end-to-end slice passes.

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

### Phase 97 — camera, player actions and vehicle states (in progress)

The active Phase 97 plan is [`PHASE97_CAMERA_ANIMATION_VEHICLE_SYSTEMS_PLAN.md`](PHASE97_CAMERA_ANIMATION_VEHICLE_SYSTEMS_PLAN.md)
(not the older HUD/map-refinement scope previously recorded here). Implemented slices cover
four player-camera modes, a procedural first-person action viewmodel, context-checked hood
slides, and vehicle cockpit/ride views. Vehicle damage slices add independent tire states and
separate breakable window panes; action/pose cleanup on camera changes is regression-tested.
The CI matrix now includes `phase97_test` and `phase99_test`–`phase109_test`; the latest
observed full Godot 4.7.2 run on branch head `957fdad8` (run `49138505603`) passed the
Phase 97 and Phase 98 test jobs, all other test slices, script loading, audit, and validation.
That remote CI result does not establish local execution, visual quality, audio quality, or
performance on target hardware.

**Remaining:** multi-angle in-game review of camera clipping, cockpit sightlines, action poses,
hood-slide readability and tire/glass hit feedback; check animation transitions and failure
paths interactively; profile representative vehicle/NPC scenarios on the target hardware.
No foreign assets were introduced for these increments. See the dedicated plan for the detailed
slice inventory, coverage and acceptance criteria.

### Phase 98 — controller support (in progress)

The active controller design remains [`PHASE98_CONTROLLER_SUPPORT_PLAN.md`](PHASE98_CONTROLLER_SUPPORT_PLAN.md),
but its former “Godot headless pending” status is stale. Native InputMap/Joypad support,
focused controller paths, utility actions, remapping and controller-aware prompts have
synthetic regression coverage in the existing input tests (notably `phase11_test` and
`phase22_test`). The latest observed full Godot 4.7.2 run on branch head `957fdad8` (run
`49138505603`) passed those test slices. **Naming caveat:** the current `phase98_test` CI
slice checks the hood-slide traversal from the Phase 97 camera/animation plan; it is not the
controller test. Keep the controller design distinct from the Phase 97 plan and avoid using
phase-number labels alone to infer test scope.

**Remaining:** physical Xbox 360/One device and usability checks, uncommon-device mappings,
remaining focus/prompt coverage, and review of the full remap/conflict experience. Synthetic
headless input tests do not replace real controller testing. The implementation uses Godot's
native InputMap and project services; no third-party plugin is required.

## Compatibility and performance rules

- Keep chunk generation deterministic and change `GEN_VERSION` when generated content
  changes; do not change layout seeds without an explicit migration decision.
- Keep expensive NPC animation, weather visuals, and network updates budgeted and
  distance/quality-aware; profile before raising active-world density.
- Preserve existing single-player behavior behind no-op/disabled feature defaults until
  each phase passes its focused test suite.
