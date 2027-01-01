extends Node3D
## Bancada de movimento: -- <pasta|-> <velocidade> <rota: reta|curva|lado> id id id...  Grava quadros e mede quanto o pé plantado escorrega.
var fs := []; var v := 2.0; var way := "reta"; var t := 0.0; var cam: Camera3D; var slip := {}; var old := {}; var us := 0.0; var n := 0
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var out := a[0]; v = float(a[1]); way = a[2]; Game.persist = false; Game.opt.quality = 2; get_window().size = Vector2i(1280, 560)
	var we := WorldEnvironment.new(); we.environment = Mats.environment("mansion"); add_child(we)
	for x in range(-14, 30): for z in range(-3, 4): Mats.box(Vector3(.98, .1, .98), Mats.solid(Color(.16, .14, .2) if (x + z) % 2 else Color(.26, .22, .3)), Vector3(x, -.05, z), self)
	var k := DirectionalLight3D.new(); k.light_energy = 1.6; k.light_color = Color(.85, .9, 1); k.rotation = Vector3(-.8, .5, 0); k.shadow_enabled = true; add_child(k)
	var j := 0; for id in Array(a).slice(3): var f := Foe.create(id); add_child(f); f.position = Vector3(j * 2.7, 0, 0); f.spawn_t = 0; f.set_physics_process(false); f.rotation.y = PI / 2; f.demo("stalk"); f.get("body").stiff = 60; fs.append(f); slip[id] = [0.0, 0]; j += 1
	cam = Camera3D.new(); cam.fov = 34; add_child(cam); cam.current = true; var w := (fs.size() - 1) * 1.35
	if way == "custo": # tempo de script por quadro de cada fantasma
		for f in fs:
			var b: SpectreModel = f.get("body"); b.set_process(false); var t0 := Time.get_ticks_usec(); for i in 400: f.position.x += .04; b._process(1 / 60.0)
			print("CUSTO ", f.id, " ", (Time.get_ticks_usec() - t0) / 400, " us")
		get_tree().quit(); return
	RenderingServer.render_loop_enabled = false # só desenha os quadros gravados (precisa de --fixed-fps)
	var every := int(OS.get_environment("CADA")) if OS.get_environment("CADA") else 6
	for q in 210:
		await get_tree().process_frame; cam.position = fs[0].get_global_transform_interpolated().origin * Vector3(1, 0, 0) + Vector3(w + 2.2, 1.7, 3.6 + w * 1.1); cam.look_at(cam.position * Vector3(1, 0, 0) + Vector3(-2.2, 1.15, 0)); _measure(q)
		if out != "-" and q >= 90 and q % every == 0 and q <= (126 if every > 2 else 999): RenderingServer.render_loop_enabled = true; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/%03d.png" % [out, q - 90]); RenderingServer.render_loop_enabled = false
	for id in slip: print("PÉ ", id, " escorrega ", snappedf(slip[id][0] / maxf(1, slip[id][1]), .001), " m/s em ", slip[id][1], " amostras")
	get_tree().quit()
func _physics_process(dt: float) -> void:
	t += dt; for f in fs:
		var d := Vector3(1, 0, 0); if way == "curva": d = d.rotated(Vector3.UP, .9 * sin(t * 1.6)); f.rotation.y = lerp_angle(f.rotation.y, atan2(d.x, d.z), dt * 6)
		elif way == "lado": f.rotation.y = .25
		f.position += d * v * smoothstep(0, .5, t) * (1.0 if way != "curva" else .6 + .4 * sin(t * 2.5)) * dt
func _measure(q: int) -> void:
	for f in fs:
		var g: Gait = f.get("body").gait; if g.mode == "fly" or q < 60: continue
		for i in g.legs.size():
			var l: Dictionary = g.legs[i]; var p: Vector3 = f.get("body").get_global_transform_interpolated() * g.sk.get_bone_global_pose(l.foot).origin; var key := str(f.get_instance_id(), i); var on: bool = l.u >= 1 if g.mode == "crawl" else g.dn[i] and fposmod(g.ph + .5 * i, 1.0) < lerpf(.62, .4, g.run) * .66
			if on and old.has(key): slip[f.id][0] += (p - old[key]).length() * 60; slip[f.id][1] += 1
			if on: old[key] = p
			else: old.erase(key)
