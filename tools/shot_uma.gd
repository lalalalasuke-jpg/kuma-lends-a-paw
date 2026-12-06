extends SceneTree
# コマさんの立ち絵2種を牧場の場面で見比べる → build/shots/uma_*.png

func _initialize() -> void:
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	for n in ["uma", "uma_b"]:
		m.story._set_bg("ranch")
		m.story._set_chars("%s kuma" % n)
		m.story._show_line("コマ", "……あんたが、ポン吉の手紙にあった くまさんかい")
		m.story._finish_typing()
		for f in 8:
			await process_frame
		root.get_texture().get_image().save_png("res://build/shots/%s.png" % n)
	quit()
