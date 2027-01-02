class_name Foe extends Node3D
## Base de toda entidade: vida, dano, enfraquecimento, captura e morte.

signal gone(foe: Foe, captured: bool)

const WEAK_AT := 0.28
const WEAK_TIME := 9.0

var id := ""
var hp := 100.0
var hp_max := 100.0
var radius := 0.6
var height := 2.0
var weak := false
var weak_t := 0.0
var cap := 0.0            # progresso da captura, 0..1
var capturing := false
var grab_t := 0.0         # sendo arrancado do corpo neste instante
var alive := true
var real := true          # ilusões não contam, não capturam
var can_capture := true
var big := false          # chefe: não é empurrado, preso nem fotografado
var solid := false        # preso pelas paredes?
var exposed := 0.0        # janela de contra-ataque: dano x1.5
var stun := 0.0
var push := Vector3.ZERO
var flash := 0.0
var mat: ShaderMaterial
var mission: Node
var player: Node3D
var speed_k := 1.0
var bounds := 0.0         # raio máximo a partir de `home`
var home := Vector3.ZERO
var state := "idle"
var st := 0.0
var spawn_t := 0.0
var tint := Color.WHITE
var bound_t := 0.0        # preso pelas correntes de luz
var hover := 0.0
var burn := 0.0
var burn_n := 0.0
var pure := false         # morreu purificado
var photo := false        # presa na fotografia
var rite := ""            # ritual do caçador no controle: purify | photo
var writhe := 0.0
var roam_t := 0.0         # assombração livre: some sozinha depois deste tempo
var rise := 0.0           # surge do chão
var tk := randf_range(5, 9) # espera até a próxima telecinese
var tk_kind := ""
var line: Tether
var voice_t := randf_range(2, 5)

func setup(m: Node, p: Node3D, pos: Vector3) -> void:
	mission = m; player = p; position = pos; home = pos; add_to_group("foes")
	hp_max *= Game.threat_hp(); hp = hp_max; spawn_t = 0.9; var b = get("body"); if b is SpectreModel and not b.aura_m: b.aura(tint, maxf(radius, .5) * 1.5, height, .85 if real else .4)

func center() -> Vector3: return global_position + Vector3(0, height * 0.55, 0)
func to_player() -> Vector3:
	var d := player.global_position - global_position; d.y = 0; return d
func dmg(v: float) -> float: return v * Game.threat_dmg()
func go(s: String) -> void: state = s; st = 0.0
## Anda com inércia: acelera, freia e troca de lado sem tranco.
var _gv := Vector3.ZERO
var _gf := 0
func glide(v: Vector3, dt: float, k := 5.0) -> void:
	var f := Engine.get_physics_frames(); if f - _gf > 2: _gv = Vector3.ZERO
	_gf = f; _gv = _gv.lerp(v, 1 - exp(-dt * k)); position += _gv * dt

func hit(amount: float, dir: Vector3, crit := false, knock := 0.0) -> void:
	if not alive or spawn_t > 0.3: return
	if exposed > 0: amount *= 1.5
	hp -= amount; flash = 1.0; push += Vector3(dir.x, 0, dir.z).normalized() * knock; if alive: _feel(dir, amount, crit, knock)
	Fx.number(center() + Vector3(0, height * 0.4, 0), str(int(round(amount))), Game.COL.gold if crit or exposed > 0 else Color.WHITE, 1.3 if crit else 0.9)
	Sfx.at("crit" if crit else "hit", global_position, 1.0)
	if state == "seize" and knock >= 1.5: _unline(); go("recover"); exposed = 1.3; tk = 6
	on_hit(amount, knock)
	if can_capture and real and not weak and hp <= hp_max * WEAK_AT and hp > -hp_max * 0.25:
		_weaken()
	elif hp <= 0.0: die(false)

func on_hit(_a: float, _k: float) -> void: pass

