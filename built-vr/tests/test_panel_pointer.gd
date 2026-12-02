extends RefCounted

func run() -> void:
	var xf := Transform3D.IDENTITY
	var size := Vector2(0.3, 0.225)
	var centre := PanelPointer.hit_uv(Vector3(0, 0, 1), Vector3(0, 0, -1), xf, size)
	T.near(centre.x, 0.5, 0.0001, "centre u")
	T.near(centre.y, 0.5, 0.0001, "centre v")
	var right := PanelPointer.hit_uv(Vector3(0.075, 0, 1), Vector3(0, 0, -1), xf, size)
	T.near(right.x, 0.75, 0.0001, "quarter-width offset gives u 0.75")
	var up := PanelPointer.hit_uv(Vector3(0, 0.05625, 1), Vector3(0, 0, -1), xf, size)
	T.near(up.y, 0.25, 0.0001, "above centre gives smaller v (top is v=0)")
	T.eq(PanelPointer.hit_uv(Vector3(0, 0, 1), Vector3(1, 0, 0), xf, size), PanelPointer.MISS, "parallel ray misses")
	T.eq(PanelPointer.hit_uv(Vector3(0, 0, -1), Vector3(0, 0, 1), xf, size), PanelPointer.MISS, "ray from behind misses")
	T.eq(PanelPointer.hit_uv(Vector3(1, 0, 1), Vector3(0, 0, -1), xf, size), PanelPointer.MISS, "outside bounds misses")
	T.eq(PanelPointer.hit_uv(Vector3(0, 0, -1), Vector3(0, 0, -1), xf, size), PanelPointer.MISS, "panel behind the ray misses")
	var moved := Transform3D(Basis.from_euler(Vector3(0, PI / 2, 0)), Vector3(2, 0, 0))
	var rotated := PanelPointer.hit_uv(Vector3(3, 0, 0), Vector3(-1, 0, 0), moved, size)
	T.near(rotated.x, 0.5, 0.0001, "rotated and moved panel centre u")
