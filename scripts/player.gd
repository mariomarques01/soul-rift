class_name Player extends CharacterBody3D
## Hunter: movimento, câmera sobre o ombro, armas, captura, poderes e corrupção.

signal died
signal event(n: String)

const SPEED := 4.7
## Posição do corpo em relação aos olhos: só os braços entram no quadro.
const VIEW := Vector3(-.02, -1.60, .02)
const VIEW_GRIP := Vector3(0, -1.71, -.30)
const DEMON_TIME := 9.0
const CRASH_TIME := 5.0

# comandos do quadro (HUD, teclado ou robô de teste)
const SILVER := Color(.86, .93, 1.0) # bala de prata
var cmd := { move = Vector2.ZERO, fire = false, free = false, dodge = false, reload = false, blink = false, burst = false, demon = false, use = false, purify = false, dome = false, photo = false, soul0 = false, soul1 = false }
var was := {}              # comandos do quadro anterior, para reconhecer um toque novo
var mission: Node
var model: HunterModel     # braços e arma, presos à câmera
var double: HunterModel    # corpo inteiro: só o espelho enxerga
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
var dodge_t := 0.0
var dodge_cd := 0.0
var dodge_dir := Vector3.ZERO
var iframe := 0.0
var combat_t := 0.0
var cds := { blink = 0.0, burst = 0.0, purify = 0.0, dome = 0.0, photo = 0.0 }
var rites: Rites
var reap: Reaping          # efeito da captura
var souls: Souls           # poderes roubados
var grip := {}             # telecinese: { by, kind, t, dur, esc }
var air := 0.0             # altura do corpo fora do chão
var knock := Vector3.ZERO
var run_k := 0.0
var look_idle := 0.0       # tempo desde o último gesto de câmera
var cam_yaw := 0.0
var cam_pitch := 0.0
var portal_k := 0.0        # travessia da fenda
var target: Foe
var weak_target: Foe
var locked := false
var dead := false
var hurt_fx := 0.0
var step_d := 0.0
var bound := 0.0
var bound_c := Vector3.ZERO
var area := Rect2()       # limite retangular em volta de bound_c (cemitério)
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
	cam = Camera3D.new(); cam.top_level = true; cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; cam.near = .05; cam.far = 220; add_child(cam); cam.current = true; cam.cull_mask = 0xFFFFF & ~(1 << 10)
	model = HunterModel.new(); cam.add_child(model); model.first_person(); double = HunterModel.new(); add_child(double); double.set_layer(1 << 10); double.visible = false
	lamp = SpotLight3D.new(); lamp.light_color = Color(.86, .93, 1.0); lamp.light_energy = 5.5; lamp.spot_range = 17; lamp.spot_angle = 31; lamp.spot_attenuation = .9; lamp.spot_angle_attenuation = 1.3; lamp.shadow_enabled = Game.opt.quality > 0; lamp.shadow_bias = .06; lamp.position = Vector3(.35, -.1, -.9); cam.add_child(lamp)
	var fill := Mats.omni(Color(.80, .86, 1.0), .9, 1.6, Vector3(-.15, .35, .25), cam); fill.light_cull_mask = 1 << 11; fill.light_specular = .8 # só os braços e a arma
	rites = Rites.new(); rites.p = self; add_child(rites); reap = Reaping.new(); reap.p = self; add_child(reap); souls = Souls.new(); souls.p = self; add_child(souls); for k in Game.SOULS: cds[k] = 0.0
	hp_max = Game.max_hp(); hp = hp_max; energy_max = Game.max_energy(); energy = energy_max; ammo = wdata().clip

func wdata() -> Dictionary: return Game.WEAPONS[Game.weapon]
func aim_back() -> Vector3: return Vector3(sin(yaw), 0, cos(yaw))
func look(d: Vector2) -> void:
	yaw = wrapf(yaw - d.x, -PI, PI); pitch = clampf(pitch - d.y * (-1.0 if Game.opt.invert else 1.0), -1.1, .9)
func busy() -> bool: return dodge_t > 0 or dead

