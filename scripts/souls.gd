class_name Souls extends Node
## Poderes roubados: cada espécie capturada empresta o seu. Dois por missão, escolhidos no bunker.

var p: Player
var fx: Array = []         # efeitos vivos: Callable(dt) -> bool; false encerra
var junk: Array = []       # nós criados pelos efeitos
var drive := false         # salto ou investida no comando do corpo
var lift := 0.0
var veil := 0.0            # invisível
var echo := 0.0            # o duplo atira junto
var twin: Node3D

func col(id: String) -> Color: return Game.ENTITIES[id].color
func ready_for(s: int) -> bool: var id: String = Game.souls[s]; return id != "" and p.cds[id] <= 0 and p.energy >= Game.SOULS[id].cost
func clear() -> void:
	fx.clear(); drive = false; lift = 0; veil = 0; echo = 0; twin = null
	for n in junk: if is_instance_valid(n): n.queue_free()
	junk.clear()
	for f: Foe in get_tree().get_nodes_in_group("foes"): if f.has_meta("still"): f.remove_meta("still"); f.freeze(false)

func use(s: int) -> bool:
	var id: String = Game.souls[s]
	if id == "" or drive: return false
	if not ready_for(s): Sfx.play("deny", .5); return false
	var c: Dictionary = Game.SOULS[id]
	if not call("_" + id, _d(c.dmg * Game.soul_mult(id))): Sfx.play("deny", .5); p.mission.hud.toast("Nenhum fantasma ao alcance.", Color(.8, .85, 1), 1.6); return false
	p.energy -= c.cost; p.cds[id] = c.cd; p.combat_t = 1.5; p.add_corruption(c.corr); p.model.shot("cast", 1.5); _flare(col(id)); p.glow_hand(col(id), 1.3); p.mission.hud.soul_tint(col(id)); p.mission.power_used(id); return true

func tick(dt: float) -> void:
	veil = maxf(0, veil - dt); echo = maxf(0, echo - dt); if veil > 0: p.iframe = maxf(p.iframe, .1); if p.mission and p.mission.hud: p.mission.hud.tint_c = col("crianca"); p.mission.hud.soul_flash = maxf(p.mission.hud.soul_flash, .34 * minf(1, veil * 2))
	for f in fx.duplicate(): if not f.call(dt): fx.erase(f)
	junk = junk.filter(func(n): return is_instance_valid(n))

## A mão se acende: toda alma sai pela palma.
func _flare(c: Color) -> void:
	var h := p.reap.hand(); var w := p.mission; Sfx.play("burst", .5, 1.3); Fx.flash(h, c, 7, 8, .4); Fx.kick(.16); Soulfx.shell(w, h, c, .55, .32); var n := Soulfx.flame(w, h, c, c * .35, Vector2(.10, .17), .6); _run(.6, func(_u, _dt): if is_instance_valid(n): n.global_position = p.reap.hand() + Vector3.UP * .12)
	Soulfx.motes(w, h + fwd() * .25, c, 16, Vector2(.018, .05), { direction = fwd() + Vector3.UP * .2, spread = 40.0, initial_velocity_min = 2.0, initial_velocity_max = 6.0, lifetime = .5 })
## Aparição do dono da alma, translúcida, por um instante.
func _ghost(id: String, at: Vector3, yaw: float, pose: Dictionary, dur: float, move := Vector3.ZERO) -> SpectreModel:
	var b := Mother.model() if id == "mae" else Sineiro.model() if id == "sineiro" else Cirurgiao.model() if id == "cirurgiao" else Wraith.model(id); p.mission.add_child(b); _keep(b); b.mat.set_shader_parameter("rim_col", col(id)); b.mat.set_shader_parameter("add_col", Vector3(col(id).r, col(id).g, col(id).b) * .10); b.set_pose(pose, 300); b.global_position = at; b.rotation.y = yaw
	_run(dur, func(u, _dt): if is_instance_valid(b): b.global_position = at + move * (1 - pow(1 - u, 3)); b.mat.set_shader_parameter("dissolve", maxf(smoothstep(.45, 1.0, u), 1 - smoothstep(0, .12, u))), func(): b.queue_free())
	return b
func _floor(v: Vector3) -> Vector3: return Vector3(v.x, p.global_position.y, v.z)
func _v3(c: Color) -> Vector3: return Vector3(c.r, c.g, c.b)

func _d(v: float) -> float: return v * p._dmg()
func _keep(n: Node) -> Node: junk.append(n); return n
func _tether() -> Tether: var l := Tether.new(); p.mission.add_child(l); return _keep(l)
func _run(dur: float, f: Callable, done := Callable()) -> void: # f(progresso, dt)
	var s := { t = 0.0 }
	fx.append(func(dt):
		s.t += dt; var u: float = minf(1, s.t / dur); f.call(u, dt)
		if u >= 1 and done.is_valid(): done.call()
		return u < 1)
func fwd() -> Vector3: return -p.aim_back()
func prey(r := 14.0, all := false) -> Array: # inimigos atingíveis, do mais perto do centro da mira para fora
	var o := p.cam.global_position; var fw := -p.cam.global_basis.z; var a := []
	for f: Foe in get_tree().get_nodes_in_group("foes"): var d := f.center() - o; if f.alive and not f.weak and f.rite == "" and f.spawn_t <= .3 and d.length() < r and (all or fw.angle_to(d) < .95) and p.clear_line(o, f.center()): a.append(f)
	a.sort_custom(func(x, y): return fw.angle_to(x.center() - o) + x.global_position.distance_to(o) * .03 < fw.angle_to(y.center() - o) + y.global_position.distance_to(o) * .03); return a
func ok(f) -> bool: return is_instance_valid(f) and f.alive
func _reach(d: Vector3, L: float) -> Vector3: # até onde dá para ir sem atravessar parede
	var a := p.global_position; var b := a + d * L; var h := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a + Vector3.UP * .8, b + Vector3.UP * .8, 1)); if h: b = h.position - d * .6; b.y = a.y
	return b

