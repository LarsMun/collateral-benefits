extends SceneTree
## Rebuilds the workshop meshes from workshop_meshes.gd. Only needed after a change there:
## godot --headless --path . --script res://office/furniture/bake_workshop_meshes.gd


func _init() -> void:
	var meshes := WorkshopMeshes.all()
	for file: String in meshes:
		var mesh: ArrayMesh = meshes[file].call()
		var error := ResourceSaver.save(mesh, "res://office/furniture/meshes/%s.res" % file, ResourceSaver.FLAG_COMPRESS)
		print("%-22s %2d materials  %s" % [file, mesh.get_surface_count(), "ok" if error == OK else error_string(error)])
	quit()
