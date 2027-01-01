extends Node3D
## Bancada: vê uma entidade de perto. -- <observer|bride> <saida> [pose]
func _ready() -> void:
	# sem desenhar enquanto espera (precisa de --fixed-fps; remover se entrar partícula de GPU)
	RenderingServer.render_loop_enabled = false
	var a := OS.get_cmdline_user_args(); Game.persist = false; Game.opt.quality = 2; get_window().size = Vector2i(1500, 900)
	var we := WorldEnvironment.new(); we.environment = Mats.environment("mansion"); add_child(we); Mats.box(Vector3(14, .1, 14), Mats.room(1, Color.GRAY, Color.GRAY), Vector3(0, -.05, 0), self); Mats.box(Vector3(14, 6, .1), Mats.room(0, Color(.08, .07, .13), Color(.13, .11, .2)), Vector3(0, 3, -3), self)
	var k := SpotLight3D.new(); k.light_energy = 7; k.light_color = Color(.8, .88, 1); k.spot_range = 12; k.spot_angle = 40; k.shadow_enabled = true; k.position = Vector3(1.4, 2.6, 4.4); add_child(k); k.look_at(Vector3(0, 1.3, 0)); Mats.omni(Color(1, .6, .3), 1.6, 8, Vector3(-3, 3, 0), self)
	var i := 0
	for v in [[0.0, 0.0], [.85, 1.0]]:
		var f: Foe = Observer.new() if a[0] == "observer" else Bride.new(); add_child(f); f.position.x = -1.25 + 2.5 * i; f.rotation.y = v[0]; f.spawn_t = 0; f.demo(a[2 + i] if a.size() > 2 + i else "idle"); i += 1
	var c := Camera3D.new(); c.fov = 42; add_child(c); c.position = Vector3(0, 1.65, 4.6); c.look_at(Vector3(0, 1.4, 0)); c.current = true
	if a.size() > 4: c.position = Vector3(-1.25, 2.15, 1.5); c.look_at(Vector3(-1.25, 1.95, 0))
	await get_tree().create_timer(1.2).timeout; RenderingServer.render_loop_enabled = true; for i in 5: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a[1]); get_tree().quit()