# ---- Observador: um olho se abre no ar e prende todos à vista
func _observer(d: float) -> bool:
	var a := prey(15); if a.is_empty(): return false
	var c := col("observer"); var w := p.mission; Sfx.play("teleport", .8, .6); Sfx.play("whisper", .9, .7)
	var em := Soulfx.mat(Soulfx.EYE, c, Color(.8, .15, .3), 0.0, 1.5); var eye: MeshInstance3D = _keep(Soulfx.quad(w, em)); var mid := Vector3.ZERO; for f: Foe in a: mid += f.center() / a.size()
	_run(3.4, func(u, _dt):
		if not is_instance_valid(eye): return
		var cb := p.cam.global_basis; eye.global_position = p.cam.global_position - cb.z * 4.2 + cb.y * 1.45; eye.global_basis = cb; eye.scale = Vector3(1.9, 1.3, 1) * (1 + .03 * sin(u * 60)); var blink := 1.0 - smoothstep(.0, 1.0, 1 - absf(u - .55) * 40); em.set_shader_parameter("prog", smoothstep(0, .07, u) * (1 - smoothstep(.90, 1, u)) * blink), func(): eye.queue_free())
	for f: Foe in a:
		f.stun = 3.4; f.exposed = 3.4; f._unline(); f.set_meta("still", true); f.freeze(true); f.hit(d, Vector3.ZERO); Fx.sigil(f.global_position, c, 1.7, 3.4, 1.8); Soulfx.shell(w, f.center(), c, f.height * .75, .55); Soulfx.bolt(w, eye.global_position if eye.global_position != Vector3.ZERO else p.cam.global_position, f.center(), c, .30, .5); var hs := []
		for i in 3: var hm := Mats.shader("ring", { mode = 5 if i == 1 else 0, color = c, power = 1.0, prog = 1.05 if i == 1 else .92 }); var h := Mats.mesh(Mats.plane(), hm, Vector3.ZERO, w); h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _keep(h); hs.append([h, hm])
		_run(3.4, func(u, _dt): # anéis rúnicos travam o corpo
			var live: bool = ok(f) and not f.weak
			for i in 3:
				var h: MeshInstance3D = hs[i][0]; if not is_instance_valid(h): continue
				h.visible = live; if not live: continue
				h.global_position = f.global_position + Vector3.UP * f.height * [.22, .55, .85][i]; h.rotation = Vector3(.22 * sin(u * 9 + i * 2), u * (9 if i % 2 else -9), .22 * cos(u * 7 + i)); h.scale = Vector3.ONE * (.95 - .12 * i) * lerpf(2.4, 1.0, smoothstep(0, .09, u)); hs[i][1].set_shader_parameter("power", 1.5 * (1 - smoothstep(.85, 1, u)))
			, func():
				for h in hs: h[0].queue_free()
				if is_instance_valid(f): f.remove_meta("still"); f.freeze(false); if f.alive: Soulfx.motes(w, f.center(), c, 26, Vector2(.05, .05), { emission_sphere_radius = .6 }))
	return true

# ---- Noiva: três reflexos saem do véu e cortam os inimigos em X
func _bride(d: float) -> bool:
	var a := prey(15, true); if a.is_empty(): return false
	var c := col("bride"); var w := p.mission; Sfx.play("scream", .5, 1.3); Soulfx.motes(w, p.global_position + Vector3.UP * 1.4 + fwd() * 1.2, Color(.75, .05, .09, 1), 46, Vector2(.085, .060), { emission_sphere_radius = 1.5, initial_velocity_max = 2.6, gravity = Vector3(0, -.9, 0), lifetime = 2.4, angular_velocity_min = -260.0, angular_velocity_max = 260.0 }, 0) # pétalas
	for i in 3:
		var f: Foe = a[i % a.size()]; var b := Bride.model(); w.add_child(b); _keep(b); b.mat.set_shader_parameter("add_col", Vector3(.16, .26, .36)); b.mat.set_shader_parameter("rim_col", c); b.set_pose(Wraith.P.lunge, 400); var o := p.global_position + p.aim_back().cross(Vector3.UP) * (i - 1) * 1.6 - p.aim_back() * 1.1; b.global_position = o; var s := { hit = false, v = Vector3.ZERO, t = 0.0 }; Soulfx.smoke(w, o + Vector3.UP * .6, c * .6, .5, 2, .6)
		_run(1.0 + .12 * i, func(u, dt):
			if not is_instance_valid(b): return
			var g: Vector3 = f.global_position if ok(f) else o + fwd() * 7; var k := clampf((u - .15 * i) / .55, 0, 1); var q: Vector3 = o.lerp(g, k * k) if k < 1 else b.global_position + s.v * 9 * dt; if k < 1 and k > .05: s.v = (g - o).normalized()
			b.global_position = q; var z: Vector3 = g - o; b.rotation.y = atan2(z.x, z.z); b.mat.set_shader_parameter("dissolve", maxf(smoothstep(.72, 1.0, u), .5 * (1 - smoothstep(0, .15, u)))); s.t -= dt; if s.t <= 0 and k > .1 and not Soulfx.low(): s.t = .09; Fx.afterimage(b, c, .35)
			if k >= 1 and not s.hit:
				s.hit = true; if ok(f) and not f.weak: f.hit(d, z, false, 2.0)
				var hp := (f.center() if ok(f) else q + Vector3.UP * 1.2) - fwd() * .5; Soulfx.face(w, Soulfx.CLAW, hp, c, c, .95, .4, 1.15, [.5, -.7, 1.6][i]); Soulfx.shell(w, hp, c, 1.3, .4); Fx.flash(hp, c, 7, 7, .3); Fx.kick(.28); Sfx.at("slash", q, .9); Soulfx.motes(w, hp, Color(.75, .05, .09, 1), 18, Vector2(.07, .05), { lifetime = 1.4, initial_velocity_max = 5.0, angular_velocity_max = 300.0 }, 0)
			, func(): b.queue_free())
	return true

