class_name DomainTestAssert
extends RefCounted
## Zero-dependency assertion helper for headless Godot domain unit tests.

var passed: int = 0
var failed: int = 0
var failures: Array[String] = []


func assert_true(condition: bool, message: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		failures.append("FAIL: %s" % message)


func assert_false(condition: bool, message: String) -> void:
	assert_true(not condition, message)


func assert_eq(actual: Variant, expected: Variant, message: String) -> void:
	if actual == expected:
		passed += 1
	else:
		failed += 1
		failures.append("FAIL: %s (expected=%s, actual=%s)" % [message, str(expected), str(actual)])


func assert_approx(actual: float, expected: float, tolerance: float, message: String) -> void:
	if absf(actual - expected) <= tolerance:
		passed += 1
	else:
		failed += 1
		failures.append("FAIL: %s (expected=%.4f, actual=%.4f)" % [message, expected, actual])


func assert_null(value: Variant, message: String) -> void:
	assert_true(value == null, message)


func assert_not_null(value: Variant, message: String) -> void:
	assert_true(value != null, message)
