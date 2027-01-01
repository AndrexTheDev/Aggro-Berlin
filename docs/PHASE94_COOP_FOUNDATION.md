# Phase 94 — online co-op foundation (pre-implementation inventory)

## Status

This document records the original single-player baseline. The user selected a
**host-authoritative listen server**, direct ENet connection with port-forwarding acceptable,
per-player progression in a shared world, a shared mission trigger, and session termination
on host loss. `CoopSessionService` provides the initial ENet lifecycle, host-owned peer-to-player
bindings, a host-validated mission trigger, bounded movement-intent handling and sequenced position
snapshots. `CoopPlayerRoster` is wired into `World` and spawns/removes lightweight peer proxies;
it does not instantiate a second `PlayerController`. When connected, the normal controller now
forwards bounded horizontal intent, one-shot jump edges and a walk/sprint/crouch mode while
connected; its offline path remains unchanged. The host moves the guest's collision-aware
`CharacterBody3D` proxy and publishes snapshots; the client interpolates those corrections toward
its local player node. The Phase-94 loopback test covers roster lifecycle, trigger authority,
per-peer progression, input sequence/rate validation, proxy motion, host/guest snapshots,
correction convergence and stale-snapshot rejection. The host roster is initialized before
the guest connects. A versioned reliable join snapshot carries the complete current roster and
positions for up to three peers (host plus two guests); later joins and disconnects refresh the
roster on already connected guests. Movement and mission requests wait until a client validates
its snapshot. The suite rejects stale sequences, unknown protocol versions, incomplete/duplicate
rosters and non-finite positions; disconnect/reconnect receives the appropriate current roster.
Host-managed guest progress now has a separate versioned store at `user://coop_profiles_v1.bin`.
Trusted host code assigns one of eight named guest slots; accepted trigger IDs persist and reload
on reconnect, while `user://save.bin` stays separate. The F8 co-op panel now exposes direct host/join
controls and, on the host, connected-guest selection plus available persistent slots. Opening the
panel blocks local gameplay input. The host session's slot facade remains the authority, and the UI
is explicitly experimental and unauthenticated; campaigns and more than two guests remain
unsupported. Phase-94 tests cover panel availability/input blocking and a live three-peer bootstrap,
slot collision and disconnect-roster refresh.
The deterministic snapshot-delivery test
also exercises delayed delivery, a missing sequence, jittered follow-up delivery, bounded
interpolation, and rejection of a late reordered packet. Godot 4.7.2 CI passes these checks
alongside wall-blocking, airborne gravity, floor landing, grounded-jump/airborne-repeat checks
and walk/sprint/crouch acceleration and speed caps (run 52371489022; Phase-94 job passed).
A separate GitHub Actions test routes the live loopback ENet client through a deterministic
UDP relay in both directions across three 20-second profiles: mild (1-in-15 loss, 8–120 ms
scheduled delay), moderate (1-in-9, 8–140 ms), and heavy (1-in-7, 20–160 ms). Host targets
cycle every two seconds during each profile, so each run checks repeated correction convergence
rather than a single move.
Relay counters require actual drops, delays, reordering and byte traffic per profile and direction.
The test checks at least eight settled targets per profile, p95 convergence (≤1.5 s), p95
steady-state error (≤0.1 m), final error (≤0.15 m), bounded maximum correction step, guest input
movement and continued proxy/session validity. It emits transient-error and mean/p95/max process-
frame times; the relay records bytes/sec per direction. Seven Actions runs passed: 52828086510,
52828110328, 53020135488, 53027519935, 53035060645, 53036604599 and 53038493871. The latest
run tested host-selected slot bounds, host-only assignment, profile round-trip/isolation,
corrupt-file preservation and progress restoration on reconnect; Phase-94 jobs 164231874052 and
164231874102 plus aggregation job 164235347897 all passed. Each run has three repetitions per
runner. Across all seven samples, group-median p95 convergence spans 400–850 ms and within-group
observations span 366–1250 ms. Latest-run median p95 convergence [min,max] was mild 533 [417,666] /
466 [433,466], moderate 433 [400,650] / 767 [750,900], and heavy 766 [550,767] / 400 [366,550] ms
(ubuntu26 / ubuntu22). P95 settled error rounded to 0.0000 m for every profile/image group.
Latest-run median mean / p95 / maximum process-frame times ranged 0.354–0.430 / 0.431–0.616 /
0.445–0.798 ms. Median relay byte rates (Host→Guest / Guest→Host) were 872/566, 907/608 and
912/649 B/s on ubuntu26 and 868/572, 908/621 and 905/635 B/s on ubuntu22 (mild/moderate/heavy).
A subsequent full run, 53039921216, passed the slot-facade assignment/availability checks,
assignment-signal behavior, duplicate-slot rejection, and both Phase-94 runner jobs
(164236610439 and 164236610465). Each soak run's six input reports and combined summary are in
separate 30-day artifacts. Full run `53044473593` passed after the lobby UI and modal-input smoke
check were added; Phase-94 jobs `164251613941` (ubuntu22) and `164251614035` (ubuntu26) passed.
Full Actions run `53060972402` passed the expanded three-peer lifecycle, simultaneous slot
collision, refreshed guest roster and disconnect cleanup on both runners; Phase-94 jobs
`164305619748` and `164305619764` and cross-runner aggregation `164308631925` succeeded. Repeat
run `53062345284` passed the same checks on both runners (jobs `164310128988`, `164310128747`;
aggregate `164313406252`). Full run `53125052888` passed after safehouse MissionSystem/HUD wiring;
Phase-94 jobs `164508708061` (`ubuntu-latest`) and `164508707931` (`ubuntu-22.04`) plus aggregate
`164510139462` succeeded. Run `53126182472` passed after binding the board to the catalog mission
`delivery_berlin_route` and adding host-side busy/available validation; Phase-94 jobs
`164512221660` (`ubuntu-latest`) and `164512221702` (`ubuntu-22.04`) plus aggregate
`164514005978` succeeded. A prior 30-second-per-profile attempt passed on ubuntu22 but lost the
live proxy during one ubuntu-latest
repetition; it was not accepted as a verified 30-second
profile baseline. The soak now reports link loss explicitly. All these localhost measurements
are diagnostics, not production budgets or general Internet-path results.
Host jump is floor-validated and cooldown-limited; nominal speed
and acceleration values follow `PlayerController`. Local stamina/injury modifiers, crouch shape,
jump buffer/coyote/mantle parity and full player state are not replicated. The production
`MissionSystem` now registers the host-owned safehouse board trigger, offers a request button in
the mission menu while connected, and presents accepted/rejected results in HUD and menu for host
and guest. An accepted board request starts the fixed catalog mission `delivery_berlin_route`
on both peers after the host confirms that its mission system can accept it. The pending change
set adds an ordered chain of host-checked route-stop triggers: each stop requires this peer's
accepted previous trigger and the host's active mission. At the final stop, the host resolves the
catalog cash/component payload and sends it only to the activating peer; that peer applies its
own local reward and completion state. The route-trigger chain is session-scoped, not written as
permanent profile progress. The vehicle-driving condition is still detected locally, and vehicle
state is not replicated, so this is not full authoritative vehicle/mission simulation. GitHub
Actions run `53214635958` passed the full headless matrix, including Phase-94 soak jobs
`164791140384` (`ubuntu-latest`) and `164791140413` (`ubuntu-22.04`) plus cross-runner aggregate
`164793965289`. The Phase-94 lifecycle checks verify that an owner disconnect clears the host's
mission, a reconnected peer can retry without restoring ephemeral route triggers, and malformed
cash/reward payloads are rejected by host and guest. Stable cross-device profile identity and
host-save recovery remain unresolved. The
current authority proposal and remaining persistence/trigger questions are in
[`PHASE94_COOP_AUTHORITY_PROPOSAL.md`](PHASE94_COOP_AUTHORITY_PROPOSAL.md).

