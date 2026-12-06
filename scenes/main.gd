extends Node2D

# くま紳士の牧場（仮）— 7日間のお手伝い（試作）。
# 動物や花畑・巣箱の頭に「してほしいこと」の吹き出しが出る。道具をとってからお世話する:
#   ごはん＝えさ箱、ほし草＝ほし草置き場、お水＝水おけ、ブラッシング＝ブラシ（とってから相手へ）、
#   なでる・巣箱の組み立て・巣箱の見回り＝手ぶら、おとしもの＝ほうきを持ってタップ（置き場をもう一度タップでもどす）。
# タップは予約になって順番に歩いていく。お日さまが沈んだら、その日の機嫌で品質（★1〜3）が決まって喫茶店へ出荷。
# 1日目 にわとり → 2日目から牛 → にわとりか牛が初めて★3を出した次の朝、おばあちゃんが花畑の話 →
# 夕方のお店で花の種 → 2日後の朝に花が咲く → 巣箱を作る（材料を買って、合間に組み立て）→
# その日の終わりに迷子のみつばちの群れ → 花を持って巣箱まで案内（ミニゲーム）→ 次の日から はちみつ。
# 7日目でおしまい: にわとり・牛だけ＝ノーマル／みつばちが来た＝グッド／最後の日に全部★3＝ハッピー。

const DAY_SECONDS := 150.0          # 1日の長さ（6:00〜18:00）
const START_HOUR := 6
const END_HOUR := 18
const LAST_DAY := 7
const YARD := Rect2(40, 330, 640, 700)          # 柵の中（くまが歩ける）
const ZONE := {"chicken": Rect2(70, 520, 380, 360), "cow": Rect2(500, 560, 150, 260)}
const FLOWER_POS := Vector2(320, 440)
const HIVE_POS := Vector2(590, 450)
const NEEDS := {"chicken": ["feed", "water", "pet"], "cow": ["hay", "water", "brush"], "flower": ["water"], "hive": ["check"], "feeder": ["feed"], "hayrack": ["hay"]}
const NEED_BASE := {"chicken": 9.0, "cow": 10.0, "flower": 18.0, "hive": 18.0, "feeder": 16.0, "hayrack": 18.0}
const DAY_SPEEDUP := 0.93           # 1日ごとに吹き出しの間かくが何倍になるか
const DAY_SPEEDUP_BEES := 0.95      # 花畑を植えたあと（やることが増えるので少しゆるめ）
const MAX_NEEDS := 4                # 同時に出る吹き出しの上限
const FEEDER_POS := Vector2(400, 890)   # えさ入れ（買うと にわとりの『ごはん』はここにまとめて入れる）
const HAYRACK_POS := Vector2(620, 840)  # ほし草入れ
const WANT := {"feed": "feed", "hay": "hay", "water": "water", "brush": "brush", "pet": "", "check": "", "build": ""}
const GRACE := 4.0                  # 吹き出しが出てから機嫌が下がり始めるまで
const GRACE_BEES := 6.0             # 花畑を植えたあと
const WAIT_DROP := 2.2              # 待たせている間、1秒ごとに下がる機嫌
const POOP_DROP := 0.25             # おとしもの1つで、動物の機嫌が1秒ごとに下がる
const CARE_UP := 16.0               # お世話で上がる機嫌
const QUICK_BONUS := 6.0            # GRACE 内にお世話できたらおまけ
const WORK_TIME := 0.45             # お世話にかかる時間
const PICK_TIME := 0.25             # 道具をとる時間
const QUEUE_MAX := 6
const CS := 1.6                     # にわとりの大きさ
const HEN_LOOK := {                  # 名前 → [大きさ, 体の色, とさかの大きさ]
	"こっこ": [1.1, Color(1, 0.99, 0.96), 7.0],
	"ぴよこ": [0.85, Color(1, 0.99, 0.96), 3.5],
	"けっこー": [1.0, Color(0.8, 0.56, 0.36), 5.0],
}
# とくに何もない朝の、コマさんのひとこと
const MORNING := {
	3: "きのうの卵、ポン吉の孫が
『喫茶店で いいにおいがしてた』って 手紙をよこしたよ。",
	4: "……あんた、帽子、ほんとに汚さないね。たいしたもんだ。",
	5: "ポン吉のやつ、若いころは ここで毎日
バケツを ひっくり返してたんだよ。
あんたのほうが よっぽど手ぎわがいい。",
	6: "この子たち、あんたの足音を覚えたみたいだね。
朝から そわそわしてるよ。",
}
const CHICKEN_NAMES := ["こっこ", "ぴよこ", "けっこー"]
const COW_NAME := "モカ"            # 仮の名前
const PRICE := {"egg": {1: 20, 2: 35, 3: 60}, "milk": {1: 40, 2: 70, 3: 120}, "honey": {1: 60, 2: 100, 3: 160}}
const PRODUCT_NAMES := {"egg": "卵", "milk": "牛乳", "honey": "はちみつ"}
const HIVE_COST := 100
const HIVE_STEPS := 4               # 組み立ての回数
# 道具の置き場（柵の下のほう）。ほし草とブラシは牛が来てから
const STATIONS := {"feed": Vector2(80, 975), "hay": Vector2(220, 975), "water": Vector2(360, 985), "brush": Vector2(500, 975), "broom": Vector2(640, 975)}
const ITEM_NAMES := {"": "手ぶら", "feed": "えさ", "hay": "ほし草", "water": "お水", "brush": "ブラシ", "broom": "ほうき", "flowers": "お花"}
# 夕方のお買い物
const SHOP := {
	"feed_bag": {"name": "大きなえさ袋", "desc": "えさを3回分 持てる", "price": 120},
	"bucket": {"name": "大きなバケツ", "desc": "お水を3回分 持てる", "price": 120},
	"seeds": {"name": "花の種", "desc": "荒れた花畑に植える", "price": 80},
	"good_feed": {"name": "いいえさ", "desc": "にわとりが ごはんを ほしがりにくくなる", "price": 150},
	"good_hay": {"name": "いいほし草", "desc": "牛が ほし草を ほしがりにくくなる", "price": 150},
	"feeder": {"name": "えさ入れ", "desc": "ごはんは えさ入れに まとめて入れればOK", "price": 200},
	"hayrack": {"name": "ほし草入れ", "desc": "ほし草は ほし草入れに入れればOK", "price": 180},
}
const WILD_FLOWERS := [Vector2(250, 640), Vector2(440, 760), Vector2(430, 560)]
const SWARM_START := Vector2(110, 900)
var FONT: Font = load("res://fonts/NotoSansJP-Subset.ttf")
const INK := Color(0.33, 0.22, 0.14)

var day := 1
var money := 100
var clock := 0.0          # 0〜DAY_SECONDS
var running := false
var mode := "care"        # care（お世話）/ swarm（みつばちの案内）/ over（おしまい）
var beings: Array = []    # 動物・花畑・巣箱 {kind, name, pos, target, face, need, wait, mood, mood_sum, friend, next, t, stars, active}
var cow: Dictionary
var flower: Dictionary
var hive: Dictionary
var feeder: Dictionary
var hayrack: Dictionary
var flower_stage := 0     # 0 荒れたまま / 1 芽 / 2 咲いた
var bloom_day := 0
var hive_stage := 0       # 0 なし / 1 組み立て中 / 2 できた（みつばち待ち）/ 3 みつばちがいる
var hive_progress := 0
var bees_day := 0         # みつばちが来た日（次の日からはちみつ）
var hint_ready := false   # 初めて★3が出た → 次の朝にヒント
var hint_given := false
var all_three_last := false
var poops: Array = []     # {pos, t, s}
var poop_next := 12.0
var queue: Array = []     # お世話の予約 {kind: "being"/"poop"/"station", ref: Dictionary}
var working := 0.0
var fx: Array = []        # 浮かぶハートなど {pos, t, kind}
var holding := ""
var uses := 0             # えさ・ほし草・お水のあと何回分
var owned := {}           # 買ったもの id -> true
var stations := {}        # 置き場 id -> {id, pos}
# みつばちの案内
var swarm_pos := SWARM_START
var swarm_lost := false
var detour := 0.0
var wild_cool := [0.0, 0.0, 0.0]

