class_name StashPanel
extends CenterPanel
## 仓库：不限容量。点背包里的一格，整格存进仓库；点仓库里的一样，能拿多少拿多少。

var market: Market
var _bag: VBoxContainer
var _store: VBoxContainer
var _caption: Label


func _init(in_market: Market) -> void:
	super("仓库棚", Vector2(760, 0))
	market = in_market
	close_actions = PackedStringArray(["pause", "interact"])


func _ready() -> void:
	super._ready()
	_caption = UI.label("", 20, UI.DIM)
	_caption.custom_minimum_size = Vector2(710, 0)
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_caption)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 24)
	body.add_child(columns)
	_bag = _column(columns, "背包")
	_store = _column(columns, "仓库　不限容量")
	add_button("离开", request_close)
	_refresh()


func _column(parent: Control, title: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(330, 0)
	box.add_theme_constant_override("separation", 6)
	var head := UI.label(title, 24, UI.ACCENT)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(head)
	parent.add_child(box)
	return box


func _refresh() -> void:
	_caption.text = "背包 %d/%d 格。结算时本局拾取都进了这里，要带进图的得先拿进背包。" % [Game.inv.slots.size(), Game.inv.capacity]
	UI.clear(_bag, 1)
	UI.clear(_store, 1)
	if Game.inv.slots.is_empty():
		_note(_bag, "背包是空的")
	for s in Game.inv.slots:
		var id: String = s.id
		_button(_bag, "%s×%d" % [DB.items[id].name, s.count], func() -> void: _changed(market.stash_put(id, s.count)))
	if Game.stash.is_empty():
		_note(_store, "仓库是空的")
	for id in Game.stash:
		_button(_store, "%s×%d" % [DB.items[id].name, Game.stash[id]], func() -> void: _changed(market.stash_take(id, int(Game.stash[id]))))


func _note(box: VBoxContainer, text: String) -> void:
	box.add_child(UI.label(text, 20, UI.DIM))


func _button(box: VBoxContainer, text: String, on_pressed: Callable) -> void:
	var b := UI.button(text, on_pressed, 330)
	box.add_child(b)


func _changed(_moved: int) -> void:
	Game.save()
	_refresh()


func request_close() -> void:
	market.modal.close()
