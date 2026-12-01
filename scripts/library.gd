extends Node
## Autoload "Library": the levels and models you make in the editors.
##
## Bundled (read-only) content ships in res://levels/*.level and
## res://models/*.model — commit exported files there to include them in
## the game. Your own work saves to user:// (in the browser, that's the
## browser's storage) and overrides a bundled copy with the same id.

signal changed

const USER_LEVELS := "user://levels"
const USER_MODELS := "user://models"
const RES_LEVELS := "res://levels"
const RES_MODELS := "res://models"
const USER_DIALOGUES := "user://dialogues"
const RES_DIALOGUES := "res://dialogues"
const BUILTIN_AREAS := {
	"desert": {"name": "The Bleached Waste (built-in)", "spawns": ["start", "hut_door"]},
	"hut": {"name": "Your Hut (built-in)", "spawns": ["door", "start"]},
}

var levels := {}
var models := {}
var dialogues := {}
var _import_cb: Callable
var _js_cb = null


func _ready() -> void:
	reload()


func reload() -> void:
	levels = {}
	models = {}
	dialogues = {}
	_load_dir(RES_DIALOGUES, ".dialogue", dialogues)
	_load_dir(USER_DIALOGUES, ".dialogue", dialogues)
	_load_dir(RES_LEVELS, ".level", levels)
	_load_dir(USER_LEVELS, ".level", levels)
	_load_dir(RES_MODELS, ".model", models)
	_load_dir(USER_MODELS, ".model", models)
	changed.emit()


func _load_dir(dir: String, ext: String, into: Dictionary) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		if not f.ends_with(ext):
			continue
		var data = read_json(dir + "/" + f)
		if typeof(data) == TYPE_DICTIONARY and data.has("id"):
			into[str(data.id)] = data


static func read_json(path: String):
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))


static func slug(s: String) -> String:
	var out := ""
	for ch in s.to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
		elif out != "" and not out.ends_with("_"):
			out += "_"
	out = out.trim_suffix("_")
	return out if out != "" else "untitled"


func _unique_id(base: String, taken: Dictionary) -> String:
	var id := slug(base)
	var n := 2
	var candidate := id
	while taken.has(candidate):
		candidate = "%s_%d" % [id, n]
		n += 1
	return candidate


# --- Saving -----------------------------------------------------------------

## Saves a level (assigning a stable id on first save). Returns the id.
func save_level(data: Dictionary) -> String:
	if str(data.get("id", "")) == "":
		data["id"] = _unique_id(data.get("name", "level"), levels)
	_write(USER_LEVELS, str(data.id) + ".level", data)
	levels[str(data.id)] = data.duplicate(true)
	changed.emit()
	return str(data.id)


func save_model(data: Dictionary) -> String:
	if str(data.get("id", "")) == "":
		data["id"] = _unique_id(data.get("name", "model"), models)
	_write(USER_MODELS, str(data.id) + ".model", data)
	models[str(data.id)] = data.duplicate(true)
	changed.emit()
	return str(data.id)


func save_dialogue(data: Dictionary) -> String:
	if str(data.get("id", "")) == "":
		data["id"] = _unique_id(data.get("name", "dialogue"), dialogues)
	_write(USER_DIALOGUES, str(data.id) + ".dialogue", data)
	dialogues[str(data.id)] = data.duplicate(true)
	changed.emit()
	return str(data.id)


func get_dialogue(id: String) -> Dictionary:
	return dialogues.get(id, {})


## [[id, display name], ...] sorted by name.
func dialogue_choices() -> Array:
	var out := []
	var ids := dialogues.keys()
	ids.sort()
	for id in ids:
		out.append([id, str(dialogues[id].get("name", id))])
	return out


func _write(dir: String, file: String, data: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir + "/" + file, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))
		f.close()


# --- Lookups ----------------------------------------------------------------

## Every place a door can lead: [[area_id, display name], ...]
func area_choices() -> Array:
	var out := []
	for id in BUILTIN_AREAS:
		if not levels.has(id):
			out.append([id, BUILTIN_AREAS[id].name])
	var ids := levels.keys()
	ids.sort()
	for id in ids:
		out.append(["lvl:" + id, str(levels[id].get("name", id))])
	return out


func spawns_of(area_id: String) -> Array:
	var key := area_id.substr(4) if area_id.begins_with("lvl:") else area_id
	if levels.has(key):
		var out := []
		for o in levels[key].get("objects", []):
			if o.get("type", "") == "spawn":
				out.append(str(o.get("spawn_id", "start")))
		if out.is_empty():
			out.append("start")
		return out
	if BUILTIN_AREAS.has(area_id):
		return BUILTIN_AREAS[area_id].spawns
	return ["start"]


# --- Export / import ----------------------------------------------------------

## Browser: downloads the file. Desktop: writes to user://exports and opens it.
func export_json(data: Dictionary, filename: String) -> String:
	var text := JSON.stringify(data, "\t")
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(text.to_utf8_buffer(), filename, "application/json")
		return "Downloaded " + filename
	DirAccess.make_dir_recursive_absolute("user://exports")
	var path := "user://exports/" + filename
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return "Export failed"
	f.store_string(text)
	f.close()
	OS.shell_open(ProjectSettings.globalize_path("user://exports"))
	return "Exported to " + ProjectSettings.globalize_path(path)


## Opens a file picker; calls `cb` with the parsed Dictionary.
func import_json(cb: Callable) -> void:
	_import_cb = cb
	if OS.has_feature("web"):
		_js_cb = JavaScriptBridge.create_callback(_on_js_file)
		var win = JavaScriptBridge.get_interface("window")
		win.godotImportCb = _js_cb
		JavaScriptBridge.eval("""
			(function () {
				var i = document.createElement('input');
				i.type = 'file';
				i.accept = '.level,.model,.dialogue,.json';
				i.onchange = function (e) {
					var f = e.target.files[0];
					if (!f) return;
					var r = new FileReader();
					r.onload = function () { window.godotImportCb(r.result); };
					r.readAsText(f);
				};
				i.click();
			})();
		""", true)
		return
	var fd := FileDialog.new()
	fd.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.filters = PackedStringArray(["*.level, *.model, *.dialogue, *.json ; Level, model or dialogue"])
	fd.use_native_dialog = true
	fd.file_selected.connect(_on_file_picked.bind(fd))
	fd.canceled.connect(fd.queue_free)
	add_child(fd)
	fd.popup_centered(Vector2i(820, 520))


func _on_file_picked(path: String, fd: FileDialog) -> void:
	_deliver(FileAccess.get_file_as_string(path))
	fd.queue_free()


func _on_js_file(args) -> void:
	_deliver(str(args[0]))


func _deliver(text: String) -> void:
	var data = JSON.parse_string(text)
	if typeof(data) == TYPE_DICTIONARY and _import_cb.is_valid():
		_import_cb.call(data)
