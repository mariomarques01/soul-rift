class_name Wraith extends Foe
## Os dez fantasmas comuns: mesma base de corpo e poses, um jeito de caçar para cada um.

## h altura, hp, v velocidade, far distância preferida, fl flutua, eye altura do rosto (fz: quanto ele fica à frente), lit brilho próprio, tk telecinese, vo vozes
const T := {
	crianca = { h = 1.30, hp = 70, v = 4.6, far = 4.5, fl = false, eye = 1.10, lit = .25, rim = .35, tk = ["push"], vo = ["laugh", "laugh", "whisper"], r = .42 },
	sem_rosto = { h = 2.30, hp = 120, v = 7.0, far = 0.0, fl = true, eye = 2.08, lit = .25, rim = .5, tk = ["choke"], vo = ["breath", "whisper"], r = .55 },
	bruxa = { h = 2.12, hp = 115, v = 2.8, far = 7.5, fl = true, eye = 1.98, mist = 0.9, rim = 0.45, tk = ["lift", "push"], vo = ["laugh", "whisper", "cry"], r = .55 },
	ceifador = { h = 2.60, hp = 150, v = 3.2, far = 0.0, fl = true, eye = 2.26, mist = 0.9, rim = 0.5, tk = ["lift"], vo = ["breath", "growl"], r = .62 },
	carcereiro = { h = 2.38, hp = 190, v = 2.3, far = 0.0, fl = true, eye = 2.19, mist = 0.8, rim = 0.45, tk = [], vo = ["growl", "chain"], r = .70 },
	necromante = { h = 2.40, hp = 140, v = 2.4, far = 8.0, fl = true, eye = 2.24, mist = 0.9, rim = 0.5, tk = ["lift", "choke"], vo = ["whisper", "growl"], r = .55 },
	imitador = { h = 1.92, hp = 125, v = 4.2, far = 6.0, fl = false, eye = 1.80, mist = 0.45, rim = 0.4, tk = [], vo = ["breath", "whisper"], r = .5 },
	rastejante = { h = .95, fz = .5, hp = 110, v = 5.0, far = 3.6, fl = false, eye = .59, mist = 0, rim = 0.35, tk = [], vo = ["growl", "breath"], r = .8 },
	devorador = { h = 2.30, hp = 210, v = 1.9, far = 0.0, fl = true, eye = 2.15, mist = 0.8, rim = 0.45, tk = [], vo = ["growl", "roar"], r = .85 },
	infernal = { h = 2.22, hp = 175, v = 3.3, far = 0.0, fl = true, eye = 2.07, mist = 0.6, rim = 0.45, tk = ["push"], vo = ["growl", "roar"], r = .72 },
}
const P := {
	idle = { chest = Vector3(6, 0, 0), head = Vector3(2, 0, 4), "arm.l" = Vector3(-8, 0, 4), "fore.l" = Vector3(-16, 0, 0), "hand.l" = Vector3(-6, 0, 0) },
	stalk = { chest = Vector3(15, 0, 0), head = Vector3(-10, 0, -5), "arm.l" = Vector3(-30, 0, 9), "fore.l" = Vector3(-34, 0, 0), "hand.l" = Vector3(-12, 0, 0), skirt = Vector3(-8, 0, 0) },
	wind = { chest = Vector3(-12, 22, 0), head = Vector3(8, -16, 0), "arm.l" = Vector3(-24, 0, 26), "fore.l" = Vector3(-50, 0, 0), "arm.r" = Vector3(-130, 0, -24), "fore.r" = Vector3(-34, 0, 0), "hand.r" = Vector3(-10, 0, 0) },
	lunge = { chest = Vector3(36, -24, 0), head = Vector3(-26, 14, 0), "arm.l" = Vector3(-52, 0, 10), "fore.l" = Vector3(-18, 0, 0), "arm.r" = Vector3(-42, 0, 26), "fore.r" = Vector3(-6, 0, 0), skirt = Vector3(-22, 0, 0) },
	cast = { chest = Vector3(-8, 0, 0), head = Vector3(-4, 0, 0), "arm.l" = Vector3(-92, 0, 12), "fore.l" = Vector3(-12, 0, 0), "hand.l" = Vector3(-34, 0, 0), skirt = Vector3(6, 0, 0) },
	raise = { chest = Vector3(-16, 0, 0), head = Vector3(-22, 0, 0), "arm.l" = Vector3(-142, 0, 28), "fore.l" = Vector3(-18, 0, 0), "hand.l" = Vector3(-20, 0, 0) },
	scream = { chest = Vector3(-18, 0, 0), head = Vector3(-24, 0, 0), "arm.l" = Vector3(10, 0, 44), "fore.l" = Vector3(-20, 0, 0), "hand.l" = Vector3(-24, 0, 0) },
	recover = { chest = Vector3(30, 0, 0), head = Vector3(20, 0, 10), "arm.l" = Vector3(-14, 0, 0), "fore.l" = Vector3(-10, 0, 0) },
	seize = { chest = Vector3(-4, 0, 0), head = Vector3(6, 0, -12), "arm.r" = Vector3(-90, 0, 4), "fore.r" = Vector3(-4, 0, 0), "hand.r" = Vector3(-36, 0, 0), "arm.l" = Vector3(12, 0, 26), "fore.l" = Vector3(-18, 0, 0) },
	hold = { chest = Vector3(-14, 0, 0), head = Vector3(-2, 0, 18), "arm.r" = Vector3(-114, 0, 0), "fore.r" = Vector3(-4, 0, 0), "hand.r" = Vector3(26, 0, 0), "arm.l" = Vector3(-34, 0, 40), "fore.l" = Vector3(-22, 0, 0) },
	weak = { chest = Vector3(42, 0, 4), head = Vector3(24, 10, 0), "arm.l" = Vector3(-50, 0, -6), "fore.l" = Vector3(-56, 0, 0), "arm.r" = Vector3(-18, 0, 4) },
}
## Postura de cada um, para ninguém ficar parado igual ao outro.
const SIG := {
	bruxa = { idle = { chest = Vector3(24, 10, 0), head = Vector3(-20, -14, 10), "arm.l" = Vector3(-52, 0, 20), "fore.l" = Vector3(-58, 0, 0), "hand.l" = Vector3(-30, 0, 0), "arm.r" = Vector3(-26, 0, -8), "fore.r" = Vector3(-30, 0, 0) }, stalk = { chest = Vector3(30, -8, 0), head = Vector3(-28, 12, -12), "arm.l" = Vector3(-78, 0, 16), "fore.l" = Vector3(-34, 0, 0), "hand.l" = Vector3(-38, 0, 0), "arm.r" = Vector3(-28, 0, -10), "fore.r" = Vector3(-28, 0, 0), skirt = Vector3(-10, 0, 0) } },
	ceifador = { idle = { chest = Vector3(8, 6, 0), head = Vector3(14, 0, 12), "arm.l" = Vector3(-18, 0, 12), "fore.l" = Vector3(-24, 0, 0), "hand.l" = Vector3(10, 0, 0), "arm.r" = Vector3(-34, 0, -14), "fore.r" = Vector3(-44, 0, 0) }, stalk = { chest = Vector3(16, 12, 0), head = Vector3(6, -10, -10), "arm.l" = Vector3(-84, 0, 6), "fore.l" = Vector3(-10, 0, 0), "hand.l" = Vector3(-24, 0, 0), "arm.r" = Vector3(-30, 0, -18), "fore.r" = Vector3(-50, 0, 0), skirt = Vector3(-10, 0, 0) } },
	carcereiro = { idle = { chest = Vector3(26, 0, 6), head = Vector3(18, 0, -14), "arm.l" = Vector3(-22, 0, 8), "fore.l" = Vector3(-8, 0, 0), "arm.r" = Vector3(-14, 0, -4), "fore.r" = Vector3(-6, 0, 0) }, stalk = { chest = Vector3(34, 8, 6), head = Vector3(-18, -6, -16), "arm.l" = Vector3(-46, 0, 22), "fore.l" = Vector3(-20, 0, 0), "arm.r" = Vector3(-20, 0, -14), "fore.r" = Vector3(-12, 0, 0), skirt = Vector3(-8, 0, 0) } },
	necromante = { idle = { chest = Vector3(-6, 0, 0), head = Vector3(18, 0, 0), "arm.l" = Vector3(-44, 0, 22), "fore.l" = Vector3(-62, 0, 0), "hand.l" = Vector3(34, 0, 0) }, stalk = { chest = Vector3(-4, 6, 0), head = Vector3(12, -8, 8), "arm.l" = Vector3(-58, 0, 40), "fore.l" = Vector3(-50, 0, 0), "hand.l" = Vector3(40, 0, 0), skirt = Vector3(-8, 0, 0) } },
	imitador = { idle = { chest = Vector3(4, 24, 0), head = Vector3(4, -30, 34), "arm.l" = Vector3(4, 0, 3), "fore.l" = Vector3(-4, 0, 0), "arm.r" = Vector3(-10, 0, -22), "fore.r" = Vector3(-96, 0, 0), "hand.r" = Vector3(-30, 0, 0) }, stalk = { chest = Vector3(12, -18, 0), head = Vector3(-6, 22, -36), "arm.l" = Vector3(-10, 0, 14), "fore.l" = Vector3(-88, 0, 0), "hand.l" = Vector3(-40, 0, 0), "arm.r" = Vector3(6, 0, -3), "fore.r" = Vector3(-8, 0, 0) } },
	devorador = { idle = { chest = Vector3(-14, 0, 0), head = Vector3(-18, 0, -10), "arm.l" = Vector3(-34, 0, -10), "fore.l" = Vector3(-72, 0, 0), "hand.l" = Vector3(-10, 0, 0) }, stalk = { chest = Vector3(10, 0, 4), head = Vector3(-26, 0, 12), jaw = Vector3(12, 0, 0), "arm.l" = Vector3(-60, 0, 36), "fore.l" = Vector3(-36, 0, 0), "hand.l" = Vector3(-30, 0, 0), skirt = Vector3(-6, 0, 0) } },
	infernal = { idle = { chest = Vector3(18, 0, 0), head = Vector3(-16, 0, 6), "arm.l" = Vector3(-8, 0, 34), "fore.l" = Vector3(-52, 0, 0), "hand.l" = Vector3(-34, 0, 0) }, stalk = { chest = Vector3(32, 10, 0), head = Vector3(-30, -6, -6), "arm.l" = Vector3(-40, 0, 44), "fore.l" = Vector3(-44, 0, 0), "hand.l" = Vector3(-40, 0, 0), "arm.r" = Vector3(-12, 0, -40), "fore.r" = Vector3(-60, 0, 0), skirt = Vector3(-12, 0, 0) } },
}
const FACE := { chest = Vector3(4, 0, 0), head = Vector3(0, 0, 6), "arm.l" = Vector3(-96, 0, 12), "fore.l" = Vector3(-22, 0, 0), "hand.l" = Vector3(-26, 0, 0) }