## Current architecture inventory

| Area | Current single-player implementation | Co-op consequence |
|---|---|---|
| Boot/world ownership | `project.godot` starts `scenes/world/world.tscn`. The scene instantiates the Safehouse/player and a `WorldStreamer`; `scripts/world/world.gd` creates NPC, traffic, missions and other world systems as local nodes. | World services currently live in one local scene tree; a session/world lifecycle does not exist. |
| Input and movement | `scripts/player/player_controller.gd` handles local movement and forwards bounded horizontal intent, jump edges and walk/sprint/crouch mode while connected. | Offline behavior remains unchanged. Host simulates the guest in a colliding `CharacterBody3D` proxy with project-default gravity, grounded cooldown-limited jumps, nominal mode speeds and ground/air acceleration; stamina/injury modifiers, crouch shape and full local jump buffering remain unsimulated. |
| Global game state | `Game` is a project autoload (`scripts/core/game.gd`) and owns shared money, wanted state, settings and UI/context flags. `Missions` is another autoload with one `active_id`, completion set and route index. | Important state is singleton/global rather than scoped to a session, player identity or network authority. A second player could mutate or observe the same state. |
| NPCs and traffic | `NpcPool` and `TrafficManager` are created by `World`; both acquire the first node in group `player`, manage local free lists and use local deterministic RNG seeds. NPC/vehicle AI ticks inside the local simulation. | No server-owned entity lifecycle, replicated spawn/despawn, per-entity network identity or reconciliation rules exist. |
| Chunk streaming | `WorldStreamer` tracks one `_player`, selected via `get_first_node_in_group("player")`; it builds and unloads local chunks. `ChunkGenerator` uses deterministic map/layout seeds and a local `user://chunks` cache. | Deterministic generation is a useful foundation, but there is no shared world seed negotiation, interest-management policy, authoritative chunk state or streamed entity handoff. The chunk cache is not a network protocol. |
| Vehicles | `SandboxVehicle` is a local `VehicleBody3D` simulation with a single `_driver` reference and local input/AI modes. `vehicle_id` supports local garage/save identification. | No per-peer input ownership, authoritative vehicle simulation, snapshot interpolation, transfer rules or protection against competing drivers exists. A stable local ID is not a network entity ID. |
| Missions | `MissionSystem` stores one global active mission, completed IDs and route index; it spawns and ticks objective entities locally. `MissionCatalog` is static data. | The safehouse start and ordered route stops are host-validated per activating peer. The host resolves the fixed catalog reward and sends it only to that peer; vehicle simulation and full campaign state are not replicated. |
| Save/persistence | The existing `Game.save_game()` continues to write the single-player `user://save.bin` (`SAVE_VERSION` 1). `CoopProfileStore` separately writes version-1 accepted-trigger lists to `user://coop_profiles_v1.bin` via a temporary file and same-directory rename. | The host-only API and F8 lobby panel assign one of eight stable guest slots and restore trigger progress on reconnect. No client can choose a slot. Broader campaign state, cross-device recovery and non-Linux rename behavior remain unverified. |
| Networking/tests | `scripts/core/coop_session.gd` owns direct ENet lifecycle, host-only peer bindings, trigger RPC, bounded movement intents and sequenced host/guest position snapshots; `CoopPlayerRoster` spawns proxies and interpolates corrections. | Local horizontal input is forwarded; the host moves guest proxies with collision-aware CharacterBody simulation while the client still predicts locally. A host-approved trigger starts one fixed catalog mission on both peers; ordinary accepted triggers can persist in host-selected guest slots, while the mission route chain is session-scoped. The host sends completion reward values only to the activating peer; broader mission/campaign state is not replicated. |

