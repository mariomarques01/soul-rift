extends Node
## Captura telas: godot --path . res://tests/shot.tscn -- <cena> <saida.png>
var m: Mission
func _ready() -> void:
	# sem desenhar enquanto espera (precisa de --fixed-fps; remover se entrar partícula de GPU)
	RenderingServer.render_loop_enabled = false
	var a := OS.get_cmdline_user_args(); Game.persist = false; var out: String = a[1]; var k: String = a[0]
	get_window().size = Vector2i(1560, 720)
	if k.begins_with("hub"):
		Game.captured.merge({ observer = 2, bride = 1, gravedigger = 1, ceifador = 1, crianca = 2, infernal = 1 }, true); Game.power_lv.blink = 2; Game.credits = 640; Game.essence = 48; Game.threat_max = 3
		var h := Hub.new(); add_child(h); await _w(1.5); if k != "hub": h.show_tab(k.trim_prefix("hub_"))
		await _w(2.5); _save(out); return
	Game.runs = 1
	if k == "salt": Game.weapon_lv.shotgun = 1; Game.weapon = "shotgun"
	m = Mission.new(); m.fixed_seed = 11; add_child(m); m.hud.bot = true; m.hud.touch = true; m.player.god = true; m.scares.calm = 999; var so: int = Game.opt.scares; Game.opt.scares = so; await _w(1.0)
	var p := m.player
	if k.begins_with("w_"): # w_<id>[_vez]: cada fantasma atacando de verdade
		var q := k.trim_prefix("w_").rsplit("-", true, 1); var rk: Vector2i = m.mansion.seals[1]; var c := m.mansion.center(rk); p.snap(c + Vector3(.5, 0, 4), 0); await _w(.5); Game.opt.autofire = false; m.haunt_t = 999; seed(5)
		if q.size() > 1 and q[1] == "face": m.scares._slam_face(q[0]); await _w(.3); _save(out); return
		var ex: bool = q.size() > 1 and q[1] == "ash"; if ex: p.snap(m.mansion.center(m.mansion.seals[0]) + Vector3(0, 0, 4), 0); c = m.mansion.center(m.mansion.seals[0])
		var f := m.spawn(q[0], c + Vector3(-.3, 0, -.6), c, 5); m.hud.toasts.clear(); f.tk = 99; f.cool = 1.0
		if q.size() > 1 and q[1].begins_with("hit"): # um tiro de verdade, N centésimos de segundo depois
			f.cool = 9; await _w(1.6); var z: Vector3 = f.center() - p.cam.global_position; p.yaw = atan2(-z.x, -z.z); p.pitch = atan2(z.y, Vector2(z.x, z.z).length()); await _w(.25)
			var at := f.global_position; var hp := f.hp; p.target = f; p.fire_t = 0; p._fire(); if q[1] == "hit0": Fx.tw[Fx.mzl].kill()
			await _w(.01 * int(q[1].trim_prefix("hit"))); print("RECUO ", q[0], " ", at.distance_to(f.global_position), " m, dano ", hp - f.hp); _save(out); return
		if ex: f.stun = 99; await _w(1.1); var z: Vector3 = f.center() - p.cam.global_position; p.yaw = atan2(-z.x, -z.z); p.pitch = atan2(z.y, Vector2(z.x, z.z).length()); f.weak = true; f.weak_t = 9; f.can_capture = true; await _w(.1); p.rites.purify(); await _w(3.0); _save(out); return
		await _w(float(q[1]) if q.size() > 1 else 2.2); _save(out); return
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
		"choke", "lift", "push", "purify", "purify1", "purify2", "purify3", "ash", "fail", "fail2", "miss", "flash", "flash2", "trap", "pola", "dome", "fire", "reload", "dead", "haunt", "pure":
			var rk: Vector2i = m.mansion.rooms.keys().filter(func(x): return not x in m.mansion.seals and x != m.mansion.start and x != m.mansion.boss)[0]; var c := m.mansion.center(rk); p.snap(c + Vector3(.4 if k in ["choke", "lift"] else 1.9, 0, 2.6), 0); await _w(3.5); Game.opt.autofire = false; m.haunt_t = 999
			if k == "salt": Game.weapon_lv.shotgun = 1; Game.weapon = "shotgun"
			var f := m.spawn("bride" if k in ["lift", "salt", "pure", "fail", "fail2", "flash", "flash2", "trap", "pola"] else "observer", c + Vector3(1.1, 0, -1.6), c, 5); m.hud.toasts.clear(); await _w(1.0); f.tk = 99; f.spawn_t = 0
			if k in ["choke", "lift", "push"]:
				f.tk_kind = k; f.go("seize"); f.line = Tether.new(); f.add_child(f.line); p.look_idle = 1; await _w(.8 if k == "push" else 2.2)
			elif k.begins_with("purify") or k in ["ash", "fail", "fail2", "miss"]:
				f.stun = 99; await _w(.1)
				if k != "miss": var q: Vector3 = f.center() - p.cam.global_position; p.yaw = atan2(-q.x, -q.z); p.pitch = atan2(q.y, Vector2(q.x, q.z).length()); await _w(.15)
				else: p.yaw += .9; await _w(.15)
				p.rites.purify(); await _w({ purify = 1.0, purify1 = 1.5, purify2 = 2.3, purify3 = 3.2, ash = 4.7, fail = 2.3, fail2 = 2.85, miss = .25 }[k])
			elif k in ["flash", "flash2", "trap", "pola"]:
				Game.known.bride = true; f.stun = 99; await _w(.1); var q: Vector3 = f.center() - p.cam.global_position; p.yaw = atan2(-q.x, -q.z); p.pitch = atan2(q.y, Vector2(q.x, q.z).length()); await _w(.15); p.rites.photo(); await _w(.7 if k != "flash" else .6)
				if k != "flash": RenderingServer.render_loop_enabled = true; await _w(.2); RenderingServer.render_loop_enabled = false; await _w({ flash2 = .1, trap = .65, pola = 3.0 }[k])
			elif k == "fire": p.cmd.fire = true; await _w(.5)
			elif k == "dead": p.god = false; p.hp = 1; f.home = f.position; p.iframe = 0; p.hurt(50, Vector3.FORWARD); await _w(1.3)
			elif k == "reload": p.ammo = 3; p._reload(); await _w(.5)
			elif k == "pure": await _w(.1)
			elif k == "dome": p.rites.sanctuary(); await _w(1.1)
			else: await _w(1.2)
		"gate": p.snap(m.mansion.center(m.mansion.seals[0]), 0); m._open_portal(m.mansion.seals[0]); await _w(1.4); var q := m.gate_spot(m.mansion.seals[0]) - p.global_position; p.snap(p.global_position - q * .5, atan2(-q.x, -q.z)); await _w(1)
		"warp1", "warp2", "warp3": p.snap(m.mansion.center(m.mansion.seals[0]) + Vector3(0, 0, 1), 0); m._switch("mansion", m.mansion.center(m.mansion.seals[1]), 0, func(): pass, m.mansion.center(m.mansion.seals[0]) + Vector3(0, 0, -2), Game.COL.rift, Arenas.portal(m, m.mansion.center(m.mansion.seals[0]) + Vector3(0, 0, -2), Game.COL.rift)); await _w({ warp1 = .62, warp2 = 1.5, warp3 = 2.3 }[k])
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