var body: SpectreModel
var c: Dictionary
var cool := 1.4
var heat := 0.0
var fade := 1.0
var side := 1.0
var seen_t := 0.0
var yaw := 0.0
var aim := Vector3.ZERO
var from := Vector3.ZERO
var did := false
var n := 0                # golpes desde a última troca
var tick := 0.0
var was := Vector3.ZERO
var fires: Array = []     # rastro de fogo do Infernal
var dead_kin: Array = []  # mortos erguidos pelo Necromante

static func model(k: String) -> SpectreModel:
	var d: Dictionary = T[k]; if d.has("mist"): return SpectreModel.make(k, { rim_col = Game.ENTITIES[k].color, rim = d.rim, gain = .80, fade_h = d.mist, ember = 1.0 if k == "infernal" else 0.0 })
	return SpectreModel.make(k, { rim_col = Game.ENTITIES[k].color, rim = d.rim, gain = .74, fade_h = .30 if d.fl else 0.0, atlas = 1.0, lit = d.lit, wind = 0.0 })
static func make(k: String) -> Wraith:
	var w := Wraith.new(); var d: Dictionary = T[k]; w.id = k; w.c = d; w.hp_max = d.hp; w.radius = d.r; w.height = d.h; w.tint = Game.ENTITIES[k].color; w.body = model(k); w.add_child(w.body); w.mat = w.body.mat; w.body.set_pose(P.idle); w.body.gait.stepped.connect(w._step)
	if k in ["infernal", "devorador", "bruxa"]: var l := Mats.omni(w.tint, 1.5, 3.6, Vector3(0, .1, .6), w); w.remove_child(l); w.body.attach("chest", l)
	return w