var world: Node2D
var tint: CanvasModulate
var overlay: Node2D
var player: Node2D
var hud_day: Label
var hud_money: Label
var hud_hand: Label
var hud_tip: Label
var msg_panel: PanelContainer
var msg_label: Label
var msg_button: Button
var msg_button2: Button
var result_panel: PanelContainer
var result_label: Label
var result_button: Button
var shop_box: VBoxContainer
var story_layer: CanvasLayer   # お話（喫茶店・牧場に着く・お披露目会）
var story: Control


func _ready() -> void:
	randomize()
	tint = CanvasModulate.new()
	add_child(tint)
	world = Node2D.new()
	add_child(world)
	world.draw.connect(_draw_world)
	player = Node2D.new()
	player.set_script(load("res://scenes/player.gd"))
	add_child(player)
	player.bounds = YARD.grow(-10)
	player.position = Vector2(360, 900)
	player.arrived.connect(_on_arrived)
	player.canceled.connect(func(): queue.clear())
	overlay = Node2D.new()
	add_child(overlay)
	overlay.draw.connect(_draw_overlay)
	var spots := [Vector2(140, 600), Vector2(380, 640), Vector2(240, 820)]
	for i in CHICKEN_NAMES.size():
		beings.append(_make("chicken", CHICKEN_NAMES[i], spots[i], true))
	cow = _make("cow", COW_NAME, Vector2(570, 690), false)
	flower = _make("flower", "花畑", FLOWER_POS, false)
	hive = _make("hive", "巣箱", HIVE_POS, false)
	feeder = _make("feeder", "えさ入れ", FEEDER_POS, false)
	hayrack = _make("hayrack", "ほし草入れ", HAYRACK_POS, false)
	beings.append(cow)
	beings.append(flower)
	beings.append(hive)
	beings.append(feeder)
	beings.append(hayrack)
	for id in STATIONS:
		stations[id] = {"id": id, "pos": STATIONS[id]}
	_build_ui()
	story_layer = CanvasLayer.new()
	story_layer.layer = 20
	add_child(story_layer)
	story = Control.new()
	story.set_script(load("res://scenes/story.gd"))
	story_layer.add_child(story)
	Tr.lang = "ja" if OS.get_locale_language() == "ja" else "en"
	story.show_title(func(): _play_story("start", {}, _day1_message))


# お話を流して、終わったら cb をよぶ
func _play_story(label: String, fl: Dictionary, cb: Callable) -> void:
	mode = "story"
	running = false
	story_layer.visible = true
	story.play(label, fl)
	await story.done
	story_layer.visible = false
	cb.call()


func _day1_message() -> void:
	_show_message("コマ", Tr.t("ごはんは えさ箱、お水は 水おけで とってから、\nその子をタップしておやり。なでるのは 手ぶらでね。\nおとしものは ほうきを持って タップだよ。\n\nお日さまが しずむまでが 1日だよ。"), Tr.t("お世話をはじめる"), _start_day)


func _make(kind: String, name: String, pos: Vector2, active: bool) -> Dictionary:
	return {"kind": kind, "name": name, "pos": pos, "target": pos, "face": 1.0, "need": "", "wait": 0.0,
		"mood": 60.0, "mood_sum": 0.0, "friend": 0, "next": 3.0, "t": randf() * 5.0, "stars": 0, "active": active}


func _active() -> Array:
	return beings.filter(func(b): return b.active)


func _animals() -> Array:
	return beings.filter(func(b): return b.active and (b.kind == "chicken" or b.kind == "cow"))


# ---------- 1日の流れ ----------

func _start_day() -> void:
	msg_panel.visible = false
	mode = "care"
	clock = 0.0
	poops.clear()
	queue.clear()
	holding = ""
	uses = 0
	player.speed = 420.0
	poop_next = _interval(14.0)
	for b in beings:
		b.need = ""
		b.wait = 0.0
		b.mood = 60.0
		b.mood_sum = 0.0
		b.next = _interval(3.0) + randf() * 3.0
	if hive_stage == 1:
		hive.next = 2.0
	running = true


func _interval(base: float) -> float:
	# 日が進むと短くなる（1日ごとに DAY_SPEEDUP 倍）
	return base * pow(DAY_SPEEDUP_BEES if flower_stage >= 1 else DAY_SPEEDUP, day - 1) * randf_range(0.8, 1.25)


func _end_day() -> void:
	running = false
	queue.clear()
	if hive_stage == 2:
		_start_swarm()
		return
	_show_result()


func _show_result() -> void:
	mode = "care"
	var lines := [Tr.t("%d日目 おつかれさま！\n") % day]
	var total := 0
	var all_three := true
	var any_three := false
	for b in _animals():
		var avg: float = b.mood_sum / DAY_SECONDS
		var stars := 1
		if avg >= 55:
			stars = 2
		if avg >= 78 and b.friend >= 1:
			stars = 3
		var item := "egg" if b.kind == "chicken" else "milk"
		total += _line(lines, Tr.t("%s の%s") % [Tr.t(b.name), Tr.t(PRODUCT_NAMES[item])], item, stars)
		if avg >= 60 and b.friend < 3:
			b.friend += 1
			lines[-1] += Tr.t("  なかよし UP！")
		if stars == 3:
			any_three = true
		else:
			all_three = false
	if hive_stage == 3 and bees_day < day:
		# はちみつ: 花畑と巣箱の機嫌の平均
		var avg: float = (flower.mood_sum + hive.mood_sum) / (2.0 * DAY_SECONDS)
		var stars := 1
		if avg >= 55:
			stars = 2
		if avg >= 78:
			stars = 3
		total += _line(lines, Tr.t("はちみつ"), "honey", stars)
		if stars != 3:
			all_three = false
	money += total
	lines.append(Tr.t("\n喫茶店へ出荷: %dG") % total)
	if any_three and not hint_given:
		hint_ready = true
	if day == 1:
		lines.append(Tr.t("\nなかよしになると、★3 を出してくれるよ"))
	if day >= LAST_DAY:
		all_three_last = all_three
		lines.append(Tr.t("\n一週間の お手伝い、おつかれさま！"))
		result_button.text = Tr.t("お披露目会へ")
	if day < LAST_DAY:
		result_button.text = Tr.t("つぎの日へ")
	result_label.text = "\n".join(lines)
	_refresh_shop()
	result_panel.visible = true


func _line(lines: Array, label: String, item: String, stars: int) -> int:
	var price: int = PRICE[item][stars]
	lines.append("%s  %s  %dG" % [label, "★".repeat(stars) + "☆".repeat(3 - stars), price])
	return price


func _ending_id() -> String:
	if hive_stage == 3 and all_three_last and bees_day < LAST_DAY:
		return "happy"
	if hive_stage == 3:
		return "good"
	return "normal"


func _ending_text() -> String:
	match _ending_id():
		"happy":
			return "【ハッピーエンド】\n特製はちみつパンケーキで、お披露目会は大にぎわい！"
		"good":
			return "【グッドエンド】\nはちみつパンケーキで、お披露目会はにぎやかに！"
	return "【ノーマルエンド】\nふわふわパンケーキで、お披露目会をひらけたよ"


