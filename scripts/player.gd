class_name Player extends CharacterBody3D
## Hunter: movimento, câmera sobre o ombro, armas, captura, poderes e corrupção.

signal died
signal event(n: String)

const SPEED := 5.0
const CAM_DIST := 3.3
const DEMON_TIME := 9.0
const CRASH_TIME := 5.0

# comandos do quadro (HUD, teclado ou robô de teste)
var cmd := { move = Vector2.ZERO, fire = false, melee = false, dodge = false, reload = false, blink = false, burst = false, demon = false, use = false }
var mission: Node
var model: HunterModel
var cam: Camera3D
var lamp: SpotLight3D
var yaw := 0.0
var pitch := -0.08
var hp := 100.0
var hp_max := 100.0
var energy := 100.0
var energy_max := 100.0
var corruption := 0.0
var demon := 0.0
var crash := 0.0
var ammo := 0
var reload_t := 0.0
var fire_t := 0.0
var melee_t := 0.0
var melee_n := 0
var dodge_t := 0.0
var dodge_cd := 0.0
var dodge_dir := Vector3.ZERO
var iframe := 0.0
var combat_t := 0.0
var cds := { blink = 0.0, burst = 0.0 }
var target: Foe
var weak_target: Foe
var locked := false
var dead := false
var hurt_fx := 0.0
var step_d := 0.0
var beam_t := 0.0
var bound := 0.0
var bound_c := Vector3.ZERO
var cam_kick := 0.0
var cam_roll := 0.0
var fov_k := 0.0
var god := false
var hide_body := 0.0
var stats := { shots = 0, hits = 0, dmg_taken = 0.0, kills = 0, caps = 0 }
var dmg_k := 1.0
var cd_k := 1.0
var dodge_k := 1.0
var assist_t: Foe

func _ready() -> void:
	collision_layer = 2; collision_mask = 1; var c := CollisionShape3D.new(); var s := CapsuleShape3D.new(); s.radius = .38; s.height = 1.7; c.shape = s; c.position.y = .85; add_child(c)
	model = HunterModel.new(); add_child(model); cam = Camera3D.new(); cam.top_level = true; cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; cam.near = .08; cam.far = 220; add_child(cam); cam.current = true
	lamp = SpotLight3D.new(); lamp.light_color = Color(.86, .93, 1.0); lamp.light_energy = 5.5; lamp.spot_range = 17; lamp.spot_angle = 31; lamp.spot_attenuation = .9; lamp.spot_angle_attenuation = 1.3; lamp.shadow_enabled = Game.opt.quality > 0; lamp.shadow_bias = .06; lamp.position = Vector3(.35, -.1, -.9); cam.add_child(lamp)
	hp_max = Game.max_hp(); hp = hp_max; energy_max = Game.max_energy(); energy = energy_max; ammo = wdata().clip

func wdata() -> Dictionary: return Game.WEAPONS[Game.weapon]
func aim_back() -> Vector3: return Vector3(sin(yaw), 0, cos(yaw))
func look(d: Vector2) -> void:
	yaw = wrapf(yaw - d.x, -PI, PI); pitch = clampf(pitch - d.y * (-1.0 if Game.opt.invert else 1.0), -1.1, .9)
func busy() -> bool: return dodge_t > 0 or dead