## Pisada audível: pesada no Carcereiro e no Devorador, leve na Criança.
func _step(k: float) -> void:
	if not alive or not real or player == null or spawn_t > 0 or fade < .5: return
	Sfx.at("step", global_position, .5 + .5 * minf(k, 1.6), 1.35 - .5 * minf(k, 1.5))
	if k > .8 and to_player().length() < 7: Fx.kick(.05 * k)
func demo(s: String) -> void: _pose(s, 0); body.set_pose(body.pose, 400)
func tks() -> Array: return c.tk
func voices() -> Array: return c.vo
func hand() -> Vector3: return body.skel.global_transform * body.skel.get_bone_global_pose(body.bones["hand.r"]).origin if body.bones.has("hand.r") else center() + global_basis.z * .7
func tk_pose(s: String) -> void: _pose(s, 0); body.stiff = 110; body.position.y = .14 + sin(st * 8) * .03; heat = minf(.5, st); _paint()
func weak_move(dt: float) -> void: heat = 0; fade = 1; freeze(false); _pose("weak", dt); body.stiff = 40; body.position.y = -.14 if c.fl else 0.0; face(to_player(), dt, 3); _paint()
func _paint() -> void: mat.set_shader_parameter("alpha", fade); mat.set_shader_parameter("heat", heat * .6)

