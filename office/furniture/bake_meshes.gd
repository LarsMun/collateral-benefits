extends SceneTree
## Bouwt alle meubelmeshes opnieuw uit furniture_meshes.gd. Alleen nodig na een wijziging daarin:
## godot --headless --path . --script res://office/furniture/bake_meshes.gd


func _init() -> void:
	var meshes := FurnitureMeshes.all()
	for file: String in meshes:
		var mesh: ArrayMesh = meshes[file].call()
		var path := "res://office/furniture/meshes/%s.res" % file
		var error := ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
		var triangles := 0
		for i in mesh.get_surface_count():
			triangles += mesh.surface_get_array_index_len(i) / 3
		print("%-22s %6d driehoeken  %2d materialen  %s" % [file, triangles, mesh.get_surface_count(),
				"ok" if error == OK else error_string(error)])
	quit()
