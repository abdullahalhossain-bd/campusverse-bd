class_name ScreenRegistry
extends RefCounted
## Registers Presentation screens by stable string ID using factory Callables
## so screens can be instantiated with injected dependencies (no global singletons).

var _factories: Dictionary = {} # screen_id (String) -> Callable


func register_screen(screen_id: String, factory: Callable) -> ValidationResult:
	var trimmed: String = screen_id.strip_edges()
	if not DomainId.is_valid_entity_id(trimmed):
		return ValidationResult.fail("SCREEN_INVALID_ID", "screen_id", "Invalid screen ID '%s'." % trimmed)
	if not factory.is_valid():
		return ValidationResult.fail("SCREEN_INVALID_FACTORY", "factory", "Screen factory Callable must be valid.")
	if _factories.has(trimmed):
		return ValidationResult.fail("SCREEN_DUPLICATE_ID", "screen_id", "Screen '%s' is already registered." % trimmed)
	_factories[trimmed] = factory
	return ValidationResult.ok()


func has_screen(screen_id: String) -> bool:
	return _factories.has(screen_id.strip_edges())


func list_screen_ids() -> Array[String]:
	var out: Array[String] = []
	for k: Variant in _factories.keys():
		out.append(str(k))
	out.sort()
	return out


func create_screen(screen_id: String) -> CvScreen:
	var trimmed: String = screen_id.strip_edges()
	if not _factories.has(trimmed):
		return null
	var factory: Callable = _factories[trimmed] as Callable
	var instance: Variant = factory.call()
	if instance is CvScreen:
		return instance as CvScreen
	return null
