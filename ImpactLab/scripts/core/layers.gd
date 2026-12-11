class_name Layers
extends RefCounted
## Physics layer bit values. Names match project.godot [layer_names].
##
## Stairs use two colliders: the real step boxes (STEPS) which props, ragdolls,
## debris and bullets touch, and an invisible smooth slope (RAMP) which only
## the player and NPC capsules touch, so characters glide up stairs instead of
## snagging on every riser.

const WORLD := 1        # static map geometry
const PLAYER := 2       # player capsule
const NPC := 4          # NPC capsule (animated mode)
const PROP := 8         # dynamic props
const HITBOX := 16      # NPC limb hit areas (animated mode)
const RAGDOLL := 32     # ragdoll limb bodies
const DEBRIS := 64      # shards, casings, planks
const RAMP := 128       # invisible stair slope for characters only
const STEPS := 256      # real stair steps (everything except characters)

const WORLD_ALL := WORLD | STEPS         # static geometry as seen by physics objects, rays and shots
const CHAR_WORLD := WORLD | RAMP         # static geometry as seen by player / NPC capsules
const FLOOR_RAY := WORLD | STEPS | RAMP  # any walkable surface (footsteps, ground checks)

# What weapons / tools can hit.
const SHOT_MASK := WORLD | STEPS | PROP | HITBOX | RAGDOLL | DEBRIS
const GRAB_MASK := PROP | HITBOX | RAGDOLL | DEBRIS
const SOLID_MASK := WORLD | STEPS | PROP
const BLOOD_MASK := WORLD | STEPS | PROP