# ---- Criança: você some numa nuvem de sombra; o próximo tiro vale por três
func _crianca(_x: float) -> bool:
	var c := col("crianca"); var w := p.mission; veil = 4.0; p.release(true); Sfx.play("laugh", .8, 1.35); Fx.ring(p.global_position, c, 3, .5, 1.3); Soulfx.smoke(w, p.global_position + Vector3.UP * .5 + fwd() * 2.0, c, .8, 6, .9); Soulfx.crack(w, p.global_position, c, 1.8, 1.4)
	var g := _ghost("crianca", p.global_position + fwd() * 2.2, p.yaw, Wraith.P.idle, 1.3, fwd() * 2.5); g.scale *= 1.0; var s := { t = 0.0, n = 0 }
	_run(4.0, func(_u, dt): # pegadas de luz atrás de você
		if veil <= 0: return
		s.t -= dt; if s.t <= 0 and p.velocity.length() > 1: s.t = .28; s.n += 1; var sd := p.velocity.normalized().cross(Vector3.UP) * (.16 if s.n % 2 else -.16); Fx.warn(p.global_position + sd, .16, .7, c); Soulfx.motes(w, p.global_position + sd, c, 6, Vector2(.03, .03), { gravity = Vector3(0, 1, 0), initial_velocity_max = .8 }))
	for f: Foe in get_tree().get_nodes_in_group("foes"): if f.state in ["seize", "hold", "wind", "aim", "chain"]: f._unline(); f.go("recover")
	return true

# ---- Sem-Rosto: a garganta aperta de longe; ergue e arremessa no chão
func _sem_rosto(d: float) -> bool:
	var a := prey(13); if a.is_empty(): return false
	var c := col("sem_rosto"); var w := p.mission; var f: Foe = a[0]; var l := _tether(); var s := { n = 0 }; Sfx.play("choke", .6, .8); Sfx.at("levitate", f.center(), 1, 1.2); f._unline(); f.stun = 2.2; var side := p.cam.global_basis.x
	_ghost("sem_rosto", _floor(p.global_position + fwd() * 1.9 - side * 1.3), p.yaw + PI, Wraith.P.get("seize", Wraith.P.lunge), 1.5, fwd() * .5); Soulfx.crack(w, _floor(f.global_position), c, 1.9, 2.4)
	var cm := Soulfx.mat(Soulfx.VORTEX, c, c, 1.0, 1.0); var ring: MeshInstance3D = _keep(Soulfx.quad(w, cm))
	_run(2.1, func(u, dt):
		if not ok(f) or f.weak: l.clear(); ring.visible = false; return
		f.bind(.3); var nk := f.center() + Vector3.UP * f.height * .28; l.link(p.reap.hand(), nk, c, 6, .18, .016, false, dt); l.link(p.reap.hand(), nk, Color(.9, .8, 1), 2, .05, .008, true, 0, true); ring.global_position = nk - fwd() * .35; ring.global_basis = p.cam.global_basis; ring.scale = Vector3.ONE * (.75 - .25 * u + .05 * sin(u * 70)); cm.set_shader_parameter("power", smoothstep(0, .1, u))
		if u * 5 > s.n + 1: s.n += 1; f.hit(d, Vector3.ZERO); Soulfx.shell(w, nk, c, .8, .3, true); Fx.kick(.18); Sfx.play("heart", .8, .8 + .1 * s.n); Soulfx.motes(w, nk, c, 14, Vector2(.03, .09))
		, func():
			l.queue_free(); ring.queue_free()
			if ok(f) and not f.weak: var g := _floor(f.global_position); f.hit(d * 2.2, Vector3.ZERO, true); f.stun = .8; Soulfx.crack(w, g, c, 3.2, 2.6); Soulfx.shell(w, g + Vector3.UP * .4, c, 2.6, .5); Soulfx.smoke(w, g, Color(.4, .35, .45), .9, 5, .9); Fx.debris(f, .2); Fx.ring(g, c, 4.2, .5, 2.0); Fx.kick(.7); Fx.stop(.06); Sfx.at("slam", g, 1.2, .8))
	return true

# ---- Bruxa: cinco caveiras de fogo verde giram em volta de você e caçam
func _bruxa(d: float) -> bool:
	if prey(16, true).is_empty(): return false
	var c := Color(.22, 1.0, .42); var c2 := Color(.02, .30, .22); var w := p.mission; Sfx.play("charge", .7, 1.4); Fx.sigil(p.global_position + fwd() * 1.6, c, 1.9, 1.3, 1.7); Soulfx.flames(w, p.global_position + fwd() * 1.9, c, c2, 1.3, .55, 6, .9)
	for i in 5:
		var n := Node3D.new(); w.add_child(n); _keep(n); n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; var core := Mats.sphere(.075, Mats.glow(Color(.75, 1, .8), 2.2), Vector3.ZERO, n); core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var fl := Soulfx.flame(n, Vector3.ZERO, c, c2, Vector2(.26, .46), 0); fl.position = Vector3(0, .26, 0); fl.material_override.set_shader_parameter("power", 1.5)
		var tr := Soulfx.motes(n, Vector3.ZERO, c, 22, Vector2(.10, .10), { one_shot = false, explosiveness = 0.0, lifetime = .55, local_coords = false, initial_velocity_min = 0.0, initial_velocity_max = .5, gravity = Vector3(0, 1.2, 0), emission_sphere_radius = .05 }); var s := { v = Vector3.ZERO, done = false }; var go: float = .22 + .07 * i
		_run(3.0, func(u, dt):
			if s.done or not is_instance_valid(n): return
			if u < go * .5: var an: float = TAU * i / 5 + u * 26; n.global_position = p.cam.global_position - p.cam.global_basis.z * 1.7 + (p.cam.global_basis.x * cos(an) + p.cam.global_basis.y * sin(an)) * lerpf(.2, .78, smoothstep(0, .08, u)); s.v = fwd() * 5 + Vector3(randf_range(-4, 4), randf_range(1, 4), randf_range(-4, 4)); return
			var a := prey(18, true)
			if a:
				var f: Foe = a[i % a.size()]; var q := f.center() - n.global_position; s.v = (s.v as Vector3).lerp(q.normalized() * 14, 1 - exp(-dt * 6.5))
				if q.length() < f.radius + .3: s.done = true; var hp := n.global_position; f.hit(d, q, false, .8); Soulfx.shell(w, hp, c, .95, .35); Soulfx.flames(w, _floor(f.global_position), c, c2, .5, .6, 3, .8); Soulfx.motes(w, hp, c, 20, Vector2(.05, .05), { gravity = Vector3(0, 1.5, 0) }); Fx.flash(hp, c, 6, 6, .25); Fx.kick(.16); Sfx.at("sizzle", hp, .9); core.visible = false; fl.visible = false; tr.emitting = false; return
			n.global_position += s.v * dt, func(): n.queue_free())
	return true