func _physics_process(dt: float) -> void:
	if dead: velocity = Vector3.ZERO; air = move_toward(air, 0, dt * 6); return
	_timers(dt); rites.tick(dt); souls.tick(dt); _assist(dt)
	var mv: Vector2 = cmd.move; var wish := Vector3(mv.x, 0, mv.y).rotated(Vector3.UP, yaw)
	if locked or grip or souls.drive: wish = Vector3.ZERO
	_target(dt)
	if grip: _gripped(dt)
	elif not locked and not souls.drive: _actions(dt, wish)
	was = cmd.duplicate(); air = move_toward(air, _air_goal(), dt * (2.4 if grip else 40.0 if souls.drive else 9.0)); model.grip = grip.kind if grip else ""
	# analógico no fim do curso: corre; no meio: anda
	run_k = move_toward(run_k, 1.0 if mv.length() > .93 and mv.y < .35 and combat_t <= 0 and not rites.busy() else 0.0, dt * 3.5)
	var sp := SPEED * (1 + .42 * run_k) * (.25 if rites.busy() else 1.0) * (1.25 if demon > 0 else .6 if crash > 0 else 1.0) * (.35 if weak_target and cmd.use else 1.0) * (.82 if combat_t > 0 and fire_t > 0 else 1.0)
	var v := wish * sp
	if dodge_t > 0: v = dodge_dir * 11.5 * dodge_k * clampf(dodge_t / .2, .35, 1)
	velocity = velocity.lerp(v, 1 - exp(-dt * (45.0 if dodge_t > 0 else 13.0 if v.length() > velocity.length() * .6 else 15.0))); knock = knock.lerp(Vector3.ZERO, 1 - exp(-dt * 5)); velocity += knock * minf(1, dt * 30); velocity.y = 0; move_and_slide(); global_position.y = bound_c.y
	if bound > 0:
		var o := global_position - bound_c; o.y = 0
		if o.length() > bound: global_position = bound_c + o.normalized() * bound
	if area.has_area(): global_position = Vector3(bound_c.x + clampf(global_position.x - bound_c.x, area.position.x, area.end.x), global_position.y, bound_c.z + clampf(global_position.z - bound_c.z, area.position.y, area.end.y))
	# braços sempre prontos; correndo, a arma baixa
	var lv := velocity.rotated(Vector3.UP, -yaw) / SPEED; model.drive(Vector2(lv.x, -lv.z), run_k < .6 or reload_t > 0, dt)
	if double.visible: double.rotation.y = yaw + PI; double.drive(Vector2(lv.x, -lv.z), combat_t > 0, dt)

func _timers(dt: float) -> void:
	fire_t = maxf(0, fire_t - dt); dodge_t = maxf(0, dodge_t - dt); dodge_cd = maxf(0, dodge_cd - dt); iframe = maxf(0, iframe - dt); combat_t = maxf(0, combat_t - dt); hurt_fx = move_toward(hurt_fx, 0, dt * 1.8); mark = maxf(0, mark - dt * 4.5)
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
		dodge_dir = wish.normalized() if wish.length() > .2 else -aim_back() * -1.0; dip = .34; dodge_t = .34; dodge_cd = .75; iframe = .36; reload_t = reload_t if reload_t > 0 else 0.0; Sfx.play("dodge", .8); model.shot("dodge", 1.7); Fx.ring(global_position, Game.COL.tech, 1.5, .3, .6)
	if cmd.demon and corruption >= 76: become_demon()
	if cmd.blink: _blink(wish)
	if cmd.burst: _burst()
	if cmd.purify and not was.get("purify", false): rites.purify()
	if cmd.dome and not was.get("dome", false): rites.sanctuary()
	if cmd.photo and not was.get("photo", false): rites.photo()
	if rites.busy(): return
	for i in 2: if cmd["soul%d" % i] and not was.get("soul%d" % i, false) and not reap.active(): souls.use(i)
	if weak_target and cmd.use and dodge_t <= 0:
		combat_t = 1.2; var wt := weak_target; reap.pull(wt); hold_view(wt.center(), dt, 3.5)
		if wt.cap < .02: Sfx.play("capture", .9)
		wt.capture_tick(dt, .58 * (1.0 + .1 * Game.up_lv.core)); return
	# recarrega sozinho quando a luta dá uma folga
	if (cmd.reload or combat_t <= 0) and reload_t <= 0 and ammo < wdata().clip: _reload()
	var auto: bool = Game.opt.autofire and target != null and not target.weak and target.real
	if (cmd.fire or auto) and dodge_t <= 0: _fire()

func _reload() -> void: reload_t = wdata().reload * (.5 if demon > 0 else 1.0); Sfx.play("reload_shotgun" if Game.weapon == "shotgun" else "reload", .9, 1, .02); model.shot("reload", 1.2 / wdata().reload)

