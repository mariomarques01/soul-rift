class_name PauseMenu extends Control
var hud: Hud
var box: VBoxContainer
func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; set_anchors_and_offsets_preset(PRESET_FULL_RECT); var bg := ColorRect.new(); bg.color = Color(0, 0, .02, .72); bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT); add_child(bg); var c := CenterContainer.new(); c.set_anchors_and_offsets_preset(PRESET_FULL_RECT); add_child(c); var p := Ui.panel(); c.add_child(p); box = Ui.col(14); p.add_child(box)
func open() -> void:
	visible = true; for x in box.get_children(): x.queue_free()
	box.add_child(Ui.label("PAUSA", 38, Color.WHITE, true)); box.add_child(Ui.options()); var r := Ui.row(); r.alignment = BoxContainer.ALIGNMENT_END; box.add_child(r)
	var quit := Ui.button("ABANDONAR (PERDE 65%)", func(): pass, Game.COL.evil, 22); quit.pressed.connect(func():
		if quit.text.begins_with("CERTEZA"): hud.close_pause(); hud.mission.finish("dead")
		else: quit.text = "CERTEZA? TOQUE DE NOVO")
	r.add_child(quit); var b := Ui.button("CONTINUAR", hud.close_pause, Game.COL.tech, 24, true); b.custom_minimum_size.x = 240; r.add_child(b)
