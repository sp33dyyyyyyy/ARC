class_name ToolFactory
extends RefCounted
## Builds tools by id. Each tool takes one ObjectBudget slot (the tape's hook rides along free).

static func build(tool_id: String) -> Grabbable:
	var g: Grabbable
	match tool_id:
		"hand_saw": g = HandSaw.new()
		"tape": g = TapeMeasure.new()
		"pencil": g = PencilTool.new()
		"spirit_level": g = SpiritLevelTool.new()
		"workbench": g = Workbench.new()
		"sawhorse": g = Sawhorse.new()
		_: return null
	if not ObjectBudget.try_acquire():
		g.free()
		return null
	g.set_meta("tool_id", tool_id)
	g.tree_exiting.connect(ObjectBudget.release, CONNECT_ONE_SHOT)
	return g

## A frozen, non-simulated copy of a tool for the catalogue preview (no budget slot, no physics).
static func build_preview(tool_id: String) -> Node3D:
	var g: Grabbable
	match tool_id:
		"hand_saw": g = HandSaw.new()
		"tape": g = TapeMeasure.new()
		"pencil": g = PencilTool.new()
		"spirit_level": g = SpiritLevelTool.new()
		"workbench": g = Workbench.new()
		"sawhorse": g = Sawhorse.new()
		_: return null
	g.freeze = true
	g.gravity_scale = 0.0
	g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in g.get_children():
		if c is CollisionShape3D:
			c.disabled = true
	if g is TapeMeasure:
		g.hook.free()
		g.hook = null
	return g
