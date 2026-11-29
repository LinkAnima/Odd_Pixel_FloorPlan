@tool
class_name LevelLoader
extends Node3D
## Rebuilds a level exported from the Floor Plan Level Editor.
##
## Add this node to a scene, point `level_path` at an exported .json file,
## and the level is built from your part scenes when the scene runs.
## Tick "Rebuild In Editor" to preview it in the Godot editor too.
##
## Part scene convention (set per part in the editor's "Godot scene" field):
##   - 1 unit = 1 m = 1 grid cell.
##   - Footprint of a W x D part runs from the origin along +X (width) and +Z (depth),
##     i.e. the origin sits on the part's north-west corner, on the floor.
##     (Set `pivot` to CENTER instead if your scenes are centred on their footprint.)
##   - The part's front faces -Z (north on the plan) before rotation.
##
## Piece settings (set per placed piece in the editor, e.g. a door's "opens"):
##   - If the part scene's root node has a property with the same name, it is set
##     BEFORE the node enters the tree, so _ready() already sees the value.
##     Use @export var opens: String = "inward"  (or an enum: the choice text is
##     matched to the enum's option names, e.g. enum Opens { INWARD, OUTWARD, LOCKED }).
##   - If the root node has func apply_level_props(props: Dictionary), it is called
##     with every setting after the node is added to the level.
##   - All settings are also stored as metadata: node.get_meta("level_props").
##
## Materials (PBR texture sets defined in the editor):
##   - Each material is looked up at <material_dir>/<id>.tres. If it exists it is used as is,
##     so any tweaks you make to it in Godot are kept.
##   - If it doesn't exist, it is built from the textures in the material's folder
##     (default res://textures/<id>/) and, when running from the editor, saved there.
##     Delete the .tres to rebuild it from the textures.
##   - Texture files are matched by their ending: _albedo/_basecolor/_diffuse, _normal,
##     _roughness, _metallic, _ao, _height, _emission, or one packed _orm.
##     A size suffix like _2k is ignored. Normal maps should be OpenGL style (+Y).
##   - The material is set as material_override on every mesh in the part scene.
##     Put meshes in the group "level_material" to limit it to just those meshes,
##     or in "keep_material" to keep a mesh's own material (glass, screens...).

enum Pivot { CORNER, CENTER }

## Exported level file, e.g. res://levels/example_level.json
@export_file("*.json") var level_path: String = ""
## Where the part scenes' origin sits on their footprint.
@export var pivot: Pivot = Pivot.CORNER
## Used when a part has no scene path in the file: <scene_dir>/<part_id>.tscn
@export_dir var scene_dir: String = "res://parts"
## Optional overrides: part id (String) -> PackedScene. Wins over paths in the file.
@export var scene_overrides: Dictionary = {}
## Where built materials are saved and looked up: <material_dir>/<id>.tres
@export_dir var material_dir: String = "res://materials"
## Used when a material in the file has no folder: <texture_dir>/<id>/
@export_dir var texture_dir: String = "res://textures"
## Save materials built from textures as .tres files (only when running from the editor).
@export var save_created_materials: bool = true
## Optional overrides: material id (String) -> Material. Wins over everything else.
@export var material_overrides: Dictionary = {}
## Place a world tile at its world position (tile x tile size). Turn off to keep it at this node's origin.
@export var apply_world_offset: bool = true
## Build automatically when the game starts.
@export var build_on_ready: bool = true
## Click to (re)build the level inside the Godot editor for previewing.
@export var rebuild_in_editor: bool = false:
	set(value):
		rebuild_in_editor = false
		if Engine.is_editor_hint() and is_inside_tree():
			load_level(level_path)

signal level_built(data: Dictionary)

var level_data: Dictionary = {}
var _scene_cache: Dictionary = {}
var _material_cache: Dictionary = {}

