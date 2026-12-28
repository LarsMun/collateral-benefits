class_name CharacterParts
extends RefCounted
## Catalogus van modelonderdelen. Eén ingang in MODELS per modelbestand.
##
## Nieuw pakket erbij (zelfde skelet en opbouw)? Voeg een ingang toe. Animaties
## worden per model gemaakt en Appearance.random kiest uit alle modellen waarvan
## het bestand bestaat.
##
## Een onderdeel: "mesh" is de naam in het bestand, "slots" koppelt materiaalnaam
## aan een kleurvak van Appearance (zie Appearance.color_of), "drop" noemt
## materialen waarvan het vlak wordt weggelaten.

const MODELS: Dictionary = {
	&"men": {
		"path": "res://people/models/men.fbx",
		"person": "LOOK_MAN",
		"height": 1.78,
		"eyes": "Eye",
		"heads": {
			&"parted": {"mesh": "Suit_Head", "style": "LOOK_HAIR_SHORT", "slots": {"Hair": &"hair", "Eyebrows": &"brows"}},
			&"swept": {"mesh": "Casual_Head", "style": "LOOK_HAIR_SWEPT", "slots": {"Hair": &"hair", "Eyebrows": &"brows"}},
			&"tied": {"mesh": "Casual2_Head", "style": "LOOK_HAIR_PONYTAIL", "slots": {"Hair": &"hair", "Eyebrows": &"brows", "Skin_Darker": &"skin"}},
			&"spiky": {"mesh": "Beach_Head", "style": "LOOK_HAIR_SPIKY", "slots": {"Hair": &"hair", "Eyebrows": &"brows"}, "drop": ["Earrings"]},
			&"long": {"mesh": "Adventurer_Head", "style": "LOOK_HAIR_MEDIUM", "beard": true, "slots": {"Hair": &"hair", "Eyebrows": &"brows"}},
			&"buzz": {"mesh": "Farmer_Head", "style": "LOOK_HAIR_CLIPPED", "cap": true, "slots": {"Eyebrows": &"hair"}, "drop": ["Beige", "Red"]},
			&"crop": {"mesh": "Punk_Head", "style": "LOOK_HAIR_CROPPED", "cap": true, "slots": {"Red_Dark": &"hair", "Eyebrows": &"brows"}, "drop": ["Earrings", "Red"]},
			&"bald": {"mesh": "Punk_Head", "style": "LOOK_BALD", "bald": true, "cap": true, "slots": {"Red_Dark": &"skin", "Eyebrows": &"brows"}, "drop": ["Earrings", "Red"]},
			&"senior": {"mesh": "King_Head", "style": "LOOK_HAIR_WAVY", "beard": true, "slots": {"Hair_White": &"hair"}, "drop": ["Gold"]},
		},
		"tops": {
			&"suit": {"mesh": "Suit_Body", "noun": "LOOK_SUIT", "het": true, "tie": true, "slots": {"White": &"shirt", "Suit": &"top", "Tie": &"tie"}},
			&"shirt_tie": {"mesh": "Suit_Body", "noun": "LOOK_SHIRT", "het": true, "tie": true, "slots": {"White": &"top_light", "Suit": &"top", "Tie": &"tie"}},
			&"shirt": {"mesh": "Suit_Body", "noun": "LOOK_SHIRT", "het": true, "slots": {"White": &"top_light", "Suit": &"top", "Tie": &"top_light"}},
			&"sweater": {"mesh": "Casual_Body", "noun": "LOOK_HOODIE", "slots": {"Purple": &"top"}},
			&"polo": {"mesh": "Casual2_Body", "noun": "LOOK_TSHIRT", "het": true, "slots": {"LightBrown": &"top"}},
			&"work": {"mesh": "Farmer_Body", "noun": "LOOK_DUNGAREES", "slots": {"LightBlue": &"top", "Brown": &"shirt", "Beige": &"shirt"}},
		},
		"legs": {
			&"slacks": {"mesh": "Suit_Legs", "slots": {"Suit": &"trousers"}},
			&"jeans": {"mesh": "Casual2_Legs", "slots": {"LightBlue": &"trousers"}},
			&"work": {"mesh": "Farmer_Pants", "slots": {"LightBlue": &"trousers"}},
		},
		"shoes": {
			&"dress": {"mesh": "Suit_Feet", "slots": {"Black": &"shoes"}},
			&"casual": {"mesh": "Casual2_Feet", "slots": {"White": &"soles", "Red_Dark": &"shoes"}},
			&"boots": {"mesh": "Worker_Feet", "slots": {"Grey": &"shoes", "Black": &"soles"}},
		},
		# Losse snor, past op elk hoofd zonder baard.
		"moustache": {"mesh": "Worker_Head", "keep": ["Moustache"], "slots": {"Moustache": &"brows"}},
	},
	&"women": {
		"path": "res://people/models/women.fbx",
		"person": "LOOK_WOMAN",
		"height": 1.70,
		"eyes": "Brown",
		"heads": {
			&"bob": {"mesh": "Suit_Head", "style": "LOOK_HAIR_MEDIUM", "slots": {"Hair_Blond": &"hair", "Hair_Brown": &"brows"}},
			&"updo": {"mesh": "Formad_Head", "style": "LOOK_HAIR_UPDO", "cap": true, "slots": {"Red": &"hair"}},
			&"tucked": {"mesh": "Soldier_Head", "style": "LOOK_HAIR_TUCKED", "slots": {"Hair_Brown": &"hair"}},
			&"short": {"mesh": "SciFi_Head", "style": "LOOK_HAIR_SHORT", "slots": {"Hair_Black": &"hair", "Blue": &"hair"}, "drop": ["Black"]},
			&"long": {"mesh": "Witch_Head", "style": "LOOK_HAIR_LONG", "slots": {"Hair_Black": &"hair"}, "drop": ["Purple", "Gold"]},
			&"crop": {"mesh": "Adventurer_Head", "style": "LOOK_HAIR_CLIPPED", "cap": true, "slots": {"Hair_Brown": &"hair"}},
		},
		"tops": {
			&"suit": {"mesh": "Suit_Body", "noun": "LOOK_SUIT", "het": true, "slots": {"White": &"shirt", "Black": &"top"}},
			&"shirt": {"mesh": "Suit_Body", "noun": "LOOK_BLOUSE", "slots": {"White": &"top_light", "Black": &"top"}},
			&"polo": {"mesh": "Casual_Body", "noun": "LOOK_TSHIRT", "het": true, "slots": {"White": &"top"}},
			&"dress": {"mesh": "Formal_Body", "noun": "LOOK_DRESS", "slots": {"LimeGreen": &"top", "Gold": &"shoes"}},
			&"work": {"mesh": "Worker_Body", "noun": "LOOK_WORK_VEST", "het": true, "slots": {"Worker_Vest": &"top", "Worker_Yellow": &"top_light", "White": &"shirt"}},
		},
		"legs": {
			&"slacks": {"mesh": "Suit_Legs", "slots": {"Black": &"trousers"}},
			&"jeans": {"mesh": "Casual_Legs", "slots": {"Orange": &"trousers"}},
			&"skirt": {"mesh": "Formal_Legs", "skirt": true, "slots": {"LimeGreen": &"trousers"}},
			&"work": {"mesh": "Worker_Legs", "slots": {"Brown_02": &"trousers", "Brown2": &"trousers"}},
		},
		"shoes": {
			&"dress": {"mesh": "Suit_Feet", "slots": {"Black": &"shoes"}},
			&"casual": {"mesh": "Casual_Feet", "slots": {"Grey": &"shoes"}},
			&"pumps": {"mesh": "Formal_Feet", "slots": {"Red": &"shoes"}},
			&"boots": {"mesh": "Worker_Feet", "slots": {"Black": &"shoes"}},
		},
	},
}

