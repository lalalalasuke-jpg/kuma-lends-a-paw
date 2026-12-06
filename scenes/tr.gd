class_name Tr

# ことばの切り替え（「お茶会パズル」と同じしくみ）。日本語をそのまま「見出し」にして、英語のときは英語を出す。
#   画面の文字（HUD・ボタン・朝のひとこと・ショップ） → 下の UI
#   お話の文（台本 story.txt）                    → story/story_en.txt（ja: と en: の組）
# 辞書にない文はそのまま日本語で出る（tools/check_ui.gd が見つけてくれる）。
# %d・%s が入る文は、先に Tr.t() で訳してから % で数字を入れる。

static var lang := "ja"  # "ja" / "en"
static var story_en := {}
static var missing := {}  # 英語のときに辞書になかった文（チェック用）


static func t(s: String) -> String:
	if lang == "ja" or s == "":
		return s
	if UI.has(s):
		return UI[s]
	if story_en.is_empty():
		load_story_en()
	if story_en.has(s):
		return story_en[s]
	missing[s] = true
	return s


static func load_story_en() -> void:
	var f := FileAccess.open("res://story/story_en.txt", FileAccess.READ)
	if f == null:
		return
	var ja := ""
	while not f.eof_reached():
		var l := f.get_line()
		if l.begins_with("ja: "):
			ja = l.substr(4).strip_edges()
		elif l.begins_with("en: ") and ja != "":
			story_en[ja] = l.substr(4).strip_edges()
			ja = ""