const MAP_NAMES := {
	"albedo": ["albedo", "basecolor", "basecolour", "diffuse", "diff", "color", "colour", "col"],
	"normal": ["normal", "normalgl", "normalopengl", "nrm", "nor", "norm", "normaldx"],
	"roughness": ["roughness", "rough", "rgh"],
	"metallic": ["metallic", "metalness", "metal", "mtl"],
	"ao": ["ao", "ambientocclusion", "occlusion", "occ"],
	"height": ["height", "displacement", "disp", "bump"],
	"emission": ["emission", "emissive", "emit"],
	"orm": ["orm", "arm"],
}
const TEXTURE_EXTS := ["png", "jpg", "jpeg", "webp", "tga", "exr", "hdr", "bmp", "svg", "dds", "ktx"]


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if build_on_ready and level_path != "":
		load_level(level_path)


## Load and build a level file. Returns true on success.
func load_level(path: String) -> bool:
	if not FileAccess.file_exists(path):
		push_error("LevelLoader: file not found: %s" % path)
		return false
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("LevelLoader: %s is not valid JSON." % path)
		return false
	return build(parsed)


## Build from already-parsed level data (handy for levels downloaded at runtime).
func build(data: Dictionary) -> bool:
	if data.get("format", "") != "floorplan-level":
		push_error("LevelLoader: data is not a floorplan-level file.")
		return false
	clear()
	level_data = data
	_scene_cache.clear()
	_material_cache.clear()
	var materials: Dictionary = data.get("materials", {})

	var cell: float = float(data.get("cell_size", 1.0))
	var floor_height: float = float(data.get("floor_height", 3.0))
	var parts: Dictionary = data.get("parts", {})
	var offset := world_offset(data) if apply_world_offset else Vector3.ZERO

	for floor_data in data.get("floors", []):
		var floor_index := int(floor_data.get("index", 0))
		var floor_node := Node3D.new()
		floor_node.name = "Floor%d" % floor_index
		floor_node.position = offset + Vector3(0.0, floor_index * floor_height, 0.0)
		add_child(floor_node)

		for piece in floor_data.get("pieces", []):
			var part_id := String(piece.get("part", ""))
			var scene := _scene_for(part_id, parts)
			if scene == null:
				continue
			var def: Dictionary = parts.get(part_id, {})
			var size: Array = def.get("size", [1, 1])
			var w := float(size[0]) * cell
			var d := float(size[1]) * cell
			var rot := posmod(int(piece.get("rot", 0)), 4)

			# Footprint on the grid after rotation (90/270 swap width and depth).
			var fw := d if rot % 2 == 1 else w
			var fd := w if rot % 2 == 1 else d
			var center := Vector3(float(piece.get("x", 0)) * cell + fw * 0.5, 0.0,
					float(piece.get("y", 0)) * cell + fd * 0.5)

			# rot counts clockwise quarter turns seen from above = negative turns around +Y.
			var basis := Basis(Vector3.UP, -rot * PI * 0.5)
			var origin := center
			if pivot == Pivot.CORNER:
				origin = center - basis * Vector3(w * 0.5, 0.0, d * 0.5)

			var inst := scene.instantiate()
			if inst is Node3D:
				(inst as Node3D).transform = Transform3D(basis, origin)
			inst.set_meta("part_id", part_id)
			inst.set_meta("grid_cell", Vector2i(int(piece.get("x", 0)), int(piece.get("y", 0))))
			inst.set_meta("floor", floor_index)

			var settings := _resolve_settings(def, piece.get("props", {}))
			_apply_settings(inst, settings, def)

			var material_id := String(piece.get("material", def.get("material", "")))
			if material_id != "":
				var mat := _material_for(material_id, materials)
				if mat:
					_apply_material(inst, mat)
				inst.set_meta("material_id", material_id)
			floor_node.add_child(inst)
			if inst.has_method("apply_level_props"):
				inst.apply_level_props(settings)

	level_built.emit(data)
	return true


## The shared material for an id: override, saved .tres, or built from its texture folder.
func get_level_material(material_id: String) -> Material:
	return _material_for(material_id, level_data.get("materials", {}))