## Pose da cena. Passos, voo e tecido ficam com o Gait, que lê o deslocamento do corpo.
func _pose(s: String, dt: float) -> void:
	var p: Dictionary = (SIG[id][s] if SIG.has(id) and SIG[id].has(s) else P.get(s, P.idle)).duplicate()
	if id == "rastejante":
		var up := s in ["wind", "cast", "raise", "seize"]; p = { chest = Vector3(-26 if up else 0, 0, 0), head = Vector3(-18 if up else 0, 0, 0), tail = Vector3(16 if s == "weak" else 0, 0, 0) }
		if up: for q in [["l", 1.0], ["r", -1.0]]: p["leg1." + q[0]] = Vector3(-58, 0, 24 * q[1]); p["shin1." + q[0]] = Vector3(-26 + 18 * sin(st * 20), 0, 0)
		body.set_pose(p, 160); return
	if id == "bruxa" and s in ["cast", "raise"]: p["arm.r"] = Vector3(-34, 0, -10); p["fore.r"] = Vector3(-24, 0, 0) # o cajado fica de pé
	elif id == "ceifador" and P.has(s) and s != "idle" and s != "stalk": # a lâmina vai para trás e desce à frente
		var w := { wind = -42.0, lunge = 78.0 }.get(s, 6.0) as float; p["hand.r"] = Vector3(w - p.get("arm.r", p["arm.l"]).x - p.get("fore.r", p["fore.l"]).x, 0, 0)
	elif id == "necromante" and s in ["cast", "raise"]: var k := .42 if s == "cast" else .62; p["arm.l"] *= k; p["fore.l"] = Vector3(-26, 0, 0)
	if s in ["wind", "cast", "raise", "scream", "lunge"]: p.jaw = Vector3(16 + 3 * sin(st * 31), 0, 0) # o grito
	body.set_pose(p, 190.0 if s in ["wind", "lunge", "cast", "raise"] else 62.0)

func _seen() -> bool:
	var cm := get_viewport().get_camera_3d(); if cm == null: return false
	var d := center() - cm.global_position; return d.normalized().dot(-cm.global_basis.z) > .84 and d.length() < 20
func hit(amount: float, dir: Vector3, crit := false, knock := 0.0) -> void:
	if id == "necromante" and _kin() > 0 and not crit: amount *= .35; Fx.ring(global_position, tint, 1.6, .3)
	if id == "devorador" and state == "cast" and not crit: amount *= .2; Fx.spark(center() + global_basis.z * .6, tint, .5) # o vórtice engole as balas
	super(amount, dir, crit, knock)
func on_hit(_a: float, k: float) -> void:
	n += 1
	if k >= 1.5 and state in ["wind", "cast", "raise", "chain", "aim"]: _unline(); go("recover"); exposed = 1.2; heat = 0
	elif id == "imitador" and n >= 3 and state in ["idle", "stalk"]: n = 0; aim = to_player().normalized().cross(Vector3.UP) * side; side = -side; go("roll"); Sfx.at("dodge", global_position, .9); Fx.afterimage(body, tint, .4)
	elif id == "crianca" and n >= 4 and state in ["idle", "stalk"]: n = 0; go("vanish"); Sfx.at("laugh", global_position, 1.1, 1.25)
