extends SceneTree
# 1日目の画面写真を build/shots/ に撮る
#   godot --path . --resolution 720x1280 --script tools/shot_day1.gd


func shot(name: String) -> void:
	for f in 6:
		await process_frame
	m.story_layer.visible = false  # はじまりのお話は飛ばす
	root.get_texture().get_image().save_png("res://build/shots/%s.png" % name)


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	await shot("day1_intro")
	m._start_day()
	await create_timer(6.0).timeout
	# 吹き出しを全員に出して、おとしものも1つ置く
	var kinds := ["feed", "water", "pet"]
	for i in m.chickens.size():
		m.chickens[i].need = kinds[i]
		m.chickens[i].wait = 5.0 if i == 2 else 0.0
	m.poops.append({"pos": Vector2(420, 760), "t": 0.0})
	m.queue.append({"kind": "station", "ref": m.stations["feed"]})
	m.queue.append({"kind": "chicken", "ref": m.chickens[0]})
	m.queue.append({"kind": "station", "ref": m.stations["broom"]})
	m.queue.append({"kind": "poop", "ref": m.poops[0]})
	await create_timer(1.6).timeout
	await shot("day1_care")
	await create_timer(5.0).timeout
	print("holding=", m.holding, " need0=", m.chickens[0].need, " poops=", m.poops.size())
	await shot("day1_care2")
	m.money = 300
	m.clock = m.DAY_SECONDS - 0.05
	await create_timer(0.3).timeout
	await shot("day1_result")
	m._buy("bucket")
	await shot("day1_shop")
	print("money=", m.money, " stars=", m.chickens.map(func(c): return c.stars))
	quit()
