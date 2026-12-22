class_name TestCase
extends RefCounted
## Base minimale des tests : chaque méthode test_* est lancée sur une
## instance neuve par tests/run_tests.gd.

var failures: Array[String] = []


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func check_eq(actual: Variant, expected: Variant, message: String) -> void:
	if actual != expected:
		failures.append("%s (attendu %s, obtenu %s)" % [message, expected, actual])