## Vakken die in elk onderdeel hetzelfde zijn. "Brown" zijn de ogen in women.fbx.
const COMMON_SLOTS: Dictionary = {"Skin": &"skin", "Eye": &"eyes", "Brown": &"eyes"}

## Ruimt de gedeelde skeletten op bij het afsluiten; nodes doen dat niet zelf.
class SkeletonKeeper extends RefCounted:
	var skeletons: Array[Skeleton3D] = []

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			for skeleton in skeletons:
				skeleton.free()


static var _sources: Dictionary = {}
static var _keeper := SkeletonKeeper.new()
static var _meshes: Dictionary = {}
static var _materials: Dictionary = {}


## Modellen waarvan het bestand in het project staat.
static func available_models() -> Array[StringName]:
	var result: Array[StringName] = []
	for id: StringName in MODELS:
		if ResourceLoader.exists(MODELS[id]["path"]):
			result.append(id)
	return result


static func entry(model: StringName, group: String, id: StringName) -> Dictionary:
	return MODELS[model][group][id]


static func has_entry(model: StringName, group: String, id: StringName) -> bool:
	return MODELS[model][group].has(id)


## Nieuw, kaal skelet voor een personage.
static func new_skeleton(model: StringName) -> Skeleton3D:
	var source := skeleton_of(model)
	var result := Skeleton3D.new()
	result.name = "Skeleton3D"
	for i in source.get_bone_count():
		result.add_bone(source.get_bone_name(i))
	for i in source.get_bone_count():
		result.set_bone_parent(i, source.get_bone_parent(i))
		result.set_bone_rest(i, source.get_bone_rest(i))
	result.reset_bone_poses()
	return result