func _physics_process(dt: float) -> void:
	if dead: velocity = Vector3.ZERO; return
	_timers(dt)
	var mv: Vector2 = cmd.move; var wish := Vector3(mv.x, 0, mv.y).rotated(Vector3.UP, yaw)
	if locked: wish = Vector3.ZERO
	_target(dt)
	if not locked: _actions(dt, wish)
	var sp := SPEED * (1.25 if demon > 0 else .6 if crash > 0 else 1.0) * (.35 if weak_target and cmd.use else 1.0) * (.82 if combat_t > 0 and fire_t > 0 else 1.0)
	var v := wish * sp
	if dodge_t > 0: v = dodge_dir * 11.5 * dodge_k * clampf(dodge_t / .2, .35, 1)
	velocity = velocity.lerp(v, minf(1, dt * (18 if dodge_t <= 0 else 40))); velocity.y = 0; move_and_slide(); global_position.y = bound_c.y
	if bound > 0:
		var o := global_position - bound_c; o.y = 0
		if o.length() > bound: global_position = bound_c + o.normalized() * bound
	# corpo: olha a mira em combate, olha o caminho ao explorar
	var aiming: bool = combat_t > 0 or (weak_target and cmd.use)
	var ty := yaw + PI if aiming else (atan2(velocity.x, velocity.z) if velocity.length() > .6 else model.rotation.y)
	if dodge_t > 0: ty = atan2(dodge_dir.x, dodge_dir.z)
	model.rotation.y = lerp_angle(model.rotation.y, ty, minf(1, dt * 16))
	var lv := velocity.rotated(Vector3.UP, -model.rotation.y) / SPEED; model.drive(Vector2(-lv.x, lv.z), aiming, dt)
	step_d += velocity.length() * dt
	if step_d > 2.1 and dodge_t <= 0: step_d = 0; Sfx.play("step", .5, 1, .15)

func _timers(dt: float) -> void:
	fire_t = maxf(0, fire_t - dt); melee_t = maxf(0, melee_t - dt); dodge_t = maxf(0, dodge_t - dt); dodge_cd = maxf(0, dodge_cd - dt); iframe = maxf(0, iframe - dt); combat_t = maxf(0, combat_t - dt); hurt_fx = move_toward(hurt_fx, 0, dt * 1.8)
	for k in cds: cds[k] = maxf(0, cds[k] - dt * (3.0 if demon > 0 else 1.0) * cd_k)
	energy = minf(energy_max, energy + dt * (5.0 if combat_t > 0 else 9.0))
	if reload_t > 0:
		reload_t -= dt
		if reload_t <= 0: ammo = wdata().clip
	if demon > 0:
		demon -= dt
		if demon <= 0: crash = CRASH_TIME; corruption = 20; Sfx.play("lock", 1, .7); event.emit("crash"); _paint()
	elif crash > 0:
		crash -= dt
		if crash <= 0: _paint()
	elif corruption > 0 and combat_t <= 0: corruption = maxf(0, corruption - dt * .6)
	var c := Color(.9, .05, .1) * (.22 + .08 * sin(Time.get_ticks_msec() * .01)) if demon > 0 else Color.BLACK; model.tint(c + Color(1, .1, .1) * hurt_fx * .35)

func _paint() -> void:
	var t := Game.corruption_tier(corruption); var c: Color = Game.COL.evil if demon > 0 else Color(.25, .25, .3) if crash > 0 else [Game.COL.tech, Color("6f8cff"), Game.COL.rift, Color("e04bff"), Game.COL.evil][t]
	model.core_color(c, 4.0 if demon > 0 else .5 if crash > 0 else 2.0 + .5 * t)

func add_corruption(v: float) -> void:
	if demon > 0: return
	var a := Game.corruption_tier(corruption)
	corruption = clampf(corruption + (v * (1.0 - .05 * Game.up_lv.will) if v > 0 else v), 0, 100); var b := Game.corruption_tier(corruption)
	if a != b: _paint(); if b > a: event.emit("tier%d" % b)
	if corruption >= 100: become_demon()

func become_demon() -> void:
	if demon > 0 or crash > 0: return
	demon = DEMON_TIME; corruption = 100; energy = energy_max; reload_t = 0; ammo = wdata().clip; iframe = .8; Sfx.play("roar", 1, 1.3); Sfx.play("burst", .8); Fx.kick(.8); Fx.ring(global_position, Game.COL.evil, 8, .7, 2); Fx.flash(global_position + Vector3.UP, Game.COL.evil, 10, 14, .6); _paint(); _blast(5, 30, 4); event.emit("demon")

func _dmg() -> float: return Game.corruption_dmg(corruption) * (1.9 if demon > 0 else 1.0) * (.7 if crash > 0 else 1.0) * dmg_k

