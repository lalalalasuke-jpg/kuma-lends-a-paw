extends Control
# お話プレイヤー（「お茶会パズル」の台本エンジンから、お話に使うところだけ持ってきたもの）
#   play("start") でラベルから読みはじめ、@end まで来たら done を出す
#   命令: @bg 背景 / @ch 立ち絵… / @pic 一枚絵（@pic off で消す）/ @set / @if 条件 -> 行き先 / @goto / @end
#   絵がまだ無いときは「（仮）」の札を出して、そのまま進められる

signal done

const STORY := "res://story/story.txt"
const W := 720
const BG_Y := 80
const BG_H := 540
const PLACE := {"cafe": "喫茶店", "cafe_party": "喫茶店（お披露目会）", "ranch": "コマさんの牧場"}
const NAMES := {"uma": "コマさん", "ranch": "牧場の背景", "pancake": "パンケーキ",
	"pancake_honey": "はちみつパンケーキ", "pancake_special": "特製はちみつパンケーキ",
	"ranch_friends": "牧場のみんな"}
const INK := Color("3a2a20")
const BROWN := Color("5a4636")
const ACCENT := Color("a0522d")

var ops: Array = []
var labels := {}
var pc := 0
var flags := {}
var mode := "idle"   # idle / say / menu
var typing := false
var tw: Tween

var bg_rect: TextureRect
var bg_note: Label
var char_layer: Control
var pic_layer: Control
var place_label: Label
var name_label: Label
var text_label: Label
var next_mark: Label
var choice_box: VBoxContainer
var title_start: Button  # タイトルの「はじめる」（テストから押す用）


func _ready() -> void:
	_parse()
	_build_ui()