func _fire() -> void:
	combat_t = 1.6
	if fire_t > 0 or reload_t > 0: return
	if ammo <= 0: _reload(); return
	var w := wdata(); fire_t = 1.0 / w.rate / (1.25 if demon > 0 else 1.0); ammo -= 1; stats.shots += 1
	var last: bool = ammo == 0 and Game.weapon == "pistol"; var col: Color = Game.COL.evil if demon > 0 else w.color
	Sfx.play(Game.weapon if Game.weapon == "shotgun" else "shot", .9, .84 if last else 1.0, .03); model.shot("shoot", 2.0); slide_k = 1.0 if w.pellets == 1 else 0.0; hot = minf(1, hot + (.16 if w.pellets == 1 else .6)); jab(1.15 if w.pellets == 1 else 2.9, 3.0 if w.pellets == 1 else 6.5); cam_kick += .013 if w.pellets == 1 else .05; cam_roll += randf_range(-.006, .006) * (1 if w.pellets == 1 else 3); Fx.kick(.05 if w.pellets == 1 else .28)
	var fire_col := col if demon > 0 else Color(1, .80, .50); if demon <= 0: col = SILVER # fogo quente na boca, prata no rastro
	var mz := model.muzzle.global_position; Fx.flash(mz, fire_col, 4.5, 6, .07); Fx.muzzle(mz, fire_col, .22 if w.pellets == 1 else .42); Fx.jet(mz, -cam.global_basis.z, fire_col, .30 if w.pellets == 1 else .6, 15 if w.pellets == 1 else 24)
	if w.pellets == 1: var gx := gun_xf(); Fx.shell(gx * Vector3(-.04, .15, .07), cam.global_basis.x * randf_range(1.5, 2.1) + Vector3.UP * randf_range(1.3, 1.9) + cam.global_basis.z * randf_range(.1, .6) + velocity * .8, 0, global_position.y, Basis(cam.global_basis.x, PI / 2))
	else: Soulfx.face(mission, Soulfx.SMOKE, mz - cam.global_basis.z * .25, Color(.34, .33, .34), Color(.12, .12, .12), .22, .8, 2.6, randf() * TAU)
	var o := cam.global_position; var fw := -cam.global_basis.z; var base := fw
	if target: base = (target.center() - o).normalized()
	var acc := {}; var dir0 := base; var sneak := 3.0 if souls.veil > 0 else 1.0; if sneak > 1: souls.veil = 0; iframe = .1; Fx.ring(global_position, souls.col("crianca"), 2.4, .35, 1.3)
	for i in w.pellets:
		var s := deg_to_rad(w.spread); var d := (base + cam.global_basis.x * randfn(0, s * .5) + cam.global_basis.y * randfn(0, s * .5)).normalized()
		var hit := _ray(o + d * .1, d, w.range); if i < 5: Fx.tracer(mz, hit.pos, col, .085 if last else .045 if w.pellets == 1 else .028)
		if hit.foe:
			acc[hit.foe] = acc.get(hit.foe, 0) + 1; var hb = hit.foe.get("body"); if acc[hit.foe] <= 3 and hb is SpectreModel: hb.wound(hit.pos, d, .10 if last else .058)
			if acc[hit.foe] <= 2: var at: Vector3 = hit.pos - d * hit.foe.radius * .45; Fx.burst(at, d, col.lerp(hit.foe.tint, .45), .62 if last else .40); Fx.jet(at + d * hit.foe.radius, d, hit.foe.tint.lerp(Color.WHITE, .3), .55, 30)
		elif hit.n != Vector3.ZERO: Fx.hole(hit.pos, hit.n, col.lerp(Color(1, .6, .25), .5), .12 if w.pellets == 1 else .075, i < 3)
	if not acc.is_empty(): stats.hits += 1; energy = minf(energy_max, energy + w.gain * .3)
	if souls.echo > 0: var hf: Foe = acc.keys()[0] if acc else null; souls.echo_shot(hf, hf.center() if hf else o + dir0 * 14, Game.weapon_dmg(Game.weapon) * w.pellets * _dmg())
	for f: Foe in acc:
		var crit: bool = randf() < .1 or last; var a: float = Game.weapon_dmg(Game.weapon) * acc[f] * _dmg() * (1.8 if crit else 1.0) * sneak * randf_range(.93, 1.07)
		if w.pellets > 1: a *= clampf(1.35 - f.global_position.distance_to(global_position) * .05, .45, 1.2)
		f.hit(a, dir0, crit, w.knock * acc[f] / w.pellets); Fx.flash(f.center() - dir0 * (f.radius + .3), col, 3.2, 3.6, .11); mark = 1.0; mark_k = 2 if not f.alive or f.weak else 1 if crit else 0; if crit and f.real: Fx.stop(.035)
		if last: Fx.ring(f.global_position, col, 3, .35); Fx.flash(f.center(), col, 6, 8, .2); _blast_at(f.global_position, 3, Game.weapon_dmg(Game.weapon) * 1.5 * _dmg(), 1, f)

func _ray(o: Vector3, d: Vector3, r: float) -> Dictionary:
	var e := o + d * r; var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, e, 1))
	if h: e = h.position
	var nm: Vector3 = h.normal if h else Vector3.ZERO; var best := o.distance_to(e); var foe: Foe = null
	for f: Foe in get_tree().get_nodes_in_group("foes"):
		if f.spawn_t > .3: continue
		var a := f.global_position + Vector3(0, f.radius * .6, 0); var b := f.global_position + Vector3(0, f.height - f.radius * .4, 0); var p := Geometry3D.get_closest_points_between_segments(o, e, a, b)
		if p[0].distance_to(p[1]) < f.radius and o.distance_to(p[0]) < best: best = o.distance_to(p[0]); foe = f
	return { pos = o + d * best, foe = foe, n = nm }

