extends "res://tools/build_world.gd"
## Guarda as sete plantas de casa, normais e espelhadas, em scenes/homes/: a cidade que nasce andando (town.gd) as usa prontas.
## godot --headless --path . res://tools/build_homes.tscn


func _ready() -> void:
	_materials()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://scenes/homes"))
	var homes := Houses.new(self)
	for i in Houses.KINDS.size():
		for flip in 2:
			var hold := Node3D.new()
			homes.house(hold, i, Vector3.ZERO, 0.0, flip == 1)
			var h := hold.get_child(0)
			hold.remove_child(h)
			_claim(h, h)
			var ps := PackedScene.new()
			assert(ps.pack(h) == OK)
			print("casa %d %d: %s" % [i, flip, error_string(ResourceSaver.save(ps, "res://scenes/homes/home_%d_%d.scn" % [i, flip], ResourceSaver.FLAG_COMPRESS))])
			h.free()
			hold.free()
	root.free()
	get_tree().quit()


func _claim(n: Node, top: Node) -> void:
	for c in n.get_children():
		c.owner = top
		if c.scene_file_path == "":
			_claim(c, top)
