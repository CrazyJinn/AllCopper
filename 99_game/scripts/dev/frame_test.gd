class_name FrameTest
extends RefCounted
## 要真的跑几帧才查得出的东西，无头下也能跑。
## 前半段查机制：移动、翻滚、射击、怪的打法、暂停、过门、死亡结算。
## 后半段照着玩家的真实操作把整个循环走一遍：按键与鼠标都从输入队列进，按钮真的点，对话真的按空格翻。

const NAMES := {"laomo": "老莫", "medic": "流浪女医", "scavenger_boy": "拾荒少年"}

var failures: Array[String] = []
var tree: SceneTree
var window: Window
var _mouse_at := Vector2.ZERO


func run(main: Node) -> Array[String]:
	tree = main.get_tree()
	window = tree.root
	Game.save_path = "user://selftest_save.json"
	Game.new_game()

	var battle := Battle.new({})
	main.add_child(battle)
	var p := battle.player
	ok(battle.modal._current is DialogueBox and tree.paused, "首通进图应放着独白，游戏暂停")
	await _hold(KEY_SPACE)
	ok(not tree.paused and battle.modal._current == null, "独白按空格放完应继续，实得 暂停 %s、%s" % [tree.paused, str(battle.modal._current)])
	ok(p.roll_left <= 0.0 and not p.invulnerable, "按空格放完独白，罗兰不该顺势翻滚")

	var x0 := p.global_position.x
	Input.action_press("move_right")
	await _frames(30)
	Input.action_release("move_right")
	ok(p.global_position.x > x0 + 60.0, "按住 D 三十帧应向右走出一段，实得 %.0f" % (p.global_position.x - x0))
	p.start_roll()
	ok(p.invulnerable, "翻滚一开始应无敌")
	await _frames(30)
	ok(not p.invulnerable, "翻滚结束后应恢复能被命中")

	# 鼠标指到第一只怪身上，按住左键打
	var rat: Enemy = battle.room.enemies[0]
	_aim_at(rat.global_position)
	_shoot(true)
	await _frames(20)
	_shoot(false)
	ok(p.ammo < p._mag(), "打过枪弹匣应少子弹")
	# 子弹飞到怪身上要一会儿，盯着看它挨打的那一下有没有闪
	var seen_flash := false
	for i in 120:
		await _frames(1)
		seen_flash = seen_flash or rat._block.modulate.r > 1.0
		if rat.hp < float(rat.def.hp) and seen_flash:
			break
	ok(rat.hp < float(rat.def.hp), "指到怪按住左键应打中它，血量 %.0f/%.0f" % [rat.hp, float(rat.def.hp)])
	ok(seen_flash, "怪被打中时应闪一下")
	await _tap(KEY_R)
	await _frames(2)
	ok(p.reloading, "按 R 应开始换弹")
	await _frames(100)
	ok(p.ammo == p._mag() and not p.reloading, "换弹完弹匣应满，实得 %d" % p.ammo)

	var shield0 := p.shield
	p.global_position = rat.global_position - Vector2(110, 0)
	await _frames(90)
	ok(p.shield < shield0 or p.hp < p.max_hp or p.poison_left > 0.0, "辐射巨鼠凑近应打得到人")
	if p.poison_left > 0.0:
		var hp_before := p.hp
		await _frames(60)
		ok(p.hp < hp_before - 1.0, "中毒应持续掉血")

	var hurt := p.hp
	await _tap(KEY_2)
	ok(Game.inv.count_of("biscuit") == 1 and p.hp > hurt, "按 2 应吃掉一块压缩饼干回血")
	await _tap(KEY_Q)
	ok(p.grenade_cd > 0.0, "按 Q 应扔出手雷")

	_kill_all(battle)
	await _frames(3)
	var drops := battle.room.pickups()
	ok(drops.size() >= 3, "怪死后地上应有掉落，实得 %d" % drops.size())
	# 掉落都挪到脚边，按一下 F 应该全捡走
	for pk in drops:
		pk.global_position = p.global_position + Vector2(20, 0)
	await _frames(3)
	ok(battle.hud.hint_label.text == "F  拾取 %d 件" % drops.size(), "脚边有好几样东西时提示应写着拾取几件，实得「%s」" % battle.hud.hint_label.text)
	await _tap(KEY_F)
	ok(battle.room.pickups().is_empty(), "按一下 F 应把脚边的东西都捡了")

	var door: Door = battle.room._doors[0]
	p.global_position = door.position + door.block_size / 2.0
	p.velocity = Vector2.ZERO
	await _frames(12)
	ok(battle.room.def.id == "r2", "走进开着的门洞应换到下一间房，实得 %s" % battle.room.def.id)

	var enemy: Enemy = battle.room.enemies[0]
	var epos := enemy.global_position
	battle.modal.show_pause()
	ok(tree.paused, "暂停应停下游戏")
	await _frames(20)
	ok(enemy.global_position == epos, "暂停时怪不该动")
	battle.modal.close()
	ok(not tree.paused, "关掉暂停应继续")
	await _frames(20)
	ok(enemy.global_position != epos, "继续后怪应接着动")
	ok(Game.raid.time > 0.5, "局里的计时应在走，实得 %.1f 秒" % Game.raid.time)

	# 骨翼鸦俯冲前要先蓄力站住
	battle.enter_room("r3", "right")
	await _frames(2)
	var crow: Enemy = null
	for e in battle.room.enemies:
		if e.def.has("dive"):
			crow = e
	var windup_seen := false
	if crow == null:
		ok(false, "第三间房里应有骨翼鸦")
	for i in 90:
		if crow == null or crow.state == "rush":
			break
		windup_seen = windup_seen or crow.state == "windup"
		await _frames(1)
	ok(windup_seen, "骨翼鸦俯冲前应先蓄力")

	p.take_damage(99999.0)
	await _frames(3)
	ok(battle.over and battle.modal._current is ResultPanel, "死亡应弹出结算画面")
	ok(tree.paused, "结算画面出来后游戏应停下")
	_drop(main, battle)

	await _walkthrough()
	return failures


