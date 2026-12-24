class_name CampusRepository
extends RefCounted
## Repository contract for loading campus domain definitions.
## Implementations live in Infrastructure / Content Runtime; never depend on storage here.


func find_by_id(_campus_id: CampusId) -> Campus:
	## Returns the Campus for campus_id, or null if not installed/found.
	return null


func is_available(_campus_id: CampusId) -> bool:
	## Returns true if the campus package is locally installed and ready for offline play.
	return false
