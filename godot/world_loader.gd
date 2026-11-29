class_name WorldLoader
extends Node3D
## Loads the tiles of a world made in the Floor Plan Level Editor, and can
## stream them in and out around the player.
##
## Setup:
##   1. Export every tile of the world into one folder (default res://levels).
##      Each file knows its own tile position, so file names don't matter.
##   2. Add a WorldLoader node at the world origin (needs level_loader.gd in the project).
##   3. Leave Stream Target empty to load every tile at start, or set it to your
##      player to load only the tiles within Load Distance.
##
## For exported games: if tiles don't load, add *.json to the export preset's
## "Filters to export non-resource files/folders" (Resources tab).

## Folder with the exported tile files.
@export_dir var levels_dir: String = "res://levels"
## Only load tiles of this world. Empty = the first world found in the folder.
@export var world_name: String = ""
## Leave empty to load every tile at start. Set it to stream tiles around this node.
@export var stream_target: Node3D
## Tiles whose edge is closer than this (metres) are loaded.
@export var load_distance: float = 150.0
## Extra distance before a loaded tile is unloaded again, so tiles don't flicker at a border.
@export var unload_margin: float = 50.0
## Seconds between streaming checks.
@export var check_interval: float = 0.5

@export_group("Level Loader Settings")
@export var pivot: LevelLoader.Pivot = LevelLoader.Pivot.CORNER
@export_dir var scene_dir: String = "res://parts"
@export_dir var material_dir: String = "res://materials"
@export_dir var texture_dir: String = "res://textures"
@export var save_created_materials: bool = true

signal tile_loaded(tile: Vector2i, loader: LevelLoader)
signal tile_unloaded(tile: Vector2i)

## Vector2i tile -> {"path": String, "rect": Rect2 (XZ, metres), "loader": LevelLoader or null}
var tiles: Dictionary = {}
var _timer := 0.0


func _ready() -> void:
	scan()
	if stream_target == null:
		for tile in tiles:
			load_tile(tile)
	else:
		_update_streaming()


func _process(delta: float) -> void:
	if stream_target == null:
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = check_interval
		_update_streaming()


## Find the world's tile files in levels_dir.
func scan() -> void:
	tiles.clear()
	var dir := DirAccess.open(levels_dir)
	if dir == null:
		push_error("WorldLoader: folder not found: %s" % levels_dir)
		return
	var names := dir.get_files()
	for f in names:
		if f.get_extension().to_lower() != "json":
			continue
		var path := levels_dir.path_join(f)
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(data) != TYPE_DICTIONARY or data.get("format", "") != "floorplan-level":
			continue
		var world: Dictionary = data.get("world", {})
		if world.is_empty():
			continue
		var wname := String(world.get("name", ""))
		if world_name == "":
			world_name = wname
		if wname != world_name:
			continue
		var tile_a: Array = world.get("tile", [0, 0])
		var tile := Vector2i(int(tile_a[0]), int(tile_a[1]))
		if tiles.has(tile):
			push_warning("WorldLoader: two files are tile %s; using %s." % [tile, tiles[tile]["path"]])
			continue
		var grid: Dictionary = data.get("grid", {})
		var size_a: Array = world.get("tile_size", [grid.get("width", 0), grid.get("height", 0)])
		var cell := float(data.get("cell_size", 1.0))
		var size := Vector2(float(size_a[0]), float(size_a[1])) * cell
		tiles[tile] = {"path": path, "rect": Rect2(Vector2(tile) * size, size), "loader": null}
	if tiles.is_empty():
		push_warning("WorldLoader: no world tiles found in %s." % levels_dir)


func load_tile(tile: Vector2i) -> LevelLoader:
	var info = tiles.get(tile)
	if info == null:
		return null
	if info["loader"] != null:
		return info["loader"]
	var loader := LevelLoader.new()
	loader.name = "Tile_%d_%d" % [tile.x, tile.y]
	loader.build_on_ready = false
	loader.apply_world_offset = true
	loader.pivot = pivot
	loader.scene_dir = scene_dir
	loader.material_dir = material_dir
	loader.texture_dir = texture_dir
	loader.save_created_materials = save_created_materials
	add_child(loader)
	loader.load_level(info["path"])
	info["loader"] = loader
	tile_loaded.emit(tile, loader)
	return loader


func unload_tile(tile: Vector2i) -> void:
	var info = tiles.get(tile)
	if info == null or info["loader"] == null:
		return
	info["loader"].queue_free()
	info["loader"] = null
	tile_unloaded.emit(tile)


## Which tile a world position (in this node's space) falls in, or null if none.
func tile_at(local_position: Vector3) -> Variant:
	var p := Vector2(local_position.x, local_position.z)
	for tile in tiles:
		if tiles[tile]["rect"].has_point(p):
			return tile
	return null


func _update_streaming() -> void:
	var p3 := to_local(stream_target.global_position)
	var p := Vector2(p3.x, p3.z)
	for tile in tiles:
		var info: Dictionary = tiles[tile]
		var d := _distance_to_rect(p, info["rect"])
		if info["loader"] == null and d <= load_distance:
			load_tile(tile)
		elif info["loader"] != null and d > load_distance + unload_margin:
			unload_tile(tile)


func _distance_to_rect(p: Vector2, r: Rect2) -> float:
	var dx := maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
	var dy := maxf(maxf(r.position.y - p.y, 0.0), p.y - r.end.y)
	return Vector2(dx, dy).length()
