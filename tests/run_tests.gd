extends Node
## Draait alle bestanden tests/test_*.gd en stopt met exitcode 0 of 1.
## Eén bestand draaien: voeg "-- test_accident" toe aan het commando.


func _ready() -> void:
	var wanted := OS.get_cmdline_user_args()
	var passed := 0
	var failed := 0
	for file in DirAccess.get_files_at("res://tests"):
		if not file.begins_with("test_") or not file.ends_with(".gd") or file == "test_case.gd":
			continue
		if not wanted.is_empty() and not wanted.has(file.get_basename()):
			continue
		var test: TestCase = load("res://tests/" + file).new()
		add_child(test)
		for method in test.get_method_list():
			if not method.name.begins_with("test_"):
				continue
			test.failures.clear()
			test.stage = Node3D.new()
			add_child(test.stage)
			await test.call(method.name)
			test.stage.queue_free()
			await get_tree().physics_frame
			await get_tree().physics_frame
			var ok := test.failures.is_empty()
			passed += int(ok)
			failed += int(not ok)
			print("%s  %s.%s" % ["OK  " if ok else "FOUT", file.get_basename(), method.name])
			for failure in test.failures:
				print("        ", failure)
		test.queue_free()
	print("\n%d geslaagd, %d mislukt" % [passed, failed])
	get_tree().quit(0 if failed == 0 and passed > 0 else 1)
