class_name ShopPanel
extends CenterPanel
## 商店。买页签列这个卖家卖的东西与文献；卖页签列背包与仓库里能卖的，先卖仓库里的。

var market: Market
var vendor: String
var _list: VBoxContainer
var _wallet: Label
var _tabs := {}
var _tab := "buy"


func _init(in_market: Market, vendor_id: String) -> void:
	super("老莫的买卖" if vendor_id == "laomo" else "流浪女医", Vector2(780, 0))
	market = in_market
	vendor = vendor_id


func _ready() -> void:
	super._ready()
	_wallet = UI.label("", 22, UI.ACCENT)
	_wallet.size = Vector2(720, 28)
	_wallet.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_wallet)
	# 只有老莫收东西，女医那里没有卖的页签
	if vendor == "laomo":
		var tabs: Array[Control] = []
		for tab in ["buy", "sell"]:
			var b := UI.button("买" if tab == "buy" else "卖", func() -> void: _switch(tab), 120)
			b.toggle_mode = true
			_tabs[tab] = b
			tabs.append(b)
		row(tabs)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	body.add_child(_list)
	add_button("关闭", request_close)
	_refresh()


func _switch(tab: String) -> void:
	_tab = tab
	_refresh()


func _refresh() -> void:
	_wallet.text = "纽扣电池　%d" % Game.batteries
	for tab in _tabs:
		var b: Button = _tabs[tab]
		b.button_pressed = tab == _tab
	UI.clear(_list)
	var plan: Dictionary = DB.shop[vendor]
	if _tab == "buy":
		for id in plan.goods:
			var def: Dictionary = DB.items[id]
			var price := int(plan.prices[id])
			if def.has("capacity"):
				if Game.equipment == id:
					_line(def.name, "已装备")
				else:
					_line(def.name, "%d 电池　背着它背包多 %d 格" % [price, int(def.capacity)], price, func() -> void: _buy(id))
			else:
				_line(def.name, "%d 电池　已有 %d" % [price, Game.inv.count_of(id) + int(Game.stash.get(id, 0))], price, func() -> void: _buy(id))
		for doc_id in plan.get("docs", []):
			var title := "《%s》" % DB.documents[doc_id].title
			if Game.docs.has(doc_id):
				_line(title, "已收录")
			else:
				_line(title, "%d 电池　稀有文献" % int(plan.doc_price), int(plan.doc_price), func() -> void: _buy_doc(doc_id))
	else:
		var shown := {}
		for id in Game.stash:
			shown[id] = true
		for s in Game.inv.slots:
			shown[s.id] = true
		var any := false
		for id in shown:
			var sell := int(DB.items[id].sell)
			var in_bag := Game.inv.count_of(id)
			var in_stash := int(Game.stash.get(id, 0))
			if sell <= 0 or in_bag + in_stash <= 0:
				continue
			any = true
			var line := _line(DB.items[id].name, "背包 %d　仓库 %d　每个 %d 电池" % [in_bag, in_stash, sell])
			line.add_child(UI.button("卖一个", func() -> void: _sell(id, 1), 120))
			line.add_child(UI.button("全卖", func() -> void: _sell(id, in_bag + in_stash), 120))
		if not any:
			_line("没有能卖的。去废墟里搜刮一趟吧。", "")


## price 是点了要花的电池，买不起就把按钮置灰。
func _line(item_name: String, note: String, price: int = -1, on_pressed: Callable = Callable()) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var left := UI.label(item_name, 22)
	left.custom_minimum_size = Vector2(220, 44)
	h.add_child(left)
	var right := UI.label(note, 20, UI.DIM)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(right)
	if on_pressed.is_valid():
		var b := UI.button("买", on_pressed, 100)
		b.disabled = Game.batteries < price
		h.add_child(b)
	_list.add_child(h)
	return h


func _changed() -> void:
	Game.save()
	_refresh()


func _buy(id: String) -> void:
	var price := int(DB.shop[vendor].prices[id])
	if Game.batteries < price:
		return
	Game.batteries -= price
	if DB.items[id].has("capacity"):
		Game.equipment = id
		Game.refresh_capacity()
	else:
		var left := 1 - Game.inv.add(id, 1, true)
		if left > 0:
			Game.stash[id] = int(Game.stash.get(id, 0)) + left
	_changed()


func _buy_doc(doc_id: String) -> void:
	var price := int(DB.shop[vendor].doc_price)
	if Game.batteries < price or Game.docs.has(doc_id):
		return
	Game.batteries -= price
	Game.docs.append(doc_id)
	_changed()


func _sell(id: String, count: int) -> void:
	var n := mini(count, int(Game.stash.get(id, 0)))
	if n > 0:
		Game.stash[id] = int(Game.stash[id]) - n
		if Game.stash[id] <= 0:
			Game.stash.erase(id)
	n += Game.inv.remove(id, count - n)
	Game.batteries += n * int(DB.items[id].sell)
	_changed()


func request_close() -> void:
	market.modal.close()