# ---- Ceifador: ele aparece às suas costas e a foice varre tudo à frente
func _ceifador(d: float) -> bool:
	var c := Color(.66, .36, 1.0); var w := p.mission; var n := Node3D.new(); w.add_child(n); _keep(n); n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; var ar := []; var s := { n = [] }; var base := p.global_position; var yw := p.yaw; Sfx.play("slash", 1, .6); Sfx.play("roar", .35, 1.6)
	for q in [[4.6, 1.9, 1.5, c, 1.15, .36], [4.1, 1.1, 1.35, Color(.95, .85, 1), 1.02, .30], [3.4, .8, 1.2, Color(.35, .12, .8), .86, .42]]: var x := Soulfx.arc(n, q[3], q[0], q[1], q[2]); x.position.y = q[4]; x.rotation.z = q[5]; ar.append(x)
	n.global_position = base + Vector3.UP * -.25; n.rotation.y = yw; _ghost("ceifador", base + fwd() * 2.3 + p.cam.global_basis.x * -2.1, yw + PI, Wraith.P.get("wind", Wraith.P.lunge), .8, p.cam.global_basis.x * 1.6)
	_run(.62, func(u, _dt):
		for i in 3: if is_instance_valid(ar[i]): ar[i].material_override.set_shader_parameter("prog", clampf(u * 1.35 - .05 * i, 0, 1)); ar[i].material_override.set_shader_parameter("power", 1.7 * (1 - smoothstep(.65, 1, u)))
		p.cam_roll += .010 * sin(PI * u)
		for f: Foe in get_tree().get_nodes_in_group("foes"):
			if f in s.n or f.weak or f.spawn_t > .3: continue
			var q := f.global_position - base; q.y = 0; if q.length() < 4.9 + f.radius and absf(angle_difference(atan2(-q.x, -q.z), yw)) < 1.35 and u > .2: s.n.append(f); f.hit(d, q, true, 3.0); var hp := f.center() - fwd() * .4; Soulfx.motes(w, hp, c, 30, Vector2(.03, .14), { direction = p.cam.global_basis.x, spread = 35.0, initial_velocity_min = 3.0, initial_velocity_max = 9.0 }); Soulfx.shell(w, hp, c, 1.2, .35); Fx.flash(hp, c, 8, 7, .3); Fx.stop(.06); Fx.kick(.5)
		, func(): n.queue_free())
	for i in 5: var a := lerpf(1.0, -1.0, i / 4.0); w.later(.05 * i, func(): Soulfx.crack(w, base + fwd().rotated(Vector3.UP, a) * 3.6, c, .8, 1.3))
	p.mission.cut_orbs(base + fwd() * 2, 4.5); return true

# ---- Carcereiro: correntes de ferro fisgam e arrastam até você
func _carcereiro(d: float) -> bool:
	var a := prey(14); if a.is_empty(): return false
	var c := Color(.62, .42, 1.0); var w := p.mission; var f: Foe = a[0]; var ch := []; var s := { on = false, tw = 0.0 }; Sfx.play("chain", 1.1, .9); f.stun = 3.2; f._unline(); for i in 3: ch.append(_keep(Soulfx.chain(w, c)))
	var org := [Vector3(-1.9, .05, -1.2), Vector3(1.9, .05, -1.0)] # duas saem do chão, uma da mão
	for o in org: Soulfx.crack(w, _floor(p.global_position + o.rotated(Vector3.UP, p.yaw)), c, .9, 1.6)
	var yw := p.yaw; var p0 := p.global_position
	_run(1.25, func(u, dt):
		if not ok(f): for x in ch: x.visible = false
		if not ok(f): return
		var k := clampf(u / .18, 0, 1); s.tw += dt * (2.0 if s.on else 14.0); var sl := .5 * (1 - smoothstep(.15, .3, u))
		for i in 3: var from: Vector3 = p.reap.hand() if i == 2 else p0 + (org[i] as Vector3).rotated(Vector3.UP, yw); var to: Vector3 = f.center() + Vector3.UP * [-.3, .35, .05][i] * f.height * .5; Soulfx.lay(ch[i], from, from.lerp(to, k), sl + (.25 if i < 2 and s.on else 0.0), s.tw + i)
		if k >= 1 and not s.on: s.on = true; f.hit(d, Vector3.ZERO, false, 0.0); f.exposed = 3.0; Fx.kick(.5); Fx.stop(.05); Sfx.at("chain", f.center(), 1.2, .7); Soulfx.shell(w, f.center(), c, 1.3, .4); Soulfx.motes(w, f.center(), Color(1, .7, .3), 30, Vector2(.02, .09), { initial_velocity_max = 8.0, gravity = Vector3(0, -8, 0), lifetime = .7 }); Fx.sigil(f.global_position, c, 1.4, 1.2, 1.6)
		if s.on and not f.big: var q := p.global_position - f.global_position; q.y = 0; if q.length() > 2.3: f.position += q.normalized() * minf(q.length() - 2.3, 17 * dt); if Engine.get_physics_frames() % 4 == 0: Soulfx.motes(w, _floor(f.global_position), Color(1, .6, .25), 8, Vector2(.02, .06), { lifetime = .4 })
		, func():
			for x in ch: x.queue_free()
			if ok(f): f.stun = maxf(f.stun, 1.6); Fx.ring(_floor(f.global_position), c, 2.4, .4, 1.4))
	return true