## 从主菜单开始，照着玩家会做的事把集市、进图、结算、回城、再进图走一遍。
func _walkthrough() -> void:
	Main.goto("main_menu")
	await _frames(2)
	# 有存盘时点「开始」要点两下，第一下只是警告
	Game.batteries = 5
	Game.save()
	await _click(_find(Main.current(), "开始"))
	ok(Main.current() is MainMenu, "有存盘时点一下「开始」不该开新档，实得 %s" % Main.current().get_class())
	ok(_find(Main.current(), "再点一次", true) != null, "有存盘时第一下「开始」应变成警告")
	await _click(_find(Main.current(), "再点一次", true))
	ok(Main.current() is Market and Game.batteries == 0, "第二下「开始」才开新档，实得 %s、%d 电池" % [Main.current().get_class(), Game.batteries])
	var market: Market = Main.current()
	Game.batteries = 300
	Game.inv.add("essence", 3, true)

	await _talk(market, "laomo", NpcMenuPanel)
	await _click(_find(_panel(market, NpcMenuPanel), "交易"))
	await _trade(market)
	await _stash(market)
	await _inventory(market)
	# 电池不够时，女医的「买」该是灰的
	Game.batteries = 0
	await _talk(market, "medic", ShopPanel)
	await _medic_broke(market)
	Game.batteries = 213
	await _talk(market, "medic", ShopPanel)
	await _medic(market)
	await _talk(market, "scavenger_boy", null, true)

	await _talk(market, "laomo", NpcMenuPanel)
	await _click(_find(_panel(market, NpcMenuPanel), "强化"))
	await _upgrade(market)

	await _enter_stage()
	var battle: Battle = Main.current()
	await _frames(2)
	ok(battle != null and Game.raid.first and battle.modal._current is DialogueBox, "首通进图应放着独白")
	await _click(battle.modal._current)
	ok(not tree.paused and not battle.modal.busy, "独白点一下应放完")
	ok(battle.player.ammo == battle.player._mag() and battle.player.roll_left <= 0.0, "点掉独白，罗兰不该顺势开枪或翻滚，实得弹匣 %d" % battle.player.ammo)

	await _tap(KEY_ESCAPE)
	ok(_panel(battle, PausePanel) != null and tree.paused, "按 Esc 应出暂停菜单")
	await _click(_find(_panel(battle, PausePanel), "继续"))
	ok(battle.modal._current == null and not tree.paused, "点「继续」应回到战斗")
	await _tap(KEY_ESCAPE)
	await _click(_find(_panel(battle, PausePanel), "放弃本局"))
	var lost: ResultPanel = _panel(battle, ResultPanel)
	ok(battle.over and lost != null and not Game.last_result.won and tree.paused, "点「放弃本局」应按死亡结算")
	await _click(_find(lost, "回集市"))
	await _frames(2)
	ok(Main.current() is Market and not tree.paused, "点「回集市」应回到集市")

	await _enter_stage()
	var win: Battle = Main.current()
	await _frames(2)
	await _hold(KEY_SPACE)
	win.enter_room("r5", "right")
	await _frames(2)
	ok(win.modal._current is DialogueBox and tree.paused, "进 Boss 房应放门前那处演出")
	await _hold(KEY_SPACE)
	_kill_all(win)
	await _frames(2)
	var won: ResultPanel = _panel(win, ResultPanel)
	ok(win.over and won != null and Game.last_result.won and Game.last_result.first, "杀掉头目应通关并出结算")
	ok('"east_ruins": true' in FileAccess.get_file_as_string(Game.save_path), "结算完就该存盘，不用等到回集市")
	await _click(_find(won, "回集市"))
	await _frames(2)
	market = Main.current()
	ok(market is Market and market.modal._current is DialogueBox and tree.paused, "首通后回到集市应放撤离后的演出")
	await _hold(KEY_SPACE)
	ok(market.modal._current == null and not tree.paused and Game.seen.get("leave:east_ruins", false), "演出放完应能走动")

	await _enter_stage()
	await _frames(2)
	var farm: Battle = Main.current()
	ok(farm != null and not farm.modal.busy and not Game.raid.first, "通关后再进城东废墟是刷取局，没有演出")

	# 前面都是瞬移加一击必杀。最后让不死的机器人用真实的走位、瞄准、射击、过门把两种局各打通一遍
	seed(20261230)
	Game.new_game()
	var bot := Bot.new()
	for mode in ["首通", "刷取"]:
		var raid: Dictionary = await bot.play_once(tree, mode == "刷取")
		ok(raid.won and raid.home and not raid.stuck, "不死机器人应能把%s局从头打通并回到集市，实得 %s" % [mode, bot.line(mode, 1, raid)])
	ok(Game.cleared.get("east_ruins", false), "机器人打通之后这一关应是已通关")


