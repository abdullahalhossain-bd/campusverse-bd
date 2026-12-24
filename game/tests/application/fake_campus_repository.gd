class_name FakeCampusRepository
extends CampusRepository
## In-memory fake CampusRepository for Application Layer unit tests.

var campuses: Dictionary = {}
var available_ids: Dictionary = {}


func register(campus: Campus, available: bool = true) -> void:
	campuses[campus.id.value] = campus
	available_ids[campus.id.value] = available


func find_by_id(campus_id: CampusId) -> Campus:
	if campus_id == null or not campuses.has(campus_id.value):
		return null
	return campuses[campus_id.value] as Campus


func is_available(campus_id: CampusId) -> bool:
	if campus_id == null or not available_ids.has(campus_id.value):
		return false
	return bool(available_ids[campus_id.value])