# ---- alvo e mira
func _target(_dt: float) -> void:
	target = null; weak_target = null; var bw := 99.0; var best := 99.0; var fw := -cam.global_basis.z; var o := cam.global_position; var rng: float = wdata().range
	for f: Foe in get_tree().get_nodes_in_group("foes"):
		var d := f.global_position.distance_to(global_position)
		if f.weak and d < 7.0 and d < bw: bw = d; weak_target = f
		if f.spawn_t > .3 or d > rng: continue
		var to := f.center() - o; var ang := fw.angle_to(to); var lim := atan(f.radius / maxf(1, to.length())) + deg_to_rad(5.5 * Game.opt.assist)
		if ang < lim:
			var sc := ang + (.15 if f.weak else 0.0)
			if sc < best and clear_line(o, f.center()): best = sc; target = f

func clear_line(a: Vector3, b: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()

func _actions(dt: float, wish: Vector3) -> void:
	if cmd.dodge and dodge_cd <= 0 and dodge_t <= 0:
		dodge_dir = wish.normalized() if wish.length() > .2 else -aim_back() * -1.0; dodge_t = .34; dodge_cd = .75; iframe = .36; reload_t = reload_t if reload_t > 0 else 0.0; Sfx.play("dodge", .8); model.shot("dodge", 1.7); Fx.ring(global_position, Game.COL.tech, 1.5, .3, .6)
	if cmd.demon and corruption >= 76: become_demon()
	if cmd.blink: _blink(wish)
	if cmd.burst: _burst()
	if weak_target and cmd.use and dodge_t <= 0:
		combat_t = 1.2; beam_t -= dt
		if beam_t <= 0: beam_t = .05; Fx.beam(model.core.global_position, weak_target.center() + Vector3(randf_range(-.2, .2), randf_range(-.3, .3), 0), Game.COL.soul, .09, .09)
		if weak_target.cap < .02: Sfx.play("capture", .9)
		weak_target.capture_tick(dt, .62 * (1.0 + .1 * Game.up_lv.core)); return
	if cmd.melee and melee_t <= 0: _melee()
	if cmd.reload and reload_t <= 0 and ammo < wdata().clip: _reload()
	var auto: bool = Game.opt.autofire and target != null and not target.weak and target.real
	if (cmd.fire or auto) and melee_t < .12 and dodge_t <= 0: _fire()

func _reload() -> void: reload_t = wdata().reload * (.5 if demon > 0 else 1.0); Sfx.play("reload", .8); model.shot("reload", 1.2 / wdata().reload)

func _fire() -> void:
	combat_t = 1.6
	if fire_t > 0 or reload_t > 0: return
	if ammo <= 0: _reload(); return
	var w := wdata(); fire_t = 1.0 / w.rate / (1.25 if demon > 0 else 1.0); ammo -= 1; stats.shots += 1
	var last: bool = ammo == 0 and Game.weapon == "pistol"; var col: Color = Game.COL.evil if demon > 0 else w.color
	Sfx.play(Game.weapon if Game.weapon == "shotgun" else "shot", .75, .8 if last else 1.0); model.shot("shoot", 2.0); cam_kick = .012 if w.pellets == 1 else .04; Fx.kick(.05 if w.pellets == 1 else .28)
	var mz := model.muzzle.global_position; Fx.flash(mz, col, 3.5, 5, .08); Fx.spark(mz, col, .35)
	var o := cam.global_position; var fw := -cam.global_basis.z; var base := fw
	if target: base = (target.center() - o).normalized()
	var acc := {}; var dir0 := base
	for i in w.pellets:
		var s := deg_to_rad(w.spread); var d := (base + cam.global_basis.x * randfn(0, s * .5) + cam.global_basis.y * randfn(0, s * .5)).normalized()
		var hit := _ray(o + d * 1.5, d, w.range); Fx.beam(mz, hit.pos, col, .11 if last else .05, .08)
		if hit.foe: acc[hit.foe] = acc.get(hit.foe, 0) + 1
		else: Fx.spark(hit.pos, col, .3)
	if not acc.is_empty(): stats.hits += 1
	for f: Foe in acc:
		var crit: bool = randf() < .1 or last; var a: float = Game.weapon_dmg(Game.weapon) * acc[f] * _dmg() * (1.8 if crit else 1.0) * randf_range(.93, 1.07)
		if w.pellets > 1: a *= clampf(1.35 - f.global_position.distance_to(global_position) * .05, .45, 1.2)
		f.hit(a, dir0, crit, w.knock * acc[f] / w.pellets); Fx.spark(f.center() - dir0 * f.radius, col, .8)
		if last: Fx.ring(f.global_position, col, 3, .35); Fx.flash(f.center(), col, 6, 8, .2); _blast_at(f.global_position, 3, Game.weapon_dmg(Game.weapon) * 1.5 * _dmg(), 1, f)

func _ray(o: Vector3, d: Vector3, r: float) -> Dictionary:
	var e := o + d * r; var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, e, 1))
	if h: e = h.position
	var best := o.distance_to(e); var foe: Foe = null
	for f: Foe in get_tree().get_nodes_in_group("foes"):
		if f.spawn_t > .3: continue
		var a := f.global_position + Vector3(0, f.radius * .6, 0); var b := f.global_position + Vector3(0, f.height - f.radius * .4, 0); var p := Geometry3D.get_closest_points_between_segments(o, e, a, b)
		if p[0].distance_to(p[1]) < f.radius and o.distance_to(p[0]) < best: best = o.distance_to(p[0]); foe = f
	return { pos = o + d * best, foe = foe }

