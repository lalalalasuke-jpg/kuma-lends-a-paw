extends Node2D

# くま紳士の牧場（仮）— 1日目の試作。
# にわとりの頭に「してほしいこと」の吹き出しが出る。
# 道具をとってからお世話する: ごはん＝えさ箱、お水＝水おけ でとってから にわとりへ（1回で使い切り）、
# なでる＝手ぶらで、おとしもの＝ほうきを持ってタップ（ほうきは置き場をもう一度タップでもどす）。
# タップは予約になって順番に歩いていく。時計が 6:00 → 18:00 まで進んだら、その日の機嫌で卵の品質（★1〜3）が決まって出荷。
# 日が進むと吹き出しが出る間かくが少しずつ短くなる。

const DAY_SECONDS := 150.0          # 1日の長さ（6:00〜18:00）
const START_HOUR := 6
const END_HOUR := 18
const YARD := Rect2(40, 330, 640, 700)   # にわとりが歩く柵の中
const NEEDS := ["feed", "water", "pet"]
const NEED_NAMES := {"feed": "ごはん", "water": "お水", "pet": "なでる", "clean": "お掃除"}
const GRACE := 4.0                  # 吹き出しが出てから機嫌が下がり始めるまで
const WAIT_DROP := 2.2              # 待たせている間、1秒ごとに下がる機嫌
const POOP_DROP := 0.25             # おとしもの1つで、全員の機嫌が1秒ごとに下がる
const CARE_UP := 16.0               # お世話で上がる機嫌
const QUICK_BONUS := 6.0            # GRACE 内にお世話できたらおまけ
const WORK_TIME := 0.45             # お世話にかかる時間
const QUEUE_MAX := 6
const EGG_PRICE := {1: 20, 2: 35, 3: 60}
const CHICKEN_NAMES := ["ハナ", "モモ", "キナコ"]
const CS := 1.6                     # にわとりの大きさ
const PICK_TIME := 0.25             # 道具をとる時間
# 道具の置き場（柵の下のほう）
const STATIONS := {"feed": Vector2(130, 975), "water": Vector2(360, 985), "broom": Vector2(590, 975)}
const ITEM_NAMES := {"": "手ぶら", "feed": "えさ", "water": "お水", "broom": "ほうき"}
# 夕方のお買い物。えさ・お水を一度に何回分か持てるようになる道具
const SHOP := {
	"feed_bag": {"name": "大きなえさ袋", "desc": "えさを3回分 持てる", "price": 120},
	"bucket": {"name": "大きなバケツ", "desc": "お水を3回分 持てる", "price": 120},
}
var FONT: Font = load("res://fonts/NotoSansJP-Subset.ttf")

var day := 1
var money := 100
var clock := 0.0          # 0〜DAY_SECONDS
var running := false
var chickens: Array = []  # {name, pos, target, face, need, wait, mood, mood_sum, friend, next, t, bob}
var poops: Array = []     # {pos, t}
var poop_next := 12.0
var queue: Array = []     # お世話の予約 {kind: "chicken"/"poop", ref: Dictionary}
var working := 0.0
var fx: Array = []        # 浮かぶハートなど {pos, t, kind}
var holding := ""         # 手に持っている道具 "" / feed / water / broom
var uses := 0             # えさ・お水のあと何回分
var owned := {}           # 買った道具 id -> true
var shop_box: VBoxContainer
var stations := {}        # 置き場 id -> {id, pos}（予約の目印に同じ辞書を使う）
var hud_hand: Label

var world: Node2D
var tint: CanvasModulate   # 朝はうす暗く、昼は明るく、夕方は夕焼け色に
var overlay: Node2D
var player: Node2D
var hud_day: Label
var hud_money: Label
var msg_panel: PanelContainer
var msg_label: Label
var msg_button: Button
var result_panel: PanelContainer
var result_label: Label
var result_button: Button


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
	for i in CHICKEN_NAMES.size():
		var p: Vector2 = [Vector2(200, 560), Vector2(500, 600), Vector2(340, 800)][i]
		chickens.append({"name": CHICKEN_NAMES[i], "pos": p, "target": p, "face": 1.0, "need": "", "wait": 0.0,
			"mood": 60.0, "mood_sum": 0.0, "friend": 0, "next": 3.0 + i * 2.5, "t": randf() * 5.0, "stars": 0})
	for id in STATIONS:
		stations[id] = {"id": id, "pos": STATIONS[id]}
	_build_ui()
	_show_message("うまのおばあちゃん", "おはよう、ららすけさん。\nまずは にわとりたちの お世話から たのむよ。\nごはんは えさ箱、お水は 水おけで とってから、\nその子をタップしておやり。なでるのは 手ぶらでね。\nおとしものは ほうきを持って タップだよ。", "お世話をはじめる", _start_day)


