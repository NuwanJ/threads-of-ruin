extends SceneTree
# Headless check: AnimLoader and AudioManager hide missing assets, so fail loudly here.

func _initialize() -> void:
 await process_frame
 var bad: Array[String] = []
 var scripts := ""
 for dir in ["res://scripts", "res://scripts/entities", "res://scripts/levels", "res://scripts/ui"]:
  for f in DirAccess.get_files_at(dir):
   if f.ends_with(".gd"):
    scripts += FileAccess.get_file_as_string(dir + "/" + f)
 for dir in ["res://scenes/entities", "res://scenes/levels", "res://scenes/ui"]:
  for f in DirAccess.get_files_at(dir):
   if f.ends_with(".tscn"):
    var scene := load(dir + "/" + f) as PackedScene
    if scene == null or not scene.can_instantiate():
     bad.append(f)
 var re := RegEx.create_from_string('"folder": "(\\w+)"')
 var folders := {}
 for m in re.search_all(scripts):
  folders[m.get_string(1)] = true
 for folder in folders:
  if not root.get_node("AnimLoader")._load_anim_folder(folder, 10.0, true).valid:
   bad.append("animation " + folder)
 re = RegEx.create_from_string('"(res://[^"%]+\\.\\w+)"')
 for m in re.search_all(scripts):
  if not ResourceLoader.exists(m.get_string(1)):
   bad.append(m.get_string(1))
 var audio := root.get_node("AudioManager")
 for sfx in audio.SFX_NAMES:
  if not audio._sfx_cache.has(sfx):
   bad.append("sfx " + sfx)
 re = RegEx.create_from_string('play_sfx\\("(\\w+)"')
 for m in re.search_all(scripts):
  if not m.get_string(1) in audio.SFX_NAMES:
   bad.append("play_sfx " + m.get_string(1))
 print("CHECK FAILED: %s" % [bad] if bad else "CHECK OK: %d animations" % folders.size())
 quit(1 if bad else 0)
