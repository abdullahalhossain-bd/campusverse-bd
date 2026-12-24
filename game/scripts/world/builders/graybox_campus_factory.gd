class_name GrayboxCampusFactory
extends RefCounted
## Builds a generic placeholder graybox campus WorldEnvironmentConfig for testing
## and early vertical-slice prototyping. NOT a detailed recreation of any real campus.


static func create_default_graybox(
	campus_id: CampusId,
	lighting: WorldLightingConfig = null
) -> WorldEnvironmentConfig:
	var cid: CampusId = campus_id if campus_id != null else CampusId.hatem_ali_college()
	var placements: Array[WorldObjectPlacement] = [
		# Entrance gate placeholder (south edge)
		WorldObjectPlacement.new("entrance_gate", WorldObjectPlacement.Kind.ENTRANCE_GATE, Vector3(0.0, 0.0, 48.0), Vector3(12.0, 6.0, 1.5), 0.0, true, "Main Entrance"),
		# Internal road & courtyard (no collision; ground base carries physics)
		WorldObjectPlacement.new("main_road", WorldObjectPlacement.Kind.ROAD, Vector3(0.0, 0.02, 22.0), Vector3(8.0, 0.04, 52.0), 0.0, false),
		WorldObjectPlacement.new("central_courtyard", WorldObjectPlacement.Kind.COURTYARD, Vector3(0.0, 0.03, -2.0), Vector3(32.0, 0.05, 24.0), 0.0, false),
		# Green areas
		WorldObjectPlacement.new("lawn_west", WorldObjectPlacement.Kind.GREEN_AREA, Vector3(-28.0, 0.01, 20.0), Vector3(26.0, 0.02, 34.0), 0.0, false),
		WorldObjectPlacement.new("lawn_east", WorldObjectPlacement.Kind.GREEN_AREA, Vector3(28.0, 0.01, 20.0), Vector3(26.0, 0.02, 34.0), 0.0, false),
		# Building blockouts
		WorldObjectPlacement.new("building_north", WorldObjectPlacement.Kind.BUILDING, Vector3(0.0, 0.0, -30.0), Vector3(44.0, 10.0, 14.0), 0.0, true, "Academic Block Placeholder"),
		WorldObjectPlacement.new("building_west", WorldObjectPlacement.Kind.BUILDING, Vector3(-34.0, 0.0, -10.0), Vector3(14.0, 8.0, 28.0), 0.0, true, "West Wing Placeholder"),
		WorldObjectPlacement.new("building_east", WorldObjectPlacement.Kind.BUILDING, Vector3(34.0, 0.0, -10.0), Vector3(14.0, 8.0, 28.0), 0.0, true, "East Wing Placeholder"),
		# Boundary walls
		WorldObjectPlacement.new("wall_north", WorldObjectPlacement.Kind.BOUNDARY_WALL, Vector3(0.0, 0.0, -56.0), Vector3(114.0, 3.0, 1.0), 0.0, true),
		WorldObjectPlacement.new("wall_west", WorldObjectPlacement.Kind.BOUNDARY_WALL, Vector3(-56.0, 0.0, 0.0), Vector3(1.0, 3.0, 114.0), 0.0, true),
		WorldObjectPlacement.new("wall_east", WorldObjectPlacement.Kind.BOUNDARY_WALL, Vector3(56.0, 0.0, 0.0), Vector3(1.0, 3.0, 114.0), 0.0, true),
		# Trees & benches
		WorldObjectPlacement.new("tree_sw", WorldObjectPlacement.Kind.TREE, Vector3(-22.0, 0.0, 18.0), Vector3(4.0, 7.0, 4.0), 0.0, true),
		WorldObjectPlacement.new("tree_se", WorldObjectPlacement.Kind.TREE, Vector3(22.0, 0.0, 18.0), Vector3(4.0, 7.0, 4.0), 0.0, true),
		WorldObjectPlacement.new("tree_nw", WorldObjectPlacement.Kind.TREE, Vector3(-22.0, 0.0, 32.0), Vector3(4.0, 6.5, 4.0), 0.0, true),
		WorldObjectPlacement.new("bench_west", WorldObjectPlacement.Kind.BENCH, Vector3(-11.0, 0.0, 4.0), Vector3(2.2, 0.8, 0.7), 90.0, true),
		WorldObjectPlacement.new("bench_east", WorldObjectPlacement.Kind.BENCH, Vector3(11.0, 0.0, 4.0), Vector3(2.2, 0.8, 0.7), -90.0, true),
	]
	return WorldEnvironmentConfig.new(
		"graybox_campus_v1",
		cid,
		Vector2(116.0, 116.0),
		0.6,
		lighting if lighting != null else WorldLightingConfig.new(),
		placements
	)