# ---------- 1日の流れ ----------

func _start_day() -> void:
	msg_panel.visible = false
	clock = 0.0
	poops.clear()
	queue.clear()
	holding = ""
	uses = 0
	poop_next = _interval(14.0)
	for c in chickens:
		c.need = ""
		c.wait = 0.0
		c.mood = 60.0
		c.mood_sum = 0.0
		c.next = _interval(3.0) + randf() * 3.0
	running = true


func _interval(base: float) -> float:
	# 日が進むと短くなる（1日ごとに 0.85 倍）
	return base * pow(0.85, day - 1) * randf_range(0.8, 1.25)


func _end_day() -> void:
	running = false
	queue.clear()
	var lines := ["%d日目 おつかれさま！\n" % day]
	var total := 0
	for c in chickens:
		var avg: float = c.mood_sum / DAY_SECONDS
		var stars := 1
		if avg >= 55:
			stars = 2
		if avg >= 78 and c.friend >= 1:
			stars = 3
		c.stars = stars
		var price: int = EGG_PRICE[stars]
		total += price
		var up := ""
		if avg >= 60 and c.friend < 3:
			c.friend += 1
			up = "  なかよし UP！"
		lines.append("%s の卵  %s  %dG%s" % [c.name, "★".repeat(stars) + "☆".repeat(3 - stars), price, up])
	money += total
	lines.append("\n喫茶店へ出荷: %dG" % total)
	if day == 1:
		lines.append("\nなかよしになると、★3 の卵を産んでくれるよ")
	result_label.text = "\n".join(lines)
	_refresh_shop()
	result_panel.visible = true


func _next_day() -> void:
	result_panel.visible = false
	day += 1
	_show_message("うまのおばあちゃん", "%d日目の朝だよ。\nにわとりたちも、だいぶ慣れてきたみたいだね。\n（試作: 牛やみつばちは このあと足していくよ）" % day, "お世話をはじめる", _start_day)


# ---------- 毎フレーム ----------

func _process(delta: float) -> void:
	if running:
		clock += delta
		_update_chickens(delta)
		_update_poops(delta)
		_update_work(delta)
		if clock >= DAY_SECONDS:
			clock = DAY_SECONDS
			_end_day()
	else:
		for c in chickens:
			c.t += delta
	for f in fx:
		f.t += delta
	fx = fx.filter(func(f): return f.t < 1.0)
	_update_hud()
	world.queue_redraw()
	overlay.queue_redraw()


func _update_chickens(delta: float) -> void:
	for c in chickens:
		c.t += delta
		if c.need == "":
			c.next -= delta
			if c.next <= 0:
				c.need = NEEDS[randi() % NEEDS.size()]
				c.wait = 0.0
			# 吹き出しがない間はとことこ歩く
			if c.pos.distance_to(c.target) < 4:
				if randf() < delta * 0.6:
					c.target = _free_spot(c)
			else:
				var d: Vector2 = (c.target - c.pos)
				c.face = signf(d.x) if absf(d.x) > 1 else c.face
				c.pos = c.pos.move_toward(c.target, 45 * delta)
		else:
			c.wait += delta
			if c.wait > GRACE:
				c.mood -= WAIT_DROP * delta
		c.mood -= POOP_DROP * poops.size() * delta
		c.mood = clampf(c.mood, 0, 100)
		c.mood_sum += c.mood * delta


func _free_spot(me: Dictionary) -> Vector2:
	# ほかの子と重ならない場所をさがす（吹き出しがかぶらないように）
	var best := Vector2.ZERO
	var best_gap := -1.0
	for k in 12:
		var p := Vector2(randf_range(YARD.position.x + 70, YARD.end.x - 70), randf_range(YARD.position.y + 150, 860))
		var gap := 9999.0
		for c in chickens:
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
	if poop_next <= 0 and poops.size() < 5:
		var c: Dictionary = chickens[randi() % chickens.size()]
		poops.append({"pos": c.pos + Vector2(-c.face * 40, 30), "t": 0.0})
		poop_next = _interval(14.0)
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


