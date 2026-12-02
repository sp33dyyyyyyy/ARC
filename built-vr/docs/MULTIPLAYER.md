# Making BUILT VR multiplayer, with private servers

**Status:** build order steps 1 and 2 are done. Step 1: headset-hosted worlds on the same Wi-Fi, a six-digit code, an optional PIN, avatars. Step 2 (`scripts/net/net_world.gd`): the loose pieces that come from the tablet are shared: the host sends where each awake one is at 15 Hz, the others show frozen copies; picking one up makes you its simulator while you hold it and the host takes it back (with your last speed) when you let go; spawning and deleting from any tablet reaches everyone; a late joiner gets everything already there. Step 3 (done, same file): **cuts and fasteners** are shared too: a cut piece is sent as the faces of its wood (the same data a saved world uses, `scripts/core/world_codec.gd`), a nail or screw as where it went in and how deep, and every headset rebuilds the joints itself. **Not shared yet:** what a tool is doing in the moment, and marks and sanding made after a piece first appeared. The saved-world format also gives late joiners and, later, a hosted server what they need. Everything after that is still plan. This is written against how the game works today. The model is **private servers**: you create your own world, only people you invite can join, and the world stays as you left it. There is no public lobby.

## What a "private server" is

A private server is one world with an owner, an invite code, an optional password and a saved build. There are two ways to run one, and the game can support both with the same code:

| | Host on a headset | Hosted server |
|---|---|---|
| Who runs the physics | the owner's Quest 3 | a small always-on machine (a cheap cloud VM running headless Godot) |
| Cost | free | a few pounds or dollars a month per world, more if many run at once |
| World lives while the owner is away | no, it closes with the headset | yes, friends can join and keep building |
| Number of players | about 3 to 4 | more, because no headset is doing the rendering |
| Setup for the owner | press "Start world", read out the code | press "Create world", the server does the rest |

Start with the first. The same server code then runs headless on a VM for the second, so nothing is thrown away.

## Joining and privacy

- **Invite code and password.** The owner's world gets a short code (like `OAK-4821`) and an optional password. Joining needs both. The code is looked up on a tiny **rendezvous service** that only maps codes to addresses; it never sees the build.
- **Allow list.** The owner can also keep a list of players who may join without the password, and a kick/ban list. Players are identified by a random id the game makes on first run and stores on the headset (no accounts, no email, no personal data).
- **Hosted server access.** The server refuses any connection that does not present the right code and password, and rate-limits attempts so codes cannot be guessed. Traffic is encrypted (DTLS for ENet or WebRTC, which Godot supports).
- **Roles.** Owner (can kick, change settings, delete the world), builders (can do everything), visitors (can look, grab and carry but not cut or fasten; useful for kids or guests).
- **Moderation basics.** A mute button, a "go back to spawn" button for stuck players, and a log of who cut or removed what, so a griefed build can be rolled back to the last autosave.

## What has to be shared

| Thing | Today | In multiplayer |
|---|---|---|
| Players' heads and hands | local XR rig | each player sends head and both hand poses about 30 times a second; everyone else draws avatars (a head, two hands, a name) |
| Loose pieces (boards, tools, sheets, rope) | `Grabbable` RigidBody3D | one machine simulates each body; the rest show it, smoothed |
| Holding something | `Grabbable.grab/release` | the holder simulates that item while held (feels instant) and hands it back to the host on release |
| Cutting | `Cutter.cut` splits a piece into new pieces | the cut is an event (piece id, plane, kerf); every machine runs the same split and the host names the new pieces |
| Nails, screws, bolts, holes, sanding, planing | `Embedded` records, `Holes`, shavings | events too (piece id, local position, type), never meshes |
| Structure (joints, creaks, snaps) | `StructureManager` | host only; clients get "this joint broke" events |
| Spawning from the tablet, Clear all | `Spawner` | a request to the host; the host spawns and announces |
| Safety kit, battery charge, tool state | per object | small state packets on change |

