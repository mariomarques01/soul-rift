class_name Rites extends Node
## Poderes do caçador contra fantasmas: exorcismo, câmera espiritual e círculo sagrado.

const GOLD := Color("ffe08a")
const DOME_R := 3.7
const DOME_T := 5.5
const BLOOD := Color("ff2a1c")
const SIG_R := 2.1
const T_OK := 3.5          # duração do ritual até virar cinzas
const T_FAIL := 2.5        # até o pentagrama se quebrar
const RESIST := { cirurgiao = "A luz dele é mais forte", sineiro = "Preso à própria corda", mae = "Mãe de todos os mortos", bride = "Pacto de sangue", gravedigger = "Alma enterrada", sem_rosto = "Sem rosto, sem nome", carcereiro = "Preso ao inferno", imitador = "Alma falsa", devorador = "O vórtice engole a luz" } # a luz sozinha não basta
var p: Player
var kind := ""            # purify | miss | photo | snap | trap
var t := 0.0
var foe: Foe
var line := Tether.new()
var dome_t := 0.0
var dome: MeshInstance3D
var dome_m: ShaderMaterial
var dome_hit := 0.0
var tickfx := 0.0
var center := Vector3.ZERO # centro do pentagrama
var from := Vector3.ZERO
var spin := 0.0
var red := 0.0
var broke := false
var sig: MeshInstance3D
var sig_m: ShaderMaterial
var halo: MeshInstance3D
var halo_m: ShaderMaterial
var ray: Array = []        # feixes do alto
var dust: CPUParticles3D
var shot_tex: Texture2D

func _ready() -> void: add_child(line)

func near_ghost(r := 17.0) -> Foe:
	var b: Foe = null; var bd := r
	for f: Foe in get_tree().get_nodes_in_group("foes"): var d := f.global_position.distance_to(p.global_position); if d < bd: bd = d; b = f
	return b
func sheltered() -> bool: return dome_t > 0 and is_instance_valid(dome) and dome.global_position.distance_to(p.global_position) < DOME_R
func busy() -> bool: return kind != ""
func ready_for(b: String) -> bool:
	return p.cds[b] <= 0 and p.energy >= Game.POWERS[b].cost

func tick(dt: float) -> void:
	_dome(dt)
	if kind == "": return
	t += dt
	if kind == "purify": _bind(dt)
	elif kind == "miss":
		if t > .5: kind = ""; line.clear()
	elif kind == "photo":
		if t >= .8: _snap()
	elif kind == "trap": _trap(dt)

func _pay(b: String) -> void:
	var c: Dictionary = Game.POWERS[b]; p.energy -= c.cost; p.cds[b] = c.cd; p.add_corruption(c.corr); p.combat_t = 1.5; p.mission.power_used(b)

# ---- Exorcismo: pentagrama no chão, o fantasma é sugado para o centro, se debate e vira cinzas.
func resists(f: Foe) -> bool: return f.real and not f.weak and RESIST.has(f.id)
## Há por perto um fantasma que a luz não purifica? Então o FLASH aparece nos botões.
func needs_photo() -> bool:
	for f: Foe in get_tree().get_nodes_in_group("foes"): if RESIST.has(f.id) and not f.weak and Game.known.get(f.id, false) and f.global_position.distance_to(p.global_position) < 17: return true
	return false
## Fantasma no centro da mira: a linha do olhar tem de tocar o corpo.
func focus() -> Foe:
	var o := p.cam.global_position; var e := o - p.cam.global_basis.z * 15; var b: Foe = null; var bl := 99.0
	for f: Foe in get_tree().get_nodes_in_group("foes"):
		if f.spawn_t > .3 or f.rite != "": continue
		var q := Geometry3D.get_closest_points_between_segments(o, e, f.global_position + Vector3.UP * .2, f.global_position + Vector3.UP * f.height); var L := o.distance_to(q[0])
		if L < bl and q[0].distance_to(q[1]) < f.radius + .1 + .02 * L and p.clear_line(o, f.center()): bl = L; b = f
	return b
func _say(n: String, la: String, pt: String) -> void: Sfx.play(n, 1, 1, .015); p.mission.hud.say(la, pt)