func _blink(wish: Vector3) -> void:
	if Game.power_lv.blink < 1: return
	var p: Dictionary = Game.POWERS.blink
	if cds.blink > 0 or energy < p.cost: Sfx.play("deny", .5); return
	energy -= p.cost; cds.blink = p.cd; var d := wish.normalized() if wish.length() > .2 else -aim_back(); var a := global_position; var b := a + d * 7.0
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a + Vector3.UP * .8, b + Vector3.UP * .8, 1))
	if h: b = h.position - d * .6; b.y = a.y
	for i in 3: Fx.spark(a.lerp(b, i / 2.0) + Vector3.UP, Game.COL.tech, .6)
	Fx.rush(Game.COL.tech, 8 if Soulfx.low() else 14); Soulfx.shell(mission, a + Vector3.UP, Game.COL.tech, 1.9, .45); Soulfx.smoke(mission, a + Vector3.UP * .4, Color(.12, .30, .48), .8, 5, .9, .6); glow_hand(Game.COL.tech)
	global_position = b; iframe = .45; Sfx.play("teleport", .9, 1.2); Fx.flash(b + Vector3.UP, Game.COL.tech, 6, 8, .25); fov_k = 1; _blast_at(a, 3.2, 34 * Game.power_mult("blink") * _dmg(), 2); Fx.ring(a, Game.COL.tech, 3.2, .4, 1.4); add_corruption(p.corr); mission.power_used("blink")

func _burst() -> void:
	if Game.power_lv.burst < 1: return
	var p: Dictionary = Game.POWERS.burst
	if cds.burst > 0 or energy < p.cost: Sfx.play("deny", .5); return
	energy -= p.cost; cds.burst = p.cd; iframe = .3; combat_t = 1; model.shot("cast", 2.0); Sfx.play("burst", 1); Fx.kick(.6); Fx.stop(.05)
	glow_hand(Color("ff8ad8"), 1.3); Soulfx.shell(mission, global_position + Vector3.UP * 1.1, Color("ff8ad8"), 6.2, .6); Soulfx.crack(mission, global_position, Color("ff5fc4"), 5.2, 2.4); Soulfx.smoke(mission, global_position - aim_back() * 2.2, Color(.34, .12, .30), 1.3, 6, 1.1, .7)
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
	if rites.sheltered(): v *= .4
	if dir != Vector3.ZERO: cam_roll += .09 * signf(dir.dot(cam.global_basis.x) + .001); cam_kick += .03
	hp -= v; stats.dmg_taken += v; iframe = .45; hurt_fx = 1; cam_roll = signf(dir.dot(cam.global_basis.x) + .01) * .07; Sfx.play("hurt", .9); Fx.kick(.5); velocity += dir * 7; model.shot("hit", 1.5)
	_fall(); return true

func _fall() -> void:
	if hp <= 0 and not dead: release(); hp = 0; dead = true; model.shot("death", .9); Engine.time_scale = .35; get_tree().create_timer(.5, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0); died.emit()

# ---- telecinese dos fantasmas
func _air_goal() -> float:
	if portal_k > 0: return 1.1
	if souls.drive: return souls.lift
	if grip: return 1.55 + .12 * sin(grip.t * 2.1) if grip.kind == "lift" else 1.15 + .05 * sin(grip.t * 9)
	return 0.0
## Devolve false se o caçador escapou (esquiva, redoma ou já preso).
func seize(by: Foe, kind: String) -> bool:
	if dead or locked or grip or rites.sheltered() or rites.busy(): return false
	if iframe > 0:
		if dodge_t > 0 and mission: mission.perfect_dodge()
		return false
	grip = { by = by, kind = kind, t = 0.0, dur = 2.5 if kind == "lift" else 4.4, esc = 0.0 }; reload_t = 0.0; combat_t = 2; hurt_fx = .5; Fx.kick(.5); Fx.debris(self, grip.dur); Sfx.play("levitate", .9); Sfx.play("gasp", .9); if kind == "choke": Sfx.play("choke", 1)
	return true
func release(free := false) -> void:
	if not grip: return
	var g := grip; grip = {}; Sfx.cut("choke"); Sfx.cut("levitate"); iframe = .6
	if free:
		Fx.ring(global_position, Game.COL.tech, 3, .4, 1.5); Fx.flash(global_position + Vector3.UP * 1.6, Game.COL.tech, 7, 8, .3); Sfx.play("gasp", .8); Sfx.play("bodyfall", .5)
		if is_instance_valid(g.by) and g.by.alive: g.by.exposed = 1.5; g.by.go("recover")