func _walk_to_job(job: Dictionary) -> void:
	var p: Vector2 = job.ref.pos
	if job.kind == "station":
		player.walk_to(p + Vector2(0, -70))
		return
	var side := -1.0 if player.position.x < p.x else 1.0
	player.walk_to(p + Vector2(side * 70, 6))


func _on_arrived() -> void:
	if queue.is_empty():
		return
	var job: Dictionary = queue[0]
	# 歩いている間に相手が動いていたら、もう一度近づく
	if player.position.distance_to(job.ref.pos) > 110:
		_walk_to_job(job)
		return
	working = PICK_TIME if job.kind == "station" else WORK_TIME


func _finish_job() -> void:
	if queue.is_empty():
		return
	var job: Dictionary = queue.pop_front()
	if job.kind == "station":
		var id: String = job.ref.id
		# ほうきを持っているときに ほうき置き場 → もどす
		holding = "" if (id == "broom" and holding == "broom") else id
		uses = _capacity(holding)
		fx.append({"pos": player.position + Vector2(0, -110), "t": 0.0, "kind": "pick"})
	elif job.kind == "chicken":
		var c: Dictionary = job.ref
		if c.need == "":
			return
		var want := "" if c.need == "pet" else String(c.need)
		if holding != want:
			fx.append({"pos": c.pos + Vector2(0, -50 * CS), "t": 0.0, "kind": "no"})
			return
		c.mood = minf(100, c.mood + CARE_UP + (QUICK_BONUS if c.wait <= GRACE else 0.0))
		fx.append({"pos": c.pos + Vector2(0, -50 * CS), "t": 0.0, "kind": c.need})
		c.need = ""
		c.next = _interval(9.0)
		if holding == "feed" or holding == "water":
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


func _pick(pos: Vector2) -> Dictionary:
	var best := {}
	var best_d := 85.0
	for c in chickens:
		var d: float = pos.distance_to(c.pos + Vector2(0, -10 * CS))
		if c.need != "" and d < best_d:
			best_d = d
			best = {"kind": "chicken", "ref": c}
	for p in poops:
		var d: float = pos.distance_to(p.pos)
		if d < minf(best_d, 50.0):
			best_d = d
			best = {"kind": "poop", "ref": p}
	for id in stations:
		var d: float = pos.distance_to(stations[id].pos)
		if d < minf(best_d, 70.0):
			best_d = d
			best = {"kind": "station", "ref": stations[id]}
	return best


# ---------- 描画 ----------

func _day_t() -> float:
	return clamp(clock / DAY_SECONDS, 0.0, 1.0)


# 0 = 夜明け, 0.5 = お昼, 1 = 日の入り。キーの色のあいだを補間する
func _sky_color(tt: float) -> Color:
	var keys := [
		[0.0, Color(0.55, 0.55, 0.78)],
		[0.15, Color(0.95, 0.78, 0.7)],
		[0.3, Color(0.62, 0.82, 0.95)],
		[0.7, Color(0.62, 0.82, 0.95)],
		[0.88, Color(0.98, 0.7, 0.45)],
		[1.0, Color(0.6, 0.42, 0.6)],
	]
	for i in keys.size() - 1:
		if tt <= keys[i + 1][0]:
			var k: float = (tt - keys[i][0]) / (keys[i + 1][0] - keys[i][0])
			return (keys[i][1] as Color).lerp(keys[i + 1][1], k)
	return keys[-1][1]


func _light_color(tt: float) -> Color:
	var keys := [
		[0.0, Color(0.72, 0.72, 0.86)],
		[0.2, Color(1, 0.97, 0.95)],
		[0.75, Color(1, 1, 1)],
		[0.92, Color(1, 0.86, 0.72)],
		[1.0, Color(0.85, 0.72, 0.78)],
	]
	for i in keys.size() - 1:
		if tt <= keys[i + 1][0]:
			var k: float = (tt - keys[i][0]) / (keys[i + 1][0] - keys[i][0])
			return (keys[i][1] as Color).lerp(keys[i + 1][1], k)
	return keys[-1][1]


