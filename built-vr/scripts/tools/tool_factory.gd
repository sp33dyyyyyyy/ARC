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
		_: return null
	if not ObjectBudget.try_acquire():
		g.free()
		return null
	g.set_meta("tool_id", tool_id)
	g.tree_exiting.connect(ObjectBudget.release, CONNECT_ONE_SHOT)
	return g
