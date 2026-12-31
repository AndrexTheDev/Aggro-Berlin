# Phase 94 — listen-host authority and transport proposal

## Decision already made

The first two-player slice will use a **host-authoritative listen server**: one player hosts
and plays locally; the other connects as a client. This fixes the topology, not every policy
below. The project now has an ENet lifecycle service, a narrow mission-trigger RPC, a host-side placeholder roster, bounded horizontal intents and walk/sprint/crouch modes forwarded by `PlayerController`, and sequenced host/guest position snapshots with client correction interpolation. CI exercises a deterministic snapshot schedule and a live loopback ENet path through a bidirectional UDP relay at three impairment levels. The repeated profile sweep cycles host targets every two seconds across three 20-second relay profiles and checks movement input, at least eight settled corrections per profile, p95 convergence (≤1.5 s), settled correction error (p95 ≤0.1 m), final error (≤0.15 m), bounded steps and peer/proxy continuity. It also emits transient-error and mean/p95/max host-frame-time plus per-direction relay-byte-rate diagnostics. GitHub Actions runs 52828086510, 52828110328, 53020135488, 53027519935 and 53035060645 each passed three repeated sweeps on both `ubuntu-latest` (`ubuntu26`) and `ubuntu-22.04` (`ubuntu22`). The latest Phase-94 jobs 164220571083 and 164220571081 and aggregator 164222885190 passed after adding stale/version/shape/finite-value rejection and reconnect resynchronization checks. The versioned reliable join snapshot carries the complete two-peer roster and positions; movement and mission requests wait until validation. Across six samples, group-median p95 convergence spans 433–850 ms and within-group observations span 367–1250 ms. Host-managed persistence is now implemented for accepted trigger IDs in a separate versioned co-op file; tests cover profile isolation, invalid IDs/duplicates, preserving a corrupt file, host-only binding and reconnect restoration. The stable profile key is trusted host input, not authenticated or selected by a client. This bootstrap and persistence cover only the current two-player trigger prototype; campaign-state replication and later roster changes remain out of scope. A previous 30-second-per-profile attempt lost the live proxy in one ubuntu-latest repetition, so 20 seconds per profile remains the current verified duration; link loss is reported as a test failure rather than a script error. See [`PHASE94_COOP_FOUNDATION.md`](PHASE94_COOP_FOUNDATION.md) for per-profile values. These localhost measurements are not production budget gates; real Internet conditions and target-hardware performance remain untested. Host movement uses a collision-aware `CharacterBody3D` proxy with project-default gravity, nominal mode speeds, acceleration and grounded jump edges protected by a cooldown; stamina/injury modifiers and other `PlayerController` states, mission/HUD and persistent co-op gameplay integration remain absent.

## Proposed first-slice authority matrix (review required)

| State/domain | Proposed canonical writer | Client/replication rule | First-slice boundary |
|---|---|---|---|
| Session and peer lifecycle | Host | Host admits peers, assigns session-local player IDs, spawns/removes player entities, and decides whether a request is valid. | No account identity or host migration assumed. |
| Player input/movement | Host simulates all authoritative bodies; a client sends input intent only for its assigned player. | Host clamps/validates input and simulates `CharacterBody3D`; clients display host snapshots. Local prediction is deferred until measured latency shows it is necessary. | No client-submitted transform, velocity, damage, inventory or reward is trusted. |
| Health, weapons and inventory | Host | Clients request actions; host validates weapon/state/cooldown/range and applies effects, then replicates results. | Prefer a small explicitly selected interaction before replicating full combat/inventory. |
| Vehicles | Host | Client may submit bounded driving input only after host confirms the current driver/seat; host simulates `VehicleBody3D`; clients interpolate replicated vehicle state. | No client authority transfer or arbitrary vehicle transform in the first slice. |
| NPCs and traffic | Host | Host owns AI decisions and entity spawn/despawn; clients receive bounded state snapshots and render remote entities. | Avoid running duplicate authoritative AI on each peer; measure host CPU before increasing NPC counts. |
| Missions, money and rewards | Host | Host owns mission start/progress/completion and calculates rewards; clients send requests and receive confirmed state. | User chose per-player progression. The shared trigger is a reusable world location; each peer's acceptance/progress must be recorded separately and one player's use must not consume it for others. |
| Static world/chunks | Deterministic local generation on each peer, based on host-approved world/map/generation versions and seed. | Each peer streams local visual/physics chunks around its local player; host replicates dynamic world changes and relevant shared entities. | Existing `user://chunks` cache is local cache only, not authority or replication. Validate exact version agreement before joining. |
| Dynamic destruction/world state | Host | Host accepts validated actions and replicates compact state changes; joining clients receive a current snapshot. | Scope and persistence granularity remain to be selected for the slice. |
| Clock/weather | Host owns canonical in-game time and weather segment; clients interpolate presentation from host state. | Do not let each peer independently advance divergent campaign time. | Local weather rendering remains client-side; target-hardware visual/perf QA is separate. |
| UI, graphics, controls | Each peer locally | No replication for personal input bindings, window/render settings, menus or HUD preferences. | Do not put these in shared campaign state. |
| Persistence | Host is the sole writer of canonical co-op world/session data. | Clients never write host campaign state. Preserve the existing single-player `user://save.bin` untouched. | Per-player progression is selected, but persistence across sessions needs a stable identity policy; session `peer_id` alone is ephemeral. A separate versioned co-op save is recommended. |

