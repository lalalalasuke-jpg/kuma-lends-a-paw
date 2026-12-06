extends SceneTree
# お日さまと空の色を、時間ごとに撮る
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.story_layer.visible = false  # はじまりのお話は飛ばす
	m._start_day()
	for k in [0.02, 0.25, 0.5, 0.8, 0.97]:
		m.clock = m.DAY_SECONDS * k
		for f in 4:
			await process_frame
		root.get_texture().get_image().save_png("res://build/shots/sun_%02d.png" % int(k * 100))
	quit()