## Sente o golpe: o corpo dobra para trás, geme de dor e solta cinzas.
var pain_t := 0.0
func _feel(dir: Vector3, amount: float, crit: bool, knock: float) -> void:
	var k := clampf(.55 + amount / 60.0 + knock * .15, .6, 1.6); var b = get("body"); var d := dir.normalized()
	if b is SpectreModel: b.flinch(k, b.global_basis.x.normalized().dot(d), 1.0 if d == Vector3.ZERO else -b.global_basis.z.normalized().dot(d)); b.jolt = minf(1, .35 + k * .45)
	Fx.cinders(center() - d * radius * .5 + Vector3(randf_range(-.15, .15), randf_range(-.2, .35) * height * .4, 0), d, k, radius)
	if crit or knock >= .5: Sfx.at("sizzle", center(), .8, randf_range(.9, 1.15))
	var now := Time.get_ticks_msec() * .001
	if real and can_capture and now > pain_t: pain_t = now + randf_range(.9, 1.5); Sfx.at(voices().pick_random(), center(), 1.0, 1.35)

## No limite, a entidade para e pode ser capturada. O primeiro golpe nunca pula essa janela.
func _weaken() -> void:
	weak = true; weak_t = WEAK_TIME; hp = maxf(hp, hp_max * 0.12); go("weak"); Sfx.at("charge", global_position, 0.6, 0.7)
	Fx.ring(global_position, Game.COL.soul, 2.4, 0.6); if mission: mission.on_weak(self)

func capture_tick(dt: float, rate: float) -> bool:
	capturing = true; grab_t = .12; cap += dt * rate
	if cap >= 1.0: die(true); return true
	return false

func die(was_captured: bool) -> void:
	if not alive or player == null: return
	alive = false; remove_from_group("foes")
	if was_captured:
		Fx.ring(global_position, Game.COL.soul, 4.0, 0.7, 1.5); Fx.flash(center(), Game.COL.soul, 8, 10, 0.5); Fx.kick(.4)
	else:
		Sfx.at("ghost_die", global_position, 1.2); Fx.spark(center(), tint, 1.2, 0.6); Fx.flash(center(), tint, 6, 8, 0.4); Fx.burst(center(), Vector3.ZERO, tint.lerp(Color.WHITE, .3), height * .75, .30)
		if real and mission: Soulfx.shell(mission, center(), tint, height * .75, .55); Soulfx.smoke(mission, center() - Vector3.UP * .5, tint.lerp(Color(.5, .55, .65), .6) * .5, .9, 6, 1.3, .6)
	gone.emit(self, was_captured); _death_anim(was_captured)

## Golpe de luz: queima metade da alma; se ela já estava fraca, liberta de vez.
func purify(a: float) -> void:
	if not alive: return
	bound_t = 0
	if not real or weak or hp - a <= 0 and can_capture or hp <= a: pure = true; die(false)
	else: hit(a, Vector3.ZERO, true)
func bind(v: float) -> void:
	if can_capture or not real: bound_t = maxf(bound_t, v); if state in ["seize", "hold", "wind", "lunge", "scream", "cast"]: go("recover")
## Vai embora sem ser derrotada.
func leave() -> void:
	if not alive: return
	alive = false; remove_from_group("foes"); _unline(); Sfx.at(["laugh", "whisper", "cry"].pick_random(), global_position, 1.2); if mat: var t := create_tween(); t.tween_method(func(v): mat.set_shader_parameter("dissolve", v), 0.0, 1.0, .9); t.tween_callback(queue_free)
	else: queue_free()
func freeze(on: bool) -> void:
	if "body" in self: get("body").set_process(not on)
	if "anim" in self: get("anim").speed_scale = 0.0 if on else 1.0
## Debate-se dentro do pentagrama: braços chicoteiam, costas arqueiam, cabeça sacode.
func _writhe() -> void:
	if rite == "purify": _thrash(writhe)
