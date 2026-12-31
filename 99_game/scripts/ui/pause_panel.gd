class_name PausePanel
extends CenterPanel
## 暂停菜单。放弃一局按死亡处理。

var battle: Battle


func _init(in_battle: Battle) -> void:
	super("暂停")
	battle = in_battle


func _ready() -> void:
	super._ready()
	body.add_child(UI.label("放弃本局，身上捡到的东西会丢在废墟里。", 20, UI.DIM))
	add_button("继续", request_close)
	add_button("放弃本局", func() -> void: battle.give_up())


func request_close() -> void:
	battle.modal.close()