func _draw_world() -> void:
	var w := world
	var tt := _day_t()
	tint.color = _light_color(tt)
	w.draw_rect(Rect2(0, 0, 720, 1280), _sky_color(tt))       # 空
	# お日さま: 左の丘からのぼって、右の丘へしずむ（タイマーがわり）
	var sx := lerpf(40, 680, tt)
	var sy := 235 - sin(PI * tt) * 140
	var sun_col := Color(1, 0.92, 0.45).lerp(Color(1, 0.55, 0.3), absf(tt - 0.5) * 2 * absf(tt - 0.5) * 2)
	w.draw_circle(Vector2(sx, sy), 54, Color(sun_col, 0.25))
	w.draw_circle(Vector2(sx, sy), 40, Color(sun_col, 0.45))
	w.draw_circle(Vector2(sx, sy), 30, sun_col)
	w.draw_rect(Rect2(0, 250, 720, 1030), Color(0.62, 0.8, 0.45))       # 草地
	# 遠くの丘と納屋
	w.draw_circle(Vector2(120, 300), 125, Color(0.55, 0.75, 0.42))
	w.draw_circle(Vector2(600, 320), 150, Color(0.52, 0.72, 0.4))
	_barn(w, Vector2(560, 300))
	# 柵の中（少し土っぽく）
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.82, 0.75, 0.55)
	sb.set_corner_radius_all(30)
	w.draw_style_box(sb, YARD)
	# 柵
	var wood := Color(0.6, 0.42, 0.25)
	var line := Color(0.33, 0.22, 0.14)
	for x in range(int(YARD.position.x), int(YARD.end.x) + 1, 64):
		w.draw_rect(Rect2(x - 6, YARD.position.y - 40, 12, 46), wood)
		w.draw_rect(Rect2(x - 6, YARD.position.y - 40, 12, 46), line, false, 2)
	w.draw_rect(Rect2(YARD.position.x, YARD.position.y - 28, YARD.size.x, 8), wood)
	# 小屋（にわとり小屋）
	_coop(w, Vector2(120, 420))
	# 道具の置き場
	_station_feed(w, STATIONS.feed)
	_station_water(w, STATIONS.water)
	_station_broom(w, STATIONS.broom, holding != "broom")
	# おとしもの
	for p in poops:
		_poop(w, p.pos, 1.0)
	# にわとり（奥から順に）
	var order := chickens.duplicate()
	order.sort_custom(func(a, b): return a.pos.y < b.pos.y)
	for c in order:
		_chicken(w, c)


func _barn(w: Node2D, p: Vector2) -> void:
	var line := Color(0.33, 0.22, 0.14)
	w.draw_colored_polygon(PackedVector2Array([p + Vector2(-70, -40), p + Vector2(0, -90), p + Vector2(70, -40)]), Color(0.72, 0.28, 0.24))
	w.draw_rect(Rect2(p + Vector2(-60, -40), Vector2(120, 80)), Color(0.82, 0.36, 0.3))
	w.draw_rect(Rect2(p + Vector2(-18, -4), Vector2(36, 44)), Color(0.95, 0.9, 0.8))
	w.draw_rect(Rect2(p + Vector2(-60, -40), Vector2(120, 80)), line, false, 3)


func _coop(w: Node2D, p: Vector2) -> void:
	var line := Color(0.33, 0.22, 0.14)
	w.draw_colored_polygon(PackedVector2Array([p + Vector2(-60, -30), p + Vector2(0, -75), p + Vector2(60, -30)]), Color(0.55, 0.36, 0.22))
	w.draw_rect(Rect2(p + Vector2(-50, -30), Vector2(100, 70)), Color(0.93, 0.85, 0.65))
	w.draw_rect(Rect2(p + Vector2(-14, 6), Vector2(28, 34)), Color(0.45, 0.3, 0.2))
	w.draw_rect(Rect2(p + Vector2(-50, -30), Vector2(100, 70)), line, false, 3)