func _next_day() -> void:
	result_panel.visible = false
	if day >= LAST_DAY:
		var fl := {}
		if _ending_id() == "happy":
			fl["ending_happy"] = 1
		elif _ending_id() == "good":
			fl["ending_good"] = 1
		_play_story("ending", fl, func():
			_show_message("", Tr.t(_ending_text()) + Tr.t("\n\nあそんでくれて、ありがとう！"), Tr.t("はじめから"), func(): get_tree().reload_current_scene()))
		return
	day += 1
	clock = 0.0  # 朝の景色にもどす
	var lines := [Tr.t("%d日目の朝だよ。") % day]
	var event := false
	if day == 2:
		cow.active = true
		event = true
		lines.append(Tr.t("今日から 牛の%sも 頼むよ。うちの看板娘さ。\nほし草と お水と、ブラシ。\n……あの子の おとしものは大きいからね、ほうきの出番が増えるよ。") % Tr.t(COW_NAME))
	if hint_ready and not hint_given:
		hint_given = true
		event = true
		lines.append(Tr.t("……ほう。きのうの卵とミルク、ひさしぶりに見る いい出来だったよ。\nこの子たち、あんたに なついたね。\nそうだ、ららすけ。小屋の横に、荒れた花畑があるだろう。\n昔は花がいっぱいでね、みつばちも来てたんだ。\n花の種は 夕方のお店で買えるよ。……まあ、気が向いたらでいいけどね。"))
	if flower_stage == 1 and day >= bloom_day:
		flower_stage = 2
		event = true
		lines.append(Tr.t("……おやまあ。花畑、ほんとうに咲かせたんだね。"))
	elif flower_stage == 1:
		event = true
		lines.append(Tr.t("花畑に 芽が出たよ。お水を 忘れずにね。"))
	if hive_stage == 3 and bees_day == day - 1:
		event = true
		lines.append(Tr.t("みつばちたち、ちゃんと居ついたよ。\n……花畑にみつばち。何年ぶりだろうね。\n巣箱は ときどき様子を見てやっておくれ（手ぶらでね）。\n花の水やりも 忘れずにね。"))
	if day == LAST_DAY:
		lines.append(Tr.t("今日で最後だね。……さあさあ、しんみりしてる ひまはないよ。\n最後まで 頼んだからね。"))
	elif not event and MORNING.has(day):
		lines.append(Tr.t(MORNING[day]))
	if flower_stage == 2 and hive_stage == 0:
		lines.append(Tr.t("これだけ咲いてりゃ、みつばちが来るかもしれない。\n巣箱を作ってみるかい？ 材料は %dG だよ。\n作ったら、お世話の合間に 組み立てておくれ（手ぶらでタップ）。") % HIVE_COST)
		_show_message("コマ", "\n".join(lines), Tr.t("巣箱を作る（%dG）") % HIVE_COST, _build_hive, Tr.t("今日はやめておく"), _start_day)
		msg_button.disabled = money < HIVE_COST
		return
	_show_message("コマ", "\n".join(lines), Tr.t("お世話をはじめる"), _start_day)


func _build_hive() -> void:
	money -= HIVE_COST
	hive_stage = 1
	hive_progress = 0
	hive.active = true
	_start_day()


# ---------- みつばちの案内（ミニゲーム） ----------

func _start_swarm() -> void:
	mode = "swarm"
	swarm_pos = SWARM_START
	swarm_lost = false
	detour = 0.0
	wild_cool = [0.0, 0.0, 0.0]
	holding = "flowers"
	uses = 0
	player.speed = 170.0
	player.position = SWARM_START + Vector2(90, -60)
	_show_message("コマ", Tr.t("おや、ぶーんって 音がするね……\n迷子のみつばちの群れだよ！\nお花を持って、巣箱まで 案内してやっておくれ。\n急ぐと はぐれちゃうから、ゆっくりね。"), Tr.t("案内する"), func(): msg_panel.visible = false; running = true)


func _update_swarm(delta: float) -> void:
	for i in wild_cool.size():
		wild_cool[i] = maxf(0.0, wild_cool[i] - delta)
	var lead: Vector2 = player.position + Vector2(0, -70)
	var dist := swarm_pos.distance_to(lead)
	if detour > 0:
		detour -= delta
		hud_tip.text = Tr.t("野の花に 寄り道中……ちょっと待とう")
	elif dist < 240:
		swarm_lost = false
		swarm_pos = swarm_pos.move_toward(lead, 120 * delta)
		hud_tip.text = Tr.t("お花を見せながら、ゆっくり 巣箱まで")
		for i in WILD_FLOWERS.size():
			if wild_cool[i] <= 0 and swarm_pos.distance_to(WILD_FLOWERS[i]) < 70:
				detour = 2.5
				wild_cool[i] = 8.0
	else:
		swarm_lost = true
		hud_tip.text = Tr.t("はなれすぎちゃった……群れのそばに もどろう")
	if swarm_pos.distance_to(HIVE_POS + Vector2(0, -20)) < 80:
		running = false
		hive_stage = 3
		bees_day = day
		holding = ""
		hud_tip.text = ""
		player.speed = 420.0
		_show_message("コマ", Tr.t("みつばちたちが 巣箱に 入っていったよ！\nよくやったねぇ。明日から はちみつが とれるよ。"), Tr.t("夕方の出荷へ"), func(): msg_panel.visible = false; _show_result())


# ---------- 毎フレーム ----------

func _process(delta: float) -> void:
	if running and mode == "care":
		clock += delta
		_update_beings(delta)
		_update_poops(delta)
		_update_work(delta)
		if clock >= DAY_SECONDS:
			clock = DAY_SECONDS
			_end_day()
	elif running and mode == "swarm":
		_update_swarm(delta)
	for b in beings:
		if not running:
			b.t += delta
	for f in fx:
		f.t += delta
	fx = fx.filter(func(f): return f.t < 1.0)
	_update_hud()
	world.queue_redraw()
	overlay.queue_redraw()


func _update_beings(delta: float) -> void:
	var showing := _active().filter(func(b): return b.need != "").size()
	for b in _active():
		b.t += delta
		var animal: bool = b.kind == "chicken" or b.kind == "cow"
		if b.need == "":
			b.next -= delta
			if b.next <= 0:
				if showing >= MAX_NEEDS:
					b.next = randf_range(0.8, 1.6)  # 吹き出しが多いときは少し待ってもらう
				else:
					_new_need(b)
					if b.need != "":
						showing += 1
			if animal:
				_wander(b, delta)
		else:
			b.wait += delta
			if b.wait > _grace() and b.need != "build":
				if b.kind == "feeder" or b.kind == "hayrack":
					# 入れ物がからっぽ → 食べる子たちの機嫌が下がる
					for a in _animals():
						if (a.kind == "chicken") == (b.kind == "feeder"):
							a.mood -= WAIT_DROP * 0.6 * delta
				else:
					b.mood -= WAIT_DROP * delta
		if animal:
			var dirt := 0.0
			for p in poops:
				dirt += p.s
			b.mood -= POOP_DROP * dirt * delta
		b.mood = clampf(b.mood, 0, 100)
		b.mood_sum += b.mood * delta


func _new_need(b: Dictionary) -> void:
	if b.kind == "hive":
		if hive_stage == 1:
			b.need = "build"
		elif hive_stage == 3:
			b.need = "check"
		else:
			b.next = 999.0
			return
	else:
		b.need = _pick_need(b.kind)
	b.wait = 0.0


# いいえさ・いいほし草で ほしがりにくく、えさ入れ・ほし草入れがあれば個別には ほしがらない
func _pick_need(kind: String) -> String:
	var list: Array = NEEDS[kind]
	var weights := []
	for n in list:
		var wgt := 1.0
		if kind == "chicken" and n == "feed":
			wgt = 0.0 if owned.has("feeder") else (0.5 if owned.has("good_feed") else 1.0)
		if kind == "cow" and n == "hay":
			wgt = 0.0 if owned.has("hayrack") else (0.5 if owned.has("good_hay") else 1.0)
		weights.append(wgt)
	var total := 0.0
	for x in weights:
		total += x
	var r := randf() * total
	for i in list.size():
		r -= weights[i]
		if r <= 0 and weights[i] > 0:
			return list[i]
	return list[-1]


func _wander(b: Dictionary, delta: float) -> void:
	var speed := 45.0 if b.kind == "chicken" else 22.0
	if b.pos.distance_to(b.target) < 4:
		if randf() < delta * (0.6 if b.kind == "chicken" else 0.25):
			b.target = _free_spot(b)
	else:
		var d: Vector2 = b.target - b.pos
		b.face = signf(d.x) if absf(d.x) > 1 else b.face
		b.pos = b.pos.move_toward(b.target, speed * delta)


