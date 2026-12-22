extends SceneTree
## Lance tous les fichiers tests/test_*.gd et quitte avec le code 1 en cas
## d'échec. Utiliser tests/run.sh, qui détecte aussi les SCRIPT ERROR.

const TEST_DIR: String = "res://tests/"


func _initialize() -> void:
	var passed := 0
	var failed := 0
	for file in DirAccess.get_files_at(TEST_DIR):
		if not (file.begins_with("test_") and file.ends_with(".gd")) or file == "test_case.gd":
			continue
		var script: GDScript = load(TEST_DIR + file)
		for method: Dictionary in script.get_script_method_list():
			var test_name: String = method["name"]
			if not test_name.begins_with("test_"):
				continue
			var suite: TestCase = script.new()
			suite.call(test_name)
			if suite.failures.is_empty():
				passed += 1
				print("  ok    %s :: %s" % [file, test_name])
			else:
				failed += 1
				print("  FAIL  %s :: %s" % [file, test_name])
				for f in suite.failures:
					print("        - " + f)
	print("\n%d test(s) réussi(s), %d échoué(s)" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)
