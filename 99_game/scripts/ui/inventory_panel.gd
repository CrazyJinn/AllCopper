class_name InventoryPanel
extends CenterPanel
## 背包。局内只能丢弃；集市里能存进仓库，也能把消耗品绑到快捷栏。

var host: Node
var selected := -1
var _title: Label
var _grid: GridContainer
var _info: Label
var _actions: HBoxContainer


func _init(host_node: Node) -> void:
	super("背包", Vector2(800, 0))
	host = host_node
	close_actions = PackedStringArray(["pause", "inventory", "inventory_alt"])


func _ready() -> void:
	super._ready()
	_title = body.get_child(0)
	_grid = GridContainer.new()
	_grid.columns = 6
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	body.add_child(_grid)
	_info = UI.label("", 20, UI.DIM)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(740, 84)
	body.add_child(_info)
	_actions = HBoxContainer.new()
	_actions.add_theme_constant_override("separation", 10)
	body.add_child(_actions)
	add_button("关闭", request_close)
	_refresh()


func _refresh() -> void:
	_title.text = "背包　%d/%d 格" % [Game.inv.slots.size(), Game.inv.capacity]
	UI.clear(_grid)
	for i in Game.inv.capacity:
		var b := Button.new()
		b.custom_minimum_size = Vector2(116, 60)
		b.toggle_mode = true
		if i < Game.inv.slots.size():
			var s: Dictionary = Game.inv.slots[i]
			b.text = "%s\n×%d" % [DB.items[s.id].name, s.count]
			b.set_meta("slot", i)
			b.button_pressed = i == selected
		else:
			b.text = "—"
			b.disabled = true
		b.pressed.connect(_select.bind(i))
		_grid.add_child(b)
	UI.clear(_actions)
	if selected >= Game.inv.slots.size():
		selected = -1
	if selected < 0:
		_info.text = "点一件物品。"
		return
	var slot: Dictionary = Game.inv.slots[selected]
	var id: String = slot.id
	var count: int = slot.count
	var def: Dictionary = DB.items[id]
	var lines: Array = ["%s　%s　这一格 %d/%d" % [def.name, def.category, count, Game.inv.stack_limit(id)]]
	if def.has("heal"):
		lines.append("用掉回复 %d 点 HP" % int(def.heal))
	if def.get("heal_full", false):
		lines.append("用掉回满 HP")
	if def.has("capacity"):
		lines.append("背着它背包多 %d 格" % int(def.capacity))
	if def.has("document"):
		lines.append("收录《%s》" % DB.documents[def.document].title)
	if def.category == "材料":
		lines.append("只用来卖")
	_info.text = "\n".join(lines)
	if host is Market:
		_action("存入仓库", func() -> void:
			host.stash_put(id, count)
			selected = -1
			_refresh())
		if def.category == "消耗品":
			for k in 4:
				_action("绑到 %d" % (k + 1), func() -> void:
					Game.hotbar[k] = id
					_refresh())
	_action("丢弃一件", func() -> void:
		Game.inv.remove(id, 1)
		_refresh())
	if count > 1:
		_action("丢弃一组", func() -> void:
			Game.inv.remove(id, count)
			selected = -1
			_refresh())


func _select(i: int) -> void:
	selected = i
	_refresh()


func _action(text: String, on_pressed: Callable) -> void:
	var wrapped := func() -> void:
		on_pressed.call()
		if host is Market:
			Game.save()
	var b := UI.button(text, wrapped, 0)
	_actions.add_child(b)


func request_close() -> void:
	host.modal.close()
