class_name ItemDB
extends RefCounted
## Item catalogue. Add new weapons, equipment, props or NPC types here.
## kind: weapon | medical | tool | prop | rope | npc | target | scenario
## Medical equipment lives in MedActions.EQUIPMENT; devices, mannequins and scenarios in MedItems.
## Optional "model": res:// path to a premade .glb/.tscn that replaces the procedural model.

const CATEGORIES := ["npcs", "dummies", "weapons", "medical", "diagnostics", "supplies", "anatomy", "mannequins", "furniture", "transport",
	"rehab", "scenarios", "props", "construction", "tools", "environment", "setups"]
const CATEGORY_NAMES := {"npcs": "NPCs", "dummies": "Dummies", "weapons": "Weapons", "medical": "Injections & kits", "props": "Physics props",
	"construction": "Construction", "tools": "Tools", "environment": "Environment", "setups": "Saved setups",
	"diagnostics": "Diagnostic equipment", "supplies": "Medical supplies", "anatomy": "Anatomical models", "mannequins": "Training mannequins",
	"furniture": "Hospital furniture", "transport": "Patient transport", "rehab": "Rehabilitation", "scenarios": "Medical scenarios"}

## Data driven props: "box" (size) or "cyl" ([radius, height]) give the physics shape;
## "pbr" is a PBR material from Mats.PBR for procedural boxes; "visual" is a premade model id
## (assets/models) fitted to the shape; "light" adds a work light.
const BASE := {
	# ---------------------------------------------------------- npcs
	"npc_passive": {"name": "Civilian (passive)", "category": "npcs", "kind": "npc", "npc_kind": "passive", "desc": "Avoids conflict, flees from danger."},
	"npc_neutral": {"name": "Civilian (neutral)", "category": "npcs", "kind": "npc", "npc_kind": "neutral", "desc": "Goes about their business, defends themselves."},
	"npc_hostile": {"name": "Brawler (hostile)", "category": "npcs", "kind": "npc", "npc_kind": "hostile", "desc": "Attacks you on sight with fists."},
	# ---------------------------------------------------------- dummies and targets
	"dummy": {"name": "Test dummy", "category": "dummies", "kind": "npc", "npc_kind": "dummy", "desc": "Crash-test dummy. Ragdoll only, no AI or blood."},
	"target_paper": {"name": "Paper target", "category": "dummies", "kind": "target", "target": "paper", "desc": "Silhouette board that collects bullet holes."},
	"target_steel": {"name": "Steel target", "category": "dummies", "kind": "target", "target": "steel", "desc": "Swinging steel silhouette that rings when hit."},
	"target_plate": {"name": "Steel plate", "category": "dummies", "kind": "target", "target": "plate", "desc": "Round reactive plate."},
	"target_popper": {"name": "Popper", "category": "dummies", "kind": "target", "target": "popper", "desc": "Falls when hit, then stands back up."},
	# ---------------------------------------------------------- weapons
	"pistol": {"name": "Semi-auto pistol", "category": "weapons", "kind": "weapon", "desc": "15-round semi-automatic pistol.",
		"gun": true, "mag": 15, "damage": 34.0, "impulse": 6.0, "range": 120.0, "fire_delay": 0.14, "reload_time": 1.5, "sound": "gunshot", "model": "res://assets/models/pistol.glb"},
	"revolver": {"name": "Revolver", "category": "weapons", "kind": "weapon", "desc": "Six-shot double-action revolver. Heavy, slow, hits hard.",
		"gun": true, "mag": 6, "damage": 62.0, "impulse": 10.0, "range": 140.0, "fire_delay": 0.42, "reload_time": 2.4, "spread": 0.006, "recoil": 1.8, "sound": "shot_revolver", "grip": Vector3.ZERO},
	"smg": {"name": "Submachine gun", "category": "weapons", "kind": "weapon", "desc": "30-round compact full-auto. Hold the trigger; use two hands to steady it.",
		"gun": true, "auto": true, "mag": 30, "damage": 19.0, "impulse": 3.0, "range": 90.0, "fire_delay": 0.065, "reload_time": 1.8, "spread": 0.02, "recoil": 0.7, "sound": "shot_smg", "two_handed": true, "grip": Vector3.ZERO},
	"shotgun": {"name": "Pump shotgun", "category": "weapons", "kind": "weapon", "desc": "Eight shells, nine pellets each. Devastating up close. Two hands.",
		"gun": true, "mag": 8, "damage": 13.0, "pellets": 9, "impulse": 2.4, "range": 45.0, "fire_delay": 0.8, "reload_time": 2.8, "spread": 0.055, "recoil": 2.6, "sound": "shot_shotgun", "two_handed": true, "grip": Vector3.ZERO},
	"rifle": {"name": "Assault rifle", "category": "weapons", "kind": "weapon", "desc": "30-round full-auto rifle. Hold the trigger; two hands for accuracy.",
		"gun": true, "auto": true, "mag": 30, "damage": 29.0, "impulse": 5.0, "range": 220.0, "fire_delay": 0.085, "reload_time": 2.1, "spread": 0.012, "recoil": 1.1, "sound": "shot_rifle", "two_handed": true, "grip": Vector3.ZERO},
	"sniper": {"name": "Bolt-action rifle", "category": "weapons", "kind": "weapon", "desc": "Five rounds, one shot each. Long range, steady hands.",
		"gun": true, "mag": 5, "damage": 96.0, "impulse": 14.0, "range": 500.0, "fire_delay": 1.1, "reload_time": 3.0, "spread": 0.002, "recoil": 2.2, "sound": "shot_sniper", "two_handed": true, "grip": Vector3.ZERO},
	"lever_rifle": {"name": "Lever-action rifle", "category": "weapons", "kind": "weapon", "desc": "Nine rounds of heavy rifle ammunition. Work the lever between shots. Two hands.",
		"gun": true, "mag": 9, "damage": 58.0, "impulse": 9.0, "range": 320.0, "fire_delay": 0.55, "reload_time": 3.2, "spread": 0.006, "recoil": 1.8, "sound": "shot_rifle", "two_handed": true, "grip": Vector3.ZERO},
	"knife": {"name": "Knife", "category": "weapons", "kind": "weapon", "melee": "slash", "desc": "Fixed-blade knife. Causes bleeding.",
		"damage": 16.0, "impulse": 2.0, "range": 1.7, "fire_delay": 0.38, "model": "res://assets/models/knife.glb"},
	"bat": {"name": "Baseball bat", "category": "weapons", "kind": "weapon", "melee": "blunt", "desc": "Ash wood bat. Heavy blunt impacts.",
		"damage": 24.0, "impulse": 16.0, "range": 2.1, "fire_delay": 0.6, "model": "res://assets/models/bat.glb"},
	"crowbar": {"name": "Crowbar", "category": "weapons", "kind": "weapon", "melee": "blunt", "desc": "Forged steel crowbar. Swing it.",
		"damage": 22.0, "impulse": 14.0, "range": 1.7, "fire_delay": 0.5, "grip": Vector3.ZERO},
	"machete": {"name": "Machete", "category": "weapons", "kind": "weapon", "melee": "slash", "desc": "Long slashing blade. Causes heavy bleeding.",
		"damage": 30.0, "impulse": 5.0, "range": 1.9, "fire_delay": 0.45, "grip": Vector3.ZERO},
	"axe": {"name": "Fire axe", "category": "weapons", "kind": "weapon", "melee": "slash", "desc": "Heavy two-edged axe head on a long haft.",
		"damage": 42.0, "impulse": 12.0, "range": 2.0, "fire_delay": 0.7, "grip": Vector3.ZERO},
	"sledge": {"name": "Sledgehammer", "category": "weapons", "kind": "weapon", "melee": "blunt", "desc": "Slow, enormous blunt force.",
		"damage": 48.0, "impulse": 32.0, "range": 2.1, "fire_delay": 0.9, "grip": Vector3.ZERO},
	# ---------------------------------------------------------- medical
	"hammer": {"name": "Claw hammer", "category": "weapons", "kind": "weapon", "melee": "blunt", "desc": "Steel-head hammer. Short, fast, hard.",
		"damage": 22.0, "impulse": 5.0, "range": 1.1, "fire_delay": 0.4, "grip": Vector3.ZERO},
	"wrench": {"name": "Pipe wrench", "category": "weapons", "kind": "weapon", "melee": "blunt", "desc": "Heavy adjustable wrench.",
		"damage": 26.0, "impulse": 6.0, "range": 1.1, "fire_delay": 0.45, "grip": Vector3.ZERO},
	"pipe": {"name": "Lead pipe", "category": "weapons", "kind": "weapon", "melee": "blunt", "desc": "A length of iron pipe.",
		"damage": 30.0, "impulse": 9.0, "range": 1.5, "fire_delay": 0.55, "grip": Vector3.ZERO},
	"frag_grenade": {"name": "Frag grenade", "category": "weapons", "kind": "gear", "throwable": "frag", "desc": "Fragmentation grenade: 3 s fuse, blast and shrapnel (cover stops both). Press the trigger to throw.", "grip": Vector3.ZERO},
	"smoke_grenade": {"name": "Smoke grenade", "category": "weapons", "kind": "gear", "throwable": "smoke", "desc": "Pops after a short fuse and pours out a smoke cloud for about 20 s (cosmetic: NPCs still see through it).", "grip": Vector3.ZERO},
	"heal_inj": {"name": "Healing injection", "category": "medical", "kind": "medical", "desc": "Restores health and reduces pain.", "color": Color(0.2, 0.85, 0.35)},
	"recovery_inj": {"name": "Recovery injection", "category": "medical", "kind": "medical", "desc": "Fictional: wakes an unconscious person and revives a recently downed one.", "color": Color(0.25, 0.55, 1.0)},
	"stab_inj": {"name": "Stabilisation injection", "category": "medical", "kind": "medical", "desc": "Fictional: stops all bleeding and stabilises blood loss.", "color": Color(1.0, 0.6, 0.1)},
	"medkit": {"name": "Medical kit", "category": "medical", "kind": "medical", "desc": "Full treatment: heals, sets fractures, stops bleeding."},
	"bandage": {"name": "Bandages", "category": "medical", "kind": "medical", "desc": "Stops bleeding on the worst wound."},
	# ---------------------------------------------------------- physics props
	"crate": {"name": "Wooden crate", "category": "props", "kind": "prop", "desc": "Breakable wooden crate.", "mass": 18.0, "surface": "wood", "break_force": 260.0},
	"crate_small": {"name": "Small crate", "category": "props", "kind": "prop", "desc": "Light breakable crate.", "mass": 6.0, "surface": "wood", "break_force": 160.0},
	"barrel": {"name": "Metal barrel", "category": "props", "kind": "prop", "desc": "Heavy steel drum.", "mass": 40.0, "surface": "metal"},
	"military_crate": {"name": "Military crate", "category": "props", "kind": "prop", "desc": "Old ammunition crate. Tough.", "mass": 22.0, "surface": "wood", "box": Vector3(0.62, 0.36, 0.34), "visual": "old_military_crate"},
	"plastic_crate": {"name": "Plastic crate", "category": "props", "kind": "prop", "desc": "Stackable storage crate.", "mass": 4.0, "surface": "plastic", "box": Vector3(0.6, 0.4, 0.4), "visual": "plastic_crate_02"},
	"propane": {"name": "Gas cylinder", "category": "props", "kind": "prop", "desc": "Steel gas bottle. Inert in this sandbox.", "mass": 18.0, "surface": "metal", "cyl": [0.16, 0.68], "visual": "propane_tank"},
	"chair": {"name": "Chair", "category": "props", "kind": "prop", "desc": "Wooden chair.", "mass": 6.0, "surface": "wood"},
	"table": {"name": "Table", "category": "props", "kind": "prop", "desc": "Wooden table.", "mass": 25.0, "surface": "wood"},
	"cinder": {"name": "Concrete block", "category": "props", "kind": "prop", "desc": "Heavy cinder block.", "mass": 15.0, "surface": "concrete"},
	"plank": {"name": "Wooden plank", "category": "props", "kind": "prop", "desc": "Long plank for ramps.", "mass": 5.0, "surface": "wood"},
	"traffic_cone": {"name": "Traffic cone", "category": "props", "kind": "prop", "desc": "Light plastic cone.", "mass": 1.5, "surface": "plastic", "cyl": [0.17, 0.7], "proc": "traffic_cone"},
	"fire_extinguisher": {"name": "Fire extinguisher", "category": "props", "kind": "prop", "desc": "Red steel cylinder. Inert.", "mass": 5.0, "surface": "metal", "cyl": [0.085, 0.5], "proc": "fire_extinguisher"},
	"jerry_can": {"name": "Jerry can", "category": "props", "kind": "prop", "desc": "Plastic fuel can (empty).", "mass": 2.5, "surface": "plastic", "box": Vector3(0.36, 0.5, 0.17), "proc": "jerry_can"},
	"tyre": {"name": "Tyre", "category": "props", "kind": "prop", "desc": "Car tyre on a steel rim.", "mass": 9.0, "surface": "plastic", "cyl": [0.33, 0.24], "proc": "tyre"},
	"toolbox": {"name": "Toolbox", "category": "props", "kind": "prop", "desc": "Steel toolbox.", "mass": 5.0, "surface": "metal", "box": Vector3(0.46, 0.2, 0.2), "proc": "toolbox"},
	"bucket": {"name": "Bucket", "category": "props", "kind": "prop", "desc": "Plastic bucket.", "mass": 0.9, "surface": "plastic", "cyl": [0.15, 0.3], "proc": "bucket"},
	"cardboard_box": {"name": "Cardboard box", "category": "props", "kind": "prop", "desc": "Taped cardboard box.", "mass": 3.0, "surface": "plastic", "box": Vector3(0.5, 0.4, 0.4), "proc": "cardboard_box"},
	"office_chair": {"name": "Office chair", "category": "props", "kind": "prop", "desc": "Swivel chair on a five-star base.", "mass": 9.0, "surface": "plastic", "box": Vector3(0.62, 1.0, 0.62), "proc": "office_chair"},
	"stool": {"name": "Stool", "category": "props", "kind": "prop", "desc": "Three-legged wooden stool.", "mass": 3.0, "surface": "wood", "cyl": [0.18, 0.46], "proc": "stool"},
	"monitor": {"name": "Monitor", "category": "props", "kind": "prop", "desc": "Desk monitor.", "mass": 4.0, "surface": "plastic", "box": Vector3(0.52, 0.42, 0.2), "proc": "monitor"},
	"sandbag": {"name": "Sandbag", "category": "props", "kind": "prop", "desc": "Heavy fabric sandbag.", "mass": 18.0, "surface": "grass", "box": Vector3(0.5, 0.2, 0.3), "proc": "sandbag"},
	"barricade": {"name": "Road barricade", "category": "props", "kind": "prop", "desc": "Striped steel barrier.", "mass": 30.0, "surface": "metal", "box": Vector3(1.6, 1.0, 0.5), "proc": "barricade"},
	"wheelie_bin": {"name": "Wheelie bin", "category": "props", "kind": "prop", "desc": "Green wheeled waste bin.", "mass": 12.0, "surface": "plastic", "box": Vector3(0.6, 1.05, 0.72), "proc": "wheelie_bin"},
	"anvil": {"name": "Anvil", "category": "props", "kind": "prop", "desc": "Cast iron anvil. Very heavy.", "mass": 50.0, "surface": "metal", "box": Vector3(0.5, 0.25, 0.18), "proc": "anvil"},
	"dumbbell": {"name": "Dumbbell", "category": "props", "kind": "prop", "desc": "Iron dumbbell.", "mass": 10.0, "surface": "metal", "box": Vector3(0.4, 0.12, 0.12), "proc": "dumbbell"},
	"kettlebell": {"name": "Kettlebell", "category": "props", "kind": "prop", "desc": "Cast iron kettlebell.", "mass": 12.0, "surface": "metal", "cyl": [0.11, 0.25], "proc": "kettlebell"},
	"bowling_ball": {"name": "Bowling ball", "category": "props", "kind": "prop", "desc": "Dense, heavy and round.", "mass": 6.0, "surface": "plastic", "sphere": 0.11, "proc": "bowling_ball"},
	"brick": {"name": "Brick", "category": "props", "kind": "prop", "desc": "Clay brick.", "mass": 2.3, "surface": "concrete", "box": Vector3(0.215, 0.065, 0.1), "proc": "brick"},
	"car_wreck": {"name": "Car wreck", "category": "transport", "kind": "prop", "desc": "Burnt-out saloon. Not drivable; very heavy.", "mass": 900.0, "surface": "metal", "box": Vector3(4.3, 1.45, 1.8), "proc": "car_wreck"},
	"dumpster": {"name": "Dumpster", "category": "props", "kind": "prop", "desc": "Green steel skip on casters.", "mass": 180.0, "surface": "metal", "box": Vector3(1.8, 1.3, 0.95), "proc": "dumpster"},
	"shipping_container": {"name": "Shipping container", "category": "props", "kind": "prop", "desc": "20 ft steel container. Immovable by hand.", "mass": 2200.0, "surface": "metal", "box": Vector3(6.06, 2.6, 2.44), "proc": "shipping_container"},
	"vending_machine": {"name": "Vending machine", "category": "props", "kind": "prop", "desc": "Drinks machine. Heavy.", "mass": 260.0, "surface": "metal", "box": Vector3(0.95, 1.85, 0.8), "proc": "vending_machine"},
	"park_bench": {"name": "Park bench", "category": "props", "kind": "prop", "desc": "Timber slats on cast iron legs.", "mass": 45.0, "surface": "wood", "box": Vector3(1.6, 0.85, 0.6), "proc": "park_bench"},
	"generator": {"name": "Generator", "category": "props", "kind": "prop", "desc": "Petrol generator in a roll cage (empty).", "mass": 70.0, "surface": "metal", "box": Vector3(0.9, 0.75, 0.55), "proc": "generator"},
	"shopping_cart": {"name": "Shopping cart", "category": "props", "kind": "prop", "desc": "Wire trolley on four wheels.", "mass": 12.0, "surface": "metal", "box": Vector3(0.55, 0.95, 1.0), "proc": "shopping_cart"},
	# ---------------------------------------------------------- construction
	"slab": {"name": "Concrete slab", "category": "construction", "kind": "prop", "desc": "2 m x 1 m precast slab.", "mass": 160.0, "surface": "concrete", "box": Vector3(2.0, 0.2, 1.0), "pbr": "wall_panel"},
	"wall_panel": {"name": "Wall panel", "category": "construction", "kind": "prop", "desc": "Standing precast wall panel.", "mass": 120.0, "surface": "concrete", "box": Vector3(1.5, 2.0, 0.18), "pbr": "wall_board"},
	"jersey": {"name": "Barrier block", "category": "construction", "kind": "prop", "desc": "Low concrete traffic barrier.", "mass": 180.0, "surface": "concrete", "box": Vector3(1.8, 0.8, 0.45), "pbr": "wall_dark"},
	"pillar": {"name": "Concrete pillar", "category": "construction", "kind": "prop", "desc": "Square column, 2.4 m.", "mass": 150.0, "surface": "concrete", "box": Vector3(0.4, 2.4, 0.4), "pbr": "wall_board"},
	"beam": {"name": "Steel beam", "category": "construction", "kind": "prop", "desc": "3 m steel girder.", "mass": 70.0, "surface": "metal", "box": Vector3(3.0, 0.2, 0.2), "pbr": "rust_metal"},
	"pallet": {"name": "Pallet", "category": "construction", "kind": "prop", "desc": "Wooden shipping pallet.", "mass": 12.0, "surface": "wood", "box": Vector3(1.2, 0.14, 0.8), "pbr": "floor_rough"},
	"steel_plate": {"name": "Steel plate", "category": "construction", "kind": "prop", "desc": "Diamond-plate sheet, 1.2 x 1.2 m.", "mass": 45.0, "surface": "metal", "box": Vector3(1.2, 0.06, 1.2), "pbr": "diamond_plate"},
	# ---------------------------------------------------------- tools
	"flashlight": {"name": "Flashlight", "category": "tools", "kind": "gear", "desc": "Hand torch. Pull the trigger to switch it on and off.", "grip": Vector3.ZERO},
	"physgun": {"name": "Physics tool", "category": "tools", "kind": "tool", "desc": "Grab, move, rotate, throw or freeze objects and bodies."},
	"remover": {"name": "Removal tool", "category": "tools", "kind": "tool", "desc": "Removes the object or NPC you aim at. Undo restores it."},
	"ropetool": {"name": "Rope tool", "category": "tools", "kind": "tool", "desc": "Tap two points to tie a rope between them."},
	# ---------------------------------------------------------- environment
	"rope": {"name": "Hanging rope", "category": "environment", "kind": "rope", "desc": "A rope hung from the point you aim at."},
	"glass_pane": {"name": "Glass pane", "category": "environment", "kind": "prop", "desc": "Free-standing pane that shatters.", "mass": 10.0, "surface": "glass", "break_force": 40.0},
	"ball": {"name": "Rubber ball", "category": "environment", "kind": "prop", "desc": "Bouncy test ball.", "mass": 1.0, "surface": "plastic"},
	"work_lamp": {"name": "Work lamp", "category": "environment", "kind": "prop", "desc": "Portable floodlight on a stand.", "mass": 9.0, "surface": "metal", "box": Vector3(0.4, 1.3, 0.4), "visual": "security_light", "light": true},
}