func purify() -> void:
	if busy(): return
	var f: Foe = p.grip.by if p.grip else focus()
	if not ready_for("purify"): Sfx.play("deny", .5); return
	if f == null: _miss(); return
	_pay("purify"); p.cds.purify /= Game.power_mult("purify"); foe = f; kind = "purify"; t = 0; tickfx = 0; red = 0; broke = resists(f); p.release(true); p.iframe = maxf(p.iframe, .7); p.model.shot("purify", 1.7 / (T_FAIL + .3 if broke else T_OK + .5)); Sfx.play("purify", .8, 1, 0); Sfx.at("chain", f.center(), 1.2)
	var i := randi() % 2; _say("exorcism_%d" % (i + 1), ["Exorcizo te, immunde spiritus!", "Redi ad abyssum, in nomine lucis!"][i], ["Eu te exorcizo, espírito imundo!", "Volta ao abismo, em nome da luz!"][i])
	# o pentagrama se abre entre os dois, sem atravessar parede
	var g := p.global_position; from = f.global_position; var d := Vector3(from.x - g.x, 0, from.z - g.z); var L := d.length(); d = d.normalized(); center = Vector3(from.x, g.y, from.z)
	if not f.big and (L > 3.5 or p.clear_line(g + Vector3.UP, g + d * 4.4 + Vector3.UP)): center = g + d * clampf(L, 3.5, 4.6)
	sig_m = Mats.shader("ring", { mode = 7, color = GOLD, power = 1.7, prog = 0.0 }); sig = Mats.mesh(Mats.plane(), sig_m, Vector3.ZERO, p.mission); sig.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; sig.global_position = center + Vector3.UP * .07; sig.scale = Vector3(SIG_R, 1, SIG_R); sig.reset_physics_interpolation()
	halo_m = Mats.shader("ring", { mode = 5, color = GOLD, power = 0.0, prog = 1.1 }); halo = Mats.mesh(Mats.plane(), halo_m, Vector3.ZERO, p.mission); halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; halo.global_position = center; halo.scale = Vector3(1.25, 1, 1.25)
	ray = Fx.rays(center, GOLD, 1.9, 5.2, p.mission); dust = Soulfx.motes(p.mission, center, GOLD, 46, Vector2(.035, .035), { one_shot = false, explosiveness = 0.0, lifetime = 1.6, emission_shape = CPUParticles3D.EMISSION_SHAPE_RING, emission_ring_axis = Vector3.UP, emission_ring_radius = SIG_R * .95, emission_ring_inner_radius = .3, emission_ring_height = .1, spread = 8.0, initial_velocity_min = .7, initial_velocity_max = 2.2, gravity = Vector3(0, .6, 0), tangential_accel_min = .8, tangential_accel_max = 1.8 })
	f.rite = "purify"; f.writhe = .15; f.spawn_t = 0; f._unline(); Fx.flash(p.model.core.global_position, GOLD, 5, 7, .5); Fx.flash(center + Vector3.UP * .4, GOLD, 7, 9, .7)
## Sem fantasma na mira, as correntes se perdem no ar.
func _miss() -> void:
	p.energy -= 6; p.cds.purify = 1.3; kind = "miss"; t = 0; p.model.shot("purify", 2.6); p.combat_t = 1.5; Sfx.play("chain", .7, 1.3); Sfx.play("deny", .5); p.mission.hud.toasts.clear(); p.mission.hud.toast("A purificação falhou: centralize a mira no fantasma.", Color(1, .72, .5), 2.4)
	center = p.cam.global_position - p.cam.global_basis.z * 5.5
