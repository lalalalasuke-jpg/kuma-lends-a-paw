extends SceneTree
# 見切れチェック: お話の全セリフ・選択肢、朝のメッセージの組み合わせ、夕方の結果＋ショップ
#   godot --path . --resolution 720x1280 --script tools/check_ui.gd [-- en]   （en で英語版をチェック）
# 「NG」と出たものがはみ出し。いちばん長いものは build/shots/ui_*.png に撮る

var m
var ng := 0
const SCREEN := Rect2(0, 0, 720, 1280)


func frames(n := 6) -> void:
	for i in n:
		await process_frame


func shot(name: String) -> void:
	await frames(8)
	root.get_texture().get_image().save_png("res://build/shots/ui_%s.png" % name)


func check_rect(what: String, r: Rect2) -> void:
	if not SCREEN.encloses(r):
		ng += 1
		print("NG ", what, " rect=", r)


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await frames()
	var lang := "en" if "en" in OS.get_cmdline_user_args() else "ja"
	Tr.lang = lang
	m.story.show_title(func(): pass)
	await shot("title_" + lang)
	m.story.title_start.pressed.emit()

	# ---- お話: 全セリフ
	var st = m.story
	var lab: Label = st.text_label
	var longest := ""
	var most := 0
	for op in st.ops:
		if op.t != "say":
			continue
		lab.text = Tr.t(op.text)
		Tr.t(op.who)
		lab.visible_characters = -1
		await process_frame
		var lines := lab.get_line_count()
		var fit := lab.get_visible_line_count()
		if lines > most:
			most = lines
			longest = op.text
		if lines > fit:
			ng += 1
			print("NG お話 %d行（入るのは%d行）: %s" % [lines, fit, op.text])
	print("お話: いちばん長いのは %d 行: %s" % [most, longest])
	# 選択肢
	var groups := []
	var cur := []
	for op in st.ops:
		if op.t == "opt":
			cur.append(op.text)
		elif not cur.is_empty():
			groups.append(cur)
			cur = []
	for g in groups:
		st._clear_choices()
		st._show_choices(g.map(func(s): return {"text": s, "to": "start"}))
		await frames(3)
		for b in st.choice_box.get_children():
			if b.is_queued_for_deletion():
				continue
			check_rect("選択肢 " + b.text, b.get_global_rect())
	print("選択肢: %d 組を確認" % groups.size())
	# いちばん長いセリフを撮る
	st._clear_choices()
	st._show_line("コマ", longest)
	st._finish_typing()
	await shot("story_longest_" + lang)
	m.story_layer.visible = false

	# ---- 朝のメッセージ
	var cases := {
		"day1": func(): m._day1_message(),
		"day2_cow": func(): m.day = 1; m._next_day(),
		"morning3": func(): m.day = 2; m.cow.active = true; m._next_day(),
		"hint": func(): m.day = 3; m.hint_ready = true; m.hint_given = false; m._next_day(),
		"hint_last": func(): m.day = 6; m.hint_ready = true; m.hint_given = false; m._next_day(),
		"sprout": func(): m.day = 4; m.flower_stage = 1; m.bloom_day = 9; m._next_day(),
		"bloom_offer": func(): m.day = 5; m.flower_stage = 1; m.bloom_day = 6; m.hive_stage = 0; m._next_day(),
		"bloom_offer_last": func(): m.day = 6; m.flower_stage = 1; m.bloom_day = 7; m.hive_stage = 0; m._next_day(),
		"bees": func(): m.day = 5; m.flower_stage = 2; m.hive_stage = 3; m.bees_day = 5; m._next_day(),
		"bees_last": func(): m.day = 6; m.flower_stage = 2; m.hive_stage = 3; m.bees_day = 6; m._next_day(),
		"worst_hint_bloom_last": func(): m.day = 6; m.hint_ready = true; m.hint_given = false; m.flower_stage = 1; m.bloom_day = 7; m.hive_stage = 0; m._next_day(),
		"swarm": func(): m._start_swarm(),
		"swarm_done": func(): m._show_message("コマ", "みつばちたちが 巣箱に 入っていったよ！\nよくやったねぇ。明日から はちみつが とれるよ。", "夕方の出荷へ", func(): pass),
		"final": func(): m._show_message("", m._ending_text() + "\n\nあそんでくれて、ありがとう！", "はじめから", func(): pass),
	}
	var tallest := ""
	var tallest_h := 0.0
	for k in cases:
		m.result_panel.visible = false
		m.flower_stage = 0
		m.hive_stage = 0
		m.bees_day = 99
		m.hint_ready = false
		m.hint_given = true
		cases[k].call()
		await frames(4)
		check_rect("朝 " + k, m.msg_panel.get_global_rect())
		if m.msg_panel.size.y > tallest_h:
			tallest_h = m.msg_panel.size.y
			tallest = k
	print("メッセージ: %d 種を確認、いちばん高いのは %s（%d px）" % [cases.size(), tallest, tallest_h])
	cases[tallest].call()
	await shot("msg_tallest_" + lang)
	m.msg_panel.visible = false

	# ---- 夕方の結果＋ショップ（いちばん長いとき）
	m.day = 6
	m.cow.active = true
	m.flower_stage = 2
	m.hive_stage = 3
	m.bees_day = 4
	m.flower.active = true
	m.hive.active = true
	m.money = 50
	m.owned.clear()
	m.hint_given = true
	for b in m.beings:
		b.friend = 1
		b.mood_sum = 90.0 * m.DAY_SECONDS
	m.running = false
	m._show_result()
	await frames(6)
	check_rect("結果＋ショップ", m.result_panel.get_global_rect())
	print("結果の枠: ", m.result_panel.get_global_rect())
	await shot("result_longest_" + lang)
	# 最後の日（お披露目会へ）
	m.result_panel.visible = false
	m.day = m.LAST_DAY
	m._show_result()
	await frames(6)
	check_rect("最後の日の結果", m.result_panel.get_global_rect())
	await shot("result_last_" + lang)

	if lang == "en":
		for k in Tr.missing:
			print("英訳がない: ", k.c_escape())
		print("英訳がない文: %d" % Tr.missing.size())
	print("== [%s] 見切れ NG: %d ==" % [lang, ng])
	quit()