## Decisions required before the vertical slice

Record and review these as explicit design choices rather than assuming defaults:

1. **Session transport and reachability:** listen-host topology is selected; direct ENet versus a relay/platform transport, address/port-forwarding expectations and protocol/version compatibility remain open.
2. **Authority map:** who may write player movement/health, inventory/money, mission progress/rewards, vehicle controls/state, NPC/traffic state, destruction and world persistence. Define validation and rate limits for every client-originated command.
3. **Identity and lifecycle:** stable peer/player IDs; spawn/despawn; reconnect; late join; host departure/loss; duplicate session handling; clean return to single-player/menu state.
4. **Replication and budgets:** state snapshots/events, update rates, interpolation/prediction/rollback needs per entity class, interest management, packet/bandwidth limits and server CPU budget for representative NPC/traffic counts.
5. **Persistence ownership:** one canonical save writer, host/server save authority, per-player versus shared state, save migration/versioning, atomicity, conflict policy and recovery after disconnect or host loss.
6. **Security and trust:** never accept client-provided rewards, ownership, mission completion or arbitrary transforms without server-side checks; identify RPC allowlists and abuse limits.

## Proposed staged acceptance

1. **Design gate:** review [`PHASE94_COOP_AUTHORITY_PROPOSAL.md`](PHASE94_COOP_AUTHORITY_PROPOSAL.md), resolve its reachability/progression/host-loss/slice-content questions, and approve a state-ownership matrix, session lifecycle, transport, persistence policy and initial CPU/bandwidth budgets before gameplay replication.
2. **Harness gate:** headless tests start two local peers, establish/close sessions deterministically, and verify each peer's identity and authority boundaries.
3. **Vertical slice:** one small test area, two clients, replicated player movement and one explicitly selected shared interaction. Test late join, disconnect/reconnect, host loss policy, malformed/unauthorized requests, duplicate actions and save conflict behavior.
4. **Load/quality gate:** simulate latency and packet loss; measure server CPU, memory and bandwidth; verify NPC/traffic budgets and deterministic cleanup under join/leave churn.

Do not advertise online co-op as implemented until the end-to-end slice and all relevant gates pass. The listen-host topology, direct ENet reachability and selected first-slice behavior are user decisions; the fine-grained authority matrix and persistence contract remain to be tested and completed.