func _material_for(id: String, materials: Dictionary) -> Material:
	if _material_cache.has(id):
		return _material_cache[id]
	var mat: Material = null
	var path := material_dir.path_join(id + ".tres")
	if material_overrides.has(id):
		mat = material_overrides[id]
	elif ResourceLoader.exists(path):
		mat = load(path)
	else:
		var info: Dictionary = materials.get(id, {})
		mat = _build_material(id, info)
		if mat and save_created_materials and OS.has_feature("editor"):
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(material_dir))
			var err := ResourceSaver.save(mat, path, ResourceSaver.FLAG_CHANGE_PATH)
			if err == OK:
				print("LevelLoader: created material %s" % path)
			else:
				push_warning("LevelLoader: couldn't save %s (error %d)." % [path, err])
	_material_cache[id] = mat
	return mat


func _build_material(id: String, info: Dictionary) -> BaseMaterial3D:
	var folder := String(info.get("folder", "")).trim_suffix("/")
	if folder == "":
		folder = texture_dir.path_join(id)
	var tex := _find_textures(folder)

	var mat: BaseMaterial3D
	if tex.has("orm"):
		mat = ORMMaterial3D.new()
	else:
		mat = StandardMaterial3D.new()
	mat.resource_name = String(info.get("name", id))
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	if tex.has("albedo"):
		mat.albedo_texture = load(tex["albedo"])
	elif info.has("color"):
		mat.albedo_color = Color.html(String(info["color"]))
	if tex.has("normal"):
		mat.normal_enabled = true
		mat.normal_texture = load(tex["normal"])
		if String(tex["normal"]).to_lower().contains("dx"):
			push_warning("LevelLoader: %s looks like a DirectX normal map; Godot expects OpenGL (+Y)." % tex["normal"])
	if tex.has("orm"):
		(mat as ORMMaterial3D).orm_texture = load(tex["orm"])
		mat.ao_enabled = true
		mat.roughness = 1.0
		mat.metallic = 1.0
	else:
		if tex.has("roughness"):
			mat.roughness_texture = load(tex["roughness"])
			mat.roughness = 1.0
		if tex.has("metallic"):
			mat.metallic_texture = load(tex["metallic"])
			mat.metallic = 1.0
		if tex.has("ao"):
			mat.ao_enabled = true
			mat.ao_texture = load(tex["ao"])
	if tex.has("emission"):
		mat.emission_enabled = true
		mat.emission = Color.WHITE
		mat.emission_texture = load(tex["emission"])
	if tex.has("height") and bool(info.get("height", false)):
		mat.heightmap_enabled = true
		mat.heightmap_texture = load(tex["height"])

	var s := float(info.get("uv_scale", 1.0))
	mat.uv1_scale = Vector3(s, s, s)
	if String(info.get("mapping", "world")) == "world":
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true

	if tex.is_empty():
		push_warning("LevelLoader: no textures found in %s for material '%s'; using its plan colour." % [folder, id])
	return mat


# Finds texture files in a folder by their name ending. Works in exported games too,
# where the folder only lists .import / .remap files.
func _find_textures(folder: String) -> Dictionary:
	var found := {}
	var dir := DirAccess.open(folder)
	if dir == null:
		push_warning("LevelLoader: texture folder not found: %s" % folder)
		return found
	var files := {}
	for f in dir.get_files():
		files[f.trim_suffix(".import").trim_suffix(".remap")] = true
	var names := files.keys()
	names.sort()
	for f in names:
		if not (String(f).get_extension().to_lower() in TEXTURE_EXTS):
			continue
		var base := String(f).get_basename().to_lower()
		for sep in ["-", " ", "."]:
			base = base.replace(sep, "_")
		var tokens := Array(base.split("_", false))
		# drop size / version suffixes like 2k, 4k, 01
		while tokens.size() > 1:
			var last := String(tokens[tokens.size() - 1])
			if last.is_valid_int() or (last.ends_with("k") and last.trim_suffix("k").is_valid_int()):
				tokens.pop_back()
			else:
				break
		if tokens.is_empty():
			continue
		var tries := [String(tokens[tokens.size() - 1])]
		if tokens.size() > 1:
			tries.push_front(String(tokens[tokens.size() - 2]) + tries[0])
		var matched := false
		for t in tries:
			for map in MAP_NAMES:
				if not found.has(map) and t in MAP_NAMES[map]:
					found[map] = folder.path_join(f)
					matched = true
					break
			if matched:
				break
	return found


