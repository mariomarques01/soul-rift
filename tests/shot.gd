extends Node
## Captura telas: godot --path . res://tests/shot.tscn -- <cena> <saida.png>
var m: Mission
func _ready() -> void:
	Game.phase = 0
	# sem desenhar enquanto espera (precisa de --fixed-fps; remover se entrar partícula de GPU)
	RenderingServer.render_loop_enabled = false
	var a := OS.get_cmdline_user_args(); Game.persist = false; var out: String = a[1]; var k: String = a[0]
	get_window().size = Vector2i(1560, 720)
	if k.begins_with("hub"):
		Game.captured.merge({ observer = 2, bride = 1, gravedigger = 1, ceifador = 1, crianca = 2, infernal = 1 }, true); Game.power_lv.blink = 2; Game.credits = 640; Game.essence = 48; Game.threat_max = 3; Game.phase = 3 if k == "hub_mission" else 0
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
	if k.begins_with("v_"): # v_<arma>-<o que>[-centésimos]: a arma nas mãos
		var q := k.trim_prefix("v_").split("-"); Game.weapon_lv.shotgun = 1; Game.weapon = q[0]; p.model.set_gun(q[0]); p.ammo = p.wdata().clip; var c := m.mansion.center(m.mansion.start); p.snap(c + Vector3(0, 0, 4), 0); m.haunt_t = 999; Game.opt.autofire = false; await _w(4.0); var wt := .01 * int(q[2]) if q.size() > 2 else .5; m.hud.visible = false
		match q[1]:
			"run": p.cmd.move = Vector2(0, -1); await _w(wt)
			"walk": p.cmd.move = Vector2(0, -.6); await _w(wt)
			"fire": p.combat_t = 2; await _w(.4); p._fire(); await _w(wt)
			"rel": p.combat_t = 9; p.ammo = 0; p._reload(); await _w(wt)
			"hold": p.combat_t = 9; await _w(.6)
			"wall": p.combat_t = 9; p.yaw = PI / 2; p.snap(c + Vector3(-5.2, 0, 1.5), PI / 2); await _w(.6)
			"holes": p.combat_t = 9; p.snap(c + Vector3(-3.2, 0, 1.5), PI / 2); for i in 5: p.yaw = PI / 2 + randf_range(-.12, .12); p.pitch = randf_range(-.1, .2); await _w(.25); p._fire()
			"blink": p._blink(Vector3.ZERO); await _w(wt)
			"burst": p._burst(); await _w(wt)
			"dodge": p.cmd.move = Vector2(1, 0); p.cmd.dodge = true; await _w(wt)
		_save(out); return
	if k.begins_with("m_"): # m_<win|pic>-<n>: a parede com a janela ou o retrato de número n
		var q := k.trim_prefix("m_").split("-"); var c := []; m.haunt_t = 999; for r in m.mansion.rooms.values(): for o: MeshInstance3D in r.node.find_children("*", "MeshInstance3D", true, false): if o.material_override is ShaderMaterial and o.material_override.shader.resource_path.contains("picture") and int(o.material_override.get_shader_parameter("mode")) == int(q[0] == "win"): c.append(o)
		var o: Node3D = c[int(q[1]) % c.size()]; var f := o.global_basis.z; f.y = 0; f = f.normalized(); p.snap(o.global_position * Vector3(1, 0, 1) + f * (6.0 if q[0] == "win" else 2.6) + f.cross(Vector3.UP) * .8, atan2(f.x, f.z) - .12); p.pitch = .0 if q[0] == "win" else .28; p.cam_pitch = p.pitch; await _w(1.2); m.hud.toasts.clear(); _save(out); return
	if k.begins_with("s_"): # s_<fase>-<susto>-<centésimos>[-id]
		var q := k.trim_prefix("s_").split("-"); p.god = true; m.haunt_t = 999; Game.opt.autofire = false; if q.size() > 3: m.roster = [q[3]]
		if q[0] == "mansion": p.snap(m.mansion.center(m.mansion.seals[1]) + Vector3(.5, 0, 4), 0); await _w(4.5)
		else: m.broken = 3; m.call("_enter_" + q[0]); await _w(5.0)
		m.hud.toasts.clear(); m.hud.ttl[2] = 0; if m.scares.has_method("_h_" + q[1]): m.scares.call("_h_" + q[1], m.roster[0])
		else: m.scares.call("_" + q[1])
		await _w(.01 * int(q[2])); _save(out); return
	if k.begins_with("g_"): # g_<id>[-pose]: retrato de corpo inteiro, sem HUD nem cristal na frente
		var q := k.trim_prefix("g_").rsplit("-", true, 1); var rk: Vector2i = m.mansion.rooms.keys().filter(func(x): return not x in m.mansion.seals and x != m.mansion.start and x != m.mansion.boss)[0]; var c := m.mansion.center(rk); p.snap(c + Vector3(0, 0, 2.6), 0); await _w(3.0); m.haunt_t = 999; Game.opt.autofire = false
		var f := m.spawn(q[0], c + Vector3(0, 0, -.5), c, 5); m.hud.visible = false; p.cam.cull_mask &= ~(1 << 11); f.stun = 99; await _w(1.1); f.rotation.y = .35; if q.size() > 1: f.body.set_process(true); if f is Wraith: f._pose(q[1], 0) 
		else: f.body.set_pose(f.P.get(q[1] if q.size() > 1 else "stalk", f.P.idle))
		p.pitch = -.42 if q[0] == "rastejante" else -.12; await _w(1.0); _save(out); return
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
		"choke", "lift", "push", "purify", "purify1", "purify2", "purify3", "ash", "ash2", "fail", "fail2", "miss", "flash", "flash2", "trap", "pola", "dome", "fire", "reload", "dead", "haunt", "pure":
			var rk: Vector2i = m.mansion.rooms.keys().filter(func(x): return not x in m.mansion.seals and x != m.mansion.start and x != m.mansion.boss)[0]; var c := m.mansion.center(rk); p.snap(c + Vector3(.4 if k in ["choke", "lift"] else 1.9, 0, 2.6), 0); await _w(3.5); Game.opt.autofire = false; m.haunt_t = 999
			if k == "salt": Game.weapon_lv.shotgun = 1; Game.weapon = "shotgun"
			var f := m.spawn("bride" if k in ["lift", "salt", "pure", "fail", "fail2", "flash", "flash2", "trap", "pola"] else "observer", c + Vector3(1.1, 0, -1.6), c, 5); m.hud.toasts.clear(); await _w(1.0); f.tk = 99; f.spawn_t = 0
			if k in ["choke", "lift", "push"]:
				f.tk_kind = k; f.go("seize"); f.line = Tether.new(); f.add_child(f.line); p.look_idle = 1; await _w(.8 if k == "push" else 2.2)
			elif k.begins_with("purify") or k in ["ash", "ash2", "fail", "fail2", "miss"]:
				f.stun = 99; await _w(.1)
				if k != "miss": var q: Vector3 = f.center() - p.cam.global_position; p.yaw = atan2(-q.x, -q.z); p.pitch = atan2(q.y, Vector2(q.x, q.z).length()); await _w(.15)
				else: p.yaw += .9; await _w(.15)
				p.rites.purify(); await _w({ purify = 1.0, purify1 = 1.5, purify2 = 2.3, purify3 = 3.2, ash = 4.15, ash2 = 4.9, fail = 2.3, fail2 = 2.85, miss = .25 }[k])
			elif k in ["flash", "flash2", "trap", "pola"]:
				Game.known.bride = true; f.stun = 99; await _w(.1); var q: Vector3 = f.center() - p.cam.global_position; p.yaw = atan2(-q.x, -q.z); p.pitch = atan2(q.y, Vector2(q.x, q.z).length()); await _w(.15); p.rites.photo(); await _w(.7 if k != "flash" else .6)
				if k != "flash": RenderingServer.render_loop_enabled = true; await _w(.2); RenderingServer.render_loop_enabled = false; await _w({ flash2 = .1, trap = .65, pola = 3.0 }[k])
			elif k == "fire": p.cmd.fire = true; await _w(.5)
			elif k == "dead": p.god = false; p.hp = 1; f.home = f.position; p.iframe = 0; p.hurt(50, Vector3.FORWARD); await _w(1.3)
			elif k == "reload": p.ammo = 3; p._reload(); await _w(.5)
			elif k == "pure": await _w(.1)
			elif k == "dome": p.rites.sanctuary(); await _w(1.1)
			else: await _w(1.2)
		"soul_observer", "soul_bride", "soul_crianca", "soul_sem_rosto", "soul_bruxa", "soul_ceifador", "soul_carcereiro", "soul_necromante", "soul_imitador", "soul_rastejante", "soul_devorador", "soul_infernal", "soul_mae", "soul_sineiro", "soul_cirurgiao":
			var c := m.mansion.center(m.mansion.start); var id := k.trim_prefix("soul_"); p.god = true; Game.captured[id] = 1; Game.souls = [id, "bruxa" if id != "bruxa" else "ceifador"]; Game.captured.bruxa = 1; p.snap(c + Vector3(0, 0, 3.5), 0); m.haunt_t = 999
			for x in [-1.3, 1.2]: var f := m.spawn("ceifador", c + Vector3(x, 0, -1.6 + x * .3), c, 5); f.stun = 99; f.hp_max = 9999; f.hp = 9999
			await _w(1.5); Game.opt.autofire = false; p.cam_pitch = -.1; p.cmd.soul0 = true; await _w(.05); p.cmd.soul0 = false
			if id == "imitador": p.cmd.fire = true
			m.hud.ttl[2] = 0; m.hud.toasts.clear(); await _w({ observer = .8, bride = .68, crianca = .4, sem_rosto = 1.0, bruxa = .55, ceifador = .20, carcereiro = .55, necromante = 1.0, imitador = .9, rastejante = .50, devorador = 1.3, infernal = .9, mae = .8, sineiro = .55, cirurgiao = 1.5 }[id])
			if id == "infernal": p.snap(p.global_position, PI); await _w(.1)
		"cap2", "cap3", "cap4": # captura: fim do puxão, implosão, chegada na mão
			var c := m.mansion.center(m.mansion.start); p.god = true; p.snap(c + Vector3(0, 0, 3), 0); var f := m.spawn("bruxa", c + Vector3(0, 0, -1.2), c, 5); await _w(1.3); f.hit(f.hp * .9, Vector3.FORWARD); await _w(.3); p.cmd.use = true
			while is_instance_valid(f) and f.alive and f.cap < (.82 if k == "cap2" else 2.0): await get_tree().physics_frame
			await _w({ cap2 = .02, cap3 = .36, cap4 = .72 }[k])
		"gate": p.snap(m.mansion.center(m.mansion.boss), 0); m._open_grave(); await _w(1.4); var q := m.gate_spot(m.mansion.boss) - p.global_position; p.snap(p.global_position - q * .5, atan2(-q.x, -q.z)); await _w(1)
		"warp1", "warp2", "warp3": p.snap(m.mansion.center(m.mansion.seals[0]) + Vector3(0, 0, 1), 0); m._switch("mansion", m.mansion.center(m.mansion.seals[1]), 0, func(): pass, m.mansion.center(m.mansion.seals[0]) + Vector3(0, 0, -2), Game.COL.rift, Arenas.portal(m, m.mansion.center(m.mansion.seals[0]) + Vector3(0, 0, -2), Game.COL.rift)); await _w({ warp1 = .62, warp2 = 1.5, warp3 = 2.3 }[k])
		"grave", "grave2", "tomb0", "tomb1", "tomb2", "tomb3", "plaza", "slam":
			m.broken = 3; p.god = true; m._enter_grave(); await _w(4.2); var y := m.grave_root
			if k == "grave2": p.snap(Mission.GRAVE_AT + Vector3(0, 0, 57), .5); y.next = 4; await _w(.6)
			elif k.begins_with("tomb"):
				p.snap(Mission.GRAVE_AT + Vector3(0, 0, 69), 0); y.next = 4; await _w(.3); y._burst(m.roster[1]); var t = y.tombs.filter(func(q): return q.used)[0]; var v: Vector3 = t.pos - y.here(); p.snap(p.global_position, atan2(-v.x, -v.z)); await _w([.9, 1.38, 2.1, 3.0][int(k.right(1))])
			elif k in ["plaza", "slam"]: y.next = 4; p.snap(Mission.GRAVE_AT + Vector3(0, 0, 10), 0); await _w({ plaza = 2.0, slam = 4.8 }[k])
			if k == "slam": var b := m.boss; b.position = Arenas_at(); b.hp = b.hp_max * .6; b.phase = 2; b.did = false; b.last = "slam"; b.go("slam"); b.act("2H_Melee_Attack_Chop", .55); p.snap(Mission.GRAVE_AT + Vector3(1, 0, 6), 0); await _w(1.25)
	if k.begins_with("cr_") or k == "door": m.broken = 3; p.god = true; m.roster = ["bruxa", "ceifador", "necromante", "carcereiro"]
	if k == "door": m._enter_grave(); await _w(4.2); m.grave_root.woke = true; m.boss = Gravedigger.new(); m.add_child(m.boss); m.boss.setup(m, p, Mission.GRAVE_AT); m._boss_dead(m.boss, false); p.snap(Mission.GRAVE_AT + Vector3(1, 0, -6), 0); await _w(3.4)
	elif k.begins_with("cr_"):
		m._enter_crypt(); await _w(4.2); var y := m.crypt_root; var go := func(c: Vector2i, yw: float, o := Vector3.ZERO): p.snap(Mission.CRYPT_AT + Catacomb.mid(c) + o, yw); m.hud.toasts.clear()
		y.ambush = 9; y.shade_t = 99
		match k:
			"cr_in": await _w(.3)
			"cr_tun": go.call(Vector2i(4, 17), -PI / 2); await _w(.5)
			"cr_hand": go.call(Vector2i(1, 15), 0.0); await _w(.2); go.call(Vector2i(1, 14), 0.0, Vector3(0, 0, .6)); await _w(1.2)
			"cr_altar": go.call(Vector2i(7, 15), 0.0, Vector3(0, 0, 1)); await _w(.5)
			"cr_lit": go.call(Vector2i(7, 15), 0.0, Vector3(0, 0, 1)); y._kindle(0); await _w(1.0)
			"cr_burst": go.call(Vector2i(1, 15), 0.0); y.traps.clear(); await _w(.3); y.rouse(["bruxa"], Callable()); await _w(.5); var t: Dictionary = y.coffins.filter(func(q): return q.used)[0]; var v: Vector3 = t.pos - y.here(); p.snap(p.global_position, atan2(-v.x, -v.z)); await _w(1.0)
			"cr_hand2": go.call(Vector2i(1, 14), 0.3, Vector3(0, 0, 1.0)); y.traps.map(func(t): t.freed = true); await _w(1.4); p.snap(p.global_position, PI / 2 - .5)
			"cr_wall", "cr_water", "cr_wave":
				go.call(Vector2i(7, 14) if k == "cr_wave" else Vector2i(4, 17), 0.0 if k == "cr_wave" else -PI / 2, Vector3(0, 0, 3.5) if k == "cr_wave" else Vector3.ZERO); y.traps.clear(); y.vigil_t = 99; await _w(.3); y.busy = true; y.alive = 9
				if k == "cr_wave": y.rouse(["alma", "alma", "alma", "alma", "alma"], Callable()); await _w(6.0)
				elif k == "cr_wall": y._from_wall("alma"); await _w(2.1)
				else: y._from_water("alma"); await _w(1.35)
			"cr_vigil": go.call(Vector2i(4, 17), -PI / 2); y.traps.clear(); y.vigil_t = 0; await _w(2.0)
			"cr_shade": go.call(Vector2i(4, 17), -PI / 2); y.shade_t = 0; await _w(.3); y.shade.position = Catacomb.mid(Vector2i(6, 17)); await _w(.5)
			"cr_hall": y.opened = true; go.call(Vector2i(7, 9), 0.0); await _w(.5)
			_:
				y.opened = true; go.call(Vector2i(7, 4), 0.0, Vector3(0, 0, -1)); await _w(3.0 if k == "cr_wake" else 5.5); var b: Mother = m.boss; var z := func(q: String): b.last = q; b.did = false; b.n = 0; b.position = Mission.CRYPT_AT + Vector3(0, 0, -2); b.go(q); p.snap(Mission.CRYPT_AT + Vector3(0, 0, 4.2), 0)
				if k == "cr_mae": Game.opt.autofire = false; await _w(1.5); b.stun = 9; p.snap(b.global_position + Vector3(0, 0, 4.4), 0); b.rotation.y = .2; m.hud.visible = false; p.cam.cull_mask &= ~(1 << 11); p.pitch = .28; b.body.set_pose(Mother.REACH); await _w(1.0)
				elif k == "cr_maos": z.call("maos"); await _w(1.45)
				elif k == "cr_weep": z.call("pranto"); b.set("st", 1.0); await _w(.35)
				elif k == "cr_fall": p.pitch = .1; b.hp = 5; b.hit(20, Vector3.ZERO); p.snap(b.global_position + Vector3(0, 0, 4.0), 0); await _w(1.2)
	elif k.begins_with("ch_"):
		m.broken = 3; p.god = true; m.roster = ["bruxa", "ceifador", "necromante", "carcereiro"]; m._enter_church(); await _w(4.2); var y := m.church_root; y.storm = 999; y.odd = 999; m.hud.toasts.clear(); var go := func(v: Vector3, yw: float): p.snap(Mission.CHURCH_AT + v, yw); m.hud.toasts.clear()
		match k:
			"ch_in": await _w(.3)
			"ch_see", "ch_look", "ch_stand": go.call(Vector3(0, 0, 38.6) if k == "ch_look" else Vector3(0, 0, 31.5) if k == "ch_stand" else Vector3(0, 0, 41), -.45 if k != "ch_see" else 0.0); await _w(.3); y.act = { ch_see = 0, ch_look = 1, ch_stand = 2 }[k]; y.flash(); await _w(.10)
			"ch_aisle": go.call(Vector3(-9.0, 0, 41), -.12); await _w(.4)
			"ch_bell": go.call(Vector3(-8.0, 0, 38.5), .15); p.pitch = .3; p.cam_pitch = .3; await _w(.4)
			"ch_ring": go.call(Vector3(-8.6, 0, 36.5), .0); y._toll(0); await _w(1.1)
			"ch_box": go.call(Vector3(-7.9, 0, 33.0), .35); await _w(.2); y.rouse(["bruxa"], Callable()); await _w(2.05)
			"ch_glass": go.call(Vector3(-4.9, 0, 25.0), PI / 2 - .25); await _w(.2); y.busy = true; y.alive = 1; y._crash(y.panes.filter(func(q): return q.pos.x < 0 and q.pos.z == 27)[0], "ceifador"); await _w(.95)
			"ch_pew": go.call(Vector3(0, 0, 41), 0.0); await _w(.2); y.hurl(p.global_position, 5, 1.0); await _w(1.15)
			"ch_altar": y.opened = false; go.call(Vector3(0, 0, 13), 0.0); await _w(.4)
			_:
				y.opened = true; go.call(Vector3(0, 0, 4.5), 0.0); await _w(3.9 if k == "ch_wake" else 6.5); var b: Sineiro = m.boss; var z := func(q: String): b.cool = 9; b.last = q; b.did = false; b.n = 0; b.position = Mission.CHURCH_AT + Vector3(0, 0, -2.5); b.yaw = 0; b._pick(); b.last = q; b.did = false; b.n = 0; b.go(q); p.snap(Mission.CHURCH_AT + Vector3(0, 0, 4.0), 0)
				if k == "ch_boss": Game.opt.autofire = false; await _w(1.5); b.stun = 9; b.go("idle"); p.snap(b.global_position + Vector3(0, 0, 4.0), 0); b.rotation.y = .2; b.body.set_pose(Sineiro.IDLE); m.hud.visible = false; p.cam.cull_mask &= ~(1 << 11); p.pitch = .16; await _w(1.0); print("MACE ", b.mace.global_transform, " vis ", b.mace.is_visible_in_tree(), " hand ", b.bone("hand.r"), " st ", b.state, " links ", b.links.multimesh.visible_instance_count)
				elif k == "ch_hammer": z.call("martelo"); await _w(1.02)
				elif k == "ch_spin": z.call("giro"); await _w(1.5)
				elif k == "ch_noose": z.call("forca"); await _w(1.75)
				elif k == "ch_fall": b.hp = 5; b.hit(20, Vector3.ZERO); p.snap(b.global_position + Vector3(0, 0, 4.0), 0); await _w(1.4)
	elif k.begins_with("ho_"):
		m.broken = 3; p.god = true; m.roster = ["bruxa", "ceifador", "necromante", "carcereiro"]; m._enter_hospital(); await _w(4.2); var y := m.hospital_root; y.odd = 999; y.nurse_t = 999; y.chair_t = 999; y.ambush = 9; var go := func(v: Vector3, yw: float): p.snap(Mission.HOSPITAL_AT + v, yw); m.hud.toasts.clear(); m.hud.ttl[2] = 0
		match k:
			"ho_in": await _w(.3)
			"ho_desk": go.call(Vector3(2, 0, 47), .75); await _w(.3)
			"ho_hall": go.call(Vector3(0, 0, 36), 0); await _w(.4)
			"ho_side": go.call(Vector3(-17.6, 0, 36.5), -PI / 2 + .1); await _w(.4)
			"ho_ward": go.call(Vector3(-2.6, 0, 28.8), PI / 2); y.power_up("A"); await _w(1.0)
			"ho_ward2": go.call(Vector3(16, 0, 28.8), PI / 2 + .35); y.veils.map(func(v): v.want = 1.0); await _w(1.2)
			"ho_sit": go.call(Vector3(-2.9, 0, 29.5), PI / 2 - .3); y.power_up("A"); y.sheets.A.lie.visible = false; y.sheets.A.sit.visible = true; await _w(.8)
			"ho_morgue": go.call(Vector3(-3.0, 0, 17.6), .95); y.power_up("M"); await _w(.9)
			"ho_xray": go.call(Vector3(8.4, 0, 12.6), 0); y.xray.set_shader_parameter("wrong", 1.0); await _w(.4)
			"ho_lab": go.call(Vector3(3, 0, 11), -2.2); y.power_up("L"); await _w(.9)
			"ho_panel": go.call(Vector3(-7.9, 0, 26.2), -.3); await _w(.4)
			"ho_zap": go.call(Vector3(-7.9, 0, 26.2), -.3); y._power(0); await _w(.24)
			"ho_bed": go.call(Vector3(-9.7, 0, 29.6), 0); await _w(.2); y.busy = true; y.alive = 1; y._from_bed(y.beds.filter(func(b): return b.zone == "A" and b.pos.z < 26 and b.pos.x < -9)[-1], "bruxa"); await _w(1.12)
			"ho_drawer": go.call(Vector3(-10.2, 0, 13.6), .1); y.power_up("M"); await _w(.5); y.busy = true; y.alive = 1; y._from_drawer(y.doors[16], "ceifador"); await _w(1.5)
			"ho_veil": go.call(Vector3(-8.6, 0, 25.9), 1.2); await _w(.5); y.busy = true; y.alive = 1; y._from_veil(y.veils[1], "necromante"); await _w(.8)
			"ho_nurse", "ho_grab", "ho_turn": go.call(Vector3(-4, 0, 21.6), PI / 2); y.power_up("#"); y.nurse = Hospital.nurse_model(); y.add_child(y.nurse); y.nurse.position = Vector3(-4 - (2.3 if k == "ho_grab" else 3.2), 0, 21.6); y.nurse.rotation.y = PI / 2 - .1; y.set_process(false); y.busy = true; y.alive = 1; y.nurse.set_pose(Hospital.N_GRAB if k == "ho_grab" else Hospital.N_TURN if k == "ho_turn" else Hospital.N_WALK, 300); await _w(1.0)
			"ho_soak": # a Enfermeira e a cadeira de verdade: parado de frente, depois de costas
				go.call(Vector3(-6, 0, 36), -PI / 2); y.nurse_t = .1; y.odd = 1.0; y.chair_t = 999
				for i in 26: await _w(.5); print("soak %.1f enfermeira %s luz %.1f vida %.0f" % [i * .5, "%.1f m" % y.nurse.global_position.distance_to(p.global_position) if is_instance_valid(y.nurse) else "-", y.nurse_lit, p.hp])
				p.yaw = PI / 2; p.god = false; y.nurse_t = .1; await _w(.3); p.yaw = -PI / 2
				for i in 24: await _w(.5); print("costas %.1f enfermeira %s vida %.0f" % [i * .5, "%.1f m" % y.nurse.global_position.distance_to(p.global_position) if is_instance_valid(y.nurse) else "-", p.hp])
				y.chair_t = 0; y.nurse_t = 999; var c0: Vector3 = y.chair.position; await _w(3.0); print("cadeira andou ", y.chair.position != c0)
			"ho_stuck": # fantasma preso na parede, caçador parado: precisa sair sozinho
				go.call(Vector3(-3.04, 0, 25.18), 0.0); y.busy = true; y.alive = 1; var f: Foe = m.spawn("infernal", Mission.HOSPITAL_AT + Vector3(-1.8, 0, 26.1), Mission.HOSPITAL_AT, 11); f.hp = 9999; var blind := 0.0; var worst := 0.0
				for i in 300: await _w(.1); blind = 0.0 if p.clear_line(p.global_position + Vector3.UP * 1.3, f.global_position + Vector3.UP * 1.3) else blind + .1; worst = maxf(worst, blind)
				print("preso no máximo %.1f s" % worst)
			"ho_gate": go.call(Vector3(0, 0, 13.5), 0); await _w(.4)
			_:
				y.opened = true; y.gate.queue_free(); go.call(Vector3(0, 0, 6.0), 0.0); await _w(2.4 if k == "ho_wake" else 6.5); var b: Cirurgiao = m.boss; var z := func(q: String): b.cool = 9; b.last = q; b.position = Mission.HOSPITAL_AT + Vector3(0, 0, -2.5); b.yaw = 0; b._pick(); b.last = q; b.did = false; b.n = 0; b.go(q); p.snap(Mission.HOSPITAL_AT + Vector3(0, 0, 4.0), 0); m.hud.toasts.clear()
				if k == "ho_boss": Game.opt.autofire = false; await _w(1.5); b.stun = 9; b.go("idle"); p.snap(b.global_position + Vector3(0, 0, 3.8), 0); b.rotation.y = .2; b.body.set_pose(Cirurgiao.IDLE); m.hud.visible = false; p.cam.cull_mask &= ~(1 << 11); p.pitch = .14; await _w(1.0)
				elif k == "ho_face": Game.opt.autofire = false; await _w(1.5); b.stun = 9; b.go("idle"); p.snap(b.global_position + Vector3(0, 0, 1.7), 0); b.rotation.y = .1; b.body.set_pose(Cirurgiao.IDLE); m.hud.visible = false; p.cam.cull_mask &= ~(1 << 11); p.pitch = .5; await _w(1.0)
				elif k == "ho_knives": z.call("bisturis"); await _w(.95)
				elif k == "ho_cut": z.call("talho"); await _w(.72)
				elif k == "ho_light": z.call("foco"); await _w(1.68)
				elif k == "ho_shock": z.call("choque"); await _w(1.02)
				elif k == "ho_ram": z.call("maca"); await _w(.5); p.snap(Mission.HOSPITAL_AT + Vector3(0, 0, 7.2), 0); await _w(1.14)
				elif k == "ho_fall": b.hp = 5; b.hit(20, Vector3.ZERO); p.snap(b.global_position + Vector3(0, 0, 4.0), 0); await _w(1.4)
	_save(out)
func Arenas_at() -> Vector3: return Mission.GRAVE_AT + Vector3(0, 0, -1)
func _w(t: float) -> void: await get_tree().create_timer(t).timeout
func _save(o: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 5: await RenderingServer.frame_post_draw
	print("draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " tri ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	get_viewport().get_texture().get_image().save_png(o); get_tree().quit()