func die(was_captured: bool) -> void:
	super(was_captured)
	for m in dead_kin: if is_instance_valid(m) and m.alive: m.die(false)
func _kin() -> int: dead_kin = dead_kin.filter(func(m): return is_instance_valid(m) and m.alive); return dead_kin.size()

## Explosão no chão: o círculo enche e estoura.
func _blast(at: Vector3, r: float, delay: float, amt: float) -> void:
	at.y = player.global_position.y; var p := player; var col := tint; var v := dmg(amt); Fx.warn(at, r, delay, col.lerp(Color.RED, .35))
	if mission: mission.later(delay, func():
		Fx.pillar(at, col, r * .75, 3.4, .6); Fx.spark(at + Vector3.UP * .4, col, 1.3, .9); Fx.flash(at + Vector3.UP, col, 8, 8, .35); Sfx.at("burst", at, .9, .8); Fx.kick(.25)
		var d: Vector3 = p.global_position - at; d.y = 0; if d.length() < r: p.hurt(v, d.normalized()))
func _sweep(reach: float, ang: float, amt: float, force := 9.0) -> void:
	Sfx.at("slash", global_position, 1.1, .7); Fx.kick(.3); Fx.sweep(global_position + Vector3.UP * height * .52, yaw, tint.lerp(Color(1, .5, .45), .35), reach, ang, -.35 if id == "ceifador" else .25); if strike(reach, ang, amt): player.knock = Vector3(sin(yaw), 0, cos(yaw)) * force
func _wind(reach: float, ang: float, t: float) -> void: yaw = atan2(to_player().x, to_player().z); did = false; go("wind"); Fx.warn(global_position, reach, t, tint.lerp(Color.RED, .4), ang, yaw + PI); Sfx.at("charge", global_position, .8, .9)
func _place(at: Vector3) -> void:
	if bounds > 0: var o := at - home; o.y = 0; at = home + o.limit_length(bounds - .4)
	position = Vector3(at.x, home.y, at.z); was = position; reset_physics_interpolation(); var d := to_player(); rotation.y = atan2(d.x, d.z); Fx.ring(global_position, tint, 2, .4); if mission: mission.threat_behind(self)

