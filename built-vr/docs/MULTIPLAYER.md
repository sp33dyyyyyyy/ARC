# Making BUILT VR multiplayer

Nothing here is built yet. This is the plan, written against how the game works today.

## What has to be shared

| Thing | Today | In multiplayer |
|---|---|---|
| Players' heads and hands | local XR rig | each player sends head + both hand poses ~30 times a second; everyone else draws avatars (a head, two hands, a name) |
| Loose pieces (boards, tools, bricks gone, sheets, rope) | `Grabbable` RigidBody3D | one machine simulates each body; the rest show it, smoothed |
| Holding something | `Grabbable.grab/release` | the holder is the simulator for that item while held (feels instant), hands it back to the host on release |
| Cutting | `Cutter.cut` splits a piece into new pieces | the cut is an event (piece id, plane, kerf); every machine runs the same split and the host names the new pieces |
| Nails, screws, bolts, holes, paint, sanding, planing | `Embedded` records, `Holes`, `Paint`, shavings | events too (piece id + local position + type), never meshes |
| Structure (joints, creaks, snaps) | `StructureManager` | host only; clients get "this joint broke" events |
| Spawning from the tablet, Clear all | `Spawner` | request to the host; host spawns and announces |
| Safety kit, battery charge, tool state | per object | small state packets on change |

## Recommended architecture: one player hosts

The host (a Quest 3) runs the real physics and structure simulation. Everyone else runs a lightweight copy: bodies are driven by host snapshots, hands and held items are local.

1. **Transport.** Godot's high-level multiplayer with `ENetMultiplayerPeer` (UDP). Same-room play works over Wi-Fi with the host's local address (a join code or a QR code on the tablet). Over the internet you need either a small relay/matchmaking server (cheapest: a few-line WebSocket server that swaps addresses, then `WebRTCMultiplayerPeer` with a public STUN server) or port forwarding. Quest standalone cannot use Steam or Epic networking, and Meta's own multiplayer SDK needs a store-listed app, so Godot + your own tiny server is the practical route.
2. **Snapshots.** The host sends each awake body's position, rotation and velocity at 15 to 20 Hz, only for bodies near each player or that moved. Clients interpolate about 100 ms behind. Sleeping bodies cost nothing, which the existing physics budget already encourages. Pack to 16 bits per number: about 20 bytes a body, so 100 moving bodies at 20 Hz is about 40 kB/s.
3. **Grabbing without lag.** When you grab something you tell the host and become its owner: your machine simulates it and streams its pose, so it follows your hand with no round trip. When you let go the host takes over from your last position and velocity. If two people grab the same board it goes to whoever grabbed first; the other sees it glow red.
4. **Events, not state, for anything that changes a piece.** Cuts, fastener driving, holes, paint and sanding are sent as small commands and replayed identically on every machine. Everything that picks a result (which side of a cut a fastener ends up on, who owns which new piece) is decided by the host and sent back, so all machines agree.
5. **Structure.** Joint strain, creep, snaps and the rope solver run on the host only. Clients just show what the host reports.
6. **Voice.** Godot has no built-in voice. Either mix Opus audio over the same peer connection (a small custom channel) or lean on the headset's party chat, which already works for Quest players in the same game.

## What makes this hard in this game specifically

- **Cutting creates new bodies.** New pieces need the same ids everywhere; the host assigns them and clients adopt the ids when they replay the cut.
- **Many bodies per object.** The rope is 12 bodies, a scaffold or a pile of timber is dozens. Snapshot only awake bodies and reduce the rate with distance.
- **Determinism is not available.** Jolt is not bitwise deterministic across devices, so clients must never simulate pieces on their own for long; they follow the host's snapshots and snap back when they drift.
- **Frame budget.** A Quest 3 already runs the physics. The host pays physics plus networking, so cap players (4 is realistic) and reuse the existing physics-budget levels.
- **Persistence.** There is no save system yet. Joining mid-build means the host sends a full world dump (every piece, cut, fastener and coat of paint). That dump also becomes the save file.

## Build order

1. **Two headsets, avatars only** (head, hands, names, join code). Proves the connection and the latency. About a week.
2. **Shared loose pieces**: snapshots, ownership on grab, tablet spawning through the host. This alone makes it playable: pass a board, stack sheets together.
3. **Shared edits**: cuts, nails, screws, holes, paint, as events with host-assigned ids. This is where most of the work is.
4. **Shared structure**: joint breaks, creaks, rope.
5. **Late join, save and load, voice, reconnect.**

Tests that exist today (cuts, fasteners, structure, physics feel) would run unchanged on the host, and each new event type gets a test that applies the same event on two simulated peers and compares the result.