func _melee() -> void:
	melee_t = .55; combat_t = 1.4; reload_t = 0.0 if reload_t <= 0 else reload_t; melee_n = (melee_n + 1) % 2; model.shot("melee" if melee_n else "melee2", 1.9); Sfx.play("slash", .9)
	var near: Foe = null; var bd := 4.2
	for f: Foe in get_tree().get_nodes_in_group("foes"):
		var d := f.global_position.distance_to(global_position) - f.radius
		if d < bd: bd = d; near = f
	var dir := -aim_back()
	if near: # puxa para o alvo próximo
		dir = near.global_position - global_position; dir.y = 0; dir = dir.normalized(); if bd > 1.2: velocity = dir * 13
	get_tree().create_timer(.13, false).timeout.connect(_slash.bind(dir))

func _slash(dir: Vector3) -> void:
	if dead: return
	var c := global_position + Vector3.UP * 1.1; var side := dir.cross(Vector3.UP); var col: Color = Game.COL.evil if demon > 0 else Game.COL.soul
	for i in 6: # arco da lâmina
		var a := -1.0 + i * .35; var b := a + .36; Fx.beam(c + (dir * cos(a) + side * sin(a)) * 1.9, c + (dir * cos(b) + side * sin(b)) * 1.9, col, .13, .16)
	if mission: mission.cut_orbs(c + dir * 1.2, 2.2)
	for f: Foe in get_tree().get_nodes_in_group("foes"):
		var d := f.global_position - global_position; d.y = 0
		if d.length() - f.radius < 2.3 and (d.length() < f.radius + .5 or dir.angle_to(d) < 1.2):
			f.hit(34.0 * _dmg() * (1.0 + .08 * (Game.weapon_lv[Game.weapon] - 1)), dir, false, 1.2); energy = minf(energy_max, energy + 9); Fx.spark(f.center(), col, 1); Fx.stop(.045); Fx.kick(.22)
			if demon > 0: heal(4)

func _blink(wish: Vector3) -> void:
	if Game.power_lv.blink < 1: return
	var p: Dictionary = Game.POWERS.blink
	if cds.blink > 0 or energy < p.cost: Sfx.play("deny", .5); return
	energy -= p.cost; cds.blink = p.cd; var d := wish.normalized() if wish.length() > .2 else -aim_back(); var a := global_position; var b := a + d * 7.0
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a + Vector3.UP * .8, b + Vector3.UP * .8, 1))
	if h: b = h.position - d * .6; b.y = a.y
	for i in 5: Fx.spark(a.lerp(b, i / 4.0) + Vector3.UP, Game.COL.tech, .6)
	global_position = b; iframe = .45; Sfx.play("teleport", .9, 1.2); Fx.flash(b + Vector3.UP, Game.COL.tech, 6, 8, .25); fov_k = 1; _blast_at(a, 3.2, 34 * Game.power_mult("blink") * _dmg(), 2); Fx.ring(a, Game.COL.tech, 3.2, .4, 1.4); add_corruption(p.corr); mission.power_used("blink")

