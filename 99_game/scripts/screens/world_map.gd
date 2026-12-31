class_name WorldMap
extends Control
## 大地图：全局导航，在这里不可走动。选关卡进图。


func _ready() -> void:
	theme = DB.theme
	UI.fill(self)
	add_child(UI.backdrop())
	var title := UI.label("大地图", 44, UI.ACCENT)
	title.size = Vector2(1920, 60)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, 80)
	add_child(title)
	var region := UI.label("废土", 26, UI.DIM)
	region.size = Vector2(1920, 34)
	region.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	region.position = Vector2(0, 160)
	add_child(region)

	var first: bool = not Game.cleared.get(DB.stage.id, false)
	var stage := UI.button("城东废墟　" + ("首通" if first else "可刷取"), _enter_stage, 420)
	stage.position = Vector2(750, 420)
	stage.custom_minimum_size = Vector2(420, 90)
	add_child(stage)
	var note := UI.label("带好背包里的东西再进图。死在里面，这一局捡到的就都留在废墟里。", 22, UI.SOFT)
	note.size = Vector2(1920, 30)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.position = Vector2(0, 540)
	add_child(note)

	var back := UI.button("回集市", func() -> void: Main.goto("market"), 420)
	back.position = Vector2(750, 700)
	add_child(back)
	stage.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map") or event.is_action_pressed("pause"):
		Main.goto("market")


func _enter_stage() -> void:
	Main.goto("battle", {"stage": DB.stage.id})