func _gripped(dt: float) -> void:
	var g := grip; g.t += dt; var f = g.by; hurt_fx = maxf(hurt_fx, .2 if g.kind == "choke" else .08)
	if not is_instance_valid(f) or not f.alive or f.weak or f.state != "hold": release(true); return
	if cmd.purify and not was.get("purify", false) and rites.ready_for("purify"): rites.purify(); return
	if cmd.dome and not was.get("dome", false) and rites.ready_for("dome"): rites.sanctuary(); return
	if cmd.photo and not was.get("photo", false) and rites.ready_for("photo"): rites.photo(); return
	for k in ["fire", "free", "dodge", "use"]: if cmd[k] and not was.get(k, false): g.esc += .135; Fx.kick(.12); cam_roll += randf_range(-.03, .03)
	g.esc = maxf(0, g.esc - dt * .10)
	if g.esc >= 1: release(true); mission.perfect_dodge(); return
	if look_idle > .18: var q: Vector3 = f.global_position - global_position; q.y = f.center().y - cam.global_position.y + .25; yaw = lerp_angle(yaw, atan2(-q.x, -q.z), 1 - exp(-dt * 6)); pitch = lerpf(pitch, clampf(atan2(q.y, Vector2(q.x, q.z).length()), -.7, .5), 1 - exp(-dt * 6))
	if g.kind == "choke" and not god: hp -= f.dmg(5.5) * dt; stats.dmg_taken += f.dmg(5.5) * dt; if hp <= 0: _fall(); return
	if g.t >= g.dur:
		release(); iframe = 0.0; var d: Vector3 = global_position - f.global_position; d.y = 0
		if g.kind == "lift": air = .01; hurt(f.dmg(17), d.normalized()); Sfx.play("slam", 1, 1.1); Sfx.play("bodyfall", 1); Fx.kick(1); Fx.ring(global_position, f.tint, 4, .5, 1.7); Fx.spark(global_position + Vector3.UP * .2, Color(.6, .5, .4), 1.6); model.shot("thrown", 1.1)
		else: shove(d.normalized(), 12, f.dmg(7))
		f.go("recover"); f.exposed = 1.2
## Empurrão por força invisível: joga longe.
func shove(d: Vector3, force: float, v: float) -> bool:
	if rites.sheltered() or not hurt(v, Vector3.ZERO): return false
	knock = d * force; model.shot("thrown"); Sfx.play("bodyfall", .8); Fx.kick(.9); fov_k = .8; cam_kick = .22; dip = .5; cam_roll = .3 * signf(randf() - .5); return true

# ---- ajudas de câmera: só agem quando o polegar não está mirando
func _assist(dt: float) -> void:
	if locked or grip or look_idle < .18 or dodge_t > 0: return
	var f := target; var k: float = 2.6 * Game.opt.assist
	if f == null and cmd.fire:
		var bd := .55; k = 3.0 * Game.opt.assist
		for x: Foe in get_tree().get_nodes_in_group("foes"): var q := x.global_position - global_position; var a := absf(angle_difference(yaw, atan2(-q.x, -q.z))); if a < bd and q.length() < 15 and x.spawn_t <= .3 and clear_line(global_position + Vector3.UP * 1.5, x.center()): bd = a; f = x
	if f:
		var q := f.center() - cam.global_position; var w := 1 - exp(-dt * k); yaw = lerp_angle(yaw, atan2(-q.x, -q.z), w); pitch = lerpf(pitch, clampf(atan2(q.y, Vector2(q.x, q.z).length()), -.8, .6), w)
		var m: Vector2 = cmd.move; yaw = wrapf(yaw - m.x * (1.0 if m.y < .3 else -.4) * 1.55 * dt, -PI, PI); if m.length() > .3: pitch = lerpf(pitch, -.07, 1 - exp(-dt * 1.3))

## Mantém o olhar no ritual, sem brigar com o polegar.
func hold_view(c: Vector3, dt: float, k: float) -> void:
	if look_idle < .18: return
	var q := c - cam.global_position; var w := 1 - exp(-dt * k); yaw = lerp_angle(yaw, atan2(-q.x, -q.z), w); pitch = lerpf(pitch, clampf(atan2(q.y, Vector2(q.x, q.z).length()), -.8, .6), w)
