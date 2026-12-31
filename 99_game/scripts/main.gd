class_name Main
extends Node
## 总入口：装当前这一屏，屏与屏之间切换只经过这里。
## 开发用的入口也在这里：`-- --selftest` 跑自检，`-- --bot=<轮数>` 让机器人打几局（开关见 _bot_options），
## `-- --shots` 开窗截完所有画面，`-- --shot=<名字>` 只截一屏。

const SHOTS := [
	"menu", "market", "talk", "shop", "shop_sell", "shop_medic", "upgrade", "stash", "docs", "map",
	"monologue", "battle", "loot", "telegraph", "berserk", "inventory", "pause", "hidden", "farm", "boss", "win", "death",
]

static var me: Node


func _ready() -> void:
	me = self
	var args := OS.get_cmdline_user_args()
	if args.has("--selftest"):
		var failures: Array = SelfTest.new().run(self)
		failures.append_array(await FrameTest.new().run(self))
		for f in failures:
			printerr("FAIL  " + str(f))
		print("自检结束，失败 %d 项" % failures.size())
		get_tree().quit(0 if failures.is_empty() else 1)
		return
	for arg in args:
		if _is_bot_arg(arg):
			Game.save_path = "user://bot_save.json"
			await Bot.new().play_series(get_tree(), _bot_options(args, arg))
			get_tree().quit()
			return
		if arg == "--shots":
			_shoot("")
			return
		if arg.begins_with("--shot="):
			_shoot(arg.trim_prefix("--shot="))
			return
	goto("main_menu")


static func _is_bot_arg(arg: String) -> bool:
	return arg == "--bot" or arg.begins_with("--bot=") or arg.begins_with("--bot-god=") or arg.begins_with("--bot-dodge=")


## 机器人的开关。三种打法各带轮数：--bot=N 普通打法，--bot-dodge=N 会翻滚，--bot-god=N 不死。
## 另外可以加 --first（每轮只打首通）、--first-aid=N（进图时带几支急救针）、--seed=N（固定随机种子，结果可复现）、
## --set=<怪的id>.<字段>=<数>（临时改 enemies.json 里的一个数，比如 --set=bear_boss.hp=600，不碰文件）。
static func _bot_options(args: PackedStringArray, mode: String) -> Dictionary:
	var options := {"runs": 5, "immortal": false, "dodge": false, "first_only": args.has("--first"), "first_aid": 0, "set": {}}
	for prefix in ["--bot-god=", "--bot-dodge=", "--bot="]:
		if mode.begins_with(prefix):
			# 只认等号后面到空格为止的那一截。int() 会把整串里的数字都抠出来拼上，"2 --seed=1" 会变成 21
			options.runs = maxi(1, mode.trim_prefix(prefix).split(" ")[0].to_int())
			options.immortal = prefix == "--bot-god="
			options.dodge = prefix == "--bot-dodge="
			break
	for other in args:
		if other.begins_with("--first-aid="):
			options.first_aid = int(other.trim_prefix("--first-aid="))
		elif other.begins_with("--seed="):
			options.seed = int(other.trim_prefix("--seed="))
		elif other.begins_with("--set="):
			var kv: PackedStringArray = other.trim_prefix("--set=").split("=")
			if kv.size() == 2:
				options.set[kv[0]] = kv[1]
	return options


## 换一屏。多半是某个按钮松开的那一刻调过来的，所以等这一帧的输入处理完再换，
## 不在按钮还在处理鼠标的时候把界面拆掉。Godot 自己的换场景也是这么做的。
static func goto(screen: String, args: Dictionary = {}) -> void:
	me.call_deferred("_goto", screen, args)


func _goto(screen: String, args: Dictionary) -> void:
	get_tree().paused = false
	var old := get_child_count() - 1
	while old >= 0:
		var child := get_child(old)
		remove_child(child)
		child.queue_free()
		old -= 1
	var node: Node = null
	match screen:
		"main_menu":
			node = MainMenu.new()
		"market":
			node = Market.new()
		"world_map":
			node = WorldMap.new()
		"battle":
			node = Battle.new(args)
		_:
			push_error("没有这一屏：" + screen)
	if node is Control:
		# 界面类的一屏挂在普通节点下不会撑满画面，给它垫一层
		var layer := CanvasLayer.new()
		layer.add_child(node)
		node = layer
	if node != null:
		add_child(node)