## 和一个人说话：按 F 出对话框，按空格或点一下说完。after 是说完该出的面板，空表示什么都不出。
func _talk(market: Market, id: String, after: GDScript, by_click := false) -> void:
	for spot in market._spots:
		if spot.id == id:
			var block: Wall = spot.node
			market.player.global_position = block.position + block.block_size / 2.0 + Vector2(0, 80)
	await _frames(3)
	ok(market.hint_label.text != "", "站在%s正下方应提示按 F" % NAMES[id])
	await _tap(KEY_F)
	await _frames(2)
	var box: DialogueBox = market.modal._current
	ok(box != null and tree.paused, "按 F 和%s说话应出对话框并暂停" % NAMES[id])
	if box != null:
		ok(box._name_label.text == NAMES[id] and box._text_label.text != "", "对话框上应写着%s的名字和台词" % NAMES[id])
	if by_click:
		await _click(box)
	else:
		await _hold(KEY_SPACE)
	if after == null:
		ok(market.modal._current == null and not tree.paused, "和%s说完话应回到走动" % NAMES[id])
		return
	ok(_panel(market, after) != null and tree.paused, "和%s说完话应出%s" % [NAMES[id], after.get_global_name()])


func _trade(market: Market) -> void:
	var shop: ShopPanel = _panel(market, ShopPanel)
	if shop == null or shop.vendor != "laomo":
		ok(false, "点「交易」应出老莫的商店")
		return
	var buy_tab := _find(shop, "买") as Button
	var sell_tab := _find(shop, "卖") as Button
	ok(buy_tab.button_pressed and not sell_tab.button_pressed, "商店一打开应停在「买」页签")
	await _click(sell_tab)
	ok(shop._tab == "sell" and sell_tab.button_pressed and not buy_tab.button_pressed, "点「卖」应切到卖东西")
	await _click(_row_button(shop, "怪物精粹", "卖一个"))
	ok(Game.batteries == 301 and Game.inv.count_of("essence") == 2, "点「卖一个」应卖掉一个精粹，实得 %d 电池、%d 个" % [Game.batteries, Game.inv.count_of("essence")])
	await _click(_row_button(shop, "怪物精粹", "全卖"))
	ok(Game.batteries == 303 and Game.inv.count_of("essence") == 0, "点「全卖」应卖掉剩下的精粹，实得 %d 电池" % Game.batteries)
	await _click(buy_tab)
	ok(shop._tab == "buy" and buy_tab.button_pressed, "点「买」应切回买东西")
	await _click(_row_button(shop, "拾荒者的工具包", "买"))
	ok(Game.equipment == "tool_bag" and Game.capacity() == 16 and Game.batteries == 243, "点「买」应买下并背上工具包，实得 %s、%d 格、%d 电池" % [Game.equipment, Game.capacity(), Game.batteries])
	ok(_row_button(shop, "拾荒者的工具包", "买") == null, "买下的装备不该还能再买一次")
	await _click(_row_button(shop, "《", "买"))
	ok(Game.docs.size() == 1 and Game.batteries == 213, "点「买」应买下文献，实得 %d 篇、%d 电池" % [Game.docs.size(), Game.batteries])
	await _click(_find(shop, "关闭"))
	ok(market.modal._current == null and not tree.paused, "点「关闭」应收起商店")


