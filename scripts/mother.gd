class_name Mother extends Foe
## Chefe da Cripta: a Mãe de todos os mortos. Três fases; depois do pranto ela se curva e fica exposta.

signal phase_changed(n: int)
const REACH := { chest = Vector3(10, 0, 0), head = Vector3(6, 0, 10), jaw = Vector3(10, 0, 0), "arm.l" = Vector3(-78, 0, 20), "fore.l" = Vector3(-16, 0, 0), "hand.l" = Vector3(-26, 0, 0) }
const IDLE := { chest = Vector3(3, 0, 0), head = Vector3(8, 0, 7), "arm.l" = Vector3(-22, 0, 26), "fore.l" = Vector3(-34, 0, 0), "hand.l" = Vector3(-10, 0, 0) }
const OPEN := { chest = Vector3(-14, 0, 0), head = Vector3(-20, 0, 0), jaw = Vector3(22, 0, 0), "arm.l" = Vector3(-50, 0, 74), "fore.l" = Vector3(-20, 0, 0), "hand.l" = Vector3(-20, 0, 0), "arm2.l" = Vector3(-20, 0, 50), "fore2.l" = Vector3(30, 0, 0) }
const SWEEP := { chest = Vector3(26, -30, 0), head = Vector3(-16, 18, 0), "arm.l" = Vector3(-70, 0, 20), "arm.r" = Vector3(-88, 0, 40), "fore.l" = Vector3(-10, 0, 0), "fore.r" = Vector3(-6, 0, 0), "arm2.l" = Vector3(-40, 0, 20), jaw = Vector3(18, 0, 0) }
const WEEP := { chest = Vector3(38, 0, 0), head = Vector3(30, 0, 6), "arm.l" = Vector3(-62, 0, -12), "fore.l" = Vector3(-92, 0, 0) }
const RAISE := { chest = Vector3(-12, 0, 0), head = Vector3(-14, 0, 0), jaw = Vector3(12, 0, 0), "arm.l" = Vector3(-150, 0, 26), "fore.l" = Vector3(-16, 0, 0), "hand.l" = Vector3(-26, 0, 0) }

var body: SpectreModel
var phase := 1
var last := ""
var did := false
var n := 0
var cool := 1.6
var side := 1.0
var yaw := 0.0
var halo: OmniLight3D

static func model() -> SpectreModel: return SpectreModel.make("mae", { rim_col = Game.ENTITIES.mae.color, rim = .5, gain = .95, fade_h = .9 })
func _init() -> void: id = "mae"; hp_max = Game.ENTITIES.mae.hp; radius = 1.05; height = 3.6; can_capture = false; big = true; tint = Game.ENTITIES.mae.color
func _ready() -> void: body = model(); add_child(body); mat = body.mat; body.set_pose(RAISE, 30); halo = Mats.omni(Catacomb.FIRE, 2.0, 9, Vector3(0, 3.6, 1.5), self)
func voices() -> Array: return ["cry", "whisper", "growl"]

func on_hit(_a: float, _k: float) -> void:
	push = Vector3.ZERO; var p := 3 if hp < hp_max * .34 else 2 if hp < hp_max * .67 else 1
	if p > phase and alive and not weak: phase = p; go("rage"); did = false; exposed = 0; body.set_pose(OPEN, 90); Sfx.play("scream", 1.2, .6); Sfx.play("roar", .8, .8); Fx.kick(.9); Fx.ring(global_position, tint, 11, .9, 2.4); Soulfx.shell(mission, center(), tint, 4.5, .8); phase_changed.emit(p)

## Não morre com tiro: cai de joelhos e espera alguém levar a alma dela.
func die(c: bool) -> void:
	if c or pure: super.die(c); return
	if weak: hp = 1; return
	hp = 1; weak = true; weak_t = 9e9; can_capture = true; go("weak"); body.set_pose(WEEP, 40); exposed = 0; stun = 0; Sfx.play("cry", 1.2, .6); Fx.stop(.2); Fx.kick(.8); Soulfx.crack(mission, global_position, tint, 5, 6); Soulfx.shell(mission, center(), Color(1, .9, .7), 4, .9); mission.mother_falls()
func purify(a: float) -> void:
	if weak: pure = true; die(false)
	else: hit(a, Vector3.ZERO, true)
func weak_move(_dt: float) -> void: pass

func _pick() -> void:
	var o := ["maos", "pranto", "lagrimas", "veu"]; if to_player().length() < 5: o.append("veu")
	if phase >= 2: o.append("coro")
	o.erase(last); last = o.pick_random(); did = false; n = 0; yaw = atan2(to_player().x, to_player().z); go(last)
	match last:
		"maos": body.set_pose(RAISE, 70); Sfx.at("roar", global_position, .6, 1.3)
		"pranto": body.set_pose(OPEN, 60); Sfx.at("charge", global_position, 1.2, .6); Fx.warn(global_position, 3.4, 1.05)
		"lagrimas": body.set_pose(REACH, 80); Sfx.at("charge", global_position, 1, .9)
		"veu": _vanish()
		"coro": body.set_pose(RAISE, 50); Sfx.at("whisper", global_position, 1.4, .6)

func _vanish() -> void:
	body.set_pose(SWEEP, 60); Sfx.at("teleport", global_position, 1, .6); Fx.afterimage(body, tint, .6); Soulfx.smoke(mission, center(), Color(.10, .07, .08), 1.5, 6, 1.0)
func _fade(v: float) -> void: mat.set_shader_parameter("dissolve", v)

