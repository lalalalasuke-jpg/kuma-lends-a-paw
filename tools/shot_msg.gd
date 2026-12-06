extends SceneTree
# 長い朝のメッセージ（花畑のヒント）がはみ出さないか → build/shots/msg_hint.png

func _initialize() -> void:
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.story_layer.visible = false
	m.day = 2
	m.cow.active = true
	m.hint_ready = true
	m._next_day()
	for f in 8:
		await process_frame
	root.get_texture().get_image().save_png("res://build/shots/msg_hint.png")
	print("panel y=", m.msg_panel.position.y, " h=", m.msg_panel.size.y)
	quit()