func _chicken(w: Node2D, c: Dictionary) -> void:
	var line := Color(0.33, 0.22, 0.14)
	var f: float = c.face
	var hop := -absf(sin(c.t * 9)) * 3 if c.need == "" and c.pos.distance_to(c.target) > 4 else 0.0
	# ここから先は にわとりの足元を原点に、CS 倍で描く
	w.draw_set_transform(c.pos, 0, Vector2(CS, CS))
	var p := Vector2(0, hop)
	# 影
	_ellipse(w, Vector2(0, 26), Vector2(26, 8), Color(0, 0, 0, 0.15))
	# 足
	for k in [-8, 8]:
		w.draw_line(Vector2(k, 14), Vector2(k, 26), Color(0.9, 0.6, 0.2), 3)
	# しっぽ
	w.draw_colored_polygon(PackedVector2Array([p + Vector2(-f * 22, -4), p + Vector2(-f * 40, -22), p + Vector2(-f * 30, 6)]), Color(1, 1, 1))
	w.draw_polyline(PackedVector2Array([p + Vector2(-f * 22, -4), p + Vector2(-f * 40, -22), p + Vector2(-f * 30, 6)]), line, 1.5)
	# からだ
	_ellipse(w, p, Vector2(28, 23), line)
	_ellipse(w, p, Vector2(26, 21), Color(1, 0.99, 0.96))
	# はね
	w.draw_arc(p + Vector2(-f * 4, 2), 12, 0.2, PI - 0.2, 10, Color(0.85, 0.83, 0.8), 3)
	# 頭
	var h := p + Vector2(f * 18, -20)
	w.draw_circle(h, 15, line)
	w.draw_circle(h, 13.5, Color(1, 0.99, 0.96))
	# とさか
	for k in 3:
		w.draw_circle(h + Vector2(-4 + k * 5, -14 + absf(k - 1) * 2), 5, Color(0.9, 0.25, 0.25))
	# くちばし・目・ほっぺ
	w.draw_colored_polygon(PackedVector2Array([h + Vector2(f * 11, -3), h + Vector2(f * 22, 1), h + Vector2(f * 11, 5)]), Color(0.98, 0.7, 0.2))
	w.draw_circle(h + Vector2(f * 5, -3), 2.6, line)
	w.draw_circle(h + Vector2(f * 8, 9), 3.5, Color(0.95, 0.35, 0.35))
	w.draw_set_transform(Vector2.ZERO)
	# 名前と機嫌のバー
	w.draw_string(FONT, c.pos + Vector2(-40, 34 * CS + 24), c.name, HORIZONTAL_ALIGNMENT_CENTER, 80, 20, line)
	var bar := Rect2(c.pos + Vector2(-30, 34 * CS - 6), Vector2(60, 8))
	w.draw_rect(bar, Color(1, 1, 1, 0.7))
	var mood_col := Color(0.95, 0.45, 0.5) if c.mood < 40 else (Color(0.98, 0.78, 0.3) if c.mood < 70 else Color(0.45, 0.8, 0.45))
	w.draw_rect(Rect2(bar.position, Vector2(bar.size.x * c.mood / 100.0, bar.size.y)), mood_col)
	w.draw_rect(bar, line, false, 1.5)


func _poop(w: Node2D, p: Vector2, s: float) -> void:
	var col := Color(0.55, 0.4, 0.25)
	var line := Color(0.33, 0.22, 0.14)
	for k in 3:
		var r := (11 - k * 3) * s
		w.draw_circle(p + Vector2(0, -k * 7 * s), r + 1.5, line)
		w.draw_circle(p + Vector2(0, -k * 7 * s), r, col)


func _draw_overlay() -> void:
	var o := overlay
	var line := Color(0.33, 0.22, 0.14)
	# 予約の番号
	for i in queue.size():
		var p: Vector2 = queue[i].ref.pos + Vector2(44, -6)
		o.draw_circle(p, 13, line)
		o.draw_circle(p, 11, Color(1, 1, 1))
		o.draw_string(FONT, p + Vector2(-5, 6), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, line)
	# 吹き出し
	for c in chickens:
		if c.need == "":
			continue
		var b: Vector2 = c.pos + Vector2(0, -50 * CS - 40)
		var urgent: bool = c.wait > GRACE
		var shake := sin(c.t * 20) * 2 if urgent else 0.0
		b.x += shake
		o.draw_circle(b, 26, line)
		o.draw_circle(b, 24, Color(1, 0.93, 0.93) if urgent else Color(1, 1, 1))
		o.draw_colored_polygon(PackedVector2Array([b + Vector2(-8, 20), b + Vector2(8, 20), b + Vector2(0, 34)]), line)
		o.draw_colored_polygon(PackedVector2Array([b + Vector2(-6, 19), b + Vector2(6, 19), b + Vector2(0, 30)]), Color(1, 0.93, 0.93) if urgent else Color(1, 1, 1))
		_icon(o, c.need, b, 1.0)
	# 手に持っている道具
	if holding != "":
		var hp: Vector2 = player.position + Vector2(40, -20)
		o.draw_circle(hp, 22, Color(1, 1, 1, 0.85))
		o.draw_arc(hp, 22, 0, TAU, 24, line, 2)
		if holding == "broom":
			_broom_icon(o, hp, 0.8)
		else:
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
	# 作業中の手元
	if working > 0:
		o.draw_arc(player.position + Vector2(0, -70), 14, -PI / 2, -PI / 2 + TAU * (1 - working / WORK_TIME), 20, Color(1, 1, 1), 4)


