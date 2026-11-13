extends SceneTree
## Saves every imported `.blend` scene under res://game as a standalone `.scn`
## next to it, then points `.tres`/`.tscn` references at the frozen copy.
##
## The `.blend` sources are not in the repository; their content only lives in
## the local `.godot/imported` cache. A frozen `.scn` loads without that cache.
##
## Usage (from the project root):
##   godot --headless --path . -s tools/freeze_blend_imports.gd
## Prints one line per asset: FROZEN, FROZEN+BUNDLED, or FAILED with the reason.

const ROOTS := ["res://game"]

var _frozen := 0
var _failed := 0


func _initialize() -> void:
	var sources: Array[String] = []
	for root_dir in ROOTS:
		_collect(root_dir, sources)
	sources.sort()
	for source in sources:
		_freeze(source)
	var rewritten := 0
	for root_dir in ROOTS:
		rewritten += _rewrite_refs(root_dir)
	print("SUMMARY frozen=%d failed=%d rewritten_files=%d" % [_frozen, _failed, rewritten])
	quit(1 if _failed > 0 else 0)


func _collect(dir_path: String, out: Array[String]) -> void:
	for sub in DirAccess.get_directories_at(dir_path):
		_collect(dir_path.path_join(sub), out)
	for file in DirAccess.get_files_at(dir_path):
		if file.ends_with(".blend.import"):
			out.append(dir_path.path_join(file.trim_suffix(".import")))


## Path of the frozen copy for a `.blend` source path.
static func frozen_path(source: String) -> String:
	return source.trim_suffix(".blend") + ".scn"


func _freeze(source: String) -> void:
	var target := frozen_path(source)
	var scene := ResourceLoader.load(source, "", ResourceLoader.CACHE_MODE_REUSE) as PackedScene
	if scene == null:
		_fail(source, "import cache did not load")
		return
	var err := ResourceSaver.save(scene, target, ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		_fail(source, "save error %d" % err)
		return
	var bundled := false
	if _cache_bound(target):
		err = ResourceSaver.save(scene, target, ResourceSaver.FLAG_BUNDLE_RESOURCES | ResourceSaver.FLAG_COMPRESS)
		bundled = true
		if err != OK:
			_fail(source, "bundled save error %d" % err)
			return
		if _cache_bound(target):
			_fail(source, "still depends on the import cache after bundling")
			return
	_frozen += 1
	print("%s %s -> %s" % ["FROZEN+BUNDLED" if bundled else "FROZEN", source, target])


## True when a saved file still points into a `.blend` or the import cache.
func _cache_bound(path: String) -> bool:
	for dep in ResourceLoader.get_dependencies(path):
		var dep_path := String(dep).get_slice("::", String(dep).get_slice_count("::") - 1)
		if ".blend" in dep_path or "/.godot/" in dep_path or dep_path.begins_with("res://.godot"):
			return true
	return false


func _fail(source: String, reason: String) -> void:
	_failed += 1
	print("FAILED %s — %s" % [source, reason])


## Repoints ext_resource lines from `X.blend` to `X.scn`, dropping the stale uid.
func _rewrite_refs(dir_path: String) -> int:
	var count := 0
	for sub in DirAccess.get_directories_at(dir_path):
		count += _rewrite_refs(dir_path.path_join(sub))
	for file in DirAccess.get_files_at(dir_path):
		if not (file.ends_with(".tres") or file.ends_with(".tscn")):
			continue
		var path := dir_path.path_join(file)
		var text := FileAccess.get_file_as_string(path)
		if not ".blend\"" in text:
			continue
		var lines := text.split("\n")
		var changed := false
		for i in lines.size():
			var line := lines[i]
			if not (line.begins_with("[ext_resource") and ".blend\"" in line):
				continue
			var start := line.find("path=\"") + 6
			var finish := line.find("\"", start)
			var source := line.substr(start, finish - start)
			var target := frozen_path(source)
			if not FileAccess.file_exists(target):
				print("SKIPPED_REF %s — %s not frozen" % [path, source])
				continue
			var uid_at := line.find(" uid=\"")
			if uid_at >= 0:
				var uid_end := line.find("\"", uid_at + 6)
				line = line.substr(0, uid_at) + line.substr(uid_end + 1)
			lines[i] = line.replace(source, target)
			changed = true
		if changed:
			var out := FileAccess.open(path, FileAccess.WRITE)
			out.store_string("\n".join(lines))
			out.close()
			count += 1
			print("REWROTE %s" % path)
	return count
