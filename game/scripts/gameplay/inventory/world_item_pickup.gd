class_name WorldItemPickup
extends Area3D
## Reusable 3D world item pickup. Disappears ONLY after a successful pickup into inventory.

signal picked_up(item_id: String, quantity: int)
signal pickup_failed(result: ValidationResult)

var item_id: String = ""
var quantity: int = 1
var is_collected: bool = false

var _mesh: MeshInstance3D = null
var _col: CollisionShape3D = null


func initialize(p_item_id: String, p_quantity: int = 1, p_position: Vector3 = Vector3.ZERO) -> ValidationResult:
	item_id = p_item_id.strip_edges()
	quantity = maxi(1, p_quantity)
	is_collected = false
	position = p_position
	if not DomainId.is_valid_entity_id(item_id):
		return ValidationResult.fail("PICKUP_INVALID_ID", "item_id", "Invalid pickup item ID '%s'." % item_id)
	_build_visual()
	return ValidationResult.ok()


func attempt_pickup(
	use_case: PickupWorldItemUseCase,
	slotted_inventory: SlottedInventory,
	player: Player = null
) -> UseCaseResult:
	if is_collected:
		var err := ValidationResult.fail("PICKUP_ALREADY_COLLECTED", "is_collected", "World item '%s' already picked up." % item_id)
		pickup_failed.emit(err)
		return UseCaseResult.from_validation(err)
	if use_case == null:
		var err2 := ValidationResult.fail("PICKUP_NO_USE_CASE", "use_case", "PickupWorldItemUseCase is required.")
		pickup_failed.emit(err2)
		return UseCaseResult.from_validation(err2)

	var res: UseCaseResult = use_case.execute(item_id, quantity, slotted_inventory, player)
	if not res.success:
		# Keep world item visible and intact on failure / full inventory!
		pickup_failed.emit(res.errors)
		return res

	is_collected = true
	visible = false
	picked_up.emit(item_id, quantity)
	return res


func _build_visual() -> void:
	if _mesh != null:
		return
	_col = CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.65
	_col.shape = sphere
	add_child(_col)

	_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.45, 0.32, 0.35)
	_mesh.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.78, 0.22, 1.0) # Warm gold beacon matching HUD accent
	mat.roughness = 0.35
	_mesh.material_override = mat
	_mesh.position = Vector3(0.0, 0.55, 0.0)
	add_child(_mesh)