func _thrash(k: float) -> void:
	var q := st * 13
	if "body" in self: get("body").set_pose({ chest = Vector3(-18 + 30 * sin(q * .61), 26 * sin(q * .47), 20 * sin(q * .73)) * k, head = Vector3(-24 + 26 * sin(q * .9), 34 * sin(q * 1.13), 22 * sin(q * .8)) * k, jaw = Vector3(22, 0, 0) * k, "arm.l" = Vector3(-96 + 46 * sin(q), 0, 34 + 30 * sin(q * .7)) * k, "arm.r" = Vector3(-96 - 46 * sin(q * 1.1 + 1), 0, -34 - 30 * cos(q * .8)) * k, "fore.l" = Vector3(-42 + 40 * sin(q * 1.4), 0, 0) * k, "fore.r" = Vector3(-42 - 40 * sin(q * 1.3), 0, 0) * k, "hand.l" = Vector3(-34, 0, 0) * k, tail = Vector3(24 * sin(q * .9), 0, 18 * sin(q * .6)) * k, skirt = Vector3(16 * sin(q * .9), 0, 12 * sin(q * .6)) * k, veil = Vector3(26 * sin(q * .7), 0, 0) * k }, 190); get("body").position.y = 0
	else: rotation.z = .12 * sin(q) * k
func _unline() -> void: if line: line.queue_free(); line = null

func _death_anim(c: bool) -> void:
	_unline(); if c and "body" in self: freeze(false)
	var t := create_tween().set_parallel()
	if photo: # achatada, encolhe e voa para dentro da câmera
		var cm := get_viewport().get_camera_3d(); if cm: t.tween_property(self, "global_position", cm.global_position - cm.global_basis.z * .6 - cm.global_basis.x * .22 - Vector3.UP * .25, .42).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
		t.tween_property(self, "scale", Vector3(.05, .05, .004), .42).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); t.chain().tween_callback(queue_free); return
	if pure: # carboniza, racha em brasa e se desfaz em cinzas
		rite = ""; Fx.ash(global_position, height, home.y, player.global_position.y); t.tween_property(self, "position:y", position.y + .12, 1.5); var bm = get("body")
		if mat:
			mat.set_shader_parameter("weak", 0.0); mat.set_shader_parameter("flash", 0.0); t.tween_method(func(v): mat.set_shader_parameter("add_col", Vector3(1, .72, .32) * .55 * (1 - v)), 0.0, 1.0, .5)
			if bm is SpectreModel: t.tween_method(func(v): bm.pyre(v, height * 1.02), .02, 1.0, 1.35).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE); Fx.ascend(bm, center())
			else: t.tween_method(func(v): mat.set_shader_parameter("dissolve", v), 0.0, 1.0, 1.45).set_delay(.25).set_ease(Tween.EASE_IN)
			for a in find_children("*", "BoneAttachment3D", true, false):
				for n in a.get_children():
					if n is Light3D: t.tween_property(n, "light_energy", 0.0, .6)
					elif n is Node3D: t.tween_property(n, "scale", Vector3.ONE * .01, .5).set_delay(.35).set_ease(Tween.EASE_IN)
		else: t.tween_property(self, "scale", Vector3(.7, .02, .7), 1.1).set_ease(Tween.EASE_IN)
		t.chain().tween_callback(queue_free); return
	if c:
		t.kill(); _thrash(1.3); player.reap.swallow(self); return
	elif mat: t.tween_method(func(v): mat.set_shader_parameter("dissolve", v), 0.0, 1.0, 0.7)
	t.chain().tween_callback(queue_free)

