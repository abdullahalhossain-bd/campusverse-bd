class_name TestWorld
extends RefCounted
## Zero-dependency tests for 3D World & Environment Foundation.


static func run_all(t: DomainTestAssert) -> void:
	_test_lighting_and_placement_validation(t)
	_test_environment_config_and_multi_campus(t)
	_test_world_root_lifecycle_and_reinit(t)
	_test_world_object_collision_rules(t)


static func _test_lighting_and_placement_validation(t: DomainTestAssert) -> void:
	var day := WorldLightingConfig.new()
	t.assert_true(day.validate().is_valid(), "Default day lighting config valid")
	var low := WorldLightingConfig.low_end_mobile_preset()
	t.assert_true(low.validate().is_valid(), "Low-end mobile preset valid")
	t.assert_false(low.shadows_enabled, "Low-end mobile preset disables directional shadows")

	var bad_light := WorldLightingConfig.new()
	bad_light.sun_energy = 12.0
	t.assert_true(bad_light.validate().has_code("LIGHT_INVALID_SUN_ENERGY"), "Excessive sun energy rejected")

	var bad_obj := WorldObjectPlacement.new("bad_box", WorldObjectPlacement.Kind.BUILDING, Vector3.ZERO, Vector3(-2.0, 5.0, 3.0))
	t.assert_true(bad_obj.validate().has_code("WORLD_OBJECT_INVALID_SIZE"), "Negative object size rejected")


static func _test_environment_config_and_multi_campus(t: DomainTestAssert) -> void:
	var cfg1: WorldEnvironmentConfig = GrayboxCampusFactory.create_default_graybox(CampusId.hatem_ali_college())
	t.assert_true(cfg1.validate().is_valid(), "Default graybox config for Hatem Ali College valid")
	t.assert_eq(cfg1.get_placements_of_kind(WorldObjectPlacement.Kind.BUILDING).size(), 3, "Graybox has 3 building blockouts")

	# Confirm second campus works without hardcoding Hatem Ali College
	var cid2 := CampusId.new("bd.dhaka.sample_college")
	var cfg2: WorldEnvironmentConfig = GrayboxCampusFactory.create_default_graybox(cid2, WorldLightingConfig.low_end_mobile_preset())
	t.assert_true(cfg2.validate().is_valid(), "Graybox config valid for second campus ID")
	t.assert_true(cfg2.campus_id.equals(cid2), "Campus ID preserved")

	# Duplicate object ID caught
	var dup_cfg := WorldEnvironmentConfig.new(
		"dup_env",
		CampusId.hatem_ali_college(),
		Vector2(50.0, 50.0),
		0.5,
		WorldLightingConfig.new(),
		[
			WorldObjectPlacement.new("same_id", WorldObjectPlacement.Kind.BUILDING, Vector3.ZERO, Vector3(4.0, 4.0, 4.0)),
			WorldObjectPlacement.new("same_id", WorldObjectPlacement.Kind.BENCH, Vector3(6.0, 0.0, 0.0), Vector3(2.0, 1.0, 1.0)),
		] as Array[WorldObjectPlacement]
	)
	t.assert_true(dup_cfg.validate().has_code("WORLD_OBJECT_DUPLICATE_ID"), "Duplicate placement ID rejected")


static func _test_world_root_lifecycle_and_reinit(t: DomainTestAssert) -> void:
	var world := WorldRoot.new()
	t.assert_eq(world.status, WorldRoot.Status.IDLE, "Initial status is IDLE")

	# Missing config -> ERROR
	t.assert_true(world.initialize(null).has_code("WORLD_CONFIG_MISSING"), "Null config rejected")
	t.assert_eq(world.status, WorldRoot.Status.ERROR, "Status transitions to ERROR on null config")

	# Invalid config -> ERROR
	var bad_cfg := WorldEnvironmentConfig.new("BAD!", CampusId.hatem_ali_college(), Vector2(-10.0, 20.0))
	t.assert_false(world.initialize(bad_cfg).is_valid(), "Invalid config rejected")
	t.assert_eq(world.status, WorldRoot.Status.ERROR, "Status is ERROR on invalid config")

	# Valid init -> READY
	var cfg1: WorldEnvironmentConfig = GrayboxCampusFactory.create_default_graybox(CampusId.hatem_ali_college())
	t.assert_true(world.initialize(cfg1).is_valid(), "Valid graybox initializes WorldRoot")
	t.assert_true(world.is_ready(), "WorldRoot status is READY")
	var count1: int = world.get_generated_object_count()
	t.assert_eq(count1, cfg1.placements.size(), "All placement nodes generated")

	# Safe repeated re-initialization does not accumulate stale nodes
	var cfg2: WorldEnvironmentConfig = GrayboxCampusFactory.create_default_graybox(CampusId.new("bd.barishal.other_campus"))
	t.assert_true(world.initialize(cfg2).is_valid(), "Re-initialization succeeds cleanly")
	t.assert_eq(world.get_generated_object_count(), cfg2.placements.size(), "No stale nodes leaked on re-init")

	# Cleanup transitions to DISPOSED and removes generated nodes
	world.cleanup()
	t.assert_eq(world.status, WorldRoot.Status.DISPOSED, "Status transitions to DISPOSED after cleanup")
	t.assert_eq(world.get_generated_object_count(), 0, "All generated objects cleaned up")
	world.free()


static func _test_world_object_collision_rules(t: DomainTestAssert) -> void:
	var mats := WorldMaterialLibrary.new()
	var road := WorldObjectFactory.build_placement_node(
		WorldObjectPlacement.new("road_test", WorldObjectPlacement.Kind.ROAD, Vector3.ZERO, Vector3(4.0, 0.05, 10.0), 0.0, false),
		mats
	)
	t.assert_false(road is StaticBody3D, "Decorative road has no extra StaticBody3D")
	road.free()

	var bldg := WorldObjectFactory.build_placement_node(
		WorldObjectPlacement.new("bldg_test", WorldObjectPlacement.Kind.BUILDING, Vector3.ZERO, Vector3(10.0, 6.0, 10.0), 0.0, true),
		mats
	)
	t.assert_true(bldg is StaticBody3D, "Building blockout has StaticBody3D collision")
	bldg.free()
