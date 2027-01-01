extends Node
## Captura telas: godot --path . res://tests/shot.tscn -- <cena> <saida.png>
var m: Mission
func _ready() -> void:
	# sem desenhar enquanto espera (precisa de --fixed-fps; remover se entrar partícula de GPU)
	RenderingServer.render_loop_enabled = false
	var a := OS.get_cmdline_user_args(); Game.persist = false; var out: String = a[1]; var k: String = a[0]
	get_window().size = Vector2i(1560, 720)
	if k.begins_with("hub"):
		Game.captured = { observer = 2, bride = 1, gravedigger = 1 }; Game.power_lv = { blink = 2, burst = 1 }; Game.credits = 640; Game.essence = 48; Game.threat_max = 3
		var h := Hub.new(); add_child(h); await _w(1.5); if k != "hub": h.show_tab(k.trim_prefix("hub_"))
		await _w(2.5); _save(out); return
	Game.power_lv = { blink = 1, burst = 1 }; Game.runs = 1; m = Mission.new(); m.fixed_seed = 11; add_child(m); m.hud.bot = true; m.hud.touch = true; m.player.god = true; m.scares.calm = 999; var so: int = Game.opt.scares; Game.opt.scares = so; await _w(1.0)
	var p := m.player
	match k:
		"start": await _w(4)
		"room": p.snap(m.mansion.center(m.mansion.seals[0]) + Vector3(0.6, 0, 4.2), .05); await _w(2.5)
		"fight", "bride", "weak":
			var c := m.mansion.center(m.mansion.seals[1]); p.snap(c + Vector3(.5, 0, 4), 0); await _w(.5); Game.opt.autofire = false
			var f := m.spawn("observer" if k == "fight" else "bride", c + Vector3(-.6, 0, -2.5), c, 5); m.hud.toasts.clear(); await _w(1.3)
			if k == "weak": f.hit(f.hp * .8, Vector3.FORWARD); await _w(.2); p.cmd.use = true; await _w(.9)
			elif k == "bride": f.hit(f.hp * .5, Vector3.FORWARD); await _w(1.2)
			else: p.cmd.fire = true; await _w(.62)
		"mirror":
			var mi := m.scares.mirror; Game.opt.scares = 2; p.snap(mi.global_position * Vector3(1, 0, 1) + mi.global_basis.z * 2.6, mi.global_rotation.y); await _w(1.6)
		"sc_jump": p.snap(m.mansion.center(m.mansion.seals[1]) + Vector3(.5, 0, 4), 0); await _w(.5); m.scares._slam_face("bride"); await _w(.3)
		"sc_jump2": p.snap(m.mansion.center(m.mansion.seals[1]) + Vector3(.5, 0, 4), 0); await _w(.5); m.scares._slam_face("observer"); await _w(.3)
		"sc_back": p.snap(m.mansion.center(m.mansion.seals[1]) + Vector3(.5, 0, 4), 0); await _w(.5); m.scares.ghost("observer", m.mansion.center(m.mansion.seals[1]) + Vector3(.3, 0, -8.5), "idle"); await _w(.6)
		"sc_fourth": m.scares._fourth(); m.hud.fourth = "save"; await _w(2.1)
		"demon": p.snap(m.mansion.center(m.mansion.seals[1]) + Vector3(.5, 0, 4), 0); await _w(.5); p.add_corruption(100); await _w(.45)
		"rift": m.portal_cell = Vector2i(1, 1); m._enter_rift("echo"); await _w(4.2)
		"grave", "slam": 
			m.broken = 3; m._enter_grave(); await _w(6 if k == "grave" else 5.2)
			if k == "slam": var b := m.boss; b.position = Arenas_at(); b.hp = b.hp_max * .6; b.phase = 2; b.did = false; b.last = "slam"; b.go("slam"); b.act("2H_Melee_Attack_Chop", .55); p.snap(Mission.GRAVE_AT + Vector3(1, 0, 6), 0); await _w(1.25)
	_save(out)
func Arenas_at() -> Vector3: return Mission.GRAVE_AT + Vector3(0, 0, -1)
func _w(t: float) -> void: await get_tree().create_timer(t).timeout
func _save(o: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 5: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(o); get_tree().quit()
