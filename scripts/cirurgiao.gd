class_name Cirurgiao extends Chief
## Chefe do Hospital: o Cirurgião opera debaixo do foco aceso. Bisturis que flutuam, talhos em linha,
## luz que queima e choque. Depois do último golpe a faca crava no chão e ele fica exposto.

const IDLE := { chest = Vector3(6, 0, 0), head = Vector3(6, 0, 8), "arm.l" = Vector3(-52, 0, 16), "fore.l" = Vector3(-62, 0, 0), "hand.l" = Vector3(-14, 0, 0), "arm.r" = Vector3(-22, 0, -14), "fore.r" = Vector3(-34, 0, 0) }
const CALL := { chest = Vector3(-10, 0, 0), head = Vector3(-12, 0, -10), "arm.l" = Vector3(-132, 0, 34), "fore.l" = Vector3(-26, 0, 0), "hand.l" = Vector3(-30, 0, 0), "arm.r" = Vector3(-26, 0, -26), "fore.r" = Vector3(-30, 0, 0) }
const WIND := { chest = Vector3(4, -34, 0), head = Vector3(0, 26, 0), "arm.l" = Vector3(-58, 0, 24), "fore.l" = Vector3(-50, 0, 0), "arm.r" = Vector3(-120, 0, -62), "fore.r" = Vector3(-46, 0, 0) }
const SLASH := { chest = Vector3(24, 38, 0), head = Vector3(-14, -24, 0), jaw = Vector3(8, 0, 0), "arm.l" = Vector3(20, 0, 40), "fore.l" = Vector3(-20, 0, 0), "arm.r" = Vector3(-74, 0, 40), "fore.r" = Vector3(-6, 0, 0) }
const DOWN := { chest = Vector3(48, 0, 0), head = Vector3(-20, 0, 12), "arm.l" = Vector3(-30, 0, 20), "fore.l" = Vector3(-10, 0, 0), "arm.r" = Vector3(-62, 0, 4), "fore.r" = Vector3(-6, 0, 0) }
const SHOCK := { chest = Vector3(-6, 0, 0), head = Vector3(8, 0, 0), jaw = Vector3(10, 0, 0), "arm.l" = Vector3(-74, 0, 36), "fore.l" = Vector3(-58, 0, 0), "arm.r" = Vector3(-74, 0, -36), "fore.r" = Vector3(-58, 0, 0) }
const LIMP := { chest = Vector3(30, 0, 0), head = Vector3(34, 0, 18), "arm.l" = Vector3(-10, 0, 8), "fore.l" = Vector3(-8, 0, 0) }

var h: Hospital
var blades: Array = []     # {node, st, t, v, off}
var aim := Vector3.ZERO
var from := Vector3.ZERO
var mark := Vector3.ZERO   # para onde o foco aponta

static func model() -> SpectreModel: return SpectreModel.make("cirurgiao", { rim_col = Game.ENTITIES.cirurgiao.color, rim = .6, gain = 1.0, fade_h = .7 })
func _init() -> void: id = "cirurgiao"; hp_max = Game.ENTITIES.cirurgiao.hp; radius = .95; height = 2.9; can_capture = false; big = true; tint = Game.ENTITIES.cirurgiao.color
func _ready() -> void: body = model(); add_child(body); mat = body.mat; body.set_pose(LIMP, 200); create_tween().tween_method(func(v: float): mat.set_shader_parameter("dissolve", v), 1.0, 0.0, 1.1)
func voices() -> Array: return ["breath", "growl", "whisper"]
func bone(k: String) -> Vector3: return body.skel.global_transform * body.skel.get_bone_global_pose(body.bones[k]).origin

## O foco segue o chefe, menos quando ele o aponta para você.
func _process(dt: float) -> void:
	if not is_inside_tree() or mission == null: return
	if h == null: h = mission.hospital_root; mark = global_position
	if h == null: return
	if alive and not state in ["foco"]: mark = global_position; h.spot_k = lerpf(h.spot_k, 1.5 if exposed > 0 or weak else .9, minf(1, dt * 4))
	h.spot = h.spot.lerp(mark - h.global_position, 1 - exp(-dt * (9.0 if state == "foco" else 3.0))); h.spot.y = 0; _fly(dt)
func _fly(dt: float) -> void:
	var pc := player.global_position + Vector3.UP * 1.1
	for b in blades.duplicate():
		var n: MeshInstance3D = b.node; b.t += dt
		if b.fly:
			var nx: Vector3 = n.global_position + b.v * dt; if nx.distance_to(pc) < .62 and player.hurt(dmg(10), b.v.normalized()): b.t = 9
			elif nx.y < home.y + .03 or not player.clear_line(n.global_position, nx): b.t = 9; Fx.spark(nx, Color(1, .9, .7), .6); Sfx.at("slash", nx, .4, 1.8)
			n.global_position = nx
			if b.t > 2.2: n.queue_free(); blades.erase(b)
		else:
			var at: Vector3 = center() + global_basis * (b.off as Vector3) + Vector3.UP * .10 * sin(b.t * 4 + b.off.x * 3); n.global_position = n.global_position.lerp(at, 1 - exp(-dt * 8)); var d := (pc - n.global_position).normalized(); n.global_basis = n.global_basis.orthonormalized().slerp(Basis.looking_at(-d), minf(1, dt * 9)).scaled(Vector3.ONE * 1.9)
