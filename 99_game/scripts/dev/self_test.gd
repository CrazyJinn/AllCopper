class_name SelfTest
extends RefCounted
## 无头自检。启动时带 `-- --selftest` 就跑，交回失败项的清单。
## 这里是不用跑帧的那一段：数据、背包、一局的账、买卖与强化、存盘，再照着八条验收标准在逻辑层面走一遍。
## 按键与鼠标的真实走查在 FrameTest。不连真存盘：存盘路径在跑之前换成另一份。

var failures: Array[String] = []


func run(main: Node) -> Array[String]:
	seed(20261229)
	Game.save_path = "user://selftest_save.json"
	if FileAccess.file_exists(Game.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	_run("数据", _check_data)
	_run("背包", _check_inventory)
	_run("一局的账", _check_raid)
	_run("强化", _check_upgrade)
	_run("战斗", _check_battle.bind(main))
	_run("集市", _check_market.bind(main))
	_run("八条验收", _check_acceptance.bind(main))
	_run("存盘", _check_save)
	_run("主菜单", _check_screen.bind(main))
	return failures


## 跑一项检查。检查中途出了脚本错，Godot 只打印不抛出，所以每项检查跑完要交回真。
func _run(check_name: String, check: Callable) -> void:
	if check.call() != true:
		failures.append("「%s」这项检查中途出错，没跑完" % check_name)


func ok(cond: bool, what: String) -> void:
	if not cond:
		failures.append(what)


func _check_data() -> bool:
	ok(DB.items.size() == 10, "物品应有十种，实得 %d" % DB.items.size())
	ok(DB.enemies.size() == 5, "怪物应有五种")
	ok(DB.documents.size() == 12, "文献应有十二篇")
	for d in DB.stage.doc_pool:
		ok(DB.documents.has(d), "文献池里的 %s 不存在" % d)
		ok(DB.documents[d].source == "pool", "%s 应标成 pool" % d)
	for room in DB.stage.rooms:
		for exit in room.exits:
			var found := false
			for r in DB.stage.rooms:
				found = found or r.id == exit.to
			ok(found, "%s 的出口指向不存在的房间 %s" % [room.id, exit.to])
		for e in room.first:
			ok(DB.enemies.has(e), "%s 的首通刷怪里有不存在的 %s" % [room.id, e])
	return true


func _check_inventory() -> bool:
	var inv := Inventory.new()
	inv.capacity = 3
	ok(inv.add("essence", 7) == 7 and inv.slots.size() == 2, "精粹一堆五个，七个应占两格")
	ok(inv.add("biscuit", 3) == 3, "压缩饼干应放得下")
	ok(inv.add("wire", 1) == 0, "背包满了就不该再放")
	inv.mark_brought()
	inv.add("essence", 3)
	ok(inv.remove("essence", 6) == 6, "应拿走六个精粹")
	var s: Dictionary = inv.settle(true)
	ok(s.picked.get("essence", 0) == 2, "拿东西应先拿本局拾取的")
	ok(inv.count_of("essence") == 2, "通关后背包应回到进图前状态")
	ok(s.picked.get("biscuit", 0) == 0, "随身带来没动的东西不算本局拾取")

	var dead := Inventory.new()
	dead.capacity = 3
	dead.add("biscuit", 2)
	dead.mark_brought()
	dead.add("wire", 2)
	var d: Dictionary = dead.settle(false)
	ok(d.lost.get("wire", 0) == 2, "死亡时本局拾取应丢")
	ok(dead.count_of("biscuit") == 2 and dead.slots.size() == 1, "死亡时随身的还在")
	return true


func _check_raid() -> bool:
	Game.new_game()
	ok(Game.inv.count_of("biscuit") == 2 and Game.batteries == 0, "新档应是两块压缩饼干、零个电池")
	Game.start_raid("east_ruins")
	ok(Game.raid.first, "第一次进城东废墟应是首通局")
	Game.inv.add("essence", 4)
	Game.inv.add("notebook", 1)
	Game.inv.add("wire", 1)
	Game.raid.batteries = 7
	Game.raid.kills = 9
	Game.raid.docs.append("doc_e2")
	var win: Dictionary = Game.finish_raid(true)
	ok(win.won and win.first and win.kills == 9, "通关的账应记着首通与击杀")
	ok(win.batteries == 17, "首通应得十个奖励加局里捡的七个，实得 %d" % win.batteries)
	ok(Game.stash.get("essence", 0) == 4 and Game.stash.get("notebook", 0) == 1, "本局拾取应进仓库")
	ok(Game.docs.has("doc_e1") and Game.docs.has("doc_e2"), "泡水笔记本与局里的文献应被收录")
	ok(win.docs.size() == 2, "结算画面应列出这一局收到的文献")
	ok(Game.inv.count_of("biscuit") == 2 and Game.inv.slots.size() == 1, "背包应回到进图前状态")
	ok(Game.cleared.get("east_ruins", false), "通关后应记下城东废墟已通关")

	Game.start_raid("east_ruins")
	ok(not Game.raid.first, "通关后再进应是刷取局")
	Game.inv.add("wire", 2)
	Game.raid.batteries = 3
	Game.raid.docs.append("doc_e3")
	var lose: Dictionary = Game.finish_raid(false)
	ok(not lose.won and lose.lost.get("wire", 0) == 2, "死亡时本局拾取应丢")
	ok(lose.lost_batteries == 3 and Game.batteries == 17, "死亡时局里捡的电池应丢，钱包不动")
	ok(not Game.docs.has("doc_e3"), "死在半路的文献不算收集到")
	ok(Game.stash.get("wire", 0) == 1, "仓库不该多出死亡那局的东西")
	return true


func _check_upgrade() -> bool:
	Game.batteries = 100
	ok(Game.upgrade_cost("hp") == 10, "强化第一级应花十个")
	ok(Game.upgrade("hp") and Game.max_hp() == 140, "强化一级生命上限应变一百四十")
	ok(Game.upgrade_cost("hp") == 20, "强化第二级应花二十个")
	Game.upgrade("absorb")
	ok(is_equal_approx(Game.shield_absorb(), 0.35), "强化一级护盾吸收率应是三成五")
	Game.batteries = 1000
	Game.inv.add("tool_bag", 1)
	Game.equipment = "tool_bag"
	Game.refresh_capacity()
	ok(Game.capacity() == 16, "工具包应让背包多四格")
	for i in 10:
		Game.upgrade("slots")
	ok(Game.upgrades.slots == 5 and Game.capacity() == 26, "背包容量强化满级后应是二十六格")
	return true


func _kill_all(battle: Battle) -> void:
	while not battle.room.enemies.is_empty():
		battle.room.enemies[0].take_damage(100000.0)


func _check_battle(main: Node) -> bool:
	Game.new_game()
	var battle := Battle.new({})
	main.add_child(battle)
	var tree := battle.get_tree()
	ok(battle.room.def.id == "r1" and battle.room.enemies.size() == 3, "首通进图应是教学房，三只辐射巨鼠")
	ok(battle.modal.busy and tree.paused, "进图时应放着首通的独白，游戏暂停")
	_finish_dialogue(battle)
	ok(not tree.paused and not battle.modal.busy, "对话放完应继续")

	var p: Player = battle.player
	var hp0 := p.hp
	p.take_damage(30.0)
	ok(is_equal_approx(p.hp, hp0 - 21.0) and is_equal_approx(p.shield, 21.0), "三十点伤害应三成由护盾承受")
	p.take_damage(8.0, true)
	ok(p.poison_left > 0.0 and is_equal_approx(p.hp, hp0 - 21.0), "上毒不应立刻掉血")
	p.start_roll()
	p.take_damage(50.0)
	ok(is_equal_approx(p.hp, hp0 - 21.0), "翻滚期间应无敌")
	ok(not Game.raid.no_hit, "被命中后这一局不再是无伤")

	_kill_all(battle)
	ok(Game.raid.kills == 3 and battle.room.is_cleared, "三只都死才算清场")
	ok(battle.room._doors.size() == 1 and battle.room._doors[0].opened, "清场后应开门")
	var drops := battle.room.pickups()
	ok(drops.size() >= 3, "怪死后地上应有掉落，实得 %d" % drops.size())
	ok(drops[0].take() != "" and Game.inv.count_of("essence") >= 1, "按 F 应能拾取")

	battle.enter_room("r3", "right")
	ok(battle.room.enemies.size() == 3 and battle.room._doors.size() == 2, "第三间房应有两个出口")
	_kill_all(battle)
	ok(battle.room._doors[0].opened and not battle.room._doors[1].opened, "受过伤就不开隐藏门")

	Game.raid.no_hit = true
	battle.enter_room("r3", "right")
	_kill_all(battle)
	ok(battle.room._doors[1].opened, "无伤应开隐藏门")
	battle.enter_room("hidden", "up")
	var chests := battle.room.pickups()
	ok(chests.size() == 1 and chests[0].kind == "chest", "隐藏房里应只有一个宝箱")
	battle.open_chest(chests[0])
	ok(Game.raid.batteries == 5, "宝箱里应有五个纽扣电池")
	ok(battle.room.pickups().size() == 2, "首通局的宝箱应给泡水笔记本与急救针")
	for pk in battle.room.pickups():
		pk.take()
	ok(Game.inv.count_of("notebook") == 1 and Game.inv.count_of("first_aid") == 1, "宝箱里的东西应能拾取")

	battle.enter_room("r4", "right")
	var bear: Enemy = battle.room.enemies[0]
	ok(is_equal_approx(bear.shield, 30.0), "裂变熊应带三十点护盾")
	battle.throw_grenade(bear.global_position)
	ok(bear.shield == 0.0, "电磁手雷应打空护盾")
	_kill_all(battle)
	battle.enter_room("r5", "right")
	ok(battle.modal.busy, "进 Boss 房应放着独白")
	_finish_dialogue(battle)
	var boss: Enemy = battle.room.enemies[0]
	boss.take_damage(500.0)
	ok(battle.room.enemies.size() == 4, "头目半血应召唤三只辐射巨鼠")
	_kill_all(battle)
	ok(battle.over and Game.last_result.won and Game.last_result.first, "杀掉头目应通关")
	ok(Game.cleared.get("east_ruins", false) and not Game.in_raid(), "通关应记档并结束这一局")
	ok(Game.stash.get("notebook", 0) == 1 and Game.docs.has("doc_e1"), "带出来的泡水笔记本应进仓库并收录文献")
	main.remove_child(battle)
	battle.free()
	tree.paused = false

	var farm := Battle.new({})
	main.add_child(farm)
	ok(not Game.raid.first and not farm.modal.busy, "刷取局没有剧情演出")
	farm.enter_room("r2", "right")
	var n := farm.room.enemies.size()
	var kinds := {}
	for e in farm.room.enemies:
		kinds[e.def.id] = true
	ok(n >= 4 and n <= 6 and kinds.size() <= 2, "刷取局的普通房应有四到六只怪、至多两种，实得 %d 只 %d 种" % [n, kinds.size()])
	farm.use_hotbar(1)
	ok(Game.inv.count_of("biscuit") == 1, "用快捷栏应消耗一个压缩饼干")
	farm.use_hotbar(2)
	ok(Game.inv.count_of("biscuit") == 1, "空的快捷栏格不应消耗")
	farm.player.take_damage(99999.0)
	ok(farm.over and not Game.last_result.won and Game.batteries == 15, "死亡应结算，钱包不动")
	main.remove_child(farm)
	farm.free()
	tree.paused = false
	return true


func _check_market(main: Node) -> bool:
	Game.new_game()
	var market := Market.new()
	main.add_child(market)
	ok(market._spots.size() == 4, "集市应有三个 NPC 与一个仓库棚")
	ok(Game.has_save(), "回到集市应自动存盘")

	Game.batteries = 200
	Game.inv.add("essence", 3, true)
	Game.stash["wire"] = 2
	var shop := ShopPanel.new(market, "laomo")
	market.modal.open(shop)
	shop._sell("essence", 3)
	shop._sell("wire", 2)
	ok(Game.batteries == 205 and not Game.stash.has("wire") and Game.inv.count_of("essence") == 0, "卖东西应换到电池，实得 %d" % Game.batteries)
	shop._buy("tool_bag")
	ok(Game.equipment == "tool_bag" and Game.capacity() == 16 and Game.batteries == 145, "买下工具包应背上，容量多四格，实得 %d" % Game.batteries)
	shop._buy_doc("doc_m3")
	ok(Game.docs.has("doc_m3") and Game.batteries == 115, "买下的文献应收录，实得 %d" % Game.batteries)
	var medic := ShopPanel.new(market, "medic")
	market.modal.open(medic)
	medic._buy("first_aid")
	medic._buy("first_aid")
	ok(Game.inv.count_of("first_aid") == 2 and Game.batteries == 99, "女医的急救针应进背包，实得 %d 个、%d 电池" % [Game.inv.count_of("first_aid"), Game.batteries])
	var upgrade := UpgradePanel.new(market)
	market.modal.open(upgrade)
	ok(Game.upgrade("hp") and Game.max_hp() == 140 and Game.batteries == 89, "强化一级生命上限应变一百四十")

	market.stash_put("biscuit", 5)
	ok(Game.inv.count_of("biscuit") == 0 and Game.stash.get("biscuit", 0) == 2, "背包里的东西应能存进仓库")
	market.stash_take("biscuit", 5)
	ok(Game.inv.count_of("biscuit") == 2 and not Game.stash.has("biscuit"), "仓库里的东西应能拿回背包")

	Game.last_result = {"won": true, "first": true}
	market._arrival_beats()
	ok(market.modal.busy and Game.seen.get("leave:east_ruins", false), "首通后回到集市应放第三处演出")
	_finish_dialogue(market)
	for id in DB.documents:
		if DB.documents[id].period == "战前·早期":
			Game.docs.append(id)
	market._arrival_beats()
	ok(market.modal.busy and Game.seen.get("collection:战前·早期", false), "集齐一个时期应放演出")
	_finish_dialogue(market)
	market._arrival_beats()
	ok(not market.modal.busy, "看过的演出不再放")
	main.remove_child(market)
	market.free()

	var map := WorldMap.new()
	main.add_child(map)
	ok(map.get_child_count() >= 5, "大地图应搭出内容")
	main.remove_child(map)
	map.free()
	return true


## 把正在放的对话按到最后一行，走对话框自己发信号的那条路。
func _finish_dialogue(screen: Node) -> void:
	var box: DialogueBox = screen.modal._current
	while box != null and box.index < box.lines.size():
		box._show()


## 照着《原型设计》的八条验收标准从头走一遍，只在逻辑层面，不经过键盘鼠标。
func _check_acceptance(main: Node) -> bool:
	Game.new_game()
	var market := Market.new()
	main.add_child(market)
	ok(not market.modal.busy, "1 新档进集市，没有东西挡路")
	market.modal.open(DocumentsPanel.new(market))
	ok(market.modal.busy, "1 能打开文献界面")
	market.modal.close()
	_drop(main, market)

	var map := WorldMap.new()
	main.add_child(map)
	ok(map.get_child_count() >= 5, "2 大地图上选得到城东废墟")
	_drop(main, map)

	var battle := Battle.new({})
	main.add_child(battle)
	ok(battle.modal.busy and Game.raid.first, "2 进图是首通局，带剧情演出")
	_finish_dialogue(battle)
	for id in ["r2", "r3", "hidden", "r4", "r5"]:
		_kill_all(battle)
		_take_everything(battle)
		battle.enter_room(id, "right")
	ok(Game.inv.count_of("notebook") == 1 and Game.raid.batteries == 5, "2 顺路进了隐藏房，开过宝箱")
	ok(not Game.inv.slots.is_empty(), "2 一路搜到的物资都在背包里，占 %d 格" % Game.inv.slots.size())
	_kill_all(battle)
	ok(battle.over and Game.last_result.won, "2 打完五个房间出现结算")
	_drop(main, battle)

	var essence := int(Game.stash.get("essence", 0))
	market = Market.new()
	main.add_child(market)
	ok(essence >= 15, "3 一局下来搜到不少精粹，%d 个" % essence)
	ok(Game.stash.get("essence", 0) == essence, "3 回到集市，结算收益在仓库里")
	ok(market.modal.busy, "3 撤离后的演出在集市放")
	_finish_dialogue(market)
	var shop := ShopPanel.new(market, "laomo")
	market.modal.open(shop)
	var before := Game.batteries
	shop._sell("essence", 999)
	ok(Game.batteries - before == essence, "3 卖掉物资换到电池")
	var medic := ShopPanel.new(market, "medic")
	market.modal.open(medic)
	medic._buy("first_aid")
	ok(Game.batteries == before + essence - 8 and Game.inv.count_of("first_aid") == 1, "3 买下进图前买不起的急救针")
	_drop(main, market)

	market = Market.new()
	main.add_child(market)
	var farm := Battle.new({})
	main.add_child(farm)
	ok(not farm.modal.busy and not Game.raid.first, "4 再进城东废墟是刷取局，没有剧情演出")
	farm.enter_room("r2", "right")
	var kinds := {}
	for e in farm.room.enemies:
		kinds[e.def.id] = true
	ok(kinds.size() <= 2, "4 刷取局的怪按另一种编组")
	Game.inv.add("wire", 2)
	farm.player.take_damage(99999.0)
	ok(farm.over and not Game.last_result.won and Game.last_result.lost.get("wire", 0) == 2, "5 死一次，本局拾取丢掉")
	_drop(main, farm)

	market.modal.close()
	var before_save := _snapshot()
	Game.new_game()
	Game.load_game()
	ok(_snapshot() == before_save, "6 退出再进，读回的存盘与退出前一致")

	Game.batteries = 100
	ok(Game.upgrade("slots") and Game.capacity() == 14, "7 花电池强化背包容量，数值生效")
	Game.stash["biscuit"] = 3
	market.stash_take("biscuit", 3)
	ok(Game.inv.count_of("biscuit") == 5 and not Game.stash.has("biscuit"), "8 从仓库取东西进背包")
	_drop(main, market)
	return true


## 地上的东西都按 F 拿走。宝箱开了会掉出新东西，所以走两遍。
func _take_everything(battle: Battle) -> void:
	for sweep in 2:
		for pk in battle.room.pickups():
			pk.take()


func _drop(main: Node, node: Node) -> void:
	main.get_tree().paused = false
	main.remove_child(node)
	node.free()


func _check_save() -> bool:
	Game.save()
	ok(Game.has_save(), "存盘后应能找到存盘文件")
	var before := _snapshot()
	Game.new_game()
	ok(Game.batteries == 0 and Game.docs.is_empty(), "新档应清空进度")
	Game.load_game()
	ok(_snapshot() == before, "读盘应回到存盘时的样子")
	return true


## 存盘里该回来的东西，去掉 brought 这类局内字段。
func _snapshot() -> String:
	var slots := []
	for s in Game.inv.slots:
		slots.append("%s:%d" % [s.id, s.count])
	return JSON.stringify({
		"batteries": Game.batteries, "stash": Game.stash, "docs": Game.docs, "slots": slots,
		"equipment": Game.equipment, "upgrades": Game.upgrades, "cleared": Game.cleared,
	})


func _check_screen(main: Node) -> bool:
	var menu := MainMenu.new()
	main.add_child(menu)
	ok(menu.get_child_count() >= 2, "主菜单应搭出内容")
	main.remove_child(menu)
	menu.free()
	return true