func _free_spot(me: Dictionary) -> Vector2:
	# ほかの子と重ならない場所をさがす（吹き出しがかぶらないように）
	var zone: Rect2 = ZONE[me.kind]
	var best := me.pos as Vector2
	var best_gap := -1.0
	for k in 12:
		var p := Vector2(randf_range(zone.position.x, zone.end.x), randf_range(zone.position.y, zone.end.y))
		var gap := 9999.0
		for c in _animals():
			if c != me:
				gap = minf(gap, p.distance_to(c.target))
		if gap > 170:
			return p
		if gap > best_gap:
			best_gap = gap
			best = p
	return best


func _update_poops(delta: float) -> void:
	poop_next -= delta
	var animals := _animals()
	if poop_next <= 0 and poops.size() < 6 and not animals.is_empty():
		var a: Dictionary = animals[randi() % animals.size()]
		var big: bool = a.kind == "cow"
		poops.append({"pos": a.pos + Vector2(-a.face * (60 if big else 40), 30 if not big else 40), "t": 0.0, "s": 1.6 if big else 1.0})
		poop_next = _interval(14.0 if animals.size() <= 3 else 11.0)
	for p in poops:
		p.t += delta


func _update_work(delta: float) -> void:
	if working > 0:
		working -= delta
		if working <= 0:
			_finish_job()
		return
	if queue.is_empty() or player.walking:
		return
	_walk_to_job(queue[0])


const STAND := {"chicken": 70.0, "cow": 115.0, "flower": 140.0, "hive": 80.0, "feeder": 70.0, "hayrack": 70.0}

func _walk_to_job(job: Dictionary) -> void:
	var p: Vector2 = job.ref.pos
	if job.kind == "station":
		player.walk_to(p + Vector2(0, -70))
		return
	var gap: float = STAND.get(job.ref.get("kind", ""), 60.0) if job.kind == "being" else 55.0
	var side := -1.0 if player.position.x < p.x else 1.0
	player.walk_to(p + Vector2(side * gap, 10))


func _on_arrived() -> void:
	if queue.is_empty():
		return
	var job: Dictionary = queue[0]
	var gap: float = STAND.get(job.ref.get("kind", ""), 60.0) if job.kind == "being" else 70.0
	# 歩いている間に相手が動いていたら、もう一度近づく
	if player.position.distance_to(job.ref.pos) > gap + 60:
		_walk_to_job(job)
		return
	working = PICK_TIME if job.kind == "station" else WORK_TIME


func _finish_job() -> void:
	if queue.is_empty():
		return
	var job: Dictionary = queue.pop_front()
	if job.kind == "station":
		var id: String = job.ref.id
		# 同じ置き場をもう一度 → もどす（ほうき・ブラシ）
		holding = "" if id == holding else id
		uses = _capacity(holding)
		fx.append({"pos": player.position + Vector2(0, -110), "t": 0.0, "kind": "pick"})
	elif job.kind == "being":
		var b: Dictionary = job.ref
		if b.need == "":
			return
		var top: Vector2 = b.pos + Vector2(0, _bubble_y(b))
		if holding != WANT[b.need]:
			fx.append({"pos": top, "t": 0.0, "kind": "no"})
			return
		if b.need == "build":
			hive_progress += 1
			fx.append({"pos": top, "t": 0.0, "kind": "pick"})
			b.need = ""
			if hive_progress >= HIVE_STEPS:
				hive_stage = 2
				b.next = 999.0
			else:
				b.next = randf_range(2.0, 4.0)
			return
		b.mood = minf(100, b.mood + CARE_UP + (QUICK_BONUS if b.wait <= _grace() else 0.0))
		fx.append({"pos": top, "t": 0.0, "kind": b.need})
		b.need = ""
		b.next = _interval(NEED_BASE[b.kind])
		if holding in ["feed", "hay", "water"]:
			uses -= 1
			if uses <= 0:
				holding = ""
	else:
		if holding != "broom":
			fx.append({"pos": job.ref.pos + Vector2(0, -30), "t": 0.0, "kind": "no"})
			return
		poops.erase(job.ref)
		fx.append({"pos": job.ref.pos + Vector2(0, -30), "t": 0.0, "kind": "clean"})


# ---------- 入力 ----------

func _unhandled_input(event: InputEvent) -> void:
	if not running:
		return
	var pos := Vector2.ZERO
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
	elif event is InputEventScreenTouch and event.pressed:
		pos = event.position
	else:
		return
	pos = get_global_transform_with_canvas().affine_inverse() * pos
	if mode == "swarm":
		player.walk_to(pos)
		return
	var job := _pick(pos)
	if job.is_empty():
		if YARD.has_point(pos):
			queue.clear()
			player.walk_to(pos)
		return
	for q in queue:
		if q.ref == job.ref:
			return
	if queue.size() < QUEUE_MAX:
		queue.append(job)


const HIT := {"chicken": [Vector2(0, -16), 85.0], "cow": [Vector2(0, -30), 110.0], "flower": [Vector2(0, -10), 120.0], "hive": [Vector2(0, -30), 85.0], "feeder": [Vector2(0, -10), 70.0], "hayrack": [Vector2(0, -20), 70.0]}

func _pick(pos: Vector2) -> Dictionary:
	var best := {}
	var best_d := 9999.0
	for b in _active():
		if b.need == "":
			continue
		var h: Array = HIT[b.kind]
		var d: float = pos.distance_to(b.pos + h[0])
		if d < h[1] and d < best_d:
			best_d = d
			best = {"kind": "being", "ref": b}
	for p in poops:
		var d: float = pos.distance_to(p.pos)
		if d < 50.0 and d < best_d:
			best_d = d
			best = {"kind": "poop", "ref": p}
	for id in stations:
		if not _station_open(id):
			continue
		var d: float = pos.distance_to(stations[id].pos)
		if d < 70.0 and d < best_d:
			best_d = d
			best = {"kind": "station", "ref": stations[id]}
	return best


func _station_open(id: String) -> bool:
	return cow.active if (id == "hay" or id == "brush") else true


# ---------- 描画 ----------

func _day_t() -> float:
	return clamp(clock / DAY_SECONDS, 0.0, 1.0)


func _ramp(tt: float, keys: Array) -> Color:
	for i in keys.size() - 1:
		if tt <= keys[i + 1][0]:
			var k: float = (tt - keys[i][0]) / (keys[i + 1][0] - keys[i][0])
			return (keys[i][1] as Color).lerp(keys[i + 1][1], k)
	return keys[-1][1]