var lens: Node3D
var framing := false      # some com as mãos enquanto a foto é tirada
func raise_camera() -> void:
	if lens == null: lens = Guns.camera(); cam.add_child(lens)
	lens.visible = true; lens.position = Vector3(-.30, -.62, -.50); lens.rotation = Vector3(-.7, .2, .3); var w := lens.create_tween(); w.set_parallel(); w.tween_property(lens, "position", Vector3(-.135, -.155, -.46), .42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT); w.tween_property(lens, "rotation", Vector3(0, .05, 0), .42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	w.chain().tween_interval(.95); w.chain().tween_property(lens, "position", Vector3(-.34, -.66, -.46), .35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); w.chain().tween_callback(lens.hide)
func show_camera(on: bool) -> void: framing = not on; model.visible = on; if lens: lens.visible = on

func snap(p: Vector3, y: float) -> void:
	global_position = p; yaw = y; cam_yaw = y; pitch = -.06; cam_pitch = pitch; knock = Vector3.ZERO; velocity = Vector3.ZERO; model.rotation.y = y + PI; reset_physics_interpolation()

## Garganta, vista por dentro: onde os fios da telecinese chegam.
func throat() -> Vector3: return cam.global_position - cam.global_basis.z * .42 - Vector3.UP * .26
const EYE := 1.68
var bob := 0.0
var stepy := 0.0          # molejo da pisada
var stepv := 0.0
var mark := 0.0            # marca de acerto na mira
var mark_k := 0           # 0 acerto, 1 crítico, 2 queda
var dip := 0.0             # abaixa a câmera: esquiva, queda, soco no chão
var lean := 0.0
var wall_k := 0.0          # recolhe a arma junto de paredes
var fall_t := 0.0
func _process(dt: float) -> void:
	var rdt := dt / maxf(Engine.time_scale, .05); cam_kick = lerpf(cam_kick, 0, 1 - exp(-rdt * 11)); cam_roll = lerpf(cam_roll, 0, 1 - exp(-rdt * 7)); fov_k = lerpf(fov_k, 0, 1 - exp(-rdt * 5)); dip = lerpf(dip, 0, 1 - exp(-rdt * 6))
	var s1 := 1 - exp(-rdt * 30); cam_yaw = lerp_angle(cam_yaw, yaw, s1); cam_pitch = lerpf(cam_pitch, pitch, s1)
	# passos: balanço curto, para não enjoar
	var sp := Vector2(velocity.x, velocity.z).length() / SPEED if air < .1 and dodge_t <= 0 else 0.0; var b0 := floorf(bob / PI); bob += dt * sp * SPEED * PI / (1.45 + .65 * run_k); var bk := minf(1, sp) * (.60 + .75 * run_k)
	if floorf(bob / PI) != b0 and sp > .2: Sfx.play("step", .5 + .3 * run_k, 1, .08); stepv -= (.11 + .13 * run_k) * minf(1, sp) # o pé bate: o corpo cede
	stepv += (-stepy * 190.0 - stepv * 17.0) * minf(rdt, .034); stepy += stepv * minf(rdt, .034)
	var lat := velocity.dot(Basis(Vector3.UP, yaw).x) / SPEED; lean = lerpf(lean, clampf(lat, -1, 1) * -.021 - (signf(lat) * .12 if dodge_t > 0 and absf(lat) > .5 else 0.0), 1 - exp(-rdt * 9))
	fall_t = minf(1, fall_t + rdt * 1.5) if dead else 0.0; var fk := fall_t * fall_t
	var h := lerpf(EYE + air - dip - (1 + cos(bob * 2)) * .013 * bk + stepy + sin(tm * 1.55) * .0035, .24, fk); var p := get_global_transform_interpolated().origin + Vector3(0, h, 0)
	var gk := (1.0 if grip.kind == "choke" else .35) if grip else 0.0; var gt: float = grip.t if grip else 0.0
	var b := Basis.from_euler(Vector3(cam_pitch + cam_kick + gk * .05 * sin(gt * 9.3) + .5 * fk, cam_yaw + gk * .04 * sin(gt * 6.1), 0)); var s: float = Fx.shake * Fx.shake
	cam.global_transform = Transform3D(b * Basis(Vector3.BACK, cam_roll + lean + sin(bob) * .0035 * bk + gk * .07 * sin(gt * 4.7) + portal_k * 1.4 + 1.25 * fk + s * randf_range(-.03, .03)), p + b.x * sin(bob) * .019 * bk + (b.x * randf_range(-1, 1) + b.y * randf_range(-1, 1)) * s * .05)
	var fv := 60.0 if combat_t > 0 and not grip else 66.0 + 5 * run_k; cam.fov = clampf(lerpf(cam.fov, fv + (8 if demon > 0 else 0) + fov_k * 12 + portal_k * 62, 1 - exp(-rdt * 9)), 20, 140)
	hide_body = maxf(0, hide_body - rdt); model.visible = not framing and hide_body <= 0 and portal_k < .25 and fall_t < .5; _arms(rdt)

## Arma em primeira pessoa: pose de base, atraso do olhar, molas do coice e as mãos presas nela.
const B0 := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)) # o cano aponta para onde se olha
## posição e giro da arma vista da câmera (x direita, y cima, z para trás)
const HOLD := {
	pistol = { ready = [Vector3(.088, -.168, -.40), Vector3(.0, .012, .02)], calm = [Vector3(.112, -.198, -.37), Vector3(-.06, .10, .10)], run = [Vector3(.088, -.225, -.31), Vector3(.30, .78, .42)], tuck = [Vector3(.04, -.24, -.27), Vector3(.65, .55, .30)], cast = [Vector3(.200, -.190, -.34), Vector3(.42, -.16, -.26)], wall = [Vector3(.100, -.205, -.27), Vector3(.95, .10, .10)], lh = Vector3(.030, -.052, .018) },
	shotgun = { ready = [Vector3(.110, -.190, -.25), Vector3(.0, .020, .03)], calm = [Vector3(.128, -.225, -.23), Vector3(-.07, .14, .12)], run = [Vector3(.120, -.245, -.22), Vector3(.28, .85, .40)], tuck = [Vector3(.06, -.25, -.20), Vector3(.60, .55, .30)], cast = [Vector3(.215, -.215, -.24), Vector3(.45, -.14, -.24)], wall = [Vector3(.125, -.235, -.17), Vector3(.95, .12, .10)], lh = Vector3(.022, .010, .225) },
}
const MAGS := Vector3(0, .97, .237) # eixo do punho: por onde o pente entra
var _sway := Vector2.ZERO
var _last := Vector2.ZERO
var gp := Vector3(.1, -.35, -.3)   # posição e giro atuais da arma
var gr := Vector3(-.6, 0, 0)
var kp := Vector3.ZERO     # molas do coice
var kpv := Vector3.ZERO
var kr := Vector3.ZERO
var krv := Vector3.ZERO
var slide_k := 0.0         # ferrolho recuado
var hot := 0.0             # cano quente: solta fumaça
var hot_t := 0.0
var rl := -1               # etapa da recarga
var tm := 0.0
func jab(back: float, up: float, side := 0.0) -> void: kpv += Vector3(side * .2, up * .05, back); krv += Vector3(up, randf_range(-.4, .4) * up + side, randf_range(-.5, .5) * up)
func gun_xf() -> Transform3D: return model.gun.global_transform * Transform3D(Basis.from_scale(Vector3.ONE * .62), Vector3.ZERO)
func _key(u: float, a: float, b: float) -> float: return smoothstep(a, b, u)
func _arms(dt: float) -> void:
	dt = minf(dt, .034); tm += dt; var now := Vector2(cam_yaw, cam_pitch); var d := Vector2(angle_difference(_last.x, now.x), now.y - _last.y); _last = now; _sway = (_sway + d * .40).limit_length(.11).lerp(Vector2.ZERO, 1 - exp(-dt * 9))
	var o := cam.global_position; var q := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, o - cam.global_basis.z * 1.0, 1)); wall_k = lerpf(wall_k, clampf((1.0 - o.distance_to(q.position)) / .5, 0, 1) if q else 0.0, 1 - exp(-dt * 10))
	var H: Dictionary = HOLD[model.kind]; var busy_l := rites.busy() or model.reap > 0 or model.acts.has("cast") or model.acts.has("purify") or model.acts.has("photo") or model.acts.has("dome") or model.acts.has("absorb"); var rel := reload_t > 0
	var sp := minf(1.4, Vector2(velocity.x, velocity.z).length() / SPEED) if air < .1 else 0.0; var g: Array = H.ready if combat_t > 0 or rel else H.calm
	if busy_l: g = H.cast
	elif dodge_t > 0: g = H.tuck
	elif run_k > .5 and sp > .5 and not rel: g = H.run
	var P: Vector3 = g[0]; var R: Vector3 = g[1]; var w: float = wall_k * (0.0 if rel or busy_l else 1.0); P = P.lerp(H.wall[0], w); R = R.lerp(H.wall[1], w)
	# recarga: a mão esquerda faz o trabalho
	var lh: Vector3 = H.lh; var lb := _palm(Vector3(-.50, .18, .84), Vector3(.84, -.25, .5)) if model.kind == "pistol" else _palm(Vector3(-.62, .12, .78), Vector3(.35, -.90, .25)); var u: float = 1 - reload_t / (wdata().reload * (.5 if demon > 0 else 1.0)) if rel else 1.0
	if rel: var x := _reload_pose(u, P, R, lh); P = x[0]; R = x[1]; lh = x[2]
	elif rl >= 0: rl = -1; if model.mag: model.mag.position = Vector3.ZERO; model.mag.visible = true
	elif model.hinge: model.hinge.rotation.x = 0.0
	var k := 1 - exp(-dt * (20.0 if dodge_t > 0 else 15.0 if combat_t > 0 else 9.0)); gp = gp.lerp(P, k); gr = gr.lerp(R, k)
	# molas
	kpv += (-kp * 260.0 - kpv * 21.0) * dt; kp += kpv * dt; krv += (-kr * 210.0 - krv * 17.0) * dt; kr += krv * dt; slide_k = move_toward(slide_k, 1.0 if ammo == 0 and model.kind == "pistol" and u < .8 or rel and u < .78 and rl >= 10 else 0.0, dt * 15)
	if model.slide: model.slide.position.z = -.060 * slide_k
	# passo, respiração e inércia
	var bk := sp * (.55 + .95 * run_k); var lv := velocity.rotated(Vector3.UP, -yaw) / SPEED; var pos := gp + kp + Vector3(sin(bob) * .0115 * bk, -absf(cos(bob)) * .011 * bk + sin(tm * 1.55) * .0022, 0) + Vector3(-lv.x * .010, 0, lv.z * .008) * (1 - run_k) + Vector3(_sway.x * .22, -_sway.y * .20, 0)
	var rot := gr + kr + Vector3(-_sway.y * .75 + cos(bob * 2) * .008 * bk + sin(tm * 1.55 + .6) * .004, -_sway.x * .75 * -1.0 - lv.x * .020 + sin(bob) * .014 * bk, -_sway.x * .9 - lv.x * .045 - sin(bob) * .020 * bk)
	var ph := model.grip_k; model.rotation = Vector3(-_sway.y * .4, PI + _sway.x * .4, 0); model.position = VIEW.lerp(VIEW_GRIP, ph)
	var off := ph > .02 or model.acts.has("thrown"); model.hold_r = move_toward(model.hold_r, 0.0 if ph > .02 else 1.0, dt * 7); model.hold_l = move_toward(model.hold_l, 0.0 if off or busy_l else 1.0, dt * (9.0 if busy_l else 5.0))
	model.solve(dt, cam.global_transform * Transform3D(Basis.from_euler(rot) * B0, pos), lh, lb)
	_glow(dt)
	# fumaça do cano depois da rajada
	hot = maxf(0, hot - dt * .55); hot_t -= dt
	if hot > .35 and fire_t <= 0 and hot_t <= 0 and not Soulfx.low(): hot_t = .13; var s := Soulfx.face(mission, Soulfx.SMOKE, model.muzzle.global_position, Color(.30, .31, .34) * hot, Color(.10, .10, .11), .035, .75, 3.4, randf() * TAU); s.create_tween().tween_property(s, "global_position", s.global_position + Vector3(randf_range(-.04, .04), .24, 0), .75)