func _physics_process(dt: float) -> void:
	if not alive or player == null: return
	st += dt; flash = move_toward(flash, 0, dt * 7); exposed = maxf(0, exposed - dt); stun = maxf(0, stun - dt)
	if not capturing: cap = maxf(0, cap - dt * 0.35)
	capturing = false
	if mat:
		mat.set_shader_parameter("flash", flash * 0.7); mat.set_shader_parameter("weak", 1.0 if weak else 0.0)
	var bd = get("body"); if bd is SpectreModel and bd.gait: bd.gait.air = move_toward(bd.gait.air, 1.0 if rite != "" or hover > .05 or state == "leap" else 0.0, dt * 5); bd.gait.kick = 1.0 if rite != "" else .3; bd.gait.sink = move_toward(bd.gait.sink, .26 if weak and rite == "" else 0.0, dt * .7)
	if bd is SpectreModel: bd.heal(dt)
	if rite != "": _writhe(); return
	if spawn_t > 0:
		spawn_t -= dt
		if mat: mat.set_shader_parameter("dissolve", clampf(spawn_t / 0.9, 0, 1) * (.5 if rise > 1 else 1.0))
		if bd is SpectreModel and rite == "": # entra em cena curvado e se ergue num tranco
			if spawn_t > .34: demo("weak")
			elif spawn_t + dt > .34 and real: bd.jolt = 1.0; demo("scream" if id == "bride" else "raise" if self is Wraith else "wind"); bd.rockv.x = -3
		if rise > 0: position.y = home.y - 2.4 * smoothstep(0, 1, spawn_t / maxf(.9, rise))
		if spawn_t <= 0: rise = 0; if mat: mat.set_shader_parameter("dissolve", 0.0)
		return
	_ambient(dt); if not alive: return
	if push.length() > 0.05:
		var q := push * dt * 5.0; var o := global_position + Vector3.UP; push = push.lerp(Vector3.ZERO, minf(1, dt * 7))
		if player.clear_line(o, o + q + q.normalized() * radius): position += q # a parede segura o empurrão
	if weak:
		grab_t = maxf(0, grab_t - dt); burn = 0; if grab_t <= 0: weak_t -= dt
		if grab_t > 0: _reaped(dt)
		elif weak_t <= 0: _loose_body(1); weak = false; hp = hp_max * 0.45; cap = 0; can_capture = true; go("idle"); Fx.ring(global_position, Game.COL.evil, 2.5)
		else: _loose_body(dt * 7); weak_move(dt)
	elif bound_t > 0: weak_move(dt)
	elif stun <= 0 and not _telekinesis(dt): think(dt * 1.0)
	if bounds > 0:
		var d := position - home; d.y = 0
		if d.length() > bounds: position = home + d.normalized() * bounds + Vector3(0, position.y - home.y, 0)

## Alma sendo puxada: sai do chão, estica na direção da mão e se debate cada vez mais.
func _reaped(dt: float) -> void:
	var b = get("body"); face(to_player(), dt, 9); if not b is Node3D: return
	if b is SpectreModel: freeze(false); _thrash(.30 + .75 * cap)
	var j := sin(st * 47) * .035 * cap; b.position.y = lerpf(b.position.y, .10 + .55 * cap * cap + .05 * sin(st * 21) * cap, minf(1, dt * 8)); b.position.x = j; b.rotation.x = lerpf(b.rotation.x, .10 + .34 * cap, minf(1, dt * 6)); b.scale = Vector3(1 - .26 * cap + j, 1 + .20 * cap - j, 1 - .10 * cap)
	if mat: mat.set_shader_parameter("soul", cap); mat.set_shader_parameter("add_col", Vector3(.10, .42, .28) * cap * (.45 + .25 * sin(st * 29)))
func _loose_body(k: float) -> void:
	var b = get("body"); if not b is Node3D or b.scale == Vector3.ONE: return
	k = minf(1, k); b.scale = b.scale.lerp(Vector3.ONE, k); b.rotation.x = lerpf(b.rotation.x, 0, k); b.position.x = lerpf(b.position.x, 0, k); if b.scale.distance_to(Vector3.ONE) < .01: b.scale = Vector3.ONE; b.rotation.x = 0; b.position.x = 0
	if mat: mat.set_shader_parameter("soul", 0.0); mat.set_shader_parameter("add_col", Vector3.ZERO)

