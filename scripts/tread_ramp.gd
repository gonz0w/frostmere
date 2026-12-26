extends RefCounted
## Build from the high edge toward the low edge. The top of the rotated
## collision box runs through the center of each visible tread.
static func build(parent: Node3D, blocks: RefCounted, edge: Vector3, outward: Vector3,
		width: float, run: float, drop: float, count: int, material: String) -> void:
	var slope := outward * run - Vector3.UP * drop
	var lateral := Vector3.UP.cross(outward)
	var body := StaticBody3D.new()
	body.basis = Basis(lateral, slope.normalized().cross(lateral), slope.normalized())
	body.position = edge + slope * .5 - body.basis.y * .08
	body.set_meta("footstep", "wood" if material == "wood" else "stone")
	var shape := BoxShape3D.new()
	shape.size = Vector3(width,.16,slope.length())
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	parent.add_child(body)
	for i in range(count):
		var top := edge + slope * ((i+.5)/count)
		blocks.add(material,top-Vector3.UP*.1,lateral.abs()*width + outward.abs()*(run/count) + Vector3.UP*.2)