func _icon(o: Node2D, kind: String, p: Vector2, s: float) -> void:
	var line := Color(0.33, 0.22, 0.14)
	match kind:
		"feed":  # えさのお皿
			o.draw_rect(Rect2(p + Vector2(-14, 0) * s, Vector2(28, 8) * s), Color(0.65, 0.45, 0.3))
			for k in 6:
				o.draw_circle(p + Vector2(-10 + k * 4, -3 - (k % 2) * 3) * s, 2.6 * s, Color(0.95, 0.8, 0.35))
		"water":  # しずく
			o.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -15) * s, p + Vector2(-9, 2) * s, p + Vector2(9, 2) * s]), Color(0.35, 0.65, 0.95))
			o.draw_circle(p + Vector2(0, 3) * s, 9 * s, Color(0.35, 0.65, 0.95))
		"pet":  # ハート
			_heart(o, p, 12 * s, Color(1, 0.45, 0.55))


func _heart(o: Node2D, p: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 40:
		var t := TAU * i / 40.0
		var x := 16 * pow(sin(t), 3)
		var y := 13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t)
		pts.append(p + Vector2(x, -y) * r / 17.0)
	o.draw_colored_polygon(pts, col)


# ---------- 画面の文字 ----------

func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var bar := ColorRect.new()
	bar.color = Color(1, 1, 1, 0.75)
	bar.position = Vector2(0, 0)
	bar.size = Vector2(720, 70)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(bar)
	hud_day = _label(ui, Vector2(20, 14), 30)
	hud_money = _label(ui, Vector2(580, 14), 30)
	hud_hand = _label(ui, Vector2(300, 14), 30)
	# メッセージ（おばあちゃん）
	msg_panel = _panel(ui, Rect2(30, 820, 660, 420))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	msg_panel.add_child(box)
	msg_label = Label.new()
	msg_label.add_theme_font_size_override("font_size", 28)
	msg_label.add_theme_color_override("font_color", Color(0.25, 0.18, 0.12))
	msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(msg_label)
	msg_button = Button.new()
	msg_button.add_theme_font_size_override("font_size", 30)
	msg_button.custom_minimum_size = Vector2(0, 70)
	box.add_child(msg_button)
	# 夕方の結果
	result_panel = _panel(ui, Rect2(40, 250, 640, 800))
	var box2 := VBoxContainer.new()
	box2.add_theme_constant_override("separation", 18)
	result_panel.add_child(box2)
	result_label = Label.new()
	result_label.add_theme_font_size_override("font_size", 28)
	result_label.add_theme_color_override("font_color", Color(0.25, 0.18, 0.12))
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box2.add_child(result_label)
	shop_box = VBoxContainer.new()
	shop_box.add_theme_constant_override("separation", 10)
	box2.add_child(shop_box)
	result_button = Button.new()
	result_button.text = "つぎの日へ"
	result_button.add_theme_font_size_override("font_size", 30)
	result_button.custom_minimum_size = Vector2(0, 70)
	result_button.pressed.connect(_next_day)
	box2.add_child(result_button)
	result_panel.visible = false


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
	sb.set_content_margin_all(26)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p


var _msg_callback: Callable

func _show_message(who: String, text: String, button: String, cb: Callable) -> void:
	msg_label.text = "%s\n%s" % [who, text]
	msg_button.text = button
	if _msg_callback.is_valid() and msg_button.pressed.is_connected(_msg_callback):
		msg_button.pressed.disconnect(_msg_callback)
	_msg_callback = cb
	msg_button.pressed.connect(cb)
	msg_panel.visible = true


func _update_hud() -> void:
	var minutes := int(clock / DAY_SECONDS * (END_HOUR - START_HOUR) * 60)
	var hh := START_HOUR + minutes / 60
	var mm := (minutes % 60) / 10 * 10
	hud_day.text = "%d日目  %d:%02d" % [day, hh, mm]
	hud_money.text = "%dG" % money
	hud_hand.text = "手: %s" % ITEM_NAMES[holding] + ("×%d" % uses if uses > 1 else "")