func think(dt: float) -> void:
	cool -= dt; tick -= dt; var d := to_player(); var L := d.length(); var dir := d.normalized(); var seen := _seen(); seen_t = seen_t + dt if seen else 0.0
	if bound_t <= 0 and c.fl: body.position.y = .13 + sin(st * 1.7) * .09 + sin(st * .63) * .05
	elif not c.fl and state != "leap": body.position.y = 0
	_burning(dt)
	match state:
		"idle", "stalk": _hunt(dt, d, L, dir, seen)
		"vanish": # some e reaparece onde não se espera
			fade = 1; mat.set_shader_parameter("dissolve", clampf(st / .35, 0, 1))
			if st > (.8 if id != "crianca" else 1.5):
				mat.set_shader_parameter("dissolve", 0.0); var b: Vector3 = player.aim_back(); _place(player.global_position + (b.rotated(Vector3.UP, randf_range(-1.3, 1.3)) * randf_range(3.6, 5.0) if id == "crianca" else b * 2.9)); seen_t = 0; cool = minf(cool, .35); Sfx.at(c.vo[0], global_position, 1.2); go("stalk")
		"wind": _wind_up(dt, dir)
		"lunge":
			position += aim * (14.0 if id != "infernal" else 12.5) * dt; _trail(dt)
			if id == "infernal" and tick <= 0: tick = .11; _ignite(global_position)
			if not did and to_player().length() < radius + .95:
				did = player.hurt(dmg({ crianca = 11, infernal = 21 }.get(id, 17)), aim)
				if did: Fx.claw(tint); player.knock = aim * (4.0 if id == "crianca" else 13.0)
				if did and id == "crianca": player.energy = maxf(0, player.energy - 22); mission.hud_glitch(.8); Sfx.play("laugh", .9, 1.3)
			if st > (.75 if id == "infernal" else .3): go("recover"); exposed = 1.2; n = 0
		"roll":
			_trail(dt); position += aim * 9 * dt * (1 - st / .4); if st > .4: go("stalk"); cool = minf(cool, .3)
		"aim": # o Imitador copia o seu tiro: a linha trava pouco antes do disparo
			if st < .48: face(d, dt, 12); aim = (player.global_position + Vector3.UP * 1.25 - hand()).normalized()
			if tick <= 0: tick = .04; Fx.beam(hand(), hand() + aim * 14, Color(1, .2, .5) if st < .48 else Color(1.5, 1, 1), .018 if st < .48 else .04, .06)
			if st > .72:
				var a := hand(); var q := Geometry3D.get_closest_point_to_segment(player.global_position + Vector3.UP * 1.2, a, a + aim * 18); Sfx.at("shot", a, 1.1, .85); Fx.beam(a, a + aim * 16, tint, .11, .18); Fx.flash(a, tint, 7, 7, .15)
				if q.distance_to(player.global_position + Vector3.UP * 1.2) < .42 and player.clear_line(a, player.global_position + Vector3.UP * 1.2): player.hurt(dmg(12), aim)
				n += 1; if n % 3 != 0: go("aim"); st = .12
				else: go("recover"); exposed = .9
		"cast": _cast(dt, d, L, dir)
		"raise":
			if not did and st > .7:
				did = true; Fx.ring(global_position, tint, 6, .7, 1.6); Sfx.at("roar", global_position, .8, 1.4)
				for i in 2: var m: Foe = mission.raise_dead(global_position + dir.rotated(Vector3.UP, 1.1 if i else -1.1) * 2.2, home, bounds); if m: dead_kin.append(m)
			if st > 1.3: go("recover")
		"chain": # corrente lançada: se não esquivar, é arrastado até ele
			face(d, dt, 9 if st < .6 else 1); if line == null: line = Tether.new(); add_child(line)
			var k := clampf((st - .45) / .4, 0, 1); line.link(hand(), hand().lerp(player.global_position + Vector3.UP * 1.1, k), tint, 2, .05, .035, true, dt)
			if st > .85:
				if player.iframe <= 0 and L < 11 and not player.locked and not player.rites.busy() and player.clear_line(center(), player.global_position + Vector3.UP) and player.hurt(dmg(6), Vector3.ZERO): go("reel"); Sfx.play("chain", 1.1, .8); Fx.kick(.5)
				else: _unline(); go("recover"); exposed = 1.5
		"reel":
			if line: line.link(hand(), player.global_position + Vector3.UP * 1.1, tint, 2, .04, .04, true, dt)
			if L > 2.4: player.knock = -dir * 11
			if L <= 2.4 or st > .8: _unline(); _blast(global_position + dir * 1.5, 2.5, .62, 20); _wind(2.6, .8, .62)
		"leap":
			_trail(dt); var k := clampf(st / .5, 0, 1); var q := from.lerp(aim, k); position = Vector3(q.x, home.y, q.z); body.position.y = sin(PI * k) * 1.7
			if k >= 1: body.position.y = 0; Sfx.at("slam", global_position, .9, 1.3); Fx.kick(.35); Fx.ring(global_position, tint, 2.6, .4, 1.5); strike(2.1, PI, 17); go("recover"); exposed = 1.0
		"recover":
			if line: _unline()
			heat = move_toward(heat, 0, dt * 2); if st > (1.15 if exposed > 0 else .55): cool = randf_range(.9, 1.7); go("stalk")
	var s := state; if s in ["vanish", "reel", "chain", "aim"]: s = "cast" if s != "vanish" else "idle"
	elif s in ["leap", "roll"]: s = "lunge"
	if not (id == "sem_rosto" and state in ["idle", "stalk"] and seen): _pose(s, dt)
	_paint()

## Rastro de silhuetas nos movimentos bruscos.
var tr := 0.0
func _trail(dt: float) -> void:
	tr -= dt; if tr <= 0 and Game.opt.quality > 0: tr = .075; Fx.afterimage(body, tint, .30)
## O corpo falha como imagem de fita velha e reaparece um passo adiante.
var skip_t := randf_range(1.6, 3.2)
func _skip(dt: float, mv: Vector3, L: float) -> void:
	skip_t -= dt; if skip_t > 0 or mv.length() < .3: return
	skip_t = randf_range(1.5, 3.4) / speed_k; var v := mv.normalized() * (1.5 if L > 4.5 else .9); if L < 3.2 or not player.clear_line(global_position + Vector3.UP, global_position + v * 1.35 + Vector3.UP): return
	Fx.afterimage(body, tint, .45); body.jolt = 1.0; body.twitch = .3; position += v; reset_physics_interpolation(); Sfx.at("teleport", global_position, .18, 2.0)

