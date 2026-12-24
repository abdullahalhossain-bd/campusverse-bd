class_name QuestEventBus
extends RefCounted
## Explicit, non-global event dispatcher with event_id deduplication.
## Injected per gameplay session (never an autoload singleton).

signal event_published(event: QuestEvent)

var _processed_event_ids: Dictionary = {} # event_id -> true


func publish(event: QuestEvent) -> bool:
	if event == null or not event.is_valid():
		return false
	if _processed_event_ids.has(event.event_id):
		return false
	_processed_event_ids[event.event_id] = true
	event_published.emit(event)
	return true


func has_processed(event_id: String) -> bool:
	return _processed_event_ids.has(event_id.strip_edges())


func reset() -> void:
	_processed_event_ids.clear()


func clear_listeners() -> void:
	for conn: Dictionary in event_published.get_connections():
		var cb: Callable = conn["callable"]
		if event_published.is_connected(cb):
			event_published.disconnect(cb)
	_processed_event_ids.clear()