func _ellipse(w: Node2D, c: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	w.draw_colored_polygon(pts, col)

func _station_feed(w: Node2D, p: Vector2) -> void:
	var line := Color(0.33, 0.22, 0.14)
	w.draw_rect(Rect2(p + Vector2(-46, -30), Vector2(92, 50)), Color(0.66, 0.46, 0.28))
	w.draw_rect(Rect2(p + Vector2(-46, -30), Vector2(92, 50)), line, false, 3)
	for k in 9:
		w.draw_circle(p + Vector2(-34 + k * 8.5, -30 - (k % 2) * 4), 5, Color(0.95, 0.8, 0.35))
	w.draw_string(FONT, p + Vector2(-46, 50), "えさ箱", HORIZONTAL_ALIGNMENT_CENTER, 92, 20, line)


func _station_water(w: Node2D, p: Vector2) -> void:
	var line := Color(0.33, 0.22, 0.14)
	_ellipse(w, p + Vector2(0, -6), Vector2(56, 26), line)
	_ellipse(w, p + Vector2(0, -6), Vector2(53, 23), Color(0.55, 0.55, 0.6))
	_ellipse(w, p + Vector2(0, -10), Vector2(44, 15), Color(0.45, 0.72, 0.95))
	w.draw_string(FONT, p + Vector2(-46, 48), "水おけ", HORIZONTAL_ALIGNMENT_CENTER, 92, 20, line)


func _station_broom(w: Node2D, p: Vector2, here: bool) -> void:
	var line := Color(0.33, 0.22, 0.14)
	w.draw_rect(Rect2(p + Vector2(-40, -10), Vector2(80, 24)), Color(0.6, 0.42, 0.25))
	w.draw_rect(Rect2(p + Vector2(-40, -10), Vector2(80, 24)), line, false, 2)
	if here:
		_broom_icon(w, p + Vector2(0, -40), 1.6)
	w.draw_string(FONT, p + Vector2(-46, 50), "ほうき", HORIZONTAL_ALIGNMENT_CENTER, 92, 20, line)


func _broom_icon(o: Node2D, p: Vector2, s: float) -> void:
	var line := Color(0.33, 0.22, 0.14)
	o.draw_line(p + Vector2(8, -18) * s, p + Vector2(-2, 6) * s, Color(0.6, 0.42, 0.25), 4 * s)
	o.draw_colored_polygon(PackedVector2Array([p + Vector2(-8, 2) * s, p + Vector2(6, 8) * s, p + Vector2(0, 20) * s, p + Vector2(-16, 16) * s]), Color(0.95, 0.82, 0.45))
	o.draw_polyline(PackedVector2Array([p + Vector2(-8, 2) * s, p + Vector2(6, 8) * s, p + Vector2(0, 20) * s, p + Vector2(-16, 16) * s, p + Vector2(-8, 2) * s]), line, 1.5)


func _capacity(item: String) -> int:
	if item == "feed":
		return 3 if owned.has("feed_bag") else 1
	if item == "water":
		return 3 if owned.has("bucket") else 1
	return 0


func _refresh_shop() -> void:
	for ch in shop_box.get_children():
		ch.queue_free()
	var head := Label.new()
	head.text = "お買い物（所持金 %dG）" % money
	head.add_theme_font_size_override("font_size", 26)
	head.add_theme_color_override("font_color", Color(0.25, 0.18, 0.12))
	shop_box.add_child(head)
	for id in SHOP:
		var it: Dictionary = SHOP[id]
		var b := Button.new()
		b.add_theme_font_size_override("font_size", 24)
		b.custom_minimum_size = Vector2(0, 56)
		if owned.has(id):
			b.text = "%s（%s）  買った！" % [it.name, it.desc]
			b.disabled = true
		else:
			b.text = "%s（%s）  %dG" % [it.name, it.desc, it.price]
			b.disabled = money < it.price
			b.pressed.connect(_buy.bind(id))
		shop_box.add_child(b)


func _buy(id: String) -> void:
	var it: Dictionary = SHOP[id]
	if owned.has(id) or money < it.price:
		return
	money -= it.price
	owned[id] = true
	_refresh_shop()