func _hunt(dt: float, d: Vector3, L: float, dir: Vector3, seen: bool) -> void:
	heat = move_toward(heat, 0, dt * 2); fade = move_toward(fade, 1, dt * 3); var sp: float = c.v * speed_k; var mv := Vector3.ZERO
	if id == "sem_rosto": # imóvel sob o seu olhar; basta desviar os olhos
		freeze(seen and st > .3)
		if seen:
			if seen_t > 5.0:
				freeze(false); seen_t = 0; if mission: mission.hud_glitch(.25)
				go("vanish"); Sfx.at("teleport", global_position, .8)
			return
		face(d, dt, 14); var o := position - home; o.y = 0
		if L > 1.9 and (bounds <= 0 or o.length() < bounds - .1 or o.dot(dir) < 0): glide(dir * sp, dt, 9)
		elif L > 2.7: tk = minf(tk, .4) # você saiu do alcance: a garganta aperta de longe
		elif cool <= 0: aim = dir; _wind(2.9, 1.0, .5)
		return
	face(d, dt, 7)
	if c.far > 0: mv = dir * clampf(L - c.far, -1, 1) + dir.cross(Vector3.UP) * side * .75; if fmod(st, 2.6) < dt: side = -side
	elif L > 1.9: mv = dir
	glide(mv * sp, dt, 3.5 if c.fl else 6.0); if id != "rastejante" and id != "crianca": _skip(dt, mv, L)
	if cool > 0: return
	match id:
		"crianca":
			if L < 5.5: aim = dir; _wind(3.4, .25, .55); Sfx.at("laugh", global_position, 1, 1.3)
			elif seen_t > 2.2: go("vanish"); Sfx.at("laugh", global_position, 1, 1.25)
		"bruxa", "necromante", "devorador":
			did = false; n = 0
			if id == "necromante" and _kin() == 0 and randf() < .6 and mission and mission.has_method("raise_dead"): go("raise"); Sfx.at("charge", global_position, 1, .6)
			elif id != "devorador" or L < 9: go("cast"); Sfx.at("charge", global_position, .8, .5 if id == "devorador" else 1.2); side = 1.0 if randf() < .5 else -1.0
		"ceifador":
			if L < 3.3: _wind(3.9, 1.05, .8)
			elif L < 9 and randf() < .5: go("vanish"); Sfx.at("teleport", global_position, .9, .8)
			else: cool = .8
		"carcereiro":
			if L < 2.6: _blast(global_position + dir * 1.5, 2.6, .8, 21); _wind(2.6, .8, .8)
			elif L < 10: go("chain"); Sfx.at("chain", global_position, 1.2, .8)
		"imitador": if L < 13: n = 0; go("aim"); Sfx.at("charge", global_position, .7, 1.6)
		"rastejante":
			if L < 7.5 and randf() < .65: go("wind"); Sfx.at("growl", global_position, 1.1, 1.4)
			else: did = false; go("cast"); Sfx.at("growl", global_position, .8, 1.7)
		"infernal":
			if L > 3 and randf() < .6: _wind(9, .16, .8)
			else: did = false; n = 0; go("cast"); Sfx.at("roar", global_position, .8)

func _wind_up(dt: float, dir: Vector3) -> void:
	heat = minf(1, st * 1.6); if st - dt <= 0.02 and st > 0: Fx.burst(global_position + Vector3.UP * (c.eye + body.position.y) + global_basis.z * (.25 + c.get("fz", 0.0)), Vector3.ZERO, Color(1, .22, .14), .55, .32)
	match id:
		"rastejante":
			face(dir, dt, 10); if st > .5: from = position; aim = player.global_position + player.velocity * .25; aim = home + (aim - home).limit_length(bounds) if bounds > 0 else aim; Fx.warn(aim * Vector3(1, 0, 1) + Vector3.UP * player.global_position.y, 2.1, .5, tint); go("leap"); Sfx.at("scream", global_position, .5, 1.6)
		"crianca", "infernal": rotation.y = yaw; if st > (.55 if id == "crianca" else .8) / speed_k: aim = Vector3(sin(yaw), 0, cos(yaw)); tick = 0; go("lunge"); Sfx.at("slash", global_position, .9, .7)
		_:
			rotation.y = yaw; var t: float = { ceifador = .8, sem_rosto = .5 }.get(id, .7)
			if st > t and not did:
				did = true
				if id == "ceifador": _sweep(3.9, 1.05, 24, 12); Fx.sound_ring(global_position + Vector3.UP * 1.2, Vector3(sin(yaw), 0, cos(yaw)), 0)
				elif id == "sem_rosto": _sweep(2.9, 1.0, 20, 7)
			if did: _pose("lunge", 0)
			if st > t + .28: go("recover"); exposed = 1.2