func _draw_world() -> void:
	var w := world
	var tt := _day_t()
	# 0 = 夜明け, 0.5 = お昼, 1 = 日の入り
	tint.color = _ramp(tt, [[0.0, Color(0.72, 0.72, 0.86)], [0.2, Color(1, 0.97, 0.95)], [0.75, Color(1, 1, 1)], [0.92, Color(1, 0.86, 0.72)], [1.0, Color(0.85, 0.72, 0.78)]])
	w.draw_rect(Rect2(0, 0, 720, 1280), _ramp(tt, [[0.0, Color(0.55, 0.55, 0.78)], [0.15, Color(0.95, 0.78, 0.7)], [0.3, Color(0.62, 0.82, 0.95)], [0.7, Color(0.62, 0.82, 0.95)], [0.88, Color(0.98, 0.7, 0.45)], [1.0, Color(0.6, 0.42, 0.6)]]))
	# お日さま: 左の丘からのぼって、右の丘へしずむ（タイマーがわり）
	var sx := lerpf(40, 680, tt)
	var sy := 235 - sin(PI * tt) * 140
	var e := absf(tt - 0.5) * 2
	var sun_col := Color(1, 0.92, 0.45).lerp(Color(1, 0.55, 0.3), e * e)
	w.draw_circle(Vector2(sx, sy), 54, Color(sun_col, 0.25))
	w.draw_circle(Vector2(sx, sy), 40, Color(sun_col, 0.45))
	w.draw_circle(Vector2(sx, sy), 30, sun_col)
	w.draw_rect(Rect2(0, 250, 720, 1030), Color(0.62, 0.8, 0.45))       # 草地
	w.draw_circle(Vector2(120, 300), 125, Color(0.55, 0.75, 0.42))
	w.draw_circle(Vector2(600, 320), 150, Color(0.52, 0.72, 0.4))
	_barn(w, Vector2(560, 300))
	# 柵の中（少し土っぽく）
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.82, 0.75, 0.55)
	sb.set_corner_radius_all(30)
	w.draw_style_box(sb, YARD)
	var wood := Color(0.6, 0.42, 0.25)
	for x in range(int(YARD.position.x), int(YARD.end.x) + 1, 64):
		w.draw_rect(Rect2(x - 6, YARD.position.y - 40, 12, 46), wood)
		w.draw_rect(Rect2(x - 6, YARD.position.y - 40, 12, 46), INK, false, 2)
	w.draw_rect(Rect2(YARD.position.x, YARD.position.y - 28, YARD.size.x, 8), wood)
	# 牛の囲い（牛が来てから）
	if cow.active:
		var pen: Rect2 = ZONE.cow.grow(40)
		w.draw_rect(pen, Color(0.75, 0.68, 0.48))
		w.draw_rect(pen, wood, false, 6)
	_coop(w, Vector2(110, 420))
	if feeder.active:
		_container(w, FEEDER_POS, feeder, Color(0.95, 0.8, 0.35))
	if hayrack.active:
		_container(w, HAYRACK_POS, hayrack, Color(0.9, 0.78, 0.4))
	_flowerbed(w)
	_hive(w)
	if mode == "swarm":
		for p in WILD_FLOWERS:
			_wild_flower(w, p)
	# 道具の置き場
	_station_feed(w, STATIONS.feed)
	_station_water(w, STATIONS.water)
	_station_broom(w, STATIONS.broom, holding != "broom")
	if cow.active:
		_station_hay(w, STATIONS.hay)
		_station_brush(w, STATIONS.brush, holding != "brush")
	for p in poops:
		_poop(w, p.pos, p.s)
	# 動物（奥から順に）
	var order := _animals()
	order.sort_custom(func(a, b): return a.pos.y < b.pos.y)
	for b in order:
		if b.kind == "chicken":
			_chicken(w, b)
		else:
			_cow(w, b)
		_mood_bar(w, b, b.pos + Vector2(0, 34 * CS - 6) if b.kind == "chicken" else b.pos + Vector2(0, 62))


func _barn(w: Node2D, p: Vector2) -> void:
	w.draw_colored_polygon(PackedVector2Array([p + Vector2(-70, -40), p + Vector2(0, -90), p + Vector2(70, -40)]), Color(0.72, 0.28, 0.24))
	w.draw_rect(Rect2(p + Vector2(-60, -40), Vector2(120, 80)), Color(0.82, 0.36, 0.3))
	w.draw_rect(Rect2(p + Vector2(-18, -4), Vector2(36, 44)), Color(0.95, 0.9, 0.8))
	w.draw_rect(Rect2(p + Vector2(-60, -40), Vector2(120, 80)), INK, false, 3)


func _coop(w: Node2D, p: Vector2) -> void:
	w.draw_colored_polygon(PackedVector2Array([p + Vector2(-60, -30), p + Vector2(0, -75), p + Vector2(60, -30)]), Color(0.55, 0.36, 0.22))
	w.draw_rect(Rect2(p + Vector2(-50, -30), Vector2(100, 70)), Color(0.93, 0.85, 0.65))
	w.draw_rect(Rect2(p + Vector2(-14, 6), Vector2(28, 34)), Color(0.45, 0.3, 0.2))
	w.draw_rect(Rect2(p + Vector2(-50, -30), Vector2(100, 70)), INK, false, 3)


