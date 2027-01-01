extends Node
## Cada fantasma caça um jogador parado, depois é enfraquecido e exorcizado ou fotografado. -- [ids...]
func _ready() -> void:
	var ids := Array(OS.get_cmdline_user_args()); Game.persist = false; Game.runs = 1; Game.opt.autofire = false; var bad := 0
	var m := Mission.new(); m.fixed_seed = 11; add_child(m); m.hud.bot = true; m.scares.calm = 9999; m.haunt_t = 9999; var p := m.player; var k: Vector2i = m.mansion.seals[0]; var c := m.mansion.center(k); await _w(1)
	for id in ids:
		seed(hash(id)); p.snap(c + Vector3(0, 0, 4), 0); p.hp = 100; var f := m.spawn(id, c + Vector3(1, 0, -2), c, 5); f.tk = 999.0 if id != "sem_rosto" else 20.0; var st := {}; var t0: float = p.stats.dmg_taken; var last := ""; var far := 0.0
		for i in 60 * 22:
			await get_tree().physics_frame; p.hp = 100; p.corruption = 0; p.yaw += .012 if id == "sem_rosto" else 0.0 # um olhar parado prende o Sem-Rosto
			if f.state != last: last = f.state; st[last] = st.get(last, 0) + 1
			var o := f.global_position - c; o.y = 0; far = maxf(far, o.length())
		var d: float = p.stats.dmg_taken - t0; var hard := Rites.RESIST.has(id); var won := false; p.energy = 100
		for x in get_tree().get_nodes_in_group("foes"): if x != f: x.die(false)
		if not hard: f.hp = f.hp_max * .1; f.weak = true; f.weak_t = 9; f.can_capture = true; await _aim(p, f, c); p.rites.purify(); await _w(4.5); won = not is_instance_valid(f) or f.pure
		else:
			f.stun = 9; await _aim(p, f, c); p.rites.purify(); await _w(3.2); var held: bool = is_instance_valid(f) and f.alive and Game.known[id]; p.cds.photo = 0; p.energy = 100; f.stun = 9; await _w(1); await _aim(p, f, c); p.rites.photo(); await _w(6); won = held and m.caps[id] > 0
		var fine := d > 5 and st.size() >= 3 and won and far < 9; if not fine: bad += 1
		print("%s %s dano %d | golpes %s | dist %.1f | vencido %s%s" % ["hunt" if fine else "FALHOU", id, d, st, far, won, " (resistiu e caiu no flash)" if hard else ""])
		for x in get_tree().get_nodes_in_group("foes"): x.die(false)
		await _w(2)
	print("hunt: ", "OK" if bad == 0 else "%d problemas" % bad); get_tree().quit(bad)
func _aim(p: Player, f: Foe, c: Vector3) -> void:
	var g := f.global_position; g.y = p.global_position.y; var d := c + Vector3(0, 0, 3.5) - g; d.y = 0; p.snap(g + d.normalized() * 3.2, 0); await _w(.05)
	var z := f.center() - p.cam.global_position; p.yaw = atan2(-z.x, -z.z); p.pitch = atan2(z.y, Vector2(z.x, z.z).length()); p.cam_yaw = p.yaw; p.cam_pitch = p.pitch; await _w(.05)
func _w(t: float) -> void: for i in int(t * 60): await get_tree().physics_frame
