extends SceneTree
# お話の確認: はじまり（選択肢・牧場に着く）→ 1日目の説明、お披露目会（ハッピー）の一枚絵 → build/shots/story_*.png
#   godot --path . --resolution 720x1280 --script tools/shot_story.gd

var m


func shot(name: String) -> void:
	for f in 8:
		await process_frame
	await create_timer(0.5).timeout
	root.get_texture().get_image().save_png("res://build/shots/story_%s.png" % name)


# 文字送り。止まったら（選択肢・終わり）抜ける
func tap_until(text: String, limit := 80, pick := 0) -> bool:
	for i in limit:
		if m.story.text_label.text.contains(text) and m.story.mode == "say":
			m.story._finish_typing()
			return true
		if m.story.mode == "menu":
			m.story.choice_box.get_children().filter(func(c): return not c.is_queued_for_deletion())[pick].pressed.emit()
			continue
		if m.story.mode != "say":
			return false
		m.story._finish_typing()
		m.story._step()
	return false


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.story.title_start.pressed.emit()
	await shot("1_cafe")
	tap_until("そっか……", 40)
	m.story._step()
	await shot("3_choice")
	tap_until("あんたが、ポン吉の手紙", 60, 1)
	await shot("4_ranch")
	tap_until("___", 40)
	await shot("5_day1_msg")
	print("story visible=", m.story_layer.visible, " msg=", m.msg_panel.visible, " mode=", m.mode)
	# お披露目会（ハッピー）
	m.story_layer.visible = true
	m.story.play("ending", {"ending_happy": 1})
	tap_until("お待たせ", 30)
	await shot("6_pancake_special")
	tap_until("みんな、あんたを待ってるよ", 30)
	m.story._step()
	tap_until("また来ておくれ", 5)
	await shot("7_ranch_friends")
	tap_until("___", 40)
	print("after ending mode=", m.story.mode)
	quit()