## Gedeeld skelet, alleen om uit te lezen.
static func skeleton_of(model: StringName) -> Skeleton3D:
	return _source(model)["skeleton"]


## Van het skelet naar CharacterLook: op schaal, voeten op 0, kijkend naar -Z.
static func placement(model: StringName) -> Transform3D:
	return _source(model)["placement"]


## Animatie uit het bestand op korte naam, bijvoorbeeld "Walk".
static func animation(model: StringName, short_name: String) -> Animation:
	return _source(model)["animations"].get(short_name)


static func skin_of(model: StringName, part: Dictionary) -> Skin:
	return _source(model)["parts"][part["mesh"]]["skin"]


## Mesh van een onderdeel zonder de weggelaten vlakken. Gedeeld tussen personages.
static func mesh_of(model: StringName, part: Dictionary) -> ArrayMesh:
	var key := "%s|%s|%s|%s" % [model, part["mesh"], part.get("drop", []), part.get("keep", [])]
	if not _meshes.has(key):
		_meshes[key] = _filtered(_source(model)["parts"][part["mesh"]]["mesh"], part)
	return _meshes[key]


static func slot_of(part: Dictionary, material_name: String) -> StringName:
	return part["slots"].get(material_name, COMMON_SLOTS.get(material_name, &""))


## Eén materiaal per kleur, gedeeld door iedereen.
static func material(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if not _materials.has(key):
		var result := StandardMaterial3D.new()
		result.albedo_color = color
		result.roughness = 0.9
		_materials[key] = result
	return _materials[key]


static func _filtered(source: ArrayMesh, part: Dictionary) -> ArrayMesh:
	var drop: Array = part.get("drop", [])
	var keep: Array = part.get("keep", [])
	if drop.is_empty() and keep.is_empty():
		return source
	var result: ArrayMesh = source.duplicate()
	result.shadow_mesh = null
	for i in range(result.get_surface_count() - 1, -1, -1):
		var surface_name := result.surface_get_material(i).resource_name
		if surface_name in drop or (not keep.is_empty() and surface_name not in keep):
			result.surface_remove(i)
	return result


static func _source(model: StringName) -> Dictionary:
	if _sources.has(model):
		return _sources[model]
	var scene: Node3D = (load(MODELS[model]["path"]) as PackedScene).instantiate()
	var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]

	var parts: Dictionary = {}
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if node.skin != null:
			parts[String(node.name)] = {"mesh": node.mesh, "skin": node.skin}
	var animations: Dictionary = {}
	for id in player.get_animation_list():
		animations[id.get_slice("|", id.get_slice_count("|") - 1)] = player.get_animation(id)

	var in_file := Transform3D.IDENTITY
	var node: Node3D = skeleton
	while node != scene:
		in_file = node.transform * in_file
		node = node.get_parent() as Node3D
	var crown := (in_file * skeleton.get_bone_global_rest(skeleton.find_bone("Head_end"))).origin.y
	var size: float = MODELS[model]["height"] / crown
	# De modellen kijken naar +Z, het spel naar -Z.
	var turned := Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * size), Vector3.ZERO)

	skeleton.get_parent().remove_child(skeleton)
	for child in skeleton.get_children():
		child.free()
	skeleton.reset_bone_poses()
	scene.free()
	_keeper.skeletons.append(skeleton)
	skeleton.set_meta(&"shared", true) # hoort los te blijven

	_sources[model] = {
		"skeleton": skeleton,
		"placement": turned * in_file,
		"parts": parts,
		"animations": animations,
	}
	return _sources[model]