const UI := {
	# タイトル
	"くま紳士の\n牧場おてつだい": "The Bear Gentleman\nLends a Paw",
	"はじめる": "Start",
	"喫茶店": "Cafe",
	"喫茶店（お披露目会）": "Cafe (Unveiling Party)",
	"コマさんの牧場": "Koma's Ranch",
	# 名前
	"こっこ": "Clucky",
	"ぴよこ": "Peepy",
	"けっこー": "Doodle",
	"モカ": "Mocha",
	"花畑": "Flower bed",
	"巣箱": "Beehive",
	"えさ入れ": "Feeder",
	"ほし草入れ": "Hay rack",
	"荒れた花畑": "Overgrown flower bed",
	"組み立て %d/%d": "Building %d/%d",
	# 置き場・持ち物
	"えさ箱": "Feed",
	"ほし草": "Hay",
	"水おけ": "Water",
	"ブラシ": "Brush",
	"ほうき": "Broom",
	"手ぶら": "Empty",
	"えさ": "Feed",
	"お水": "Water",
	"お花": "Flowers",
	# HUD
	"%d日目  %d:%02d": "Day %d  %d:%02d",
	"手: %s": "Hand: %s",
	"野の花に 寄り道中……ちょっと待とう": "They stopped at the wildflowers... wait a moment",
	"お花を見せながら、ゆっくり 巣箱まで": "Show them the flowers and walk slowly to the hive",
	"はなれすぎちゃった……群れのそばに もどろう": "Too far away... go back to the swarm",
	# 夕方の結果
	"%d日目 おつかれさま！\n": "Day %d, well done!\n",
	"%s の%s": "%s's %s",
	"卵": "egg",
	"牛乳": "milk",
	"はちみつ": "Honey",
	"  なかよし UP！": "  Friendship UP!",
	"\n喫茶店へ出荷: %dG": "\nShipped to the cafe: %dG",
	"\nなかよしになると、★3 を出してくれるよ": "\nOnce they're your friends, they'll give you ★3",
	"\n一週間の お手伝い、おつかれさま！": "\nA whole week of helping. Well done!",
	"お披露目会へ": "To the unveiling party",
	"つぎの日へ": "Next day",
	"お買い物（所持金 %dG）": "Shop (you have %dG)",
	"持ってる道具: ": "Owned: ",
	"・": ", ",
	"%s  %dG\n%s": "%s  %dG\n%s",
	# ショップ
	"大きなえさ袋": "Big feed sack",
	"えさを3回分 持てる": "Carry 3 servings of feed",
	"大きなバケツ": "Big bucket",
	"お水を3回分 持てる": "Carry 3 servings of water",
	"花の種": "Flower seeds",
	"荒れた花畑に植える": "Plant them in the overgrown flower bed",
	"いいえさ": "Good feed",
	"にわとりが ごはんを ほしがりにくくなる": "Chickens ask for food less often",
	"いいほし草": "Good hay",
	"牛が ほし草を ほしがりにくくなる": "The cow asks for hay less often",
	"ごはんは えさ入れに まとめて入れればOK": "Just fill the feeder for all the chickens",
	"ほし草は ほし草入れに入れればOK": "Just fill the hay rack for the cow",
	# エンディング
	"【ハッピーエンド】\n特製はちみつパンケーキで、お披露目会は大にぎわい！": "[Happy Ending]\nThe Special Honey Pancakes made the party a huge hit!",
	"【グッドエンド】\nはちみつパンケーキで、お披露目会はにぎやかに！": "[Good Ending]\nThe honey pancakes made the party lively!",
	"【ノーマルエンド】\nふわふわパンケーキで、お披露目会をひらけたよ": "[Normal Ending]\nThe fluffy pancakes made for a lovely party.",
	"\n\nあそんでくれて、ありがとう！": "\n\nThank you for playing!",
	"はじめから": "Play again",
	# コマさんの朝のひとこと・ボタン
	"ごはんは えさ箱、お水は 水おけで とってから、\nその子をタップしておやり。なでるのは 手ぶらでね。\nおとしものは ほうきを持って タップだよ。\n\nお日さまが しずむまでが 1日だよ。": "Grab feed from the feed box or water from the bucket,\nthen tap the animal. Pats are with empty hands.\nFor droppings, pick up the broom and tap them.\n\nA day lasts until the sun goes down.",
	"お世話をはじめる": "Start caring",
	"%d日目の朝だよ。": "Morning of day %d.",
	"今日から 牛の%sも 頼むよ。うちの看板娘さ。\nほし草と お水と、ブラシ。\n……あの子の おとしものは大きいからね、ほうきの出番が増えるよ。": "From today, look after %s the cow too. She's our star.\nHay, water, and the brush.\n...Her droppings are big, so you'll need that broom more.",
	"……ほう。きのうの卵とミルク、ひさしぶりに見る いい出来だったよ。\nこの子たち、あんたに なついたね。\nそうだ、ららすけ。小屋の横に、荒れた花畑があるだろう。\n昔は花がいっぱいでね、みつばちも来てたんだ。\n花の種は 夕方のお店で買えるよ。……まあ、気が向いたらでいいけどね。": "...Well, now. Yesterday's eggs and milk were the best I've seen in years.\nThey've taken a shine to you.\nSay, Lalasuke. See that overgrown flower bed by the cottage?\nIt used to be full of flowers, and bees came, too.\nYou can buy seeds at the evening shop. ...Only if you feel like it.",
	"……おやまあ。花畑、ほんとうに咲かせたんだね。": "...Well, I never. You really made that flower bed bloom.",
	"花畑に 芽が出たよ。お水を 忘れずにね。": "Sprouts in the flower bed. Don't forget to water them.",
	"みつばちたち、ちゃんと居ついたよ。\n……花畑にみつばち。何年ぶりだろうね。\n巣箱は ときどき様子を見てやっておくれ（手ぶらでね）。\n花の水やりも 忘れずにね。": "The bees have settled in.\n...Bees in the flower bed. How many years has it been?\nCheck on the hive now and then (empty hands).\nAnd don't forget to water the flowers.",
	"今日で最後だね。……さあさあ、しんみりしてる ひまはないよ。\n最後まで 頼んだからね。": "Last day, eh. ...Come on, no time to get sentimental.\nI'm counting on you till the end.",
	"これだけ咲いてりゃ、みつばちが来るかもしれない。\n巣箱を作ってみるかい？ 材料は %dG だよ。\n作ったら、お世話の合間に 組み立てておくれ（手ぶらでタップ）。": "With this many flowers, bees might come.\nWant to build a beehive? Materials cost %dG.\nBuild it between chores (tap it with empty hands).",
	"巣箱を作る（%dG）": "Build a hive (%dG)",
	"今日はやめておく": "Not today",
	"きのうの卵、ポン吉の孫が\n『喫茶店で いいにおいがしてた』って 手紙をよこしたよ。": "Ponkichi's grandson wrote me a letter.\nSays the cafe smelled wonderful with yesterday's eggs.",
	"……あんた、帽子、ほんとに汚さないね。たいしたもんだ。": "...You really do keep that hat clean. Not bad.",
	"ポン吉のやつ、若いころは ここで毎日\nバケツを ひっくり返してたんだよ。\nあんたのほうが よっぽど手ぎわがいい。": "When Ponkichi was young, he knocked over\na bucket here every single day.\nYou're far handier than he ever was.",
	"この子たち、あんたの足音を覚えたみたいだね。\n朝から そわそわしてるよ。": "Looks like they've learned the sound of your footsteps.\nThey've been fidgeting all morning.",
	"おや、ぶーんって 音がするね……\n迷子のみつばちの群れだよ！\nお花を持って、巣箱まで 案内してやっておくれ。\n急ぐと はぐれちゃうから、ゆっくりね。": "Oh? I hear buzzing...\nIt's a lost swarm of bees!\nHold up the flowers and lead them to the hive.\nGo slowly, or they'll lose track of you.",
	"案内する": "Lead them",
	"みつばちたちが 巣箱に 入っていったよ！\nよくやったねぇ。明日から はちみつが とれるよ。": "The bees went into the hive!\nWell done. We'll have honey from tomorrow.",
	"夕方の出荷へ": "To the evening shipment",
}