func _cast(dt: float, d: Vector3, L: float, dir: Vector3) -> void:
	heat = minf(1, st)
	match id:
		"bruxa": # alterna orbes que perseguem e fogo-fátuo que brota sob os pés
			face(d, dt, 8)
			if side > 0:
				if not did and st > .5: did = true; for i in 3: mission.orb(center() + Vector3.UP * .5, dir.rotated(Vector3.UP, (i - 1) * .4), dmg(9), tint)
			elif n < 3 and st > .35 + n * .38: n += 1; _blast(player.global_position + player.velocity * .35, 1.7, .9, 16)
			if st > 1.5: go("recover")
		"necromante":
			face(d, dt, 6); if n < 5 and st > .45 + n * .16: n += 1; mission.orb(center() + Vector3.UP * .7, dir.rotated(Vector3.UP, (n - 3) * .27), dmg(8), tint, 6.5, false); Sfx.at("teleport", global_position, .4, 1.6)
			if st > 1.6: go("recover")
		"rastejante":
			face(d, dt, 8); if not did and st > .5: did = true; for i in 3: mission.orb(global_position + Vector3.UP * .9 + dir * .7, dir.rotated(Vector3.UP, (i - 1) * .22), dmg(7), tint, 8.5, false)
			if st > .9: go("recover")
		"infernal":
			face(d, dt, 4); if n < 4 and st > .5 + n * .22: n += 1; _blast(player.global_position + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * (n - 1) * 1.3, 1.6, .85, 17)
			if st > 1.7: go("recover"); exposed = .8
		"devorador": # aspira tudo; perto demais, morde
			face(d, dt, 2.2); var k := smoothstep(.5, 1.0, st)
			if L < 12 and not player.locked and player.iframe <= 0 and not player.rites.busy(): player.velocity -= dir * 26 * k * dt * clampf(1.5 - L / 12, .4, 1.3); mission.hud.glitch = maxf(mission.hud.glitch, .02) if L < 3 else mission.hud.glitch
			if tick <= 0:
				tick = .09; var o := center() + dir.rotated(Vector3.UP, randf_range(-.8, .8)) * randf_range(2.5, 6) + Vector3.UP * randf_range(-1, 1); Fx.beam(o, o.lerp(center() + dir * .4, .35), tint, .03, .2); if n % 6 == 0: Fx.sound_ring(center() + dir * 5, -dir, 0)
				n += 1
			if st > 1.0 and L < 2.1 and not did:
				did = true; if player.hurt(dmg(25), dir): player.knock = dir * 15; Sfx.at("roar", global_position, 1.2); Fx.kick(.8)
				go("recover"); exposed = 1.0
			if st > 3.6: go("recover"); exposed = 2.2

# ---- rastro de fogo
func _ignite(at: Vector3) -> void:
	if fires.size() < 12: fires.append([at, 3.2]); Fx.warn(at * Vector3(1, 0, 1) + Vector3.UP * player.global_position.y, .8, 3.0, Color(1, .35, .08))
func _burning(dt: float) -> void:
	for f in fires:
		f[1] -= dt; if randf() < dt * 3: Fx.spark(f[0] + Vector3.UP * .2, Color(1, .42, .1), .4, 1.6)
		var q: Vector3 = player.global_position - f[0]; q.y = 0; if q.length() < .8 and player.iframe <= 0: player.hurt(dmg(5), Vector3.ZERO)
	fires = fires.filter(func(f): return f[1] > 0)
func _thrash(k: float) -> void:
	super(k); if id == "rastejante": body.pose.merge({ "leg1.l" = Vector3(40 * sin(st * 15), 0, 30) * k, "leg1.r" = Vector3(40 * cos(st * 14), 0, -30) * k, "leg3.l" = Vector3(0, 26 * cos(st * 16), 28) * k, "leg3.r" = Vector3(0, 26 * sin(st * 12), -28) * k }, true)
