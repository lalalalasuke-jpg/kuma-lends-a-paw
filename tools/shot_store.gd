extends SceneTree
# 投稿ページ用のスクショ（720x1280）を docs/store/images/N_名前_ja.png / _en.png に撮る
#   godot --path . --resolution 720x1280 --script tools/shot_store.gd

var m


func frames(n := 8) -> void:
	for i in n:
		await process_frame


func shot(name: String) -> void:
	await frames()
	await create_timer(0.5).timeout
	root.get_texture().get_image().save_png("res://docs/store/images/%s_%s.png" % [name, Tr.lang])


# お話をその文まで進める（選択肢は pick 番目を選ぶ）
func story_to(text: String, pick := 0) -> void:
	var st = m.story
	for i in 200:
		if st.mode == "say" and st.text_label.text.contains(Tr.t(text)):
			st._finish_typing()
			return
		if st.mode == "menu":
			st.choice_box.get_children().filter(func(c): return not c.is_queued_for_deletion())[pick].pressed.emit()
			continue
		if st.mode != "say":
			return
		st._finish_typing()
		st._step()


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://docs/store/images")
	for lang in ["ja", "en"]:
		await run(lang)
	quit()


func run(lang: String) -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await frames(2)
	Tr.lang = lang
	m.story.show_title(func(): m._play_story("start", {}, m._day1_message))
	await shot("1_title")
	m.story.title_start.pressed.emit()
	story_to("ふわふわのパンケーキ。お茶会のとき、みんなが『また何か食べたい』って言ってくれたからね")
	await shot("2_cafe")
	story_to("丘の向こうに、昔なじみがやっている小さな牧場があってね。あそこの卵と牛乳は、そりゃあ格別なんだ")
	await shot("3_ponkichi")
	story_to("ふうん。ずいぶん立派な帽子だね。汚れても知らないよ")
	await shot("4_koma")
	# お世話の場面（4日目・牛・花畑の芽）
	m.story_layer.visible = false
	m.msg_panel.visible = false
	m.day = 4
	m.cow.active = true
	m.flower_stage = 1
	m.flower.active = true
	m.bloom_day = 9
	m._start_day()
	m.clock = m.DAY_SECONDS * 0.35
	await create_timer(0.3).timeout
	m.running = false
	m.beings[0].need = "feed"
	m.beings[1].need = "pet"
	m.beings[2].need = "water"
	m.cow.need = "brush"
	m.flower.need = "water"
	m.poops.append({"pos": Vector2(300, 960), "t": 0.0, "s": 1.0})
	m.holding = "water"
	m.uses = 1
	m.player.position = Vector2(380, 900)
	await shot("5_care")
	# みつばちの案内
	for b in m.beings:
		b.need = ""
	m.poops.clear()
	m.flower_stage = 2
	m.hive_stage = 2
	m.hive.active = true
	m.clock = m.DAY_SECONDS
	m._start_swarm()
	m.msg_panel.visible = false
	m.swarm_pos = Vector2(330, 700)
	m.player.position = Vector2(400, 800)
	m.hud_tip.text = Tr.t("お花を見せながら、ゆっくり 巣箱まで")
	await shot("6_swarm")
	# 夕方の結果とお買い物
	m.mode = "care"
	m.holding = ""
	m.hive_stage = 3
	m.bees_day = 3
	m.money = 260
	for b in m.beings:
		b.friend = 1
		b.mood_sum = 85.0 * m.DAY_SECONDS
	m.beings[2].mood_sum = 60.0 * m.DAY_SECONDS
	m._show_result()
	await shot("7_result")
	# お披露目会（ハッピー）
	m.result_panel.visible = false
	m.story_layer.visible = true
	m.story.play("ending", {"ending_happy": 1})
	story_to("お待たせ！　新メニュー……特製はちみつパンケーキだよ！")
	await shot("8_pancake")
	story_to("ららすけ。こっこも ぴよこも けっこーも、モカも、みつばちたちも。みんな、あんたを待ってるよ")
	m.story._step()
	m.story._finish_typing()
	await shot("9_friends")
	m.queue_free()
	await frames(2)