## Luz que nasce na palma da mão esquerda enquanto um poder é usado.
var palm: Array = []
var palm_c := Color.WHITE
var palm_k := 0.0
func glow_hand(c: Color, k := 1.0) -> void: palm_c = c; palm_k = maxf(palm_k, k)
func _glow(dt: float) -> void:
	palm_k = move_toward(palm_k, 0, dt * 3.2)
	if palm.is_empty(): var m := Soulfx.mat(11, Color.WHITE, Color.BLACK, .5, 0.0); var n := Soulfx.quad(cam, m); n.layers = 1 << 11; palm = [n, m, Mats.omni(Color.WHITE, 0, 2.6, Vector3.ZERO, n)]
	palm[0].visible = palm_k > .01; if palm_k <= .01: return
	var sk := model.body.skel; var b := sk.global_transform * sk.get_bone_global_pose(model.body.bones["hand.l"]); palm[0].global_transform = Transform3D(cam.global_basis.rotated(cam.global_basis.z, tm * 2.2), b * Vector3(-.05, -.10, .01)).scaled_local(Vector3.ONE * (.13 + .03 * sin(tm * 21)) * minf(1.3, .5 + palm_k * .6))
	palm[1].set_shader_parameter("c1", palm_c); palm[1].set_shader_parameter("prog", .55 + .12 * sin(tm * 17)); palm[1].set_shader_parameter("power", minf(1.2, palm_k)); palm[2].light_color = palm_c; palm[2].light_energy = 1.6 * palm_k