# ---- Necromante: a terra racha em fogo verde e um morto luta por você
func _necromante(d: float) -> bool:
	var c := Color(.25, 1.0, .55); var w := p.mission; var at := _reach((fwd() * 3.4 + p.cam.global_basis.x * 1.5).normalized(), 3.6); Soulfx.crack(w, at, c, 2.4, 3.6); Soulfx.flames(w, at, c, Color(.02, .25, .2), 1.2, .75, 8, 1.8); Soulfx.shell(w, at + Vector3.UP * .3, c, 1.9, .6); Soulfx.smoke(w, at, Color(.25, .35, .30), .8, 4, 1.1); Fx.kick(.4); Fx.sigil(at, c, 2.0, 2.2, 1.8)
	Soulfx.motes(w, at, Color(.13, .10, .08, 1), 34, Vector2(.10, .07), { spread = 40.0, initial_velocity_min = 3.0, initial_velocity_max = 7.0, gravity = Vector3(0, -12, 0), angular_velocity_max = 400.0 }, 0)
	var m := Ally.new(); w.add_child(m); _keep(m); m.rise_up(w, p, at, d); Sfx.play("roar", .4, 1.5); var aura := Soulfx.motes(m, m.global_position + Vector3.UP * .9, c, 18, Vector2(.07, .16), { one_shot = false, explosiveness = 0.0, gravity = Vector3(0, 1.6, 0), initial_velocity_min = .1, initial_velocity_max = .5, emission_sphere_radius = .45, lifetime = .8, local_coords = false, angle_max = 0.0 }); aura.name = "aura"; return true

# ---- Imitador: o espelho se parte e um duplo seu repete cada tiro
func _imitador(_x: float) -> bool:
	echo = 9.0; var c := Color(.55, .85, 1.0); var w := p.mission; var at := _side(); Soulfx.shell(w, at + Vector3.UP * 1.1, c, 1.7, .6); Sfx.play("glass", .8, .9); Soulfx.motes(w, at + Vector3.UP * 1.2, Color(.75, .9, 1, .9), 40, Vector2(.11, .08), { emission_sphere_radius = .7, initial_velocity_max = 4.5, gravity = Vector3(0, -4, 0), angular_velocity_min = -500.0, angular_velocity_max = 500.0 }, 0)
	if is_instance_valid(twin): return true
	var b := Wraith.model("imitador"); w.add_child(b); _keep(b); twin = b; b.mat.set_shader_parameter("rim_col", c); b.mat.set_shader_parameter("add_col", _v3(c) * .12); b.mat.set_shader_parameter("alpha", .8); b.set_pose({ chest = Vector3(4, -14, 0), head = Vector3(0, 14, 0), "arm.r" = Vector3(-84, 0, 0), "fore.r" = Vector3(-8, 0, 0), "arm.l" = Vector3(-70, -30, 0), "fore.l" = Vector3(-30, 0, 0) }, 200); b.global_position = at; var s := { t = .0 }
	fx.append(func(dt):
		if not is_instance_valid(b): return false
		b.global_position = b.global_position.lerp(_side(), 1 - exp(-dt * 9)); b.rotation.y = p.yaw + PI; b.mat.set_shader_parameter("dissolve", clampf(1 - echo / .6, 0, 1)); s.t -= dt
		if s.t <= 0: s.t = randf_range(.6, 1.4); if not Soulfx.low(): Fx.afterimage(b, c, .35) # falha como imagem ruim
		if echo <= 0: b.queue_free(); twin = null
		return echo > 0)
	return true
func _side() -> Vector3: return p.global_position - p.aim_back() * 1.9 + p.cam.global_basis.x * -1.5
## O Player avisa cada disparo.
func echo_shot(f: Foe, at: Vector3, d: float) -> void:
	if echo <= 0 or not is_instance_valid(twin): return
	var c := Color(.55, .85, 1.0); var o := twin.global_position + Vector3.UP * 1.45 + fwd() * .6; Soulfx.bolt(p.mission, o, at, c, .11, .16); Fx.muzzle(o, c, .22); Soulfx.motes(p.mission, at, c, 8, Vector2(.03, .06), { lifetime = .4 }); if ok(f) and not f.weak: f.hit(d * Game.SOULS.imitador.dmg * Game.soul_mult("imitador"), at - o)

# ---- Rastejante: bote sobre o alvo, garras e impacto na queda
func _rastejante(d: float) -> bool:
	var a := prey(9.5); var v := fwd(); var L := 6.0
	if a: v = a[0].global_position - p.global_position; v.y = 0; L = clampf(v.length() - 1.1, 1.0, 8.5); v = v.normalized()
	var c := Color(.80, 1.0, .45); var w := p.mission; var o := p.global_position; var b := _reach(v, L); drive = true; p.release(true); Sfx.play("growl", .8, 1.5); Sfx.play("dodge", .8, .8); Soulfx.crack(w, o, c, 1.5, 1.4); Soulfx.smoke(w, o, Color(.3, .32, .25), .7, 4, .7); var s := { t = 0.0 }
	_run(.46, func(u, dt):
		p.global_position = o.lerp(b, u); lift = sin(PI * u) * 1.5; p.iframe = maxf(p.iframe, .25); p.fov_k = .9; s.t -= dt
		if s.t <= 0: s.t = .05; var cb := p.cam.global_basis; var r := Vector2.from_angle(randf() * TAU) * randf_range(.7, 1.3); var q := p.cam.global_position - cb.z * 2.2 + cb.x * r.x + cb.y * r.y; Fx.beam(q, q + v * 1.6, c, .012, .12) # riscos de velocidade
		, func():
			drive = false; lift = 0; p.dip = .5; p.iframe = .45; var g := p.global_position; var fr := p.cam.global_position + v * 1.5 - Vector3.UP * .15; Fx.kick(.85); Fx.stop(.05); Soulfx.crack(w, g + v * .8, c, 3.4, 2.4); Soulfx.face(w, Soulfx.CLAW, fr + p.cam.global_basis.x * .25, c, c, .75, .42, 1.1, .35); Soulfx.face(w, Soulfx.CLAW, fr - p.cam.global_basis.x * .25, c, c, .75, .5, 1.1, -2.7); Soulfx.smoke(w, g + v * 1.2, Color(.35, .36, .28), 1.2, 6, .9); Fx.ring(g, c, 4.2, .5, 2.2); Fx.debris(p, .5); Soulfx.motes(w, g + v, c, 36, Vector2(.03, .10), { initial_velocity_max = 8.0, spread = 80.0 }); Fx.flash(g + Vector3.UP, c, 8, 8, .35); Sfx.play("slam", .9, 1.1); Sfx.play("slash", .9, 1.3); p._blast_at(g, 3.4, d, 4))
	return true

