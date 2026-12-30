extends Node
## Runs all files tests/test_*.gd and quits with exit code 0 or 1.
## To run one file: add "-- test_accident" to the command.
## A test only passes if it checked something, gave no engine error and left
## no stray nodes behind.

## Engine errors during the current test; TestCase.take_engine_errors empties it.
var catcher := ErrorCatcher.new()


func _ready() -> void:
	# Never touch the real progress, also with a window (from the editor).
	Career.path = ""
	Career.load_saved()
	var wanted := OS.get_cmdline_user_args()
	var passed := 0
	var failed := 0
	OS.add_logger(catcher)
	for name in wanted:
		if not ResourceLoader.exists("res://tests/%s.gd" % name):
			print("FAIL  %s does not exist" % name)
			failed += 1
	for file in DirAccess.get_files_at("res://tests"):
		if not file.begins_with("test_") or not file.ends_with(".gd") or file == "test_case.gd":
			continue
		if not wanted.is_empty() and not wanted.has(file.get_basename()):
			continue
		var script := load("res://tests/" + file) as GDScript
		if script == null or not script.can_instantiate():
			print("FAIL  %s does not load" % file)
			failed += 1
			continue
		var test: TestCase = script.new()
		add_child(test)
		for method in test.get_method_list():
			if not method.name.begins_with("test_"):
				continue
			test.failures.clear()
			test.checks = 0
			catcher.take()
			var orphans := Node.get_orphan_node_ids()
			var started := Time.get_ticks_msec()
			test.stage = Node3D.new()
			add_child(test.stage)
			await test.call(method.name)
			test.stage.queue_free()
			await get_tree().physics_frame
			await get_tree().physics_frame
			if test.checks == 0:
				test.failures.append("checked nothing")
			for error in catcher.take():
				test.failures.append("engine error: " + error)
			for id in Node.get_orphan_node_ids():
				var lost := instance_from_id(id) as Node
				if not orphans.has(id) and not lost.has_meta(&"shared"):
					test.failures.append("stray node: %s %s %s" % [lost.get_class(), lost.name, lost.get_children()])
			var ok := test.failures.is_empty()
			passed += int(ok)
			failed += int(not ok)
			print("%s  %s.%s  %.1f s" % ["OK  " if ok else "FAIL", file.get_basename(), method.name,
					(Time.get_ticks_msec() - started) / 1000.0])
			for failure in test.failures:
				print("        ", failure)
		test.queue_free()
	print("\n%d passed, %d failed" % [passed, failed])
	OS.remove_logger(catcher)
	get_tree().quit(0 if failed == 0 and passed > 0 else 1)