func _apply_material(root: Node, mat: Material) -> void:
	var meshes: Array = []
	_collect_geometry(root, meshes)
	var tagged := meshes.filter(func(n): return n.is_in_group("level_material"))
	for n in (tagged if not tagged.is_empty() else meshes):
		if not n.is_in_group("keep_material"):
			(n as GeometryInstance3D).material_override = mat


func _collect_geometry(node: Node, out: Array) -> void:
	if node is GeometryInstance3D:
		out.append(node)
	for child in node.get_children():
		_collect_geometry(child, out)


## Part defaults merged with the piece's own values.
func _resolve_settings(def: Dictionary, own) -> Dictionary:
	var out := {}
	for field in def.get("props", []):
		out[String(field.get("key", ""))] = field.get("default")
	if typeof(own) == TYPE_DICTIONARY:
		for key in own:
			out[String(key)] = own[key]
	out.erase("")
	return out


func _apply_settings(inst: Node, settings: Dictionary, def: Dictionary) -> void:
	inst.set_meta("level_props", settings)
	var fields := {}
	for field in def.get("props", []):
		fields[String(field.get("key", ""))] = field
	for key in settings:
		if not (key in inst):
			continue
		var value = settings[key]
		var current = inst.get(key)
		match typeof(current):
			TYPE_INT:
				if typeof(value) == TYPE_STRING:
					value = _enum_index(inst, key, value, fields.get(key, {}))
					if value < 0:
						push_warning("LevelLoader: '%s' has no option '%s'." % [key, settings[key]])
						continue
				else:
					value = int(value)
			TYPE_FLOAT:
				value = float(value)
			TYPE_BOOL:
				value = bool(value)
			TYPE_STRING:
				value = str(value)
			TYPE_STRING_NAME:
				value = StringName(str(value))
		inst.set(key, value)


# Turns a choice like "outward" into an enum value: first by the property's enum
# hint (OUTWARD / Outward), then by the option's position in the editor's list.
func _enum_index(inst: Node, key: String, text: String, field: Dictionary) -> int:
	for info in inst.get_property_list():
		if info.name == key and info.hint == PROPERTY_HINT_ENUM:
			var names := String(info.hint_string).split(",")
			for i in names.size():
				var parts := names[i].split(":")
				var label := parts[0].strip_edges().to_lower().replace(" ", "_")
				if label == text.to_lower():
					return int(parts[1]) if parts.size() > 1 else i
	return Array(field.get("options", [])).find(text)


## Where a world tile starts, in metres from the world origin (Vector3.ZERO if not in a world).
static func world_offset(data: Dictionary) -> Vector3:
	var world: Dictionary = data.get("world", {})
	if world.is_empty():
		return Vector3.ZERO
	var cell := float(data.get("cell_size", 1.0))
	var grid: Dictionary = data.get("grid", {})
	var tile: Array = world.get("tile", [0, 0])
	var size: Array = world.get("tile_size", [grid.get("width", 0), grid.get("height", 0)])
	return Vector3(float(tile[0]) * float(size[0]) * cell, 0.0, float(tile[1]) * float(size[1]) * cell)


## Remove the built level.
func clear() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()


func _scene_for(part_id: String, parts: Dictionary) -> PackedScene:
	if _scene_cache.has(part_id):
		return _scene_cache[part_id]
	var scene: PackedScene = null
	if scene_overrides.has(part_id):
		scene = scene_overrides[part_id]
	else:
		var path := String(parts.get(part_id, {}).get("scene", ""))
		if path == "":
			path = scene_dir.path_join(part_id + ".tscn")
		if ResourceLoader.exists(path):
			scene = load(path)
		else:
			push_warning("LevelLoader: no scene for part '%s' (looked for %s)." % [part_id, path])
	_scene_cache[part_id] = scene
	return scene

