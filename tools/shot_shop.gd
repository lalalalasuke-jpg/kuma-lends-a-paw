extends SceneTree
# お買い物の表示確認（いろいろ買ったあと）→ build/shots/shop_*.png
#   godot --path . --resolution 720x1280 --script tools/shot_shop.gd

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.story_layer.visible = false  # はじまりのお話は飛ばす
	m._start_day()
	m.day = 6
	m.cow.active = true
	m.money = 195
	for id in ["bucket", "good_feed", "good_hay", "feeder", "hayrack"]:
		m.owned[id] = true
	m.running = false
	m._show_result()
	for f in 6:
		await process_frame
	root.get_texture().get_image().save_png("res://build/shots/shop_many.png")
	m.owned.clear()
	m.money = 50
	m._refresh_shop()
	for f in 6:
		await process_frame
	root.get_texture().get_image().save_png("res://build/shots/shop_none.png")
	quit()