func _arm(off: Vector3) -> void:
	var n := Mats.mesh(Hospital.blade(), _steel(), Vector3.ZERO, self); n.top_level = true; n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.global_position = bone("hand.l"); blades.append({ node = n, fly = false, t = 0.0, v = Vector3.ZERO, off = off }); Sfx.at("slash", n.global_position, .5, 1.7); Fx.spark(n.global_position, tint, .4)
static func _steel() -> Material: var s := StandardMaterial3D.new(); s.vertex_color_use_as_albedo = true; s.metallic = .6; s.roughness = .25; s.cull_mode = BaseMaterial3D.CULL_DISABLED; s.emission_enabled = true; s.emission = Color(.45, .62, .60); s.emission_energy_multiplier = .8; return s
func _throw() -> void:
	for b in blades: if not b.fly:
		b.fly = true; b.t = 0.0; var n: MeshInstance3D = b.node; var d: Vector3 = (player.global_position + player.velocity * .22 + Vector3.UP * 1.05 - n.global_position).normalized(); b.v = d * (14.0 + phase); n.global_basis = Basis.looking_at(-d).scaled(Vector3.ONE * 2.1); Sfx.at("slash", n.global_position, .9, 1.4); Fx.beam(n.global_position, n.global_position + d * 5, tint, .03, .14); return
func _drop() -> void: for b in blades: b.node.queue_free()
func die(c: bool) -> void:
	if c or pure: _drop(); blades.clear()
	super.die(c)
func _enrage() -> void: body.set_pose(CALL, 90); _drop(); blades.clear(); Sfx.play("flat", 1, .9, 0); Sfx.play("roar", .8, 1.1); if h: h.blackout(.8)
func _fall() -> void: body.set_pose(LIMP, 30); _drop(); blades.clear(); Sfx.play("flat", 1.1, .7, 0); Sfx.play("choke", 1.1, .7)
func weak_move(_dt: float) -> void: body.rotation.z = .05 * sin(st * 1.1)

func _pick() -> void:
	var o := ["bisturis", "talho", "talho", "foco", "choque"]; if phase >= 2: o.append_array(["maca", "gas"])
	o = o.filter(func(x): return x != last); last = o.pick_random(); did = false; n = 0; yaw = atan2(to_player().x, to_player().z); go(last)
	match last:
		"bisturis": body.set_pose(CALL, 70); Sfx.at("charge", center(), 1, 1.2)
		"talho": body.set_pose(WIND, 80); Sfx.at("growl", center(), 1, .8)
		"foco": body.set_pose(CALL, 60); Sfx.at("lock", center(), 1.3, .6); mark = global_position
		"choque": body.set_pose(SHOCK, 70); Sfx.at("paddle", center(), 1.3, 1)
		"maca": body.set_pose(CALL, 70); Sfx.at("levitate", center(), 1, .8)
		"gas": body.set_pose(SHOCK, 60); Sfx.at("breath", center(), 1.5, .6)

