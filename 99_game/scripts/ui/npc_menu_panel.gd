class_name NpcMenuPanel
extends CenterPanel
## 和老莫说完话后的菜单。

var market: Market


func _init(in_market: Market) -> void:
	super("老莫", Vector2(380, 0))
	market = in_market


func _ready() -> void:
	super._ready()
	add_button("交易", func() -> void: market.modal.open(ShopPanel.new(market, "laomo")))
	add_button("强化", func() -> void: market.modal.open(UpgradePanel.new(market)))
	add_button("离开", request_close)


func request_close() -> void:
	market.modal.close()