func _flowerbed(w: Node2D) -> void:
	var r := Rect2(FLOWER_POS + Vector2(-120, -30), Vector2(240, 66))
	w.draw_rect(r, Color(0.55, 0.4, 0.28))
	w.draw_rect(r, INK, false, 3)
	var wilt: bool = flower.active and flower.mood < 40
	for i in 8:
		var p := r.position + Vector2(18 + i * 29, 44 + (i % 2) * 8)
		match flower_stage:
			0:  # 荒れた草
				w.draw_line(p, p + Vector2(-6, -16), Color(0.5, 0.55, 0.3), 3)
				w.draw_line(p, p + Vector2(5, -14), Color(0.55, 0.5, 0.3), 3)
			1:  # 芽
				w.draw_line(p, p + Vector2(0, -12), Color(0.35, 0.7, 0.3), 3)
				w.draw_circle(p + Vector2(-5, -13), 5, Color(0.45, 0.8, 0.35))
				w.draw_circle(p + Vector2(5, -13), 5, Color(0.45, 0.8, 0.35))
			2:  # 花
				var cols := [Color(1, 0.6, 0.7), Color(1, 0.85, 0.35), Color(0.75, 0.6, 1), Color(1, 1, 1)]
				var top := p + Vector2(0, -26 if not wilt else -16)
				w.draw_line(p, top, Color(0.35, 0.65, 0.3), 3)
				for k in 5:
					w.draw_circle(top + Vector2.from_angle(TAU * k / 5.0) * 7, 6, cols[i % cols.size()])
				w.draw_circle(top, 4, Color(0.95, 0.7, 0.2))
	if flower_stage == 0:
		w.draw_string(FONT, r.position + Vector2(0, -8), Tr.t("荒れた花畑"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 20, INK)
	if flower.active:
		_mood_bar(w, flower, FLOWER_POS + Vector2(0, 52))


func _hive(w: Node2D) -> void:
	if hive_stage == 0:
		return
	var p := HIVE_POS
	w.draw_rect(Rect2(p + Vector2(-8, 0), Vector2(16, 40)), Color(0.5, 0.35, 0.22))  # 台
	var steps := hive_progress if hive_stage == 1 else HIVE_STEPS
	for i in steps:  # 下から積み上げる箱
		var r := Rect2(p + Vector2(-34, -14 - i * 18), Vector2(68, 18))
		w.draw_rect(r, Color(0.92, 0.78, 0.5))
		w.draw_rect(r, INK, false, 2)
	if hive_stage >= 2:
		w.draw_colored_polygon(PackedVector2Array([p + Vector2(-42, -14 - HIVE_STEPS * 18), p + Vector2(0, -40 - HIVE_STEPS * 18), p + Vector2(42, -14 - HIVE_STEPS * 18)]), Color(0.6, 0.42, 0.25))
		w.draw_rect(Rect2(p + Vector2(-8, -10), Vector2(16, 6)), INK)
	if hive_stage == 1:
		w.draw_string(FONT, p + Vector2(-60, 62), Tr.t("組み立て %d/%d") % [hive_progress, HIVE_STEPS], HORIZONTAL_ALIGNMENT_CENTER, 120, 18, INK)
	if hive_stage == 3:
		for k in 6:  # 飛びまわるみつばち
			var a: float = hive.t * 2.0 + k * TAU / 6.0
			_bee(w, p + Vector2(cos(a) * 50, -40 + sin(a * 1.3) * 26))
		_mood_bar(w, hive, p + Vector2(0, 52))


func _bee(w: Node2D, p: Vector2) -> void:
	w.draw_circle(p, 5, Color(1, 0.82, 0.2))
	w.draw_line(p + Vector2(-2, -4), p + Vector2(-2, 4), INK, 1.5)
	w.draw_line(p + Vector2(2, -4), p + Vector2(2, 4), INK, 1.5)
	w.draw_circle(p + Vector2(-3, -6), 3, Color(1, 1, 1, 0.8))
	w.draw_circle(p + Vector2(3, -6), 3, Color(1, 1, 1, 0.8))


func _wild_flower(w: Node2D, p: Vector2) -> void:
	for k in 3:
		var q := p + Vector2(-16 + k * 16, (k % 2) * 6)
		w.draw_line(q, q + Vector2(0, -18), Color(0.35, 0.65, 0.3), 2)
		for m in 5:
			w.draw_circle(q + Vector2(0, -18) + Vector2.from_angle(TAU * m / 5.0) * 5, 4, Color(1, 0.95, 0.6))


func _chicken(w: Node2D, c: Dictionary) -> void:
	var f: float = c.face
	var hop := -absf(sin(c.t * 9)) * 3 if c.need == "" and c.pos.distance_to(c.target) > 4 else 0.0
	# 見た目は ごほうびの絵に合わせる: こっこ＝白・大きめ・とさか大／ぴよこ＝白・小さめ・とさか小／けっこー＝茶色
	var look: Array = HEN_LOOK.get(c.name, [1.0, Color(1, 0.99, 0.96), 5.0])
	var sz: float = look[0]
	var body: Color = look[1]
	var comb: float = look[2]
	w.draw_set_transform(c.pos, 0, Vector2(CS, CS) * sz)
	var p := Vector2(0, hop)
	_ellipse(w, Vector2(0, 26), Vector2(26, 8), Color(0, 0, 0, 0.15))
	for k in [-8, 8]:
		w.draw_line(Vector2(k, 14), Vector2(k, 26), Color(0.9, 0.6, 0.2), 3)
	var tail := PackedVector2Array([p + Vector2(-f * 22, -4), p + Vector2(-f * 40, -22), p + Vector2(-f * 30, 6)])
	w.draw_colored_polygon(tail, body.lightened(0.15))
	w.draw_polyline(tail, INK, 1.5)
	_ellipse(w, p, Vector2(28, 23), INK)
	_ellipse(w, p, Vector2(26, 21), body)
	w.draw_arc(p + Vector2(-f * 4, 2), 12, 0.2, PI - 0.2, 10, body.darkened(0.15), 3)
	var h := p + Vector2(f * 18, -20)
	w.draw_circle(h, 15, INK)
	w.draw_circle(h, 13.5, body)
	for k in 3:
		w.draw_circle(h + Vector2(-4 + k * 5, -12 - comb * 0.4 + absf(k - 1) * 2), comb, Color(0.9, 0.25, 0.25))
	w.draw_colored_polygon(PackedVector2Array([h + Vector2(f * 11, -3), h + Vector2(f * 22, 1), h + Vector2(f * 11, 5)]), Color(0.98, 0.7, 0.2))
	w.draw_circle(h + Vector2(f * 5, -3), 2.6, INK)
	w.draw_circle(h + Vector2(f * 8, 9), 3.5, Color(0.95, 0.35, 0.35))
	w.draw_set_transform(Vector2.ZERO)
	w.draw_string(FONT, c.pos + Vector2(-50, 34 * CS + 24), Tr.t(c.name), HORIZONTAL_ALIGNMENT_CENTER, 100, 20, INK)


func _cow(w: Node2D, c: Dictionary) -> void:
	var f: float = c.face
	var p: Vector2 = c.pos
	# ごほうびの絵に合わせて、やさしい茶色（ジャージー牛ふう）＋首にベル
	var white := Color(0.8, 0.58, 0.4)
	var spot := Color(0.62, 0.42, 0.28)
	_ellipse(w, p + Vector2(0, 48), Vector2(62, 12), Color(0, 0, 0, 0.15))
	for k in [-38, -18, 18, 38]:  # 足
		w.draw_rect(Rect2(p + Vector2(k - 7, 12), Vector2(14, 36)), INK)
		w.draw_rect(Rect2(p + Vector2(k - 5, 12), Vector2(10, 33)), white)
	_ellipse(w, p, Vector2(62, 38), INK)          # からだ
	_ellipse(w, p, Vector2(59, 35), white)
	w.draw_line(p + Vector2(-f * 60, -6), p + Vector2(-f * 72, 16), INK, 3)  # しっぽ
	var h := p + Vector2(f * 62, -28)               # 頭
	_ellipse(w, h, Vector2(28, 26), INK)
	_ellipse(w, h, Vector2(26, 24), white)
	_ellipse(w, h + Vector2(f * 8, 12), Vector2(18, 12), Color(0.95, 0.87, 0.76))  # 鼻（ジャージー牛の白っぽい口もと）
	w.draw_circle(h + Vector2(f * 3, 12), 2.5, INK)
	w.draw_circle(h + Vector2(f * 13, 12), 2.5, INK)
	w.draw_circle(h + Vector2(f * 2, -6), 4, INK)   # 目
	w.draw_circle(h + Vector2(f * 16, -6), 4, INK)
	for k in [-1, 1]:  # つの・耳
		w.draw_line(h + Vector2(k * 10, -22), h + Vector2(k * 16, -34), Color(0.95, 0.88, 0.7), 5)
		_ellipse(w, h + Vector2(k * 28, -12), Vector2(10, 6), spot)
	# ベル
	var bell := h + Vector2(-f * 14, 26)
	w.draw_line(h + Vector2(-f * 26, 14), h + Vector2(f * 2, 22), Color(0.45, 0.3, 0.2), 4)
	w.draw_circle(bell, 7, INK)
	w.draw_circle(bell, 5.5, Color(0.95, 0.78, 0.3))
	w.draw_string(FONT, p + Vector2(-50, 92), Tr.t(c.name), HORIZONTAL_ALIGNMENT_CENTER, 100, 20, INK)


func _mood_bar(w: Node2D, b: Dictionary, at: Vector2) -> void:
	var bar := Rect2(at + Vector2(-30, 0), Vector2(60, 8))
	w.draw_rect(bar, Color(1, 1, 1, 0.7))
	var col := Color(0.95, 0.45, 0.5) if b.mood < 40 else (Color(0.98, 0.78, 0.3) if b.mood < 70 else Color(0.45, 0.8, 0.45))
	w.draw_rect(Rect2(bar.position, Vector2(bar.size.x * b.mood / 100.0, bar.size.y)), col)
	w.draw_rect(bar, INK, false, 1.5)


func _poop(w: Node2D, p: Vector2, s: float) -> void:
	for k in 3:
		var r := (11 - k * 3) * s
		w.draw_circle(p + Vector2(0, -k * 7 * s), r + 1.5, INK)
		w.draw_circle(p + Vector2(0, -k * 7 * s), r, Color(0.55, 0.4, 0.25))


func _bubble_y(b: Dictionary) -> float:
	match b.kind:
		"chicken":
			return -50 * CS - 40
		"cow":
			return -110.0
		"flower":
			return -80.0
		"hive":
			return -150.0
		"feeder", "hayrack":
			return -80.0
	return -80.0


func _draw_overlay() -> void:
	var o := overlay
	# 予約の番号
	for i in queue.size():
		var p: Vector2 = queue[i].ref.pos + Vector2(44, -6)
		o.draw_circle(p, 13, INK)
		o.draw_circle(p, 11, Color(1, 1, 1))
		o.draw_string(FONT, p + Vector2(-5, 6), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)
	# 吹き出し
	for b in _active():
		if b.need == "":
			continue
		var c: Vector2 = b.pos + Vector2(0, _bubble_y(b))
		var urgent: bool = b.wait > _grace() and b.need != "build"
		c.x += sin(b.t * 20) * 2 if urgent else 0.0
		var bg := Color(1, 0.93, 0.93) if urgent else Color(1, 1, 1)
		o.draw_circle(c, 26, INK)
		o.draw_circle(c, 24, bg)
		o.draw_colored_polygon(PackedVector2Array([c + Vector2(-8, 20), c + Vector2(8, 20), c + Vector2(0, 34)]), INK)
		o.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, 19), c + Vector2(6, 19), c + Vector2(0, 30)]), bg)
		_icon(o, b.need, c, 1.0)
	# みつばちの群れ
	if mode == "swarm":
		for k in 12:
			var a: float = Time.get_ticks_msec() / 300.0 + k * 2.1
			_bee(o, swarm_pos + Vector2(cos(a) * (18 + k * 2), sin(a * 1.7) * (12 + k)))
		if swarm_lost:
			o.draw_string(FONT, swarm_pos + Vector2(-10, -50), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, INK)
		o.draw_arc(HIVE_POS + Vector2(0, -20), 80, 0, TAU, 32, Color(1, 0.9, 0.4, 0.6), 4)
	# 手に持っている道具
	if holding != "":
		var hp: Vector2 = player.position + Vector2(40, -20)
		o.draw_circle(hp, 22, Color(1, 1, 1, 0.85))
		o.draw_arc(hp, 22, 0, TAU, 24, INK, 2)
		_icon(o, holding, hp, 0.9)
	# ハート・まちがい など
	for f in fx:
		var a: float = 1.0 - f.t
		var p: Vector2 = f.pos + Vector2(0, -f.t * 50)
		if f.kind == "no":
			o.draw_line(p + Vector2(-12, -12), p + Vector2(12, 12), Color(0.85, 0.2, 0.2, a), 5)
			o.draw_line(p + Vector2(12, -12), p + Vector2(-12, 12), Color(0.85, 0.2, 0.2, a), 5)
		elif f.kind == "pick":
			o.draw_circle(p, 8 * (1 + f.t), Color(1, 0.95, 0.5, a * 0.8))
		else:
			_heart(o, p, 12, Color(1, 0.45, 0.55, a))
	if working > 0:
		o.draw_arc(player.position + Vector2(0, -70), 14, -PI / 2, -PI / 2 + TAU * (1 - working / WORK_TIME), 20, Color(1, 1, 1), 4)