func _star(i: int) -> Vector3: var a := spin + TAU * i / 5; return center + Vector3(cos(a) * .72 * SIG_R, .1, sin(a) * .72 * SIG_R)
func _bind(dt: float) -> void:
	if not is_instance_valid(foe) or not foe.alive or p.dead: _clear(.3); return
	p.iframe = maxf(p.iframe, .25); var boss := foe.big; var c := foe.center(); tickfx -= dt; spin += dt * (.5 + 2.2 * smoothstep(1.2, 3.2, t))
	red = move_toward(red, 1.0 if broke and t > 1.55 else 0.0, dt * 2.2); var col := GOLD.lerp(BLOOD, red)
	sig_m.set_shader_parameter("prog", minf(1.05, t / .6)); sig_m.set_shader_parameter("half_ang", spin); sig_m.set_shader_parameter("color", col); sig_m.set_shader_parameter("power", 1.5 + 1.0 * smoothstep(1.4, 3.3, t) + .25 * sin(t * 19) - red * (.9 if fmod(t, .13) < .05 else 0.0))
	p.glow_hand(col, .8 + .2 * sin(t * 23)); if ray: ray[1].set_shader_parameter("prog", smoothstep(.35, 1.3, t)); ray[1].set_shader_parameter("c1", col); ray[1].set_shader_parameter("power", (.55 + .45 * smoothstep(1.2, 3.3, t)) * (1.0 - .8 * red) * smoothstep(.3, .6, t)); ray[0].global_position.x = foe.global_position.x; ray[0].global_position.z = foe.global_position.z
	if not boss:
		var k := smoothstep(.5, 1.5, t); var q := from.lerp(Vector3(center.x, from.y, center.z), k * k); foe.global_position = Vector3(q.x, foe.home.y + .38 * smoothstep(.7, 1.7, t) + .06 * sin(t * 23) * k, q.z); foe.writhe = lerpf(.15, 1.0, smoothstep(.6, 1.5, t))
		var h := fmod(t * .75, 1.0); halo.global_position = Vector3(foe.global_position.x, foe.global_position.y + .2 + foe.height * .9 * h, foe.global_position.z); halo_m.set_shader_parameter("power", 1.1 * sin(PI * h) * smoothstep(1.2, 1.7, t)); halo_m.set_shader_parameter("color", col)
	foe.face(foe.to_player(), dt, 5); p.hold_view(c - Vector3.UP * .45, dt, 3.0)
	if foe.mat: foe.mat.set_shader_parameter("add_col", Vector3(col.r, col.g, col.b) * (.05 + .16 * smoothstep(1.5, 3.4, t) * (1 + .5 * sin(t * 31))))
	if tickfx <= 0:
		tickfx = .1; Fx.spark(_star(randi() % 5), col, .35, 1.0); Fx.flash(c, col, 2.5 + t * 1.6, 7, .15); if t > 1.4: Fx.kick(.10 + .07 * t); Fx.spark(c + Vector3(randf_range(-.4, .4), randf_range(-.9, .9), randf_range(-.4, .4)), col, .5, .7)
		if t < 1.5 and not boss and "body" in foe and fmod(t, .2) < .1: Fx.afterimage(foe.get("body"), col, .5)
	if t - dt < 1.35 and t >= 1.35: Sfx.at("scream" if foe.id in ["bride", "crianca", "bruxa", "sem_rosto"] else "roar", c, 1.1, .9)
	if broke and t >= T_FAIL: _break()
	elif not broke and t >= T_OK: _ashes()
func _ashes() -> void:
	var f := foe; var c := f.center(); Fx.ring(center, GOLD, 5.5, .8, 1.8); Fx.burst(c, Vector3.ZERO, Color(1, .86, .5), f.height * 1.15, .42); Soulfx.shell(p.mission, c, GOLD, 2.6, .7); Soulfx.crack(p.mission, center, GOLD, 2.2, 2.6); Fx.flash(c, GOLD, 13, 14, .7); Fx.kick(.6); Fx.stop(.09); Sfx.play("burst", .5, 1.3); Sfx.at("ash", c, 1.5)
	f.pure = true; f.die(false); _clear(1.5)
