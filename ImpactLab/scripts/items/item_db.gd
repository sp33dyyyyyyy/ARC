class_name ItemDB
extends RefCounted
## Item catalogue. Add new weapons, equipment, props or NPC types here.
## kind: weapon | medical | tool | prop | rope | npc
## Optional "model": res:// path to a premade .glb/.tscn that replaces the procedural model.

const CATEGORIES := ["weapons", "medical", "misc", "environment", "npcs"]
const CATEGORY_NAMES := {"weapons": "Weapons", "medical": "Medical", "misc": "Tools", "environment": "Objects", "npcs": "NPCs"}

const ITEMS := {
	# ---------------------------------------------------------- weapons
	"pistol": {"name": "Semi-auto pistol", "category": "weapons", "kind": "weapon", "desc": "15-round semi-automatic pistol.",
		"mag": 15, "damage": 34.0, "impulse": 6.0, "range": 120.0, "fire_delay": 0.14, "reload_time": 1.5, "model": "res://assets/models/pistol.glb"},
	"knife": {"name": "Knife", "category": "weapons", "kind": "weapon", "desc": "Fixed-blade knife. Causes bleeding.",
		"damage": 16.0, "impulse": 2.0, "range": 1.7, "fire_delay": 0.38, "model": "res://assets/models/knife.glb"},
	"bat": {"name": "Baseball bat", "category": "weapons", "kind": "weapon", "desc": "Ash wood bat. Heavy blunt impacts.",
		"damage": 24.0, "impulse": 16.0, "range": 2.1, "fire_delay": 0.6, "model": "res://assets/models/bat.glb"},
	# ---------------------------------------------------------- medical
	"heal_inj": {"name": "Healing injection", "category": "medical", "kind": "medical", "desc": "Restores health and reduces pain.", "color": Color(0.2, 0.85, 0.35)},
	"recovery_inj": {"name": "Recovery injection", "category": "medical", "kind": "medical", "desc": "Fictional: wakes an unconscious person and revives a recently downed one.", "color": Color(0.25, 0.55, 1.0)},
	"stab_inj": {"name": "Stabilisation injection", "category": "medical", "kind": "medical", "desc": "Fictional: stops all bleeding and stabilises blood loss.", "color": Color(1.0, 0.6, 0.1)},
	"medkit": {"name": "Medical kit", "category": "medical", "kind": "medical", "desc": "Full treatment: heals, sets fractures, stops bleeding."},
	"bandage": {"name": "Bandages", "category": "medical", "kind": "medical", "desc": "Stops bleeding on the worst wound."},
	# ---------------------------------------------------------- tools
	"physgun": {"name": "Physics tool", "category": "misc", "kind": "tool", "desc": "Grab, move, rotate, throw or freeze objects and bodies."},
	"remover": {"name": "Removal tool", "category": "misc", "kind": "tool", "desc": "Removes the object or NPC you aim at."},
	"ropetool": {"name": "Rope tool", "category": "misc", "kind": "tool", "desc": "Tap two points to tie a rope between them."},
	"rope": {"name": "Hanging rope", "category": "misc", "kind": "rope", "desc": "A rope hanging from the point you aim at."},
	# ---------------------------------------------------------- environment props
	"crate": {"name": "Wooden crate", "category": "environment", "kind": "prop", "desc": "Breakable wooden crate.", "mass": 18.0, "surface": "wood", "break_force": 260.0},
	"crate_small": {"name": "Small crate", "category": "environment", "kind": "prop", "desc": "Light breakable crate.", "mass": 6.0, "surface": "wood", "break_force": 160.0},
	"barrel": {"name": "Metal barrel", "category": "environment", "kind": "prop", "desc": "Heavy steel drum.", "mass": 40.0, "surface": "metal"},
	"chair": {"name": "Chair", "category": "environment", "kind": "prop", "desc": "Steel-frame chair.", "mass": 6.0, "surface": "metal"},
	"table": {"name": "Table", "category": "environment", "kind": "prop", "desc": "Wooden table.", "mass": 25.0, "surface": "wood"},
	"glass_pane": {"name": "Glass pane", "category": "environment", "kind": "prop", "desc": "Free-standing pane that shatters.", "mass": 10.0, "surface": "glass", "break_force": 40.0},
	"cinder": {"name": "Concrete block", "category": "environment", "kind": "prop", "desc": "Heavy cinder block.", "mass": 15.0, "surface": "concrete"},
	"ball": {"name": "Rubber ball", "category": "environment", "kind": "prop", "desc": "Bouncy test ball.", "mass": 1.0, "surface": "plastic"},
	"plank": {"name": "Wooden plank", "category": "environment", "kind": "prop", "desc": "Long plank for ramps.", "mass": 5.0, "surface": "wood"},
	# ---------------------------------------------------------- npcs
	"npc_passive": {"name": "Civilian (passive)", "category": "npcs", "kind": "npc", "npc_kind": "passive", "desc": "Avoids conflict, flees from danger."},
	"npc_neutral": {"name": "Civilian (neutral)", "category": "npcs", "kind": "npc", "npc_kind": "neutral", "desc": "Goes about their business, defends themselves."},
	"npc_hostile": {"name": "Brawler (hostile)", "category": "npcs", "kind": "npc", "npc_kind": "hostile", "desc": "Attacks you on sight with fists."},
	"dummy": {"name": "Test dummy", "category": "npcs", "kind": "npc", "npc_kind": "dummy", "desc": "Crash-test dummy. Ragdoll only, no AI or blood."},
}

static func get_def(id: String) -> Dictionary:
	return ITEMS.get(id, {})

static func ids_in(category: String) -> Array:
	var out: Array = []
	for id in ITEMS:
		if ITEMS[id]["category"] == category:
			out.append(id)
	return out

static func search(text: String) -> Array:
	var q := text.strip_edges().to_lower()
	var out: Array = []
	for id in ITEMS:
		var d: Dictionary = ITEMS[id]
		if q == "" or str(d["name"]).to_lower().contains(q) or str(d["desc"]).to_lower().contains(q) or id.contains(q):
			out.append(id)
	return out

static func is_equipment(id: String) -> bool:
	var k: String = get_def(id).get("kind", "")
	return k == "weapon" or k == "medical" or k == "tool"