## Base items plus the medical equipment, devices, mannequins and scenarios (built once).
static var _merged: Dictionary = {}

static func all_items() -> Dictionary:
	if _merged.is_empty():
		_merged = BASE.duplicate()
		_merged.merge(MedActions.EQUIPMENT, true)
		_merged.merge(MedItems.ITEMS, true)
	return _merged

static func get_def(id: String) -> Dictionary:
	return all_items().get(id, {})

static func ids_in(category: String) -> Array:
	var out: Array = []
	var items := all_items()
	for id in items:
		if items[id]["category"] == category:
			out.append(id)
	return out

static func search(text: String) -> Array:
	var q := text.strip_edges().to_lower()
	var out: Array = []
	var items := all_items()
	for id in items:
		var d: Dictionary = items[id]
		if q == "" or str(d["name"]).to_lower().contains(q) or str(d["desc"]).to_lower().contains(q) or id.contains(q):
			out.append(id)
	return out

static func is_equipment(id: String) -> bool:
	var k: String = get_def(id).get("kind", "")
	return k == "weapon" or k == "medical" or k == "tool" or k == "gear"

static func is_placeable(id: String) -> bool:
	var k: String = get_def(id).get("kind", "")
	return k == "prop" or k == "npc" or k == "target" or k == "rope" or k == "scenario"
