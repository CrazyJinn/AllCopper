class_name UpgradePanel
extends CenterPanel
## 强化：三项各自独立，每项五级。第 n 级花 10×n 个纽扣电池。

var market: Market
var _rows: VBoxContainer
var _wallet: Label


func _init(in_market: Market) -> void:
	super("强化", Vector2(620, 0))
	market = in_market


func _ready() -> void:
	super._ready()
	_wallet = UI.label("", 22, UI.ACCENT)
	_wallet.size = Vector2(560, 28)
	_wallet.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_wallet)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 10)
	body.add_child(_rows)
	add_button("离开", request_close)
	_refresh()


func _refresh() -> void:
	_wallet.text = "纽扣电池　%d" % Game.batteries
	UI.clear(_rows)
	for u in DB.shop.upgrades:
		var level := int(Game.upgrades[u.id])
		var maxed := level >= int(u.max_level)
		var cost := Game.upgrade_cost(u.id)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		var name_label := UI.label(u.name, 22)
		name_label.custom_minimum_size = Vector2(150, 44)
		h.add_child(name_label)
		var now := _value(u, level)
		var note := "%d/%d 级　%s" % [level, int(u.max_level), now if maxed else "%s → %s" % [now, _value(u, level + 1)]]
		var detail := UI.label(note, 20, UI.DIM)
		detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		detail.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(detail)
		var b := UI.button("已满" if maxed else "强化　%d 电池" % cost, func() -> void:
			if Game.upgrade(u.id):
				Game.save()
			_refresh(), 220)
		b.disabled = maxed or Game.batteries < cost
		h.add_child(b)
		_rows.add_child(h)


func _value(u: Dictionary, level: int) -> String:
	match u.id:
		"hp":
			return "%d 生命" % int(DB.player.max_hp + level * u.per_level)
		"absorb":
			return "%d%% 吸收" % roundi((DB.player.shield_absorb + level * u.per_level) * 100.0)
	return "%d 格" % (Game.capacity() + (level - int(Game.upgrades.slots)) * int(u.per_level))


func request_close() -> void:
	market.modal.close()