## O pacto da entidade é mais forte que a luz: o pentagrama racha e devolve a força.
func _break() -> void:
	var f := foe; var c := f.center(); var first: bool = not Game.known.get(f.id, false); Game.known[f.id] = true; Game.save_game()
	for i in 5: Fx.beam(_star(i), _star(i) + Vector3(randf_range(-1.5, 1.5), randf_range(1, 2.6), randf_range(-1.5, 1.5)), BLOOD, .07, .5); Fx.spark(_star(i), BLOOD, 1.1, .6)
	Soulfx.crack(p.mission, center, BLOOD, 3.4, 3.0); Soulfx.shell(p.mission, c, BLOOD, 3.6, .5); Soulfx.smoke(p.mission, center, Color(.38, .05, .04), 1.2, 7, 1.2, .55); Fx.ring(center, BLOOD, 8, .6, 2.2); Fx.ring(center, Color(1, .5, .35), 4, .4, 1.6); Fx.flash(c, BLOOD, 15, 15, .7); Fx.kick(1); Fx.stop(.1); Fx.debris(f, 1.0); Sfx.cut("exorcism_1"); Sfx.cut("exorcism_2"); Sfx.play("glass", 1); Sfx.play("push", 1); Sfx.at("laugh" if f.id in ["bride", "imitador", "sem_rosto"] else "roar", c, 1.3, .8)
	f.rite = ""; f.global_position.y = f.home.y; f.go("recover"); f.stun = 1.0; f.tk = maxf(f.tk, 6); if f.mat: f.mat.set_shader_parameter("add_col", Vector3.ZERO)
	var d := p.global_position - f.global_position; d.y = 0; p.knock = d.normalized() * 9; p.cam_kick = .2; p.dip = .4; p.hurt_fx = .6; p.iframe = .8; p.model.shot("thrown"); p.mission.hud.glitch = .5; p.mission.hud.sub[2] = 0.0
	p.cds.purify = 4; p.cds.photo = 0; p.energy = maxf(p.energy, Game.POWERS.photo.cost); p.mission.hud.title("A PURIFICAÇÃO FALHOU", "%s: %s. Prenda com o FLASH." % [Game.ENTITIES[f.id].name, RESIST[f.id]] if first else RESIST[f.id] + ". Use o FLASH."); _clear(.25)
func _clear(dur: float) -> void:
	kind = ""; line.clear(); if is_instance_valid(foe) and foe.alive and foe.rite == "purify": foe.rite = ""; foe.global_position.y = foe.home.y
	foe = null; if is_instance_valid(dust): dust.emitting = false; dust.create_tween().tween_callback(dust.queue_free).set_delay(2)
	dust = null; if ray: var rn: MeshInstance3D = ray[0]; var rm: ShaderMaterial = ray[1]; var rw := rn.create_tween(); rw.tween_method(func(v): rm.set_shader_parameter("power", v), float(rm.get_shader_parameter("power")) * (1.5 if dur > 1 else 1.0), 0.0, maxf(dur, .2)).set_ease(Tween.EASE_IN); rw.tween_callback(rn.queue_free); ray = []
	for x in [[sig, sig_m], [halo, halo_m]]:
		if not is_instance_valid(x[0]): continue
		var n: MeshInstance3D = x[0]; var m: ShaderMaterial = x[1]; var w := n.create_tween(); w.tween_method(func(v): m.set_shader_parameter("power", v), float(m.get_shader_parameter("power")), 0.0, dur if n == sig else .2); w.tween_callback(n.queue_free)
	sig = null; halo = null
func _process(dt: float) -> void:
	if kind == "miss":
		var a := p.model.core.global_position; var u := clampf(t / .2, 0, 1); line.link(a, a.lerp(center, u), GOLD.lerp(Color(.5, .12, .05), t / .5), 3, .14 + t * .5, .012, true, dt); return
	if kind != "purify" or not is_instance_valid(foe) or not foe.alive: return
	var col := GOLD.lerp(BLOOD, red); var c := foe.center(); line.link(p.model.core.global_position, c, col, 3, .2 * minf(1, t * 3), .020, true, dt)
	if t > .45: for i in 5: line.link(_star(i), _star(i).lerp(c + Vector3.UP * (.35 * (i % 3 - 1)), smoothstep(.45 + i * .07, .8 + i * .07, t)), col, 2, .07, .022, true, 0, true)

