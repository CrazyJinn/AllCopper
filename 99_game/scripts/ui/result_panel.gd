class_name ResultPanel
extends CenterPanel
## 结算画面。通关列出所得，死亡列出丢失。

var summary: Dictionary


func _init(s: Dictionary) -> void:
	summary = s
	super("通关" if s.won else "你死了", Vector2(640, 0))


func _ready() -> void:
	super._ready()
	var s: Dictionary = summary
	body.add_child(UI.label(
		"城东废墟 · %s　用时 %d 分 %d 秒　击杀 %d" % [
			"首通" if s.first else "刷取", int(s.time) / 60, int(s.time) % 60, s.kills],
		20, UI.DIM))
	if s.won:
		body.add_child(UI.label("本局所得", 24, UI.OK))
		_list_line("纽扣电池", int(s.batteries), "含通关奖励")
		for id in s.items:
			_list_line(DB.items[id].name, int(s.items[id]), "")
		for d in s.docs:
			body.add_child(UI.label("　文献《%s》" % DB.documents[d].title, 22))
		if s.items.is_empty() and s.docs.is_empty() and s.batteries == 0:
			body.add_child(UI.label("　两手空空", 22))
		body.add_child(UI.label("都已收进仓库。", 20, UI.DIM))
	else:
		body.add_child(UI.label("这一局的拾取丢在了废墟里", 24, UI.BAD))
		_list_line("纽扣电池", int(s.lost_batteries), "")
		for id in s.lost:
			_list_line(DB.items[id].name, int(s.lost[id]), "")
		for d in s.lost_docs:
			body.add_child(UI.label("　文献《%s》" % DB.documents[d].title, 22))
		body.add_child(UI.label("身上带的与装备都还在。", 20, UI.DIM))
	add_button("回集市", func() -> void: Main.goto("market"))


func _list_line(item_name: String, count: int, note: String) -> void:
	if count > 0:
		body.add_child(UI.label("　%s×%d%s" % [item_name, count, "　" + note if note != "" else ""], 22))