func _burst() -> void:
	if Game.power_lv.burst < 1: return
	var p: Dictionary = Game.POWERS.burst
	if cds.burst > 0 or energy < p.cost: Sfx.play("deny", .5); return
	energy -= p.cost; cds.burst = p.cd; iframe = .3; combat_t = 1; model.shot("cast", 2.0); Sfx.play("burst", 1); Fx.kick(.6); Fx.stop(.05)
	for i in 3: Fx.ring(global_position, [Color("ff8ad8"), Game.COL.rift, Color.WHITE][i], 6.5 - i * 1.3, .5 + i * .1, 1.5)
	Fx.flash(global_position + Vector3.UP, Color("ff8ad8"), 9, 13, .4); _blast(6.5, 70 * Game.power_mult("burst"), 5); mission.cut_orbs(global_position, 7); add_corruption(p.corr); mission.power_used("burst")

func _blast(r: float, d: float, k: float) -> void: _blast_at(global_position, r, d * _dmg(), k)
func _blast_at(c: Vector3, r: float, d: float, k: float, skip: Foe = null) -> void:
	for f: Foe in get_tree().get_nodes_in_group("foes"):
		if f != skip and not f.weak and f.global_position.distance_to(c) - f.radius < r: f.hit(d, f.global_position - c, false, k)

func heal(v: float) -> void: hp = minf(hp_max, hp + v)

func hurt(v: float, dir: Vector3) -> bool:
	if dead or god: return false
	if iframe > 0:
		if dodge_t > 0 and mission: mission.perfect_dodge()
		return false
	v *= .4 if demon > 0 else 1.5 if crash > 0 else 1.0
	hp -= v; stats.dmg_taken += v; iframe = .45; hurt_fx = 1; cam_roll = signf(dir.dot(cam.global_basis.x) + .01) * .07; Sfx.play("hurt", .9); Fx.kick(.5); velocity += dir * 7; model.shot("hit", 1.5)
	if hp <= 0: hp = 0; dead = true; model.shot("death", .9); Engine.time_scale = .35; get_tree().create_timer(.5, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0); died.emit()
	return true

func snap(p: Vector3, y: float) -> void:
	global_position = p; yaw = y; pitch = -.06; velocity = Vector3.ZERO; model.rotation.y = y + PI; reset_physics_interpolation()

var _cd := CAM_DIST
func _process(dt: float) -> void:
	var rdt := dt / maxf(Engine.time_scale, .05); cam_kick = lerpf(cam_kick, 0, rdt * 12); cam_roll = lerpf(cam_roll, 0, rdt * 7); fov_k = lerpf(fov_k, 0, rdt * 5)
	var b := Basis.from_euler(Vector3(pitch + cam_kick, yaw, 0)); var p := get_global_transform_interpolated().origin + Vector3(0, 1.72, 0) # cabeça
	var sh := p + b.x * .82; var sp := get_world_3d().direct_space_state
	var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(p, sh + b.x * .2, 1)); if h: sh = p + b.x * maxf(0, p.distance_to(h.position) - .25)
	var e := sh + b.z * CAM_DIST; h = sp.intersect_ray(PhysicsRayQueryParameters3D.create(sh, e + b.z * .25, 1)); var want := CAM_DIST
	if h: want = clampf(sh.distance_to(h.position) - .25, .35, CAM_DIST)
	_cd = want if want < _cd else lerpf(_cd, want, rdt * 6)
	var s: float = Fx.shake * Fx.shake; cam.global_transform = Transform3D(b * Basis(Vector3.BACK, cam_roll + s * randf_range(-.03, .03)), sh + b.z * _cd + (b.x * randf_range(-1, 1) + b.y * randf_range(-1, 1)) * s * .16)
	cam.fov = lerpf(cam.fov, 66.0 + (8 if demon > 0 else 0) + fov_k * 14, rdt * 10); hide_body = maxf(0, hide_body - rdt); model.visible = _cd > .8 and hide_body <= 0
