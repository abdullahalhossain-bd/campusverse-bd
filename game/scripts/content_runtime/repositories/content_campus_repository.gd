class_name ContentCampusRepository
extends CampusRepository
## Implements CampusRepository using InstalledCampusDiscovery and CampusPackageLoader.

var _discovery: InstalledCampusDiscovery
var _loader: CampusPackageLoader


func _init(discovery: InstalledCampusDiscovery, loader: CampusPackageLoader) -> void:
	_discovery = discovery
	_loader = loader


func is_available(campus_id: CampusId) -> bool:
	if _discovery == null or campus_id == null:
		return false
	return _discovery.find_ready(campus_id) != null


func find_by_id(campus_id: CampusId) -> Campus:
	if _loader == null or campus_id == null:
		return null
	var res: Dictionary = _loader.load_bundle(campus_id)
	if not bool(res["ok"]):
		return null
	var bundle: CampusContentBundle = res["bundle"] as CampusContentBundle
	return bundle.campus if bundle != null else null