func think(dt: float) -> void:
	dt *= speed_k; cool -= dt; var d := to_player(); var L := d.length(); var f := d.normalized(); if h == null: return
	match state:
		"idle":
			face(d, dt, 4); body.set_pose(IDLE, 30); glide((f * clampf(L - 5.0, -1, 1) + Vector3(f.z, 0, -f.x) * side * .8) * (2.1 + .5 * phase), dt, 3)
			if cool <= 0: side = -side; _pick()
		"rage":
			if not did and st > .7:
				did = true; for i in phase: var a := TAU * i / phase + randf(); mission.spawn_minion(global_position + Vector3(cos(a), 0, sin(a)) * 4)
				if phase == 3: h.dark()
			if st > 1.7: cool = .8; go("idle")
		"bisturis": # pairam em leque e partem um a um
			face(d, dt, 6); var k := 3 + 2 * phase
			if n < k and st > .12 + .10 * n: var a := lerpf(-1.25, 1.25, n / float(k - 1)); n += 1; _arm(Vector3(sin(a) * 1.7, .5 + cos(a) * 1.0, .35))
			elif n >= k and st > .12 + .10 * k + .55 + .24 * (n - k) and n < k * 2:
				n += 1; _throw(); if n == k + 1: body.set_pose(SLASH, 120)
			if n >= k * 2 and st > 1.1 + .34 * k: rest(.6)
		"talho": # três linhas marcadas no chão; a última prende a faca
			var per := 1.05 - .08 * phase; var i := int(st / per); var u := fmod(st, per) / per; var tot := 1 + phase
			if i >= tot: body.set_pose(DOWN, 60); exposed = 2.3; rest(2.3); Sfx.at("slam", global_position, 1, 1.2); Sfx.at("breath", center(), 1.3, .8); Fx.spark(global_position + global_basis.z * .9, Color(1, .9, .7), 1.2); return
			if n == i * 2: n += 1; aim = f; from = global_position; body.set_pose(WIND, 130); for k in 5: Fx.warn(mission._in_arena(from + aim * (1.4 + k * 1.9)), 1.05, per * .58 + .03 * k, tint)
			if u < .58: face(aim, dt, 14)
			else:
				if n == i * 2 + 1: n += 1; did = false; from = global_position; body.set_pose(SLASH, 320); Fx.afterimage(body, tint * .4, .3); Sfx.at("slash", center(), 1.3, .6); Sfx.at("teleport", center(), .7, 1.5); Fx.sweep(center() + aim * .9, yaw_of(aim), tint * .45, 2.2, 1.3, .25 if i % 2 else -.25, i % 2 == 1)
				var v := clampf((u - .58) / .24, 0, 1); var to: Vector3 = mission._in_arena(from + aim * 9.0 + Vector3(aim.z, 0, -aim.x) * (2.6 if i % 2 else -2.6)); var w := from.lerp(to, smoothstep(0, 1, v)); position = Vector3(w.x, position.y, w.z); face(aim, dt, 20); if not did and v < 1 and L < 1.9: did = true; Fx.kick(.5); Fx.claw(Color(1, .25, .2)); player.hurt(dmg(21), aim)
		"foco": # a luz persegue, para e queima
			face(d, dt, 4); var per := 2.0 - .15 * phase; var i := int(st / per); var u := fmod(st, per) / per
			if i >= 1 + phase: rest(.6); return
			if u < .62: mark = mark.lerp(player.global_position, 1 - exp(-dt * (3.4 + phase))); mark.y = home.y; h.spot_k = lerpf(h.spot_k, .8, minf(1, dt * 6)); if n == i * 2: n += 1; Sfx.at("paddle", player.global_position, .8, .8)
			elif n == i * 2 + 1: n += 1; Fx.warn(mark, 2.1, per * .26, Color(1, .8, .4)); Sfx.at("charge", mark, 1, 1.4)
			if u > .62: h.spot_k = lerpf(h.spot_k, 2.6, minf(1, dt * 7))
			if u > .88 and not did: did = true; _burn(mark)
			elif u < .5: did = false
		"choque": # afaste-se: duas ou mais descargas pelo piso
			face(d, dt, 3); var hl := bone("hand.l"); var hr := bone("hand.r"); if int(st * 12) != int((st - dt) * 12): Soulfx.bolt(mission, hl, hr, Color(.65, .95, 1), .10, .10)
			if n < 1 + phase and st > .95 + .68 * n:
				n += 1; body.set_pose(DOWN, 200); Sfx.at("zap", global_position, 1.4, 1.0 - .05 * n); Fx.kick(.5); mission.shockwave(global_position, 12.5, dmg(15), 8.8); Soulfx.crack(mission, global_position, Color(.6, .95, 1), 3.6, 1.0); for i in 7: var a := TAU * i / 7 + randf(); Soulfx.bolt(mission, global_position + Vector3.UP * .3, global_position + Vector3(cos(a), .04, sin(a)) * randf_range(3, 6), Color(.65, .95, 1), .16, .32)
				if n == 1 and L < 3.0: player.hurt(dmg(18), f)
				mission.later(.25, func(): if alive and not weak and state == "choque": body.set_pose(SHOCK, 120))
			if n >= 1 + phase and st > 1.4 + .68 * n: body.set_pose(LIMP, 50); exposed = 1.9; rest(1.9)
		"maca":
			face(d, dt, 3); if n < phase and st > .3 + .85 * n: n += 1; h.ram(dmg(20), side if n % 2 else -side, .95)
			if st > 1.3 + .85 * phase: rest(.5)
		"gas":
			face(d, dt, 3); if n < 2 + phase and st > .5 + .5 * n: n += 1; h.gas(mission._in_arena(player.global_position + (Vector3.ZERO if n % 2 else Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)))), dmg(6))
			if st > .9 + .5 * (2 + phase): rest(.5)
		"rest": if st > cool: cool = .65 / phase; go("idle")
static func yaw_of(v: Vector3) -> float: return atan2(-v.x, -v.z)
func _burn(at: Vector3) -> void:
	if not alive or weak: return
	var c := Color(1, .86, .5); Sfx.at("burst", at, 1.2, 1.2); Sfx.at("sizzle", at, 1.3, .9); Fx.kick(.5); Fx.pillar(at, c, .8, 5.5, .4); Fx.flash(at + Vector3.UP, c, 12, 9, .35); Fx.ring(at, c, 3.2, .45, 1.8); Soulfx.crack(mission, at, c, 3.0, 2.4); Soulfx.motes(mission, at + Vector3.UP * .2, c, 30, Vector2(.03, .10), { initial_velocity_min = 2.0, initial_velocity_max = 7.0, spread = 60.0 }); if player.global_position.distance_to(at) < 2.1: player.hurt(dmg(22), (player.global_position - at).normalized())