static func _palm(f: Vector3, back: Vector3) -> Basis: var y := -f.normalized(); var x := (back - y * back.dot(y)).normalized(); return Basis(x, y, x.cross(y))
func _reload_pose(u: float, P: Vector3, R: Vector3, lh: Vector3) -> Array:
	var k := _key(u, 0, .12) * (1 - _key(u, .84, 1.0))
	if rl < 0: rl = 0; if ammo == 0: rl = 10
	if model.kind == "pistol":
		P = P.lerp(Vector3(.070, -.135, -.345), k); R = R.lerp(Vector3(.42, .30, -.48), k); var away := Vector3(.09, -.40, -.16); var seat := Vector3(.006, -.135, -.045); var pull := away - seat
		if rl % 10 == 0 and u > .12: rl += 1; model.mag.visible = false; var x := gun_xf(); Fx.shell(x * Vector3(0, -.22, -.07), velocity * .6 - x.basis.orthonormalized() * MAGS * 1.5, 2, global_position.y, x.basis.orthonormalized() * Basis(Vector3.RIGHT, .24)); jab(-.12, -1.2); Sfx.play("shell", .35, .55)
		if rl % 10 == 1 and u > .34: rl += 1; model.mag.visible = true
		if rl % 10 == 2 and u > .58: rl += 1; model.mag.position = Vector3.ZERO; jab(.10, 3.0); Fx.kick(.05)
		if rl % 10 == 3 and u > .78: rl += 1; jab(-.35, -2.2)
		if u < .34: lh = lh.lerp(away, _key(u, .06, .28))
		elif u < .58: lh = seat + pull * (1 - _key(u, .34, .575)); model.mag.position = pull * (1 - _key(u, .34, .575)) / .62
		else: lh = seat.lerp(lh, _key(u, .64, .84))
	else:
		P = P.lerp(Vector3(.065, -.175, -.25), k); R = R.lerp(Vector3(.30, .26, -.30), k); var away := Vector3(.10, -.36, .02); var br := Vector3(.022, .085, .050); model.hinge.rotation.x = .62 * _key(u, .08, .19) * (1 - _key(u, .76, .81))
		if rl % 10 == 0 and u > .17: rl += 1; jab(.15, -3.0); var x := gun_xf(); for s in [-1, 1]: Fx.shell(x * Vector3(.04 * s, .14, .10), velocity * .6 + cam.global_basis.z * randf_range(.7, 1.0) + Vector3.UP * randf_range(1.5, 2.0) + cam.global_basis.x * .35 * s, 1, global_position.y, Basis(cam.global_basis.x, PI / 2))
		if rl % 10 == 1 and u > .58: rl += 1; jab(.12, 1.6)
		if rl % 10 == 2 and u > .79: rl += 1; jab(.25, 4.0); Fx.kick(.08)
		if u < .36: lh = lh.lerp(away, _key(u, .16, .34))
		elif u < .66: lh = away.lerp(br, _key(u, .36, .57))
		else: lh = br.lerp(lh, _key(u, .64, .78))
	return [P, R, lh]