func _icon(o: Node2D, kind: String, p: Vector2, s: float) -> void:
	match kind:
		"feed":  # えさのお皿
			o.draw_rect(Rect2(p + Vector2(-14, 0) * s, Vector2(28, 8) * s), Color(0.65, 0.45, 0.3))
			for k in 6:
				o.draw_circle(p + Vector2(-10 + k * 4, -3 - (k % 2) * 3) * s, 2.6 * s, Color(0.95, 0.8, 0.35))
		"hay":  # ほし草のたば
			for k in 7:
				o.draw_line(p + Vector2(-12 + k * 4, 12) * s, p + Vector2(-8 + k * 3, -12) * s, Color(0.9, 0.78, 0.35), 3 * s)
			o.draw_line(p + Vector2(-12, 2) * s, p + Vector2(12, 2) * s, Color(0.6, 0.42, 0.25), 3 * s)
		"water":  # しずく
			o.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -15) * s, p + Vector2(-9, 2) * s, p + Vector2(9, 2) * s]), Color(0.35, 0.65, 0.95))
			o.draw_circle(p + Vector2(0, 3) * s, 9 * s, Color(0.35, 0.65, 0.95))
		"pet":  # ハート
			_heart(o, p, 12 * s, Color(1, 0.45, 0.55))
		"brush":  # ブラシ
			o.draw_rect(Rect2(p + Vector2(-14, -8) * s, Vector2(28, 10) * s), Color(0.6, 0.42, 0.25))
			for k in 6:
				o.draw_line(p + Vector2(-12 + k * 5, 2) * s, p + Vector2(-12 + k * 5, 12) * s, INK, 2 * s)
		"broom":
			_broom_icon(o, p, 0.8 * s)
		"build":  # かなづち
			o.draw_line(p + Vector2(-8, 12) * s, p + Vector2(6, -4) * s, Color(0.6, 0.42, 0.25), 4 * s)
			o.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -14) * s, p + Vector2(14, -2) * s, p + Vector2(10, 2) * s, p + Vector2(-4, -10) * s]), Color(0.5, 0.5, 0.55))
		"check":  # 虫めがね
			o.draw_arc(p + Vector2(-3, -3) * s, 9 * s, 0, TAU, 20, INK, 3 * s)
			o.draw_line(p + Vector2(4, 4) * s, p + Vector2(12, 12) * s, INK, 4 * s)
		"flowers":  # 花たば
			for k in 3:
				var q := p + Vector2(-8 + k * 8, -6 + (k % 2) * 4) * s
				o.draw_line(q, p + Vector2(0, 12) * s, Color(0.35, 0.65, 0.3), 2)
				for m in 5:
					o.draw_circle(q + Vector2.from_angle(TAU * m / 5.0) * 4 * s, 3.5 * s, [Color(1, 0.6, 0.7), Color(1, 0.85, 0.35), Color(0.75, 0.6, 1)][k])


func _heart(o: Node2D, p: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 40:
		var t := TAU * i / 40.0
		var x := 16 * pow(sin(t), 3)
		var y := 13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t)
		pts.append(p + Vector2(x, -y) * r / 17.0)
	o.draw_colored_polygon(pts, col)


func _ellipse(w: Node2D, c: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	w.draw_colored_polygon(pts, col)


func _station_feed(w: Node2D, p: Vector2) -> void:
	w.draw_rect(Rect2(p + Vector2(-40, -30), Vector2(80, 50)), Color(0.66, 0.46, 0.28))
	w.draw_rect(Rect2(p + Vector2(-40, -30), Vector2(80, 50)), INK, false, 3)
	for k in 8:
		w.draw_circle(p + Vector2(-30 + k * 8.5, -30 - (k % 2) * 4), 5, Color(0.95, 0.8, 0.35))
	w.draw_string(FONT, p + Vector2(-46, 50), Tr.t("えさ箱"), HORIZONTAL_ALIGNMENT_CENTER, 92, 20, INK)


func _station_hay(w: Node2D, p: Vector2) -> void:
	_ellipse(w, p + Vector2(0, -8), Vector2(46, 30), INK)
	_ellipse(w, p + Vector2(0, -8), Vector2(43, 27), Color(0.92, 0.8, 0.4))
	for k in 6:
		w.draw_line(p + Vector2(-30 + k * 12, 14), p + Vector2(-24 + k * 10, -30), Color(0.8, 0.66, 0.3), 2)
	w.draw_string(FONT, p + Vector2(-46, 50), Tr.t("ほし草"), HORIZONTAL_ALIGNMENT_CENTER, 92, 20, INK)


func _station_water(w: Node2D, p: Vector2) -> void:
	_ellipse(w, p + Vector2(0, -6), Vector2(52, 26), INK)
	_ellipse(w, p + Vector2(0, -6), Vector2(49, 23), Color(0.55, 0.55, 0.6))
	_ellipse(w, p + Vector2(0, -10), Vector2(40, 15), Color(0.45, 0.72, 0.95))
	w.draw_string(FONT, p + Vector2(-46, 48), Tr.t("水おけ"), HORIZONTAL_ALIGNMENT_CENTER, 92, 20, INK)


func _station_brush(w: Node2D, p: Vector2, here: bool) -> void:
	w.draw_rect(Rect2(p + Vector2(-36, -10), Vector2(72, 24)), Color(0.6, 0.42, 0.25))
	w.draw_rect(Rect2(p + Vector2(-36, -10), Vector2(72, 24)), INK, false, 2)
	if here:
		_icon(w, "brush", p + Vector2(0, -30), 1.5)
	w.draw_string(FONT, p + Vector2(-46, 50), Tr.t("ブラシ"), HORIZONTAL_ALIGNMENT_CENTER, 92, 20, INK)


func _station_broom(w: Node2D, p: Vector2, here: bool) -> void:
	w.draw_rect(Rect2(p + Vector2(-36, -10), Vector2(72, 24)), Color(0.6, 0.42, 0.25))
	w.draw_rect(Rect2(p + Vector2(-36, -10), Vector2(72, 24)), INK, false, 2)
	if here:
		_broom_icon(w, p + Vector2(0, -40), 1.6)
	w.draw_string(FONT, p + Vector2(-46, 50), Tr.t("ほうき"), HORIZONTAL_ALIGNMENT_CENTER, 92, 20, INK)


func _broom_icon(o: Node2D, p: Vector2, s: float) -> void:
	o.draw_line(p + Vector2(8, -18) * s, p + Vector2(-2, 6) * s, Color(0.6, 0.42, 0.25), 4 * s)
	var head := PackedVector2Array([p + Vector2(-8, 2) * s, p + Vector2(6, 8) * s, p + Vector2(0, 20) * s, p + Vector2(-16, 16) * s])
	o.draw_colored_polygon(head, Color(0.95, 0.82, 0.45))
	head.append(head[0])
	o.draw_polyline(head, INK, 1.5)


# ---------- 画面の文字 ----------

func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var bar := ColorRect.new()
	bar.color = Color(1, 1, 1, 0.75)
	bar.size = Vector2(720, 70)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(bar)
	hud_day = _label(ui, Vector2(20, 14), 30)
	hud_hand = _label(ui, Vector2(290, 14), 30)
	hud_money = _label(ui, Vector2(580, 14), 30)
	hud_tip = _label(ui, Vector2(20, 80), 28)
	msg_panel = _panel(ui, Rect2(30, 760, 660, 480))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	msg_panel.add_child(box)
	msg_label = Label.new()
	msg_label.add_theme_font_size_override("font_size", 26)
	msg_label.add_theme_color_override("font_color", Color(0.25, 0.18, 0.12))
	msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(msg_label)
	msg_button = _button(box, 30)
	msg_button2 = _button(box, 26)
	result_panel = _panel(ui, Rect2(40, 200, 640, 900))
	var box2 := VBoxContainer.new()
	box2.add_theme_constant_override("separation", 14)
	result_panel.add_child(box2)
	result_label = Label.new()
	result_label.add_theme_font_size_override("font_size", 26)
	result_label.add_theme_color_override("font_color", Color(0.25, 0.18, 0.12))
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box2.add_child(result_label)
	shop_box = VBoxContainer.new()
	shop_box.add_theme_constant_override("separation", 8)
	box2.add_child(shop_box)
	result_button = _button(box2, 30)
	result_button.text = "つぎの日へ"
	result_button.pressed.connect(_next_day)
	result_panel.visible = false


func _button(parent: Node, size: int) -> Button:
	var b := Button.new()
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size = Vector2(0, 64)
	parent.add_child(b)
	return b


func _label(parent: Node, pos: Vector2, size: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(0.25, 0.18, 0.12))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _panel(parent: Node, r: Rect2) -> PanelContainer:
	var p := PanelContainer.new()
	p.position = r.position
	p.size = r.size
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 0.98, 0.93, 1.0)
	sb.set_corner_radius_all(24)
	sb.border_color = Color(0.45, 0.32, 0.2)
	sb.set_border_width_all(4)
	sb.set_content_margin_all(24)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p