# タイトル画面（はじめる・ことばの切り替え）。はじめるを押したら cb をよぶ
func show_title(cb: Callable) -> void:
	visible = true
	mode = "title"
	var old := get_node_or_null("Title")
	if old:
		old.queue_free()
	var root := Control.new()
	root.name = "Title"
	root.size = Vector2(W, 1280)
	add_child(root)
	var bg := TextureRect.new()
	bg.texture = _tex("res://art/pic/ranch_friends.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.size = Vector2(W, 1280)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	var plate := Panel.new()
	plate.position = Vector2(40, 170)
	plate.size = Vector2(W - 80, 300)
	var st := _box(Color(1, 0.98, 0.94, 0.93), BROWN)
	st.set_border_width_all(5)
	plate.add_theme_stylebox_override("panel", st)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(plate)
	var title := _label(Tr.t("くま紳士の
牧場おてつだい"), 64 if Tr.lang == "ja" else 50, BROWN)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.size = plate.size
	plate.add_child(title)
	var start := _button(Tr.t("はじめる"), 36)
	start.position = Vector2(160, 900)
	start.size = Vector2(W - 320, 96)
	start.pressed.connect(func(): root.queue_free(); cb.call())
	title_start = start
	root.add_child(start)
	var lang := _button("English" if Tr.lang == "ja" else "日本語", 26)
	lang.position = Vector2(230, 1020)
	lang.size = Vector2(W - 460, 70)
	lang.pressed.connect(func():
		Tr.lang = "en" if Tr.lang == "ja" else "ja"
		show_title(cb))
	root.add_child(lang)


func play(label: String, fl := {}) -> void:
	flags = fl.duplicate()
	visible = true
	_jump(label)
	_step()


# ---------- 台本の読み込み ----------

func _parse() -> void:
	var f := FileAccess.open(STORY, FileAccess.READ)
	var re := RegEx.new()
	re.compile("^(.+?)「(.*)」$")
	while not f.eof_reached():
		var s := f.get_line().strip_edges()
		if s == "" or s.begins_with("#"):
			continue
		if s.begins_with("*"):
			labels[s.substr(1)] = ops.size()
		elif s.begins_with("@"):
			var parts := s.substr(1).split(" ", false, 1)
			ops.append({"t": "cmd", "c": parts[0], "a": parts[1] if parts.size() > 1 else ""})
		elif s.begins_with("- "):
			var body := s.substr(2)
			var cond := ""
			if body.contains(" ? "):
				cond = body.get_slice(" ? ", 1).strip_edges()
				body = body.get_slice(" ? ", 0)
			ops.append({"t": "opt", "text": body.get_slice(" -> ", 0).strip_edges(),
				"to": body.get_slice(" -> ", 1).strip_edges(), "cond": cond})
		else:
			var m := re.search(s)
			if m:
				ops.append({"t": "say", "who": m.get_string(1), "text": m.get_string(2)})
			else:
				ops.append({"t": "say", "who": "", "text": s})


func _check(cond: String) -> bool:
	if cond == "":
		return true
	if cond.begins_with("!"):
		return int(flags.get(cond.substr(1), 0)) == 0
	return int(flags.get(cond, 0)) != 0


func _jump(label: String) -> void:
	if not labels.has(label):
		push_error("台本に *%s がない" % label)
		return
	pc = labels[label]


# ---------- 進める ----------

func _step() -> void:
	_clear_choices()
	while pc < ops.size():
		var op: Dictionary = ops[pc]
		match op.t:
			"say":
				pc += 1
				_show_line(op.who, op.text)
				return
			"opt":
				var opts := []
				while pc < ops.size() and ops[pc].t == "opt":
					if _check(ops[pc].cond):
						opts.append(ops[pc])
					pc += 1
				_show_choices(opts)
				return
			"cmd":
				pc += 1
				var a: String = op.a
				match op.c:
					"bg": _set_bg(a)
					"ch": _set_chars(a)
					"pic": _set_pic(a)
					"set": flags[a] = 1
					"goto": _jump(a)
					"if":
						if _check(a.get_slice("->", 0).strip_edges()):
							_jump(a.get_slice("->", 1).strip_edges())
					"end":
						_finish()
						return
					_:
						push_error("知らない命令 @%s" % op.c)
	_finish()


func _finish() -> void:
	mode = "idle"
	_set_pic("off")
	done.emit()


func _tap() -> void:
	if mode != "say":
		return
	if typing:
		_finish_typing()
	else:
		_step()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_tap()
	elif e is InputEventScreenTouch and e.pressed:
		_tap()


func _unhandled_input(e: InputEvent) -> void:
	if visible and e.is_action_pressed("ui_accept"):
		_tap()
		get_viewport().set_input_as_handled()


# ---------- 画面 ----------

func _build_ui() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	position = Vector2.ZERO
	size = Vector2(W, 1280)
	var base := ColorRect.new()
	base.color = Color("f6efe4")
	base.size = Vector2(W, 1280)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)
	var bar := ColorRect.new()
	bar.color = BROWN
	bar.size = Vector2(W, BG_Y)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	place_label = _label("", 30, Color.WHITE)
	place_label.position = Vector2(24, 18)
	add_child(place_label)

	var stage := Control.new()
	stage.position = Vector2(0, BG_Y)
	stage.size = Vector2(W, BG_H)
	stage.clip_contents = true
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	bg_rect = TextureRect.new()
	bg_rect.size = Vector2(W, BG_H)
	bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(bg_rect)
	bg_note = _label("", 26, Color(1, 1, 1, 0.9))
	bg_note.position = Vector2(20, 16)
	stage.add_child(bg_note)
	char_layer = Control.new()
	char_layer.size = Vector2(W, BG_H)
	char_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(char_layer)
	pic_layer = Control.new()
	pic_layer.size = Vector2(W, BG_H)
	pic_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(pic_layer)

	var text_panel := Panel.new()
	text_panel.position = Vector2(16, BG_Y + BG_H + 16)
	text_panel.size = Vector2(W - 32, 280)
	text_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_panel.add_theme_stylebox_override("panel", _box(Color("fffaf2"), BROWN))
	add_child(text_panel)
	name_label = _label("", 26, ACCENT)
	name_label.position = Vector2(24, 14)
	text_panel.add_child(name_label)
	text_label = _label("", 31, INK)
	text_label.position = Vector2(24, 56)
	text_label.size = Vector2(W - 32 - 48, 210)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_panel.add_child(text_label)
	next_mark = _label("▼", 22, ACCENT)
	next_mark.position = Vector2(W - 32 - 44, 244)
	text_panel.add_child(next_mark)

	choice_box = VBoxContainer.new()
	choice_box.position = Vector2(16, BG_Y + BG_H + 312)
	choice_box.size = Vector2(W - 32, 0)
	choice_box.add_theme_constant_override("separation", 10)
	add_child(choice_box)


func _tex(path: String) -> Texture2D:
	return load(path) if ResourceLoader.exists(path) else null


# 絵がまだ無いときの札
func _placeholder(name: String, sz: Vector2, col: Color) -> Control:
	var p := Panel.new()
	p.size = sz
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _box(col, BROWN))
	var l := _label("%s\n（仮）" % NAMES.get(name, name), 26, INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size = sz
	p.add_child(l)
	return p


func _set_bg(a: String) -> void:
	var name := a.get_slice(" ", 0)
	bg_rect.texture = _tex("res://art/bg/%s.jpg" % name)
	bg_note.text = "" if bg_rect.texture else "（%s ・ 仮）" % NAMES.get(name, name)
	bg_rect.modulate = Color.WHITE
	if not bg_rect.texture:
		var ph := GradientTexture2D.new()
		ph.gradient = Gradient.new()
		ph.gradient.set_color(0, Color("9fd0ea"))
		ph.gradient.set_color(1, Color("9cc76a"))
		ph.fill_to = Vector2(0, 1)
		bg_rect.texture = ph
	place_label.text = Tr.t(PLACE.get(name, ""))


func _set_chars(a: String) -> void:
	for c in char_layer.get_children():
		c.queue_free()
	if a.strip_edges() == "-":
		return
	var names := a.split(" ", false)
	# 2人のときは、くまをいつも右に（モノクルがあるので反転しない）。左の人は反転して右向き＝くまと向かい合う
	if names.size() == 2 and names[0].begins_with("kuma"):
		names = PackedStringArray([names[1], names[0]])
	var xs := [W / 2.0] if names.size() == 1 else [W * 0.28, W * 0.72]
	for i in names.size():
		var h := 420.0
		var tex := _tex("res://art/ch/%s.png" % names[i])
		if tex == null:
			var ph := _placeholder(names[i], Vector2(220, h - 40), Color("e9d6bd"))
			ph.position = Vector2(xs[i] - 110, BG_H - h + 34)
			char_layer.add_child(ph)
			continue
		var sc := h / tex.get_height()
		var t := TextureRect.new()
		t.texture = tex
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.size = Vector2(tex.get_width() * sc, h)
		t.position = Vector2(xs[i] - t.size.x / 2, BG_H - h - 6)
		t.flip_h = names.size() == 2 and i == 0
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		char_layer.add_child(t)


# 背景の上に、枠つきの一枚絵をポンと出す（アイテムのサムネイル風）
func _set_pic(a: String) -> void:
	for c in pic_layer.get_children():
		c.queue_free()
	var name := a.strip_edges()
	if name == "" or name == "off":
		return
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.35)
	shade.size = Vector2(W, BG_H)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic_layer.add_child(shade)
	var sz := Vector2(480, 360)
	var frame := Panel.new()
	frame.size = sz + Vector2(24, 24)
	frame.position = Vector2(W, BG_H) / 2 - frame.size / 2
	frame.pivot_offset = frame.size / 2
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := _box(Color("fffaf2"), ACCENT)
	st.set_border_width_all(6)
	st.shadow_color = Color(0, 0, 0, 0.35)
	st.shadow_size = 10
	frame.add_theme_stylebox_override("panel", st)
	pic_layer.add_child(frame)
	var tex := _tex("res://art/pic/%s.png" % name)
	if tex == null:
		tex = _tex("res://art/pic/%s.jpg" % name)
	if tex:
		var t := TextureRect.new()
		t.texture = tex
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.clip_contents = true
		t.size = sz
		t.position = Vector2(12, 12)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(t)
	else:
		var ph := _placeholder(name, sz, Color("fbe7c6"))
		ph.position = Vector2(12, 12)
		frame.add_child(ph)
	# ポンと出る
	frame.scale = Vector2(0.6, 0.6)
	frame.modulate.a = 0.0
	var t2 := create_tween().set_parallel()
	t2.tween_property(frame, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t2.tween_property(frame, "modulate:a", 1.0, 0.2)


func _show_line(who: String, text: String) -> void:
	mode = "say"
	name_label.text = Tr.t(who)
	text_label.text = Tr.t(text).replace("\\n", "\n")
	text_label.visible_characters = 0
	next_mark.hide()
	typing = true
	if tw:
		tw.kill()
	tw = create_tween()
	var n := text_label.get_total_character_count()
	tw.tween_property(text_label, "visible_characters", n, n * 0.035)
	tw.tween_callback(_finish_typing)


func _finish_typing() -> void:
	if tw:
		tw.kill()
	typing = false
	text_label.visible_characters = -1
	next_mark.visible = mode == "say"


func _show_choices(opts: Array) -> void:
	mode = "menu"
	_finish_typing()
	next_mark.hide()
	for o in opts:
		var b := _button(Tr.t(o.text), 25)
		b.custom_minimum_size = Vector2(W - 32, 64)
		b.pressed.connect(func(): _jump(o.to); _step())
		choice_box.add_child(b)


func _clear_choices() -> void:
	for c in choice_box.get_children():
		c.queue_free()


func _label(s: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _button(s: String, sz: int) -> Button:
	var b := Button.new()
	b.text = s
	b.add_theme_font_size_override("font_size", sz)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, INK)
	b.add_theme_stylebox_override("normal", _box(Color("fff3dc"), ACCENT))
	b.add_theme_stylebox_override("hover", _box(Color("ffe9c2"), ACCENT))
	b.add_theme_stylebox_override("pressed", _box(Color("f5d9a8"), ACCENT))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b


func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(3)
	s.set_corner_radius_all(16)
	s.content_margin_left = 12
	s.content_margin_right = 12
	return s