func think(dt: float) -> void:
	dt *= speed_k; cool -= dt; var d := to_player(); var L := d.length(); var f := d.normalized(); halo.light_energy = (1.0 if phase == 3 else 2.0) * (1 + .15 * sin(st * 13))
	match state:
		"idle":
			face(d, dt, 4); body.set_pose(IDLE if L > 5 else REACH, 30); var s := Vector3(f.z, 0, -f.x) * side; glide((f * clampf(L - 4.6, -1, 1) + s * .6) * (1.9 + .5 * phase), dt, 3)
			if cool <= 0: side = -side; _pick()
		"rage":
			if not did and st > .7:
				did = true; for i in phase: var a := TAU * i / phase + randf(); mission.spawn_minion(global_position + Vector3(cos(a), 0, sin(a)) * 4)
				if phase == 3: mission.crypt_root.dark()
			if st > 1.7: cool = .8; go("idle")
		"maos": # braços brotam onde o caçador pisa
			face(d, dt, 3)
			if n < 3 + phase and st > .35 + .45 * n: n += 1; var at: Vector3 = mission._in_arena(player.global_position + player.velocity * .4); Fx.warn(at, 1.9, .8, tint); mission.later(.8, func(): _grab(at))
			if st > .35 + .45 * (3 + phase) + .8: rest(.5)
		"pranto": # três ondas de lamento, depois se curva e chora
			if n < 1 + phase and st > 1.05 + .55 * n: n += 1; Sfx.at("scream", global_position, 1.2, .65 + .08 * n); Fx.kick(.5); mission.shockwave(global_position, 12, dmg(16), 8.5); Soulfx.shell(mission, center(), tint, 3.4, .5); if L < 3.4 and n == 1: player.hurt(dmg(22), f)
			if n >= 1 + phase and st > 1.5 + .55 * n: body.set_pose(WEEP, 40); exposed = 2.8; Sfx.at("cry", center(), 1.2, .8); rest(2.8)
		"lagrimas":
			face(d, dt, 6)
			if n < 2 + phase and st > .6 + .38 * n:
				n += 1; Sfx.at("sizzle", center(), 1, .8); var k := 2 + phase
				for i in k: mission.orb(global_position + Vector3.UP * 2.6 + f * .6, (player.global_position + Vector3.UP - global_position - Vector3.UP * 2.6).normalized().rotated(Vector3.UP, (i - (k - 1) / 2.0) * .24), dmg(11), tint, 7.5, n % 2 == 0)
			if st > 1.1 + .38 * (2 + phase): rest(.5)
		"veu": # some na névoa e reaparece às costas
			if st < .5: _fade(st / .5)
			elif not did:
				did = true; var b: Vector3 = player.cam.global_basis.z; b.y = 0; global_position = mission._in_arena(player.global_position + b.normalized() * 3.0); reset_physics_interpolation(); d = to_player(); yaw = atan2(d.x, d.z); rotation.y = yaw; body.set_pose(RAISE, 120); Fx.warn(global_position, 4.2, .75, Game.COL.evil, 1.1, yaw + PI); Sfx.at("scream", global_position, 1, .9); mission.threat_behind(self)
			elif st < .8: _fade(1 - (st - .5) / .3)
			else: _fade(0)
			if did and n == 0 and st > 1.3:
				n = 1; body.set_pose(SWEEP, 200); var a := Soulfx.arc(mission, tint, 4.0, 1.1, 1.25); a.global_position = global_position + Vector3.UP * 1.3; a.rotation.y = yaw + PI; var m2: ShaderMaterial = a.material_override; var w := a.create_tween(); w.tween_method(func(v): m2.set_shader_parameter("prog", v), 0.0, 1.0, .35); w.tween_callback(a.queue_free); strike(4.2, 1.1, 24); Sfx.at("slash", global_position, 1.3, .6); Fx.kick(.35)
			if st > 2.0:
				if phase >= 2 and n == 1 and randf() < .45: go("veu"); did = false; n = 0; _vanish()
				else: exposed = 1.2; rest(1.0)
		"coro": # as mãos fecham um círculo, com uma saída
			face(d, dt, 2)
			if not did and st > .5:
				did = true; var c := player.global_position; var gap := randf() * TAU
				for i in 11: var a := gap + TAU * i / 13.0 + .5; var at: Vector3 = mission._in_arena(c + Vector3(cos(a), 0, sin(a)) * 3.3); Fx.warn(at, 1.0, .9, tint); mission.later(.9 + i * .03, func(): _grab(at, 1.0, 12))
				mission.later(1.0, func(): if alive and not weak: Fx.warn(c, 2.4, 1.0, Game.COL.evil)); mission.later(2.0, func(): _grab(c, 2.4, 22))
			if st > 3.0: rest(.9)
		"rest": if st > cool: cool = .7 / phase; go("idle")
func rest(t: float) -> void: go("rest"); cool = t
func _grab(at: Vector3, r := 1.9, v := 18) -> void:
	if not alive or weak: return
	Catacomb.arms(mission, at, r * .8, int(4 + r * 3), 1.9, 1.3); Soulfx.crack(mission, at, tint, r * 1.5, 1.6); Fx.ring(at, tint, r * 1.4, .4, 1.3); Fx.spark(at + Vector3.UP * .2, Color(.4, .35, .28), 1, 1.2); Sfx.at("slam", at, .8, 1.3); if player.global_position.distance_to(at) < r: player.hurt(dmg(v), Vector3.ZERO); player.velocity *= .2
