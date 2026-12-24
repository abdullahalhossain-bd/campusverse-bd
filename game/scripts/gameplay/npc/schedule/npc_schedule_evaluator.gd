class_name NpcScheduleEvaluator
extends RefCounted
## Evaluates Task 04 NpcScheduleEntry windows against an injected Domain WorldClock.
## Never reads system wall-clock time; resolves overlaps deterministically.


static func select_active_entry(
	entries: Array[NpcScheduleEntry],
	npc_id: String,
	clock: WorldClock
) -> NpcScheduleEntry:
	if clock == null or not clock.validate().is_valid() or npc_id.strip_edges().is_empty():
		return null

	var target_id: String = npc_id.strip_edges()
	var dow: DomainEnums.DayOfWeek = clock.get_day_of_week()
	var minute: int = clock.minute_of_day
	var best: NpcScheduleEntry = null

	for entry: NpcScheduleEntry in entries:
		if entry == null:
			continue
		if not entry.validate().is_valid():
			continue
		if entry.npc_id != target_id or entry.day_of_week != dow:
			continue
		if minute < entry.start_minute or minute >= entry.end_minute:
			continue
		if best == null or _is_higher_priority(entry, best):
			best = entry

	return best


static func has_overlap(entries: Array[NpcScheduleEntry], npc_id: String) -> bool:
	var target_id: String = npc_id.strip_edges()
	var valid_entries: Array[NpcScheduleEntry] = []
	for entry: NpcScheduleEntry in entries:
		if entry != null and entry.npc_id == target_id and entry.validate().is_valid():
			valid_entries.append(entry)

	for i: int in range(valid_entries.size()):
		for j: int in range(i + 1, valid_entries.size()):
			var a: NpcScheduleEntry = valid_entries[i]
			var b: NpcScheduleEntry = valid_entries[j]
			if a.day_of_week != b.day_of_week:
				continue
			if a.start_minute < b.end_minute and b.start_minute < a.end_minute:
				return true
	return false


static func _is_higher_priority(candidate: NpcScheduleEntry, current: NpcScheduleEntry) -> bool:
	# Deterministic overlap tie-break: latest start -> shortest window -> lexical zone_id.
	if candidate.start_minute != current.start_minute:
		return candidate.start_minute > current.start_minute
	var cand_dur: int = candidate.end_minute - candidate.start_minute
	var curr_dur: int = current.end_minute - current.start_minute
	if cand_dur != curr_dur:
		return cand_dur < curr_dur
	return candidate.zone_id < current.zone_id