# ---- Devorador: buraco negro que suga fantasmas e projéteis, e implode
func _devorador(d: float) -> bool:
	var col1 := Color(.35, .60, 1.0); var w := p.mission; var c := _reach(fwd(), 5.5) + Vector3.UP * 1.35; var n := Node3D.new(); w.add_child(n); _keep(n); n.global_position = c; n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; var s := { n = 0 }; var lm := Mats.omni(col1, 3.5, 9, Vector3.ZERO, n); Sfx.play("levitate", .9, .6); Sfx.play("roar", .4, .6); var g0 := Vector3(c.x, p.global_position.y, c.z)
	var vm := Soulfx.mat(Soulfx.VORTEX, col1, Color(.3, .1, .9), 1.0, 1.3); var disc := Soulfx.quad(n, vm); var dm := Soulfx.mat(Soulfx.VORTEX, Color(.75, .55, 1), col1, 1.0, .8); var flat := Soulfx.quad(n, dm); var gm := Soulfx.mat(Soulfx.VORTEX, col1 * .7, col1, 1.0, .5); var gr := Soulfx.quad(n, gm); Soulfx.crack(w, g0, col1, 3.2, 4.2)
	var dust := Soulfx.motes(n, c, col1, 60, Vector2(.03, .12), { one_shot = false, explosiveness = 0.0, emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE, emission_sphere_radius = 3.2, initial_velocity_min = 0.0, initial_velocity_max = .2, gravity = Vector3.ZERO, radial_accel_min = -9.0, radial_accel_max = -6.0, tangential_accel_min = 4.0, tangential_accel_max = 7.0, damping_min = 0.0, damping_max = 0.0, lifetime = .85, particle_flag_align_y = true, angle_max = 0.0 }); var ch := Soulfx.motes(n, c, Color(.20, .18, .22, 1), 24, Vector2(.12, .09), { one_shot = false, explosiveness = 0.0, emission_sphere_radius = 3.0, initial_velocity_max = .2, initial_velocity_min = 0.0, gravity = Vector3.ZERO, radial_accel_min = -6.0, radial_accel_max = -4.0, tangential_accel_min = 3.0, tangential_accel_max = 5.0, damping_min = 0.0, damping_max = 0.0, lifetime = 1.0, angular_velocity_max = 300.0 }, 0)
	_run(3.2, func(u, dt):
		if not is_instance_valid(n): return
		var g := smoothstep(0, .10, u) * (1 - smoothstep(.95, 1, u)) * (1 + .05 * sin(u * 90)); disc.global_basis = p.cam.global_basis; disc.scale = Vector3.ONE * (1.75 * g + .01); flat.global_basis = Basis(Vector3.RIGHT, PI / 2 - .30); flat.scale = Vector3.ONE * (2.9 * g + .01); gr.global_position = g0 + Vector3.UP * .05; gr.global_basis = Basis(Vector3.RIGHT, PI / 2); gr.scale = Vector3.ONE * (3.4 * g + .01); lm.light_energy = 4.5 * g * randf_range(.8, 1.1); Fx.kick(.10)
		w.cut_orbs(c, 5.0); var hit: bool = u * 8 > s.n + 1
		if hit: s.n += 1; var e := c + Vector3(randf_range(-1, 1), randf_range(-.5, .5), randf_range(-1, 1)).normalized() * 2.8; Soulfx.bolt(w, e, c, col1, .16, .25); Sfx.at("heart", c, 1, .6)
		if u > .86: dust.emitting = false; ch.emitting = false
		for f: Foe in get_tree().get_nodes_in_group("foes"):
			var q := c - f.global_position; q.y = 0; if f.weak or f.spawn_t > .3 or q.length() > 7.5: continue
			if not f.big: f.stun = maxf(f.stun, .12); if q.length() > .9: f.position += q.normalized() * minf(q.length(), 4.6 * dt)
			if hit and q.length() < 3: f.hit(d, Vector3.ZERO)
		, func():
			Soulfx.shell(w, c, Color(.8, .9, 1), 3.6, .7); Soulfx.shell(w, c, col1, 2.4, .5); Soulfx.crack(w, g0, col1, 4.0, 2.0); Fx.ring(g0, col1, 5.5, .5, 2.4); Fx.flash(c, col1, 14, 13, .5); Soulfx.motes(w, c, col1, 60, Vector2(.04, .16), { initial_velocity_min = 3.0, initial_velocity_max = 10.0 }); Soulfx.smoke(w, c - Vector3.UP * .6, Color(.2, .25, .45), 1.1, 5, 1.0); Fx.kick(.85); Fx.stop(.07); Sfx.at("burst", c, 1.2, .6); Sfx.at("slam", c, 1, .6); p._blast_at(g0, 3.4, d * 2.5, 3); n.queue_free())
	return true

# ---- Mãe: o chão se enche de braços que seguram todos e embalam você
func _mae(d: float) -> bool:
	var a := prey(13, true); if a.is_empty(): return false
	var c := col("mae"); var w := p.mission; var o := p.global_position; var s := { n = 0 }; Sfx.play("cry", 1, .6); Sfx.play("roar", .5, .6); Sfx.play("slam", 1, .6); Fx.kick(.6); Soulfx.crack(w, o, c, 6.5, 4.0); Soulfx.shell(w, o + Vector3.UP, c, 2.2, .6); Fx.ring(o, c, 9, .8, 2.2); Fx.sigil(o, c, 3.0, 3.6, 1.6); Catacomb.arms(w, o + fwd() * Vector3(1, 0, 1) * 3.4, 3.2, 16, 1.5, 3.4); _ghost("mae", o + fwd() * Vector3(1, 0, 1) * 6.5 + p.cam.global_basis.x * -2.4, p.yaw + .25, Mother.OPEN, 2.2)
	for f: Foe in a: Catacomb.arms(w, f.global_position, .75, 8, 1.9, 3.5); Soulfx.crack(w, f.global_position, c, 2.2, 3.5); Soulfx.flames(w, f.global_position, Color(1, .5, .12), Color(.7, .08, .02), 1.1, .5, 6, 1.6); f.exposed = 3.5; f._unline(); if not f.big: f.stun = 3.5
	_run(3.5, func(u, dt):
		p.heal(dt * 9); if u * 7 < s.n + 1: return
		s.n += 1; Fx.kick(.15)
		for f in a: if ok(f): f.hit(d, Vector3.ZERO); Fx.ring(f.global_position, c, 1.6, .35, 1.2); Fx.spark(f.center(), c, .8))
	return true

