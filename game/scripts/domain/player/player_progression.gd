class_name PlayerProgression
extends RefCounted
## Deterministic player XP, level curve, one-time reward claims, and feature unlocks.
## Strictly separate from academic GPA.

const XP_PER_LEVEL: int = 100

var claimed_reward_ids: Array[String] = []
var unlocked_features: Array[String] = []


static func compute_level(total_xp: int) -> int:
	var safe_xp: int = maxi(0, total_xp)
	return 1 + (safe_xp / XP_PER_LEVEL)


static func compute_xp_into_level(total_xp: int) -> int:
	var safe_xp: int = maxi(0, total_xp)
	return safe_xp % XP_PER_LEVEL


static func compute_progress_ratio(total_xp: int) -> float:
	return float(compute_xp_into_level(total_xp)) / float(XP_PER_LEVEL)


func has_claimed_reward(reward_id: String) -> bool:
	return claimed_reward_ids.has(reward_id.strip_edges())


func claim_reward(reward_id: String, xp_amount: int, player: Player) -> ValidationResult:
	var rid: String = reward_id.strip_edges()
	if not DomainId.is_valid_entity_id(rid):
		return ValidationResult.fail("REWARD_INVALID_ID", "reward_id", "Invalid reward ID '%s'." % rid)
	if xp_amount < 0:
		return ValidationResult.fail("XP_NEGATIVE_DELTA", "xp_amount", "Reward XP cannot be negative.")
	if player == null:
		return ValidationResult.fail("PLAYER_MISSING", "player", "Player instance is required.")
	if has_claimed_reward(rid):
		return ValidationResult.fail("REWARD_ALREADY_CLAIMED", "reward_id", "Reward '%s' has already been claimed." % rid)

	var xp_res: ValidationResult = player.add_rpg_xp(xp_amount)
	if not xp_res.is_valid():
		return xp_res
	claimed_reward_ids.append(rid)
	_refresh_unlocks(compute_level(player.rpg_xp))
	return ValidationResult.ok()


func _refresh_unlocks(level: int) -> void:
	if level >= 2 and not unlocked_features.has("campus_fast_walk"):
		unlocked_features.append("campus_fast_walk")
	if level >= 3 and not unlocked_features.has("library_study_boost"):
		unlocked_features.append("library_study_boost")
	if level >= 5 and not unlocked_features.has("senior_mentor_badge"):
		unlocked_features.append("senior_mentor_badge")


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	for rid: String in claimed_reward_ids:
		if not DomainId.is_valid_entity_id(rid):
			result.add_error("PROGRESSION_INVALID_REWARD", "claimed_reward_ids", "Invalid reward ID '%s'." % rid)
	return result


func to_dict() -> Dictionary:
	return {
		"claimed_reward_ids": claimed_reward_ids.duplicate(),
		"unlocked_features": unlocked_features.duplicate(),
	}


static func from_dict(raw: Variant) -> PlayerProgression:
	var prog := PlayerProgression.new()
	if typeof(raw) != TYPE_DICTIONARY:
		return prog
	var d: Dictionary = raw as Dictionary
	if typeof(d.get("claimed_reward_ids", null)) == TYPE_ARRAY:
		for item: Variant in (d["claimed_reward_ids"] as Array):
			var rid: String = str(item).strip_edges()
			if DomainId.is_valid_entity_id(rid) and not prog.claimed_reward_ids.has(rid):
				prog.claimed_reward_ids.append(rid)
	if typeof(d.get("unlocked_features", null)) == TYPE_ARRAY:
		for f: Variant in (d["unlocked_features"] as Array):
			var fid: String = str(f).strip_edges()
			if not fid.is_empty() and not prog.unlocked_features.has(fid):
				prog.unlocked_features.append(fid)
	return prog