var _cb1: Callable
var _cb2: Callable

func _show_message(who: String, text: String, button: String, cb: Callable, button2 := "", cb2 := Callable()) -> void:
	msg_label.text = "%s\n%s" % [Tr.t(who), text]
	msg_button.text = button
	msg_button.disabled = false
	if _cb1.is_valid() and msg_button.pressed.is_connected(_cb1):
		msg_button.pressed.disconnect(_cb1)
	if _cb2.is_valid() and msg_button2.pressed.is_connected(_cb2):
		msg_button2.pressed.disconnect(_cb2)
	_cb1 = cb
	msg_button.pressed.connect(cb)
	msg_button2.visible = button2 != ""
	if button2 != "":
		msg_button2.text = button2
		_cb2 = cb2
		msg_button2.pressed.connect(cb2)
	msg_panel.visible = true
	_place_msg.call_deferred()


# メッセージ枠: 下の位置をそろえて、文章が長いときは上へのばす（画面からはみ出さないように）
func _place_msg() -> void:
	msg_panel.size = Vector2(660, 0)
	msg_panel.reset_size()
	var h: float = msg_panel.get_combined_minimum_size().y
	msg_panel.size = Vector2(660, h)
	msg_panel.position = Vector2(30, minf(760.0, 1240.0 - h))


func _update_hud() -> void:
	var minutes := int(clock / DAY_SECONDS * (END_HOUR - START_HOUR) * 60)
	var hh := START_HOUR + minutes / 60
	var mm := (minutes % 60) / 10 * 10
	hud_day.text = Tr.t("%d日目  %d:%02d") % [day, hh, mm]
	hud_money.text = "%dG" % money
	hud_hand.text = Tr.t("手: %s") % Tr.t(ITEM_NAMES[holding]) + ("×%d" % uses if uses > 1 else "")
	if mode != "swarm":
		hud_tip.text = ""


func _capacity(item: String) -> int:
	if item == "feed":
		return 3 if owned.has("feed_bag") else 1
	if item == "hay":
		return 1
	if item == "water":
		return 3 if owned.has("bucket") else 1
	return 0


func _shop_open(id: String) -> bool:
	if id == "seeds":
		return hint_given and flower_stage == 0
	if id == "good_hay" or id == "hayrack":
		return cow.active
	return true


func _refresh_shop() -> void:
	for ch in shop_box.get_children():
		ch.queue_free()
	if day >= LAST_DAY:
		return
	var head := Label.new()
	head.text = Tr.t("お買い物（所持金 %dG）") % money
	head.add_theme_font_size_override("font_size", 24)
	head.add_theme_color_override("font_color", Color(0.25, 0.18, 0.12))
	shop_box.add_child(head)
	# 買ったものはボタンにせず 1行にまとめる（長い文字で枠が広がらないように）
	var have := []
	for id in SHOP:
		if owned.has(id):
			have.append(Tr.t(SHOP[id].name))
	if not have.is_empty():
		var lb := Label.new()
		lb.text = Tr.t("持ってる道具: ") + Tr.t("・").join(have)
		lb.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		lb.custom_minimum_size = Vector2(560, 0)
		lb.add_theme_font_size_override("font_size", 20)
		lb.add_theme_color_override("font_color", Color(0.45, 0.36, 0.28))
		shop_box.add_child(lb)
	for id in SHOP:
		if not _shop_open(id) or owned.has(id):
			continue
		var it: Dictionary = SHOP[id]
		var b := Button.new()
		b.add_theme_font_size_override("font_size", 20)
		b.custom_minimum_size = Vector2(560, 54)
		b.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		b.text = Tr.t("%s  %dG\n%s") % [Tr.t(it.name), it.price, Tr.t(it.desc)]
		b.disabled = money < it.price
		b.pressed.connect(_buy.bind(id))
		shop_box.add_child(b)


func _buy(id: String) -> void:
	var it: Dictionary = SHOP[id]
	if owned.has(id) or money < it.price:
		return
	money -= it.price
	owned[id] = true
	if id == "seeds":
		flower_stage = 1
		flower.active = true
		bloom_day = day + 2
	if id == "feeder":
		feeder.active = true
		for c in _animals():  # もう出ている『ごはん』の吹き出しは えさ入れへ
			if c.need == "feed":
				c.need = ""
	if id == "hayrack":
		hayrack.active = true
		if cow.need == "hay":
			cow.need = ""
	_refresh_shop()



func _container(w: Node2D, p: Vector2, b: Dictionary, fill: Color) -> void:
	# えさ入れ・ほし草入れ。からっぽ（吹き出しが出ている）ときは中身なし
	var r := Rect2(p + Vector2(-44, -20), Vector2(88, 34))
	w.draw_rect(r, Color(0.6, 0.42, 0.25))
	w.draw_rect(r, INK, false, 3)
	if b.need == "":
		for k in 7:
			w.draw_circle(p + Vector2(-33 + k * 11, -20 - (k % 2) * 4), 6, fill)
	w.draw_string(FONT, p + Vector2(-60, 36), Tr.t(b.name), HORIZONTAL_ALIGNMENT_CENTER, 120, 18, INK)


# 花畑を植えたら（みつばちルート）待ってくれる時間を少し長く
func _grace() -> float:
	return GRACE_BEES if flower_stage >= 1 else GRACE
