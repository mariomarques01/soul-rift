extends Node3D
## Bancada: vê uma entidade de perto. -- <observer|bride> <saida> [pose]
func _ready() -> void:
	# sem desenhar enquanto espera (precisa de --fixed-fps; remover se entrar partícula de GPU)
	RenderingServer.render_loop_enabled = false
	var a := OS.get_cmdline_user_args(); Game.persist = false; Game.opt.quality = 2; get_window().size = Vector2i(1500, 900)
	var we := WorldEnvironment.new(); we.environment = Mats.environment("mansion"); add_child(we); Mats.box(Vector3(14, .1, 14), Mats.room(1, Color.GRAY, Color.GRAY), Vector3(0, -.05, 0), self); Mats.box(Vector3(14, 6, .1), Mats.room(0, Color(.08, .07, .13), Color(.13, .11, .2)), Vector3(0, 3, -3), self)
	var k := SpotLight3D.new(); k.light_energy = 7; k.light_color = Color(.8, .88, 1); k.spot_range = 12; k.spot_angle = 40; k.shadow_enabled = true; k.position = Vector3(1.4, 2.6, 4.4); add_child(k); k.look_at(Vector3(0, 1.3, 0)); Mats.omni(Color(1, .6, .3), 1.6, 8, Vector3(-3, 3, 0), self)
	if a[0] == "all": # fila: -- all saida pose id id id...
		var ids := Array(a).slice(3); var j := 0
		for id in ids: var f := Foe.create(id); add_child(f); f.position = Vector3((j - (ids.size() - 1) / 2.0) * 2.1, 0, 0); f.rotation.y = -.25 * (j - 2); f.spawn_t = 0; f.set_physics_process(false); f.st = .3 + j; f.demo(a[2]); j += 1
		var cc := Camera3D.new(); cc.fov = 40; add_child(cc); cc.position = Vector3(0, 1.7, 7.4); cc.look_at(Vector3(0, 1.3, 0)); cc.current = true; Mats.omni(Color(.8, .88, 1), 3.0, 12, Vector3(0, 3, 4), self)
		for q in 50: await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for q in 5: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(a[1]); get_tree().quit(); return
	var i := 0; var hs := []
	for v in [[0.0, 0.0], [.85, 1.0]]:
		if a[0] == "hunter":
			var h := HunterModel.new(); add_child(h); h.position.x = -.7 + 1.5 * i; h.rotation.y = [.35, PI - .5][i]; hs.append([h, a[2 + i] if a.size() > 2 + i else "idle"]); i += 1; continue
		var f := Foe.create(a[0]); add_child(f); f.position.x = -1.25 + 2.5 * i; f.rotation.y = v[0]; f.spawn_t = 0; f.demo(a[2 + i] if a.size() > 2 + i else "idle"); i += 1
	var c := Camera3D.new(); c.fov = 42; add_child(c); c.position = Vector3(0, 1.65, 4.6); c.look_at(Vector3(0, 1.4, 0)); c.current = true
	if a.size() > 4: for f in get_children(): if f is Foe: f.mat.set_shader_parameter("near_fade", 0.0)
	if a.size() > 4: c.position = Vector3(-1.05, 2.2, 1.6); c.look_at(Vector3(-1.25, 2.05, 0)); c.fov = 30
	if hs and a.size() < 5: c.position = Vector3(0, 1.35, 3.3); c.look_at(Vector3(0, .95, 0))
	elif hs: c.fov = 24; c.position = Vector3(-.5 + (.55 if a[4] == "2" else 0.0), 1.76, 1.0); c.look_at(Vector3(-.7, 1.72 if a[4] != "3" else 1.35, 0)); c.fov = 24.0 if a[4] != "3" else 46.0
	for q in 70:
		for h in hs: h[0].drive(Vector2(0, 1) if h[1] == "run" else Vector2.ZERO, h[1] == "aim", 1 / 60.0); if q == 58 and h[1] in HunterModel.LEN: h[0].shot(h[1])
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	for q in 5: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a[1]); get_tree().quit()
