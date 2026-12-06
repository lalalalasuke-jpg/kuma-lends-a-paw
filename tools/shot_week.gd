extends SceneTree
# 牛・花畑・巣箱・みつばちの案内・エンディングまでを早回しで通して、画面写真を build/shots/week_*.png に撮る
#   godot --path . --resolution 720x1280 --script tools/shot_week.gd

var m


func shot(name: String) -> void:
	for f in 6:
		await process_frame
	m.story_layer.visible = false  # はじまりのお話は飛ばす
	root.get_texture().get_image().save_png("res://build/shots/week_%s.png" % name)


func end_day() -> void:
	m.clock = m.DAY_SECONDS - 0.01
	await create_timer(0.2).timeout


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m._start_day()
	await create_timer(0.5).timeout
	await end_day()
	m._next_day()
	await shot("1_cow_morning")
	m._start_day()
	await create_timer(1.0).timeout
	m.cow.need = "brush"
	m.beings[0].need = "feed"
	m.poops.append({"pos": Vector2(560, 860), "t": 0.0, "s": 1.6})
	await shot("2_cow_day")
	# 初めての★3 → 次の朝にヒント
	m.hint_ready = true
	await end_day()
	m._next_day()
	await shot("3_hint")
	m._start_day()
	await end_day()
	m.money = 500
	m._refresh_shop()
	await shot("4_shop_seeds")
	m._buy("seeds")
	m._next_day()
	m._start_day()
	await create_timer(0.5).timeout
	m.flower.need = "water"
	await shot("5_sprout")
	await end_day()
	m._next_day()
	await shot("6_bloom_offer")
	m._build_hive()
	await create_timer(0.5).timeout
	m.hive_progress = 2
	m.hive.need = "build"
	await shot("7_building")
	m.hive_progress = 4
	m.hive_stage = 2
	m.hive.need = ""
	await end_day()
	await shot("8_swarm_msg")
	m.msg_panel.visible = false
	m.running = true
	await create_timer(0.5).timeout
	await shot("9_swarm")
	# くまを少しずつ巣箱へ（群れがついてくる）
	var path := [Vector2(250, 820), Vector2(380, 700), Vector2(470, 600), Vector2(560, 520), Vector2(590, 470)]
	for p in path:
		m.player.walk_to(p)
		await create_timer(2.5).timeout
		if m.hive_stage == 3:
			break
	await create_timer(1.0).timeout
	print("hive_stage=", m.hive_stage, " swarm=", m.swarm_pos)
	await shot("10_swarm_done")
	if m.msg_panel.visible:
		m.msg_panel.visible = false
		m._show_result()
	m._next_day()
	m._start_day()
	await create_timer(1.0).timeout
	m.hive.need = "check"
	m.money = 2000
	m._buy("feeder")
	m._buy("hayrack")
	m._buy("good_feed")
	m.feeder.need = "feed"
	await shot("11_bees_day")
	var cnt := 0
	for k in 40:
		await create_timer(0.25).timeout
		cnt = max(cnt, m._active().filter(func(b): return b.need != "").size())
	print("max bubbles=", cnt, " feed needs on chickens=", m._animals().filter(func(b): return b.need == "feed").size())
	m.day = m.LAST_DAY
	for b in m.beings:
		b.friend = 3
	await create_timer(0.2).timeout
	for b in m.beings:
		b.mood = 100.0
		b.mood_sum = 100.0 * m.DAY_SECONDS
	m.running = false
	m._show_result()
	await shot("12_ending")
	print("money=", m.money, " ending=", m._ending_text())
	quit()