# ---- Câmera Espiritual: o clarão congela; quem tem pacto fica preso na fotografia.
func photo() -> void:
	if busy(): return
	if not ready_for("photo"): Sfx.play("deny", .5); return
	_pay("photo"); p.cds.photo /= Game.power_mult("photo"); p.release(true); p.iframe = maxf(p.iframe, 1.1); kind = "photo"; t = 0; foe = null; p.model.shot("photo"); Sfx.play("flash_charge", .6, 1, 0); p.raise_camera()
func _framed() -> Array:
	var o := p.cam.global_position; var fw := -p.cam.global_basis.z; var a := []
	for f: Foe in get_tree().get_nodes_in_group("foes"): var d := f.center() - o; if f.spawn_t <= .3 and d.length() < 13 and fw.angle_to(d) < .42 and p.clear_line(o, f.center()): a.append(f)
	a.sort_custom(func(x, y): return fw.angle_to(x.center() - o) < fw.angle_to(y.center() - o)); return a
func _snap() -> void:
	kind = "snap"; var h: Hud = p.mission.hud; var a := _framed(); var tex: Texture2D = null
	if a and DisplayServer.get_name() != "headless": # a foto é a própria cena, sem os botões
		h.visible = false; p.show_camera(false); await get_tree().process_frame; await get_tree().process_frame
		if not is_inside_tree(): return
		h.visible = true; p.show_camera(true); tex = _crop(a[0])
	h.white = 1.0; Sfx.play("flash_pop", 1, 1, .02); var o := p.cam.global_position - p.cam.global_basis.z * .8; Fx.flash(o, Color(.9, .95, 1), 18, 18, .5); Fx.kick(.5); p.cam_kick = .05; p.mission.cut_orbs(o - p.cam.global_basis.z * 4, 5)
	var got: Foe = null
	for f: Foe in a:
		if not is_instance_valid(f) or not f.alive: continue
		if not f.real: f.die(false); Fx.number(f.center(), "FALSA", Color.WHITE) # a câmera revela as cópias
		elif f.big: f.stun = 2.6; f.exposed = 3.6; f.hit(170 * Game.power_mult("photo"), Vector3.ZERO, true); Fx.number(f.center() + Vector3.UP, "CEGO", Color.WHITE, 1.4)
		elif got == null and (RESIST.has(f.id) or f.weak): got = f; f.rite = "photo"; f._unline(); f.freeze(true); if f.mat: f.mat.set_shader_parameter("add_col", Vector3(.75, .85, 1))
		else: f.stun = maxf(f.stun, 3.2); f.exposed = 3.2; f.hit(12, Vector3.ZERO); f.go("recover"); Fx.number(f.center() + Vector3.UP * .6, "PARALISADO", Color(.8, .92, 1))
	if got: kind = "trap"; t = 0; foe = got; shot_tex = tex; _say("imago", "Imago te tenet!", "A imagem te prende!"); return
	kind = ""
	if a.is_empty(): p.cds.photo = minf(p.cds.photo, 3.5); h.toasts.clear(); h.toast("Ninguém na foto: enquadre o fantasma antes do clarão.", Color(.8, .9, 1), 2.4)
func _crop(f: Foe) -> Texture2D:
	var im := get_viewport().get_texture().get_image(); if im == null or im.is_empty() or not is_instance_valid(f): return null
	var k := im.get_width() / get_viewport().get_visible_rect().size.x; var u := p.cam.unproject_position(f.global_position + Vector3.UP * f.height * 1.05) * k; var v := p.cam.unproject_position(f.global_position) * k; var hh := maxf(90, absf(v.y - u.y) * 1.1); var ww := hh * .86
	var r := Rect2i(int(u.x - ww / 2), int(minf(u.y, v.y)), int(ww), int(hh)).intersection(Rect2i(Vector2i.ZERO, im.get_size())); if r.size.x < 20 or r.size.y < 20: return null
	im = im.get_region(r); im.resize(206, 240, Image.INTERPOLATE_BILINEAR); im.convert(Image.FORMAT_RGB8); im.adjust_bcs(1.35, 1.25, .12); return ImageTexture.create_from_image(im)