## Voz, queimadura, tempo de visita e altura das correntes.
func _ambient(dt: float) -> void:
	bound_t = maxf(0, bound_t - dt); voice_t -= dt; tk -= dt
	if (can_capture or not real) and (bound_t > 0 or hover > .01): hover = move_toward(hover, .85 if bound_t > 0 else 0.0, dt * 2.2); position.y = home.y + hover
	if voice_t <= 0 and real and can_capture: voice_t = randf_range(4.5, 9); Sfx.at(voices().pick_random(), center(), .9, .9 if id != "bride" else 1.0)
	if burn > 0:
		burn -= dt; burn_n -= dt
		if burn_n <= 0: burn_n = .5; Fx.spark(center() + Vector3(randf_range(-.3, .3), randf_range(-.6, .6), 0), Color(1, .5, .15), .7, 1.2); Fx.flash(center(), Color(1, .5, .2), 2.5, 5, .3); hit(6.0 + hp_max * .02, Vector3.ZERO)
	if roam_t > 0 and alive and not weak and bound_t <= 0 and state != "hold": roam_t -= dt; if roam_t <= 0: leave()

## Telecinese: estende a mão (aviso), agarra o caçador à distância e o mantém no ar, ou o arremessa.
func _telekinesis(dt: float) -> bool:
	if not real or not can_capture or mission == null or tks().is_empty(): return false
	var d := to_player(); var L := d.length()
	if state in ["idle", "stalk"] and tk <= 0 and L > 2.6 and L < 11 and player.grip.is_empty() and not player.locked and not player.rites.busy():
		if not player.clear_line(global_position + Vector3.UP * 1.7, player.global_position + Vector3.UP * 1.6): return false
		tk = randf_range(11, 17) / speed_k; tk_kind = tks().pick_random(); go("seize"); Sfx.at("charge", global_position, 1.3, .8); mission.on_seize(self, tk_kind); if line == null: line = Tether.new(); add_child(line)
	if state == "seize":
		face(d, dt, 9); tk_pose("seize"); var k := clampf(st / .95, 0, 1); var a := hand(); var b: Vector3 = player.global_position + Vector3.UP * 1.25
		line.link(a, a.lerp(b, k), tint.lerp(Color(1, .2, .3), k * .6), 3, .16 + .1 * k, .016 + .014 * k, false, dt)
		if st >= .95:
			if tk_kind == "push":
				_unline(); Sfx.play("push", 1); Fx.ring(global_position, tint, 7, .45, 1.8); for i in 4: Fx.sound_ring(global_position + Vector3.UP * 1.4, d.normalized(), i * .05)
				if L < 11.5: player.shove(d.normalized(), 19, dmg(10))
				go("recover"); exposed = .8
			elif L < 12 and player.clear_line(global_position + Vector3.UP * 1.7, player.global_position + Vector3.UP * 1.6) and player.seize(self, tk_kind): go("hold"); Sfx.play("push", .6, 1.4)
			else: _unline(); go("recover"); exposed = 1.4
		return true
	if state == "hold":
		face(d, dt, 9); tk_pose("hold"); var neck: Vector3 = player.throat()
		if line: line.link(hand(), neck, tint, 6, .20, .020, false, dt)
		if player.grip.is_empty() or player.grip.by != self: _unline(); go("recover"); exposed = 1.0
		return true
	if line: _unline()
	return false
func tks() -> Array: return ["push", "lift", "choke"] if id == "observer" else ["push", "lift", "lift", "choke"]
func voices() -> Array: return ["growl", "breath", "whisper"] if id == "observer" else ["cry", "whisper", "laugh"]
static func create(k: String) -> Foe: return Observer.new() if k == "observer" else Bride.new() if k == "bride" else Wraith.make(k)
func hand() -> Vector3: return center() + global_basis.z * .7 + Vector3.UP * .25
func tk_pose(_s: String) -> void: pass

func demo(_s: String) -> void: pass
func weak_move(_dt: float) -> void: pass
func think(_dt: float) -> void: pass

func face(dir: Vector3, dt: float, rate := 8.0) -> void:
	if dir.length() > 0.05: rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), minf(1, dt * rate))

## Golpe corpo a corpo: acerta se o jogador estiver no alcance e no ângulo.
func strike(reach: float, ang: float, amount: float) -> bool:
	var d := to_player()
	if d.length() <= reach and (ang >= PI or absf(wrapf(atan2(d.x, d.z) - rotation.y, -PI, PI)) <= ang):
		if player.hurt(dmg(amount), d.normalized()):
			if d.length() < 4: Fx.claw(tint)
			return true
	return false