# ---- Sineiro: um sino gigante cai e badala três vezes
func _sineiro(d: float) -> bool:
	var a := prey(13); var w := p.mission; var g := _floor(a[0].global_position) if a else _reach(fwd(), 5.0); g.y = p.global_position.y; var c := Color(1.0, .74, .34); var c2 := col("sineiro"); var s := { n = 0 }; var bm := StandardMaterial3D.new(); bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; bm.albedo_color = Color(.62, .46, .22, .72); bm.metallic = .5; bm.roughness = .35; bm.cull_mode = BaseMaterial3D.CULL_DISABLED; bm.rim_enabled = true; bm.rim = 1.0; bm.emission_enabled = true; bm.emission = Color(.85, .48, .12); bm.emission_energy_multiplier = .55
	var n := Node3D.new(); w.add_child(n); _keep(n); n.global_position = g; n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; var b := Mats.mesh(Church.bell(), bm, Vector3(0, 9, 0), n); b.scale = Vector3.ONE * 1.75; b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var l := Mats.omni(c, 2, 10, Vector3(0, 2, 0), n); Fx.sigil(g, c, 2.6, 1.0, 1.6); Fx.pillar(g, c, 1.5, 8, .6); Sfx.play("charge", .8, .7); _ghost("sineiro", g + p.cam.global_basis.x * 2.2 - fwd() * .6, p.yaw + PI * .1, Sineiro.LIFT, 2.2)
	_run(2.5, func(u, _dt):
		if not is_instance_valid(n): return
		var t: float = u * 2.5; b.position.y = 9 * (1 - pow(clampf(t / .42, 0, 1), 3)); b.rotation.z = .10 * sin(t * 14) * clampf(t - .42, 0, 1) * (2.5 - t); l.light_energy = 2 + 4 * absf(sin(t * 4)); bm.albedo_color.a = .72 * (1 - smoothstep(2.05, 2.5, t))
		if s.n < 3 and t > .42 + .62 * s.n:
			s.n += 1; var r: float = 3.0 + 2.2 * s.n; Sfx.play("bell", 1.1, 1.0 - .1 * s.n, 0); Fx.kick(.7); Fx.ring(g, c, r, .6, 2.4); Soulfx.shell(w, g + Vector3.UP * 1.3, c, r * .6, .55); w.cut_orbs(g, r)
			if s.n == 1: Sfx.play("slam", 1.1, .7); Fx.stop(.06); Soulfx.crack(w, g, c, 4.6, 3.0); Soulfx.smoke(w, g, Color(.34, .31, .28), 1.3, 6, 1.0); Fx.flash(g + Vector3.UP, c, 13, 13, .5); Soulfx.motes(w, g + Vector3.UP * .2, c, 50, Vector2(.04, .14), { initial_velocity_min = 3.0, initial_velocity_max = 9.0, spread = 80.0 })
			for f: Foe in get_tree().get_nodes_in_group("foes"):
				var q := f.global_position - g; q.y = 0; if f.weak or f.spawn_t > .3 or q.length() > r: continue
				f.exposed = maxf(f.exposed, 1.0); if not f.big: f._unline(); f.stun = maxf(f.stun, 1.1)
				f.hit(d * (1.6 if s.n == 1 else 1.0), q, s.n == 1, 2.0)
		, func(): if is_instance_valid(n): n.queue_free())
	return true

