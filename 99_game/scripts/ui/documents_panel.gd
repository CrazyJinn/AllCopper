class_name DocumentsPanel
extends CenterPanel
## 文献界面：按时期排成时间线。没收到的显示模糊空位与获取方式的提示。

const HINTS := {
	"hidden": "藏在城东废墟的隐藏房里",
	"pool": "散在城东废墟里，多刷几遍",
	"shop": "老莫手里有货",
}

var market: Market
var _info: Label
var _columns: HBoxContainer


func _init(in_market: Market) -> void:
	super("文献　按时间线拼出战前", Vector2(920, 0))
	market = in_market
	close_actions = PackedStringArray(["pause", "docs"])


func _ready() -> void:
	super._ready()
	_info = UI.label("点一篇到手的文献读正文。", 20)
	_info.custom_minimum_size = Vector2(860, 110)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_info)
	_columns = HBoxContainer.new()
	_columns.add_theme_constant_override("separation", 20)
	body.add_child(_columns)
	add_button("关闭", request_close)
	_refresh()


func _refresh() -> void:
	UI.clear(_columns)
	for period in market._periods():
		var ids := []
		for id in DB.documents:
			if DB.documents[id].period == period:
				ids.append(id)
		var got := 0
		for id in ids:
			got += 1 if Game.docs.has(id) else 0
		var column := VBoxContainer.new()
		column.custom_minimum_size = Vector2(280, 0)
		column.add_theme_constant_override("separation", 8)
		var head := UI.label("%s　%d/%d" % [period, got, ids.size()], 24, UI.ACCENT)
		column.add_child(head)
		for id in ids:
			var doc: Dictionary = DB.documents[id]
			if Game.docs.has(id):
				var b := UI.button("《%s》" % doc.title, func() -> void:
					_info.text = "《%s》　%s\n%s" % [doc.title, doc.type, doc.text], 280)
				column.add_child(b)
			else:
				column.add_child(UI.label("？？？\n" + HINTS[doc.source], 20, UI.DIM))
		_columns.add_child(column)


func request_close() -> void:
	market.modal.close()