## 现在显示着的那一屏。
static func current() -> Node:
	var top: Node = me.get_child(me.get_child_count() - 1)
	return top.get_child(0) if top is CanvasLayer else top


## 开窗逐屏截图，存到 user://shots/<名字>.png，截完退出。
## 用的是另一份存盘路径，不碰真存盘。only 给了名字就只截那一屏。
func _shoot(only: String) -> void:
	Game.save_path = "user://shot_save.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://shots"))
	for shot in SHOTS:
		if only == "" or shot == only:
			await _shoot_one(shot)
	get_tree().quit()


func _shoot_one(shot: String) -> void:
	Game.new_game()
	Game.batteries = 87
	Game.inv.add("first_aid", 2, true)
	Game.inv.add("essence", 7, true)
	Game.stash = {"wire": 3, "hide": 2, "copper": 1}
	Game.docs.assign(["doc_e1", "doc_e2", "doc_m3"])
	var market: Market = null
	var battle: Battle = null
	# 刷取局的样子：得在进图之前就是已通关的档
	if shot == "farm":
		Game.cleared["east_ruins"] = true
	match shot:
		"menu":
			goto("main_menu")
		"market", "talk", "shop", "shop_sell", "shop_medic", "docs", "upgrade", "stash":
			goto("market")
			await get_tree().process_frame
			market = get_child(0)
		"map":
			goto("world_map")
		_:
			goto("battle")
			await get_tree().process_frame
			battle = get_child(0)
			if shot != "monologue":
				battle.modal.close()
	match shot:
		"talk":
			market.player.global_position = Vector2(760, 470)
			market._talk("laomo")
		"shop":
			market.modal.open(ShopPanel.new(market, "laomo"))
		"shop_sell":
			var shop := ShopPanel.new(market, "laomo")
			market.modal.open(shop)
			shop._switch("sell")
		"shop_medic":
			market.modal.open(ShopPanel.new(market, "medic"))
		"docs":
			market.modal.open(DocumentsPanel.new(market))
		"upgrade":
			market.modal.open(UpgradePanel.new(market))
		"stash":
			market.modal.open(StashPanel.new(market))
		"loot":
			# 教学房的怪都倒在地上，罗兰站在掉落旁边
			while not battle.room.enemies.is_empty():
				battle.room.enemies[0].take_damage(100000.0)
			var drops := battle.room.pickups()
			if not drops.is_empty():
				battle.player.global_position = drops[0].global_position - Vector2(50, 0)
		"telegraph":
			# 野猪蓄力的样子：亮出要冲的那条路
			battle.enter_room("r2", "right")
			for e in battle.room.enemies:
				if e.def.has("charge"):
					e.rush_dir = Vector2(-1, 0.35).normalized()
					e._begin("windup")
					e.state_left = 9.0
			battle.player.global_position = Vector2(330, 620)
		"berserk":
			# 裂变熊狂暴的样子：血掉到四分之一以下，身子涨红
			battle.enter_room("r4", "right")
			var bear: Enemy = battle.room.enemies[0]
			bear.take_damage(bear.hp * 0.9)
			battle.player.global_position = Vector2(330, 620)
		"farm":
			battle.enter_room("r3", "right")
		"boss":
			battle.enter_room("r5", "right")
			battle.modal.close()
		"hidden":
			battle.enter_room("hidden", "up")
		"inventory":
			battle.modal.show_inventory()
		"pause":
			battle.modal.show_pause()
		"win":
			battle.enter_room("r5", "right")
			battle.modal.close()
			battle._finish(true)
		"death":
			battle.player.take_damage(99999.0)
	await get_tree().create_timer(0.6).timeout
	var image := get_viewport().get_texture().get_image()
	var err := image.save_png("user://shots/%s.png" % shot)
	print("截图 %s：%s" % [shot, error_string(err)])