func _trap(dt: float) -> void:
	if not is_instance_valid(foe) or not foe.alive or p.dead: kind = ""; foe = null; return
	p.iframe = maxf(p.iframe, .25); p.hold_view(foe.center(), dt, 3.0); tickfx -= dt; var u := clampf(t / .95, 0, 1)
	if tickfx <= 0: # moldura de luz que se fecha em volta
		tickfx = .045; var c := foe.center(); var x := p.cam.global_basis.x; var w := lerpf(1.9, .62, u * u); var hh := lerpf(2.2, foe.height * .52, u * u); var q := [c - x * w + Vector3.UP * hh, c + x * w + Vector3.UP * hh, c + x * w - Vector3.UP * hh, c - x * w - Vector3.UP * hh]
		for i in 4: Fx.beam(q[i], q[(i + 1) % 4], Color(.85, .93, 1), .035, .10)
		Fx.spark(q[randi() % 4], Color(.8, .9, 1), .4)
	if t >= .95: var f := foe; foe = null; kind = ""; Fx.flash(f.center(), Color.WHITE, 10, 10, .3); Fx.ring(f.global_position, Color(.8, .9, 1), 3.5, .5, 1.6); Sfx.play("capture", .7, 1.2); f.photo = true; f.die(false); p.mission.hud.polaroid(shot_tex, Game.ENTITIES[f.id].name); shot_tex = null

# ---- Círculo Sagrado
func sanctuary() -> void:
	if busy(): return
	if not ready_for("dome") or dome_t > 0: Sfx.play("deny", .5); return
	_pay("dome"); p.release(true); p.iframe = maxf(p.iframe, .6); p.model.shot("dome"); Sfx.play("dome", 1, 1, 0); await get_tree().create_timer(.36, false).timeout
	if p.dead or not is_inside_tree(): return
	p.dip = .6; p.cam_kick = -.12; p.glow_hand(GOLD, 1.3); Soulfx.crack(p.mission, p.global_position - p.aim_back() * .6, GOLD, 2.4, 2.2); Fx.motes_up(p.global_position, GOLD, 1.8, 2.6); var ry := Fx.rays(p.global_position - p.aim_back() * 1.5, GOLD, 3.4, 5.0, p.mission); ry[1].set_shader_parameter("prog", 1.0); var rt: Tween = ry[0].create_tween(); rt.tween_method(func(v): ry[1].set_shader_parameter("power", v), 1.3, 0.0, 1.4); rt.tween_callback(ry[0].queue_free)
	if is_instance_valid(dome): dome.queue_free()
	dome_t = DOME_T; dome_hit = 0; dome_m = Mats.shader("dome", { color = GOLD, power = 1.0 }); dome = Mats.sphere(1, dome_m, Vector3.ZERO, p.mission); dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; dome.global_position = p.global_position; dome.scale = Vector3.ONE * .1; dome.reset_physics_interpolation()
	dome.create_tween().tween_property(dome, "scale", Vector3.ONE * DOME_R, .35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT); Fx.sigil(p.global_position, GOLD, DOME_R, DOME_T, 1.1); Fx.ring(p.global_position, Color.WHITE, 6, .6, 1.8); Fx.flash(p.global_position + Vector3.UP, GOLD, 10, 13, .6); Fx.kick(.55)
func _dome(dt: float) -> void:
	if dome_t <= 0: return
	dome_t -= dt; dome_hit -= dt; var c := dome.global_position; dome_m.set_shader_parameter("power", clampf(dome_t * 1.6, 0, 1) * (1.0 + .15 * sin(dome_t * 7)))
	if sheltered(): p.heal(dt * 6); p.add_corruption(-dt * 4)
	p.mission.cut_orbs(c, DOME_R)
	for f: Foe in get_tree().get_nodes_in_group("foes"):
		var d := f.global_position - c; d.y = 0
		if d.length() - f.radius > DOME_R: continue
		if not f.big: f.position += d.normalized() * dt * 9.0
		if dome_hit <= 0: f.hit(11.0 * Game.power_mult("dome"), d, false, .5); Fx.spark(f.center(), GOLD, .8)
	if dome_hit <= 0: dome_hit = .5
	if dome_t <= 0: dome.queue_free()