# ---- Cirurgião: o foco prende todos na luz e os bisturis cortam de todos os lados
func _cirurgiao(d: float) -> bool:
	var a := prey(13); var w := p.mission; var g := _floor(a[0].global_position) if a else _reach(fwd(), 4.5); g.y = p.global_position.y; var c := Hospital.SPOT; var c2 := col("cirurgiao"); var R := 4.6; var N := 8 if Soulfx.low() else 12; var s := { n = 0, k = [], fin = false }
	var n := Node3D.new(); w.add_child(n); _keep(n); n.global_position = g; n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; var bm := Mats.shader("beam", { color = c, power = 0.0 }); var b := Mats.mesh(Hospital.cone(), bm, Vector3.ZERO, n); b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; Hospital.aim_cone(b, g + Vector3.UP * 5.2, g + Vector3.UP * .03, 2.6); var l := Mats.omni(c, 0, 10, Vector3(0, 2.4, 0), n); var st := Cirurgiao._steel()
	for i in N: var m := Mats.mesh(Hospital.blade(), st, Vector3.ZERO, n); m.scale = Vector3.ZERO; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; s.k.append(m)
	Sfx.play("lock", 1, .5); Sfx.play("paddle", 1, .8); Fx.sigil(g, c, 2.6, 2.4, 1.4); Fx.ring(g, c, 5, .6, 1.8); _ghost("cirurgiao", g - fwd() * Vector3(1, 0, 1) * -2.6 + p.cam.global_basis.x * .6, p.yaw + .15, Cirurgiao.CALL, 2.4)
	_run(2.6, func(u, dt):
		if not is_instance_valid(n): return
		var t: float = u * 2.6; bm.set_shader_parameter("power", .6 * smoothstep(0, .25, t) * (1 - smoothstep(2.15, 2.6, t)) * (1 + .06 * sin(t * 40))); l.light_energy = 2.6 * smoothstep(0, .25, t) * (1 - smoothstep(2.1, 2.6, t))
		for f: Foe in get_tree().get_nodes_in_group("foes"): # a luz segura e puxa para a mesa
			var q := g - f.global_position; q.y = 0; if f.weak or f.spawn_t > .3 or q.length() > R + 1.5: continue
			f.exposed = maxf(f.exposed, .3); if not f.big: f._unline(); f.stun = maxf(f.stun, .25); if q.length() > 1.1: f.position += q.normalized() * minf(q.length(), 3.4 * dt)
		for i in N:
			var m: MeshInstance3D = s.k[i]; var go: float = .75 + .095 * i; var an := TAU * i * 5 / N + t * .9 * (1 - smoothstep(go - .1, go, t)); var h: float = 1.2 + 1.1 * fmod(i * .37, 1.0); var o := Vector3(cos(an) * 3.1, h, sin(an) * 3.1); var e := Vector3(-o.x * .75, 1.3 - .5 * (h - 1.2), -o.z * .75); var v := clampf((t - go) / .15, 0, 1); var q := o.lerp(e, v); m.position = q; m.basis = Basis.looking_at(-(e - o).normalized()).scaled(Vector3.ONE * 2.6 * smoothstep(.08 + .03 * i, .25 + .03 * i, t) * (1 - smoothstep(go + .15, go + .32, t)))
			if s.n == i and t >= go:
				s.n += 1; Sfx.play("slash", .8, 1.1 + .05 * i); Fx.beam(g + o, g + e, c2, .05, .22); Fx.kick(.18); var hit := false
				for f: Foe in get_tree().get_nodes_in_group("foes"): if not f.weak and f.spawn_t <= .3 and f.global_position.distance_to(g) < R: hit = true; f.hit(d, e - o, i % 3 == 0, .4); Soulfx.face(w, Soulfx.CLAW, f.center(), c2, c, .7, .3, 1.1, an); Fx.spark(f.center(), c2, .7)
				if hit: p.heal(3)
		if not s.fin and t > 2.0:
			s.fin = true; Sfx.play("slash", 1.2, .5); Sfx.play("burst", 1, 1.1); Sfx.play("flat", .6, 1.1, 0); Fx.kick(.8); Fx.stop(.07); Fx.flash(g + Vector3.UP * 1.3, c, 14, 13, .5); Fx.ring(g, c2, 6.5, .6, 2.4); Soulfx.shell(w, g + Vector3.UP * 1.3, c2, 3.6, .6); Soulfx.crack(w, g, c, 4.4, 2.6); Soulfx.motes(w, g + Vector3.UP * 1.3, c2, 50, Vector2(.03, .18), { initial_velocity_min = 3.0, initial_velocity_max = 10.0 }); for r in [.8, -.8]: Soulfx.face(w, Soulfx.CLAW, g + Vector3.UP * 1.5, c, c2, 2.6, .45, 1.2, r)
			for f: Foe in get_tree().get_nodes_in_group("foes"): if not f.weak and f.spawn_t <= .3 and f.global_position.distance_to(g) < R + .6: f.hit(d * 3.0, f.global_position - g, true, 3.0)
		, func(): if is_instance_valid(n): n.queue_free())
	return true

# ---- Infernal: investida que deixa o chão em chamas
const F1 := Color(1.0, .48, .08)
const F2 := Color(.75, .06, .01)
func _infernal(d: float) -> bool:
	var v := fwd(); var w := p.mission; var o := p.global_position; var b := _reach(v, 7.5); var s := { n = [], k = 0 }; drive = true; p.release(true); Sfx.play("roar", .6, 1.4); Sfx.play("sizzle", 1, .8); Soulfx.shell(w, o + Vector3.UP, F1, 2.2, .45); Soulfx.crack(w, o, F1, 2.0, 3.0); _ghost("infernal", o + v * 1.8, p.yaw + PI, Wraith.P.lunge, .7, b - o)
	_run(.38, func(u, _dt):
		p.global_position = o.lerp(b, u); p.iframe = maxf(p.iframe, .3); p.fov_k = 1.3; var cb := p.cam.global_basis
		if u * 7 >= s.k: s.k += 1; _flame(p.global_position, d * .12); for z in [-1, 1]: Soulfx.flame(w, p.cam.global_position - cb.z * 1.5 + cb.x * z * randf_range(.8, 1.2) - Vector3.UP * .9, F1, F2, Vector2(.35, .75), .55)
		for f: Foe in get_tree().get_nodes_in_group("foes"): if not f in s.n and not f.weak and f.spawn_t <= .3 and f.global_position.distance_to(p.global_position) < 1.5 + f.radius: s.n.append(f); f.hit(d, v, true, 4.0); f.burn = 2.6; Fx.kick(.5); Fx.stop(.05); Soulfx.shell(w, f.center(), F1, 1.7, .45); Soulfx.flames(w, _floor(f.global_position), F1, F2, .6, .9, 4, 1.2); Soulfx.motes(w, f.center(), F1, 30, Vector2(.05, .05), { gravity = Vector3(0, 2, 0), initial_velocity_max = 6.0 })
		, func(): drive = false; p.iframe = .35; Fx.ring(p.global_position, F1, 3.4, .5, 1.8); Fx.kick(.4); Fx.flash(p.global_position + Vector3.UP, F1, 9, 9, .4))
	return true
func _flame(at: Vector3, d: float) -> void:
	var w := p.mission; Soulfx.crack(w, at, F1, 1.25, 4.6); Soulfx.flames(w, at, F1, F2, .55, .80, 4, 4.2); var em := Soulfx.motes(w, at + Vector3.UP * .2, F1, 14, Vector2(.035, .035), { one_shot = false, explosiveness = 0.0, gravity = Vector3(0, 1.6, 0), initial_velocity_min = .3, initial_velocity_max = 1.2, spread = 30.0, emission_sphere_radius = .6, lifetime = 1.3 }); _keep(em); var s := { t = .0 }
	_run(4.2, func(u, dt):
		s.t -= dt; if u > .85 and is_instance_valid(em): em.emitting = false
		if s.t > 0 or u > .9: return
		s.t = .4; for f: Foe in get_tree().get_nodes_in_group("foes"): if not f.weak and f.spawn_t <= .3: var z := f.global_position - at; z.y = 0; if z.length() < .9 + f.radius * .6: f.burn = maxf(f.burn, 1.6); f.hit(d, Vector3.ZERO)
		, func(): if is_instance_valid(em): em.queue_free())
