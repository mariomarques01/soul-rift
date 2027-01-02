extends Node
## Troca de telas: carregamento, bunker, missão.

var cur: Node
var layer: CanvasLayer
var veil: ColorRect
var tip: Label
var rot: Control

func _ready() -> void:
	layer = CanvasLayer.new(); layer.layer = 50; layer.process_mode = Node.PROCESS_MODE_ALWAYS; add_child(layer); veil = ColorRect.new(); veil.color = Color(.012, .012, .03); veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); layer.add_child(veil)
	var v := Ui.col(14); v.set_anchors_and_offsets_preset(Control.PRESET_CENTER); v.grow_horizontal = Control.GROW_DIRECTION_BOTH; v.grow_vertical = Control.GROW_DIRECTION_BOTH; v.alignment = BoxContainer.ALIGNMENT_CENTER; veil.add_child(v); var a := Ui.label("SOUL RIFT", 76, Color.WHITE, true); a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(a); tip = Ui.label("Abrindo o bunker...", 24, Game.COL.rift); tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(tip)
	rot = ColorRect.new(); rot.color = Color(.01, .01, .03, .97); rot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); layer.add_child(rot); var r := Ui.label("Gire o celular para jogar", 44); r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; r.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; rot.add_child(r); get_viewport().size_changed.connect(_orient); _orient()
	await _wait(3); await _warm(); await hub({})

func _orient() -> void: var s := get_viewport().get_visible_rect().size; rot.visible = s.y > s.x * 1.05
func _wait(n: int) -> void: for i in n: await get_tree().process_frame

## Compila os shaders atrás da tela de carregamento, para não travar no primeiro tiro.
func _warm() -> void:
	var w := Node3D.new(); add_child(w); var we := WorldEnvironment.new(); we.environment = Mats.environment("mansion"); w.add_child(we); var c := Camera3D.new(); w.add_child(c); c.current = true; c.position.z = 7; Fx.attach(w); var x := -4.0
	for m in [Mats.shader("portal"), Mats.shader("picture"), Mats.shader("gloom"), Mats.shader("dome"), Mats.shader("crystal"), Mats.shader("mist"), Mats.shader("ring"), Mats.room(0, Color.GRAY, Color.DARK_GRAY), Mats.glow(Color.WHITE)]: Mats.mesh(Mats.quad(), m, Vector3(x, -1, 0), w); x += 1.5
	var s := SpotLight3D.new(); s.shadow_enabled = Game.opt.quality > 0; s.position.z = 5; w.add_child(s); Mats.omni(Color.WHITE, 1, 9, Vector3(0, 0, 3), w)
	for f in [Observer.new(), Bride.new(), Minion.new()]: w.add_child(f); f.set_physics_process(false); f.position = Vector3(x - 8, 0, -1); x += 1.5
	var h := HunterModel.new(); w.add_child(h); var ar := HunterModel.new(); w.add_child(ar); ar.first_person(); Mats.prop("chest_gold", w); await _wait(2)
	Fx.spark(Vector3.ZERO, Color.WHITE); Fx.ring(Vector3.ZERO, Color.WHITE, 2); Fx.warn(Vector3.ZERO, 2, .3); Fx.number(Vector3.ZERO, "0123456789+", Color.WHITE); Fx.beam(Vector3.LEFT, Vector3.RIGHT, Color.WHITE); Fx.flash(Vector3.ZERO, Color.WHITE)
	Fx.ash(Vector3(0, -1, 0), 2, 0, -1)
	await _wait(6); w.queue_free(); await _wait(1)

func _swap(n: Node, msg: String) -> void:
	tip.text = msg; veil.visible = true; veil.modulate.a = 1; get_tree().paused = false; Engine.time_scale = 1; await _wait(2)
	if cur: cur.queue_free(); await _wait(1)
	cur = n; add_child(n); await _wait(4); var t := create_tween(); t.tween_property(veil, "modulate:a", 0.0, .5); t.tween_callback(veil.hide)

func hub(r: Dictionary) -> void:
	var h := Hub.new(); h.result = r; h.deploy.connect(mission, CONNECT_ONE_SHOT); await _swap(h, "Abrindo o bunker...")
func mission() -> void:
	var m := Mission.new(); m.finished.connect(hub, CONNECT_ONE_SHOT); await _swap(m, "A casa está ouvindo...")
