class_name WorldObjectFactory
extends RefCounted
## Modular primitive mesh builders for reusable graybox campus environment objects.
## Collision bodies are attached ONLY when placement.has_collision is true.


static func create_ground_base(world_size: Vector2, thickness: float, mats: WorldMaterialLibrary) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "GroundBase"
	body.position = Vector3(0.0, -thickness * 0.5, 0.0)

	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(world_size.x, thickness, world_size.y)
	mesh_inst.mesh = box
	mesh_inst.material_override = mats.ground
	body.add_child(mesh_inst)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size
	col.shape = shape
	body.add_child(col)
	return body


static func build_placement_node(placement: WorldObjectPlacement, mats: WorldMaterialLibrary) -> Node3D:
	var node: Node3D = null
	match placement.kind:
		WorldObjectPlacement.Kind.ROAD:
			node = _create_box_node(placement, mats.road)
		WorldObjectPlacement.Kind.COURTYARD:
			node = _create_box_node(placement, mats.courtyard)
		WorldObjectPlacement.Kind.GREEN_AREA:
			node = _create_box_node(placement, mats.grass)
		WorldObjectPlacement.Kind.BUILDING:
			node = _create_box_node(placement, mats.building)
		WorldObjectPlacement.Kind.ENTRANCE_GATE:
			node = _create_entrance_gate(placement, mats.gate)
		WorldObjectPlacement.Kind.BOUNDARY_WALL:
			node = _create_box_node(placement, mats.wall)
		WorldObjectPlacement.Kind.TREE:
			node = _create_tree_placeholder(placement, mats.trunk, mats.foliage)
		WorldObjectPlacement.Kind.BENCH:
			node = _create_box_node(placement, mats.bench)
		_:
			node = _create_box_node(placement, mats.ground)

	node.name = placement.object_id
	node.position = placement.position
	node.rotation_degrees = Vector3(0.0, placement.rotation_y_deg, 0.0)
	return node


static func _create_box_node(placement: WorldObjectPlacement, mat: StandardMaterial3D) -> Node3D:
	var box := BoxMesh.new()
	box.size = placement.size

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.mesh = box
	mesh_inst.material_override = mat
	mesh_inst.position = Vector3(0.0, placement.size.y * 0.5, 0.0)

	if not placement.has_collision:
		var root := Node3D.new()
		root.add_child(mesh_inst)
		return root

	var body := StaticBody3D.new()
	body.add_child(mesh_inst)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = placement.size
	col.shape = shape
	col.position = Vector3(0.0, placement.size.y * 0.5, 0.0)
	body.add_child(col)
	return body


static func _create_entrance_gate(placement: WorldObjectPlacement, mat: StandardMaterial3D) -> Node3D:
	var root := Node3D.new()
	var pillar_w: float = maxf(0.8, placement.size.x * 0.14)
	var half_span: float = (placement.size.x - pillar_w) * 0.5

	for side: float in [-1.0, 1.0]:
		var pillar_pos := Vector3(side * half_span, placement.size.y * 0.5, 0.0)
		var pillar_size := Vector3(pillar_w, placement.size.y, placement.size.z)
		var pillar := _create_sub_box(pillar_size, pillar_pos, mat, placement.has_collision)
		root.add_child(pillar)

	var arch_size := Vector3(placement.size.x, maxf(0.9, placement.size.y * 0.22), placement.size.z)
	var arch_pos := Vector3(0.0, placement.size.y - arch_size.y * 0.5, 0.0)
	root.add_child(_create_sub_box(arch_size, arch_pos, mat, false))
	return root


static func _create_tree_placeholder(
	placement: WorldObjectPlacement,
	trunk_mat: StandardMaterial3D,
	foliage_mat: StandardMaterial3D
) -> Node3D:
	var root := Node3D.new()
	var trunk_h: float = placement.size.y * 0.45
	var trunk_r: float = maxf(0.18, minf(placement.size.x, placement.size.z) * 0.1)

	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = trunk_r * 0.8
	trunk_mesh.bottom_radius = trunk_r
	trunk_mesh.height = trunk_h
	var trunk_inst := MeshInstance3D.new()
	trunk_inst.mesh = trunk_mesh
	trunk_inst.material_override = trunk_mat
	trunk_inst.position = Vector3(0.0, trunk_h * 0.5, 0.0)
	root.add_child(trunk_inst)

	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = maxf(0.8, minf(placement.size.x, placement.size.z) * 0.48)
	crown_mesh.height = placement.size.y * 0.6
	crown_mesh.radial_segments = 10
	crown_mesh.rings = 6
	var crown_inst := MeshInstance3D.new()
	crown_inst.mesh = crown_mesh
	crown_inst.material_override = foliage_mat
	crown_inst.position = Vector3(0.0, trunk_h + crown_mesh.height * 0.35, 0.0)
	root.add_child(crown_inst)

	if placement.has_collision:
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = trunk_r
		shape.height = trunk_h
		col.shape = shape
		col.position = Vector3(0.0, trunk_h * 0.5, 0.0)
		body.add_child(col)
		root.add_child(body)
	return root


static func _create_sub_box(size: Vector3, local_pos: Vector3, mat: StandardMaterial3D, with_collision: bool) -> Node3D:
	var box := BoxMesh.new()
	box.size = size
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.mesh = box
	mesh_inst.material_override = mat
	mesh_inst.position = local_pos
	if not with_collision:
		return mesh_inst
	var body := StaticBody3D.new()
	body.add_child(mesh_inst)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = local_pos
	body.add_child(col)
	return body