## Networking

1. **Transport.** Godot's high-level multiplayer with `ENetMultiplayerPeer` (UDP) for a hosted server or a headset on the same Wi-Fi, and `WebRTCMultiplayerPeer` for headset-to-headset over the internet (the rendezvous service doubles as the WebRTC signalling server, and a free public STUN server handles most home routers; a small TURN relay covers the rest). Quest standalone cannot use Steam or Epic networking, and Meta's own multiplayer SDK needs a store-listed app, so Godot plus your own tiny server is the practical route.
2. **Snapshots.** The host sends each awake body's position, rotation and velocity at 15 to 20 Hz, only for bodies near each player or that moved. Clients interpolate about 100 ms behind. Sleeping bodies cost nothing, which the existing physics budget already encourages. Packed to 16 bits per number that is about 20 bytes a body, so 100 moving bodies at 20 Hz is about 40 kB/s.
3. **Grabbing without lag.** When you grab something you tell the host and become its owner: your machine simulates it and streams its pose, so it follows your hand with no round trip. When you let go the host takes over from your last position and velocity. If two people grab the same board it goes to whoever grabbed first.
4. **Events, not state, for anything that changes a piece.** Cuts, fastener driving, holes and sanding are sent as small commands and replayed identically on every machine. Everything that picks a result (which side of a cut a fastener ends up on, which new piece gets which id) is decided by the host and sent back, so all machines agree.
5. **Structure.** Joint strain, creep, snaps and the rope solver run on the host only. Clients show what the host reports.
6. **Voice.** Godot has no built-in voice. Either mix Opus audio over the same connection (a small custom channel) or lean on the headset's party chat, which already works between Quest players.

## Saving worlds (needed for private servers)

A private world has to survive everyone leaving. That needs a **world file**: every piece (size, grade, position, cuts as the stored solid), every fastener, hole, connector, bolt and how worn each blade is. The host autosaves it every few minutes and on exit; a hosted server keeps the last several autosaves so a griefed or broken build can be rolled back. The same dump is what a late joiner receives, so one piece of work gives you saving, loading, late join and rollback.

## What makes this hard in this game specifically

- **Cutting creates new bodies.** New pieces need the same ids everywhere; the host assigns them and clients adopt the ids when they replay the cut.
- **Many bodies per object.** The rope is 12 bodies, a scaffold or a pile of timber is dozens. Snapshot only awake bodies and send them less often the further away they are.
- **Determinism is not available.** Jolt is not bitwise deterministic across devices, so clients must never simulate pieces on their own for long; they follow the host's snapshots and snap back when they drift.
- **Frame budget.** A Quest 3 already runs the physics. A headset host pays physics plus networking, so cap players at 4 and reuse the existing physics-budget levels. A hosted server has no rendering to pay for and can carry more.
- **Hosted servers cost money and need looking after.** Someone has to pay for them, update them when the game updates, and decide what happens to abandoned worlds (delete after 30 days of nobody joining is typical).

## Build order

1. **Two headsets, avatars only**: head, hands, names, invite code and password, rendezvous service. Proves the connection and the latency.
2. **Shared loose pieces**: snapshots, ownership on grab, tablet spawning through the host. This alone is playable: pass a board, stack sheets together.
3. **World file**: save and load a world on one headset. Needed before anything else is useful to a private world.
4. **Shared edits**: cuts, nails, screws, holes, as events with host-assigned ids. This is where most of the work is.
5. **Shared structure**: joint breaks, creaks, rope.
6. **Private-world features**: owner and visitor roles, allow list, kick, autosave rollback.
7. **Hosted servers**: the same host code run headless on a VM, plus a small "create world" service.

Tests that exist today (cuts, fasteners, structure, physics feel) would run unchanged on the host, and each new event type gets a test that applies the same event on two simulated peers and compares the result.