func _stash(market: Market) -> void:
	for spot in market._spots:
		if spot.kind == "stash":
			var block: Wall = spot.node
			market.player.global_position = block.position + block.block_size / 2.0 + Vector2(0, 90)
	await _frames(3)
	ok(market.hint_label.text != "", "站在仓库棚正下方应提示按 F")
	await _tap(KEY_F)
	var stash: StashPanel = _panel(market, StashPanel)
	if stash == null:
		ok(false, "对着仓库棚按 F 应出仓库")
		return
	await _click(_find(stash._bag, "压缩饼干×2"))
	ok(Game.stash.get("biscuit", 0) == 2 and Game.inv.count_of("biscuit") == 0, "点背包里的饼干应整格存进仓库")
	await _click(_find(stash._store, "压缩饼干×2"))
	ok(not Game.stash.has("biscuit") and Game.inv.count_of("biscuit") == 2, "点仓库里的饼干应拿回背包")
	await _tap(KEY_F)
	ok(market.modal._current == null and not tree.paused, "再按 F 应收起仓库")
	await _tap(KEY_F)
	ok(_panel(market, StashPanel) != null and tree.paused, "又按 F 应再打开仓库")
	await _click(_find(_panel(market, StashPanel), "离开"))
	ok(market.modal._current == null and not tree.paused, "点「离开」应收起仓库")


func _inventory(market: Market) -> void:
	await _tap(KEY_I)
	var inv: InventoryPanel = _panel(market, InventoryPanel)
	if inv == null:
		ok(false, "按 I 应出背包")
		return
	await _click(_find(inv, "压缩饼干\n×2"))
	ok(inv.selected >= 0 and inv._info.text.begins_with("压缩饼干"), "点一格应选中它并显示说明")
	await _click(_find(inv, "丢弃一件"))
	ok(Game.inv.count_of("biscuit") == 1, "点「丢弃一件」应少一块饼干")
	await _click(_find(inv, "绑到 3"))
	ok(Game.hotbar[2] == "biscuit", "点「绑到 3」应把饼干绑到第三格")
	await _tap(KEY_I)
	ok(market.modal._current == null and not tree.paused, "再按 I 应收起背包")
	await _tap(KEY_B)
	ok(_panel(market, InventoryPanel) != null and tree.paused, "按 B 也应打开背包")
	await _tap(KEY_ESCAPE)
	ok(market.modal._current == null and not tree.paused, "按 Esc 应收起背包")

	await _tap(KEY_J)
	ok(_panel(market, DocumentsPanel) != null, "按 J 应出文献界面")
	await _tap(KEY_J)
	ok(market.modal._current == null and not tree.paused, "再按 J 应收起文献界面")


func _medic_broke(market: Market) -> void:
	var shop: ShopPanel = _panel(market, ShopPanel)
	if shop == null:
		ok(false, "和流浪女医说完话应出她的商店")
		return
	var b := _row_button(shop, "急救针", "买")
	ok(b != null and b.disabled, "电池不够时「买」应是灰的")
	await _click(b)
	ok(Game.inv.count_of("first_aid") == 0, "买不起时点「买」不该买到东西")
	await _click(_find(shop, "关闭"))
	ok(market.modal._current == null and not tree.paused, "点「关闭」应收起商店")


func _medic(market: Market) -> void:
	var shop: ShopPanel = _panel(market, ShopPanel)
	if shop == null or shop.vendor != "medic":
		ok(false, "和流浪女医说完话应出她的商店")
		return
	ok(_find(shop, "卖") == null, "女医那里没有卖的页签")
	await _click(_row_button(shop, "急救针", "买"))
	ok(Game.inv.count_of("first_aid") == 1 and Game.batteries == 205, "在女医处点「买」应买到急救针，实得 %d 个、%d 电池" % [Game.inv.count_of("first_aid"), Game.batteries])
	await _click(_find(shop, "关闭"))
	ok(market.modal._current == null and not tree.paused, "点「关闭」应收起商店")


