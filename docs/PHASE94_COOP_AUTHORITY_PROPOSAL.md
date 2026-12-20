# Phase 94 — listen-host authority and transport proposal

## Decision already made

The first two-player slice will use a **host-authoritative listen server**: one player hosts
and plays locally; the other connects as a client. This fixes the topology, not every policy
below. There is still no multiplayer implementation in the project.

## Proposed first-slice authority matrix (review required)

| State/domain | Proposed canonical writer | Client/replication rule | First-slice boundary |
|---|---|---|---|
| Session and peer lifecycle | Host | Host admits peers, assigns session-local player IDs, spawns/removes player entities, and decides whether a request is valid. | No account identity or host migration assumed. |
| Player input/movement | Host simulates all authoritative bodies; a client sends input intent only for its assigned player. | Host clamps/validates input and simulates `CharacterBody3D`; clients display host snapshots. Local prediction is deferred until measured latency shows it is necessary. | No client-submitted transform, velocity, damage, inventory or reward is trusted. |
| Health, weapons and inventory | Host | Clients request actions; host validates weapon/state/cooldown/range and applies effects, then replicates results. | Prefer a small explicitly selected interaction before replicating full combat/inventory. |
| Vehicles | Host | Client may submit bounded driving input only after host confirms the current driver/seat; host simulates `VehicleBody3D`; clients interpolate replicated vehicle state. | No client authority transfer or arbitrary vehicle transform in the first slice. |
| NPCs and traffic | Host | Host owns AI decisions and entity spawn/despawn; clients receive bounded state snapshots and render remote entities. | Avoid running duplicate authoritative AI on each peer; measure host CPU before increasing NPC counts. |
| Missions, money and rewards | Host | Host owns mission start/progress/completion and calculates rewards; clients send requests and receive confirmed state. | Whether progress/rewards are shared or per-player remains undecided. |
| Static world/chunks | Deterministic local generation on each peer, based on host-approved world/map/generation versions and seed. | Each peer streams local visual/physics chunks around its local player; host replicates dynamic world changes and relevant shared entities. | Existing `user://chunks` cache is local cache only, not authority or replication. Validate exact version agreement before joining. |
| Dynamic destruction/world state | Host | Host accepts validated actions and replicates compact state changes; joining clients receive a current snapshot. | Scope and persistence granularity remain to be selected for the slice. |
| Clock/weather | Host owns canonical in-game time and weather segment; clients interpolate presentation from host state. | Do not let each peer independently advance divergent campaign time. | Local weather rendering remains client-side; target-hardware visual/perf QA is separate. |
| UI, graphics, controls | Each peer locally | No replication for personal input bindings, window/render settings, menus or HUD preferences. | Do not put these in shared campaign state. |
| Persistence | Host is the sole writer of canonical co-op world/campaign data. | Clients never write host campaign state. Preserve the existing single-player `user://save.bin` untouched. | Recommend a separate versioned co-op save; whether it lives only on host or is later cloud-backed remains open. |

This proposal deliberately keeps the listen host as the only gameplay authority. It is not a
peer-to-peer trust model. A host can still cheat in its own session; the goal is to prevent
guests from forging state and to keep both clients consistent.

## Transport candidate and reachability caveat

**Candidate for the first local/headless harness:** Godot's `ENetMultiplayerPeer` with a
listen host and direct client connection. It fits the chosen topology and can exercise two
peers without adding a third-party SDK. This repository currently has no transport code, so
the candidate has not been compiled or tested here.

Direct ENet connectivity does not itself provide matchmaking, NAT traversal or a relay. Before
choosing it for a public-internet slice, decide whether users may need to enter an address or
configure port forwarding. If the requirement is invite-and-join from arbitrary home networks
without router setup, evaluate a relay/platform networking service before implementation.
No credentials, backend or platform dependency is selected by this proposal.

## Session and failure policy proposal

- Use ephemeral session peer IDs for the first slice; do not equate them with save/profile IDs.
- Host departure ends the session cleanly and returns peers to menu. No host migration in the
  first slice unless explicitly added to requirements.
- A disconnect removes that peer's controlled entities and releases vehicle/interaction
  ownership through host-side cleanup; reconnect is a new authorization/spawn decision.
- Keep lobby/session state separate from persistent campaign state. Guests cannot write the
  host save; save at an explicit host-controlled checkpoint, using atomic replacement and a
  versioned schema if the separate co-op slot is approved.
- Expose a narrow RPC/command allowlist. Validate sender, ownership, sequence/rate, legal
  state transitions and relevant world constraints on the host; never expose generic remote
  method execution.

## Open approvals before network code

1. Public-internet reachability: direct address/port-forwarding acceptable, or must joining work
   without router setup via relay/platform service?
2. Campaign semantics: shared campaign/money/mission progress, or per-player progression inside
   one session? The authority rule is host either way, but save schema and gameplay differ.
3. Host departure policy: end the session (recommended for first slice) or require host
   migration/recovery?
4. Slice content: select one shared interaction whose authority can be tested before adding
   all combat, inventory, missions and vehicle systems.

## Acceptance gates

- A deterministic headless host/client harness proves connect, disconnect, identity assignment,
  host ownership and return-to-menu cleanup.
- Unauthorized peer commands, invalid sequences, duplicate actions and out-of-range values are
  rejected without mutating canonical state.
- A two-client vertical slice exercises one interaction, late join/current-state snapshot,
  disconnect cleanup and the approved host-loss behavior.
- Latency and packet loss are simulated; host CPU, memory and bandwidth are measured at the
  selected entity budget. Rendering and target-device visual review remain separate gates.