This proposal deliberately keeps the listen host as the only gameplay authority. It is not a
peer-to-peer trust model. A host can still cheat in its own session; the goal is to prevent
guests from forging state and to keep both clients consistent.

## Selected first-slice transport

The first slice uses Godot's `ENetMultiplayerPeer` with direct host/client connection. The
user confirmed that entering a direct address and configuring port forwarding when needed is
acceptable. `CoopSessionService` exposes host and client startup plus leave; `CoopPlayerRoster`
spawns a host-owned collision-aware horizontal `CharacterBody3D` proxy for each guest and
binds the peer to it. A headless test creates separate host/client `SceneMultiplayer` APIs and
checks loopback connection, peer IDs, roster spawn/despawn, host-validated trigger requests,
per-peer progression, duplicate rejection, guest reconnect, host-loss cleanup and wall collision. This is a direct-connect choice, not a matchmaking,
relay or account service.

Direct ENet connectivity does not itself provide matchmaking, NAT traversal or a relay. If a
later requirement changes to invite-and-join from arbitrary home networks without router
setup, evaluate a relay/platform networking service as a separate transport change. No
credentials, backend or platform dependency is selected.

## Session and failure policy proposal

- Use ephemeral session peer IDs for the first slice; do not equate them with save/profile IDs.
- On host departure, end the session cleanly and return peers to menu; this is the selected
  first-slice policy. No host migration.
- A disconnect removes that peer's controlled entities and releases vehicle/interaction
  ownership through host-side cleanup; reconnect is a new authorization/spawn decision.
- Keep lobby/session state separate from persistent campaign state. Guests cannot write the
  host save; save at an explicit host-controlled checkpoint, using atomic replacement and a
  versioned schema if the separate co-op slot is approved.
- Expose a narrow RPC/command allowlist. Validate sender, ownership, sequence/rate, legal
  state transitions and relevant world constraints on the host; never expose generic remote
  method execution.

## User-selected slice decisions

- Direct address/port-forwarding is acceptable; use direct ENet for the initial slice.
- Progression is per-player within the shared world. The shared mission trigger remains
  available to each peer; acceptance/progress belongs to the activating peer.
- Host departure ends the session and returns clients to menu; no host migration.
- The first interaction is a shared-world mission trigger.
- Guest progression is host-managed and persists in a separate co-op profile file; it must not write the single-player save.

## Remaining design decisions

1. **Persistence identity:** choose how trusted host code maps a reconnecting guest to its stable
   profile ID. Godot peer IDs are ephemeral and the project has no account/platform identity or
   lobby binding yet. The store and host-only binding API exist, but production profile assignment
   remains intentionally unwired until this identity source is selected.
2. **Production trigger contract:** select real mission IDs and eligibility behavior, interaction
   distances and HUD/`MissionSystem` integration. The test prototype uses a registered trigger ID,
   host-owned position/radius, per-peer one-time acceptance and host acceptance through the same
   validation path. The host samples position from its peer-bound `Node3D`; fixture bindings are
   tested, but actual player spawning/movement and `MissionSystem` integration remain future work.
3. **Host save recovery:** host is the sole writer of the separate co-op profile file, and guest
   trigger progress is persisted by stable key. Decide how a guest can export/recover that data if
   the host disappears or changes devices; no cloud sync or migration is implemented.
4. **Player identity binding:** the prototype binds one ephemeral session peer to one
   host-side player node; guests currently map to collision-aware horizontal placeholder bodies. The production
   policy for authenticated identity, actual `PlayerController` ownership and respawn/reconnect
   binding remains open.

## Acceptance gates

- A deterministic headless host/client harness proves connect, disconnect, identity assignment,
  host ownership and return-to-menu cleanup.
- Unauthorized peer commands, invalid sequences, duplicate actions and out-of-range values are
  rejected without mutating canonical state.
- A two-client vertical slice exercises one interaction, late join/current-state snapshot,
  disconnect cleanup and the approved host-loss behavior.
- Latency and packet loss are simulated; host CPU, memory and bandwidth are measured at the
  selected entity budget. Rendering and target-device visual review remain separate gates.