func _upgrade(market: Market) -> void:
	var upgrade: UpgradePanel = _panel(market, UpgradePanel)
	if upgrade == null:
		ok(false, "点「强化」应出强化界面")
		return
	await _click(_row_button(upgrade, "生命上限", "强化"))
	ok(Game.upgrades.hp == 1 and Game.batteries == 195, "点「强化」应升一级生命上限，实得 %d 级、%d 电池" % [Game.upgrades.hp, Game.batteries])
	await _click(_find(upgrade, "离开"))
	ok(market.modal._current == null and not tree.paused, "点「离开」应收起强化界面")


## 从集市右边的路口走到大地图，点城东废墟进图。
func _enter_stage() -> void:
	var market: Market = Main.current()
	market.player.global_position = Vector2(1800, 540)
	await _frames(2)
	Input.action_press("move_right")
	await _frames(30)
	Input.action_release("move_right")
	ok(Main.current() is WorldMap, "从右边的路口走出去应到大地图，实得 %s" % Main.current().get_class())
	await _click(_find(Main.current(), "城东废墟", true))
	await _frames(2)
	ok(Main.current() is Battle, "在大地图上点城东废墟应进图，实得 %s" % Main.current().get_class())


## 盖在某一屏上的面板，不是想要的那个就返回空。
func _panel(screen: Node, want: GDScript) -> Variant:
	var current: Control = screen.modal._current
	return current if current != null and current.get_script() == want else null


func _find(root: Node, text: String, prefix := false) -> Control:
	return _search(root, func(n: Node) -> bool:
		return n is Button and (n.text.begins_with(text) if prefix else n.text == text))


## 某一行里的按钮。行以 row_text 开头，按钮的文字以 button_text 开头。
func _row_button(root: Node, row_text: String, button_text: String) -> Button:
	return _search(root, func(n: Node) -> bool:
		if not (n is Button) or not n.text.begins_with(button_text):
			return false
		for sibling in n.get_parent().get_children():
			if sibling is Label:
				return sibling.text.begins_with(row_text)
		return false) as Button


func _search(root: Node, what: Callable) -> Control:
	if root == null:
		return null
	if what.call(root):
		return root as Control
	for child in root.get_children():
		var hit := _search(child, what)
		if hit != null:
			return hit
	return null


func ok(cond: bool, what: String) -> void:
	if not cond:
		failures.append(what)


func _kill_all(battle: Battle) -> void:
	while not battle.room.enemies.is_empty():
		battle.room.enemies[0].take_damage(100000.0)


func _drop(main: Node, node: Node) -> void:
	tree.paused = false
	main.remove_child(node)
	node.free()


func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame


# ---- 输入 ----
# 都从 Input 的队列进，和操作系统送来的事件走同一条路，塞事件的时机也一样：
# 一帧的开头、物理步进之前。在物理步的半中间塞，按下要晚一步才被认出来。
# 按下与抬起之间至少隔两帧，靠 Input 的按下状态判定的操作（翻滚、射击、手雷）才认得出按过。

## 按一下就松开。
func _tap(keycode: Key) -> void:
	await _frame_start()
	_press(keycode, true)
	await _frames(2)
	_press(keycode, false)
	await _frames(1)


## 按住若干帧再松开。
func _hold(keycode: Key, frames := 6) -> void:
	await _frame_start()
	_press(keycode, true)
	await _frames(frames)
	_press(keycode, false)
	await _frames(1)


func _frame_start() -> void:
	await tree.process_frame


func _press(keycode: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


## 把鼠标挪到视口的某个位置。位置用视口坐标。
## 事件之外还要挪真实指针：开了窗口时游戏瞄准读的是操作系统里的指针位置，不认合成的事件。
func _aim_at(at: Vector2) -> void:
	_mouse_at = window.get_final_transform() * at
	Input.warp_mouse(_mouse_at)
	var ev := InputEventMouseMotion.new()
	ev.position = _mouse_at
	ev.global_position = _mouse_at
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


## 左键按下或松开。先挪鼠标再按。
func _shoot(held: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = held
	ev.position = _mouse_at
	ev.global_position = _mouse_at
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


## 把鼠标挪到一块界面上，按一下左键再松开。等界面排好版再量位置。
func _click(control: Control) -> void:
	if control == null:
		return
	await _frames(2)
	_aim_at(control.get_global_rect().get_center())
	_shoot(true)
	await _frames(2)
	_shoot(false)
	await _frames(2)
