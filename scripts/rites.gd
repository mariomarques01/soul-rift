class_name Rites extends Node
## Poderes do caçador contra fantasmas: correntes de luz, círculo sagrado e o tiro especial da arma.

const GOLD := Color("ffe08a")
const DOME_R := 3.7
const DOME_T := 5.5
var p: Player
var kind := ""            # purify | lance | salt
var t := 0.0
var foe: Foe
var line := Tether.new()
var charge := 100.0       # tiro especial, 0..100
var dome_t := 0.0
var dome: MeshInstance3D
var dome_m: ShaderMaterial
var dome_hit := 0.0
var tickfx := 0.0

func _ready() -> void: add_child(line)

func near_ghost(r := 17.0) -> Foe:
	var b: Foe = null; var bd := r
	for f: Foe in get_tree().get_nodes_in_group("foes"): var d := f.global_position.distance_to(p.global_position); if d < bd: bd = d; b = f
	return b
func sheltered() -> bool: return dome_t > 0 and is_instance_valid(dome) and dome.global_position.distance_to(p.global_position) < DOME_R
func busy() -> bool: return kind != ""
func ready_for(b: String) -> bool:
	if b == "special": return charge >= 100
	return p.cds[b] <= 0 and p.energy >= Game.POWERS[b].cost
func add(v: float) -> void:
	var a := charge; charge = minf(100, charge + v); if a < 100 and charge >= 100: Sfx.play("ui_ok", .6, .7)

func tick(dt: float) -> void:
	add(dt * 2.0); _dome(dt)
	if kind == "": return
	t += dt
	if kind == "purify": _bind(dt)
	elif kind == "lance":
		tickfx -= dt
		if t < .35:
			if tickfx <= 0: tickfx = .05; Fx.spark(p.model.muzzle.global_position, Color(.8, .92, 1), .35)
		else: kind = ""; _lance()
	elif kind == "salt" and t >= .13: kind = ""; Sfx.play("salt_special", 1, 1, 0); _salt()

func _pay(b: String) -> void:
	var c: Dictionary = Game.POWERS[b]; p.energy -= c.cost; p.cds[b] = c.cd; p.add_corruption(c.corr); p.combat_t = 1.5; p.mission.power_used(b)

# ---- Correntes de Luz
func purify() -> void:
	if busy(): return
	var f: Foe = p.grip.by if p.grip else p.target if p.target else null
	if f == null:
		var bd := 13.0
		for x: Foe in get_tree().get_nodes_in_group("foes"): var d := x.global_position.distance_to(p.global_position) + (0.0 if x.real else 6.0); if d < bd and x.spawn_t <= .3 and p.clear_line(p.global_position + Vector3.UP * 1.3, x.center()): bd = d; f = x
	if f == null or not ready_for("purify"): Sfx.play("deny", .5); return
	_pay("purify"); foe = f; kind = "purify"; t = 0; tickfx = 0; p.release(true); p.iframe = maxf(p.iframe, .7); p.model.shot("purify"); Sfx.play("purify", 1.0, 1, 0); Sfx.at("chain", f.center(), 1.2)
	Fx.sigil(p.global_position, GOLD, 1.7, 1.7); Fx.sigil(f.global_position * Vector3(1, 0, 1) + Vector3.UP * p.global_position.y, GOLD, 2.1, 1.9); Fx.flash(p.model.core.global_position, GOLD, 5, 7, .5)
func _bind(dt: float) -> void:
	if not is_instance_valid(foe) or not foe.alive or p.dead: kind = ""; line.clear(); return
	foe.bind(.25); var a := p.model.core.global_position; var c := foe.center(); tickfx -= dt
	if tickfx <= 0: tickfx = .12; Fx.spark(c + Vector3(randf_range(-.4, .4), randf_range(-.8, .8), randf_range(-.4, .4)), GOLD, .5, .9); Fx.flash(c, GOLD, 3 + t * 3, 6, .16)
	if t > 1.35:
		kind = ""; line.clear(); var boss := foe is Gravedigger; Fx.pillar(foe.global_position * Vector3(1, 0, 1) + Vector3.UP * p.global_position.y, GOLD, 1.5, 6, 1.1); Fx.ring(foe.global_position, GOLD, 5, .7, 1.8); Fx.flash(c, GOLD, 12, 13, .6); Fx.kick(.5); Fx.stop(.07); Sfx.play("burst", .5, 1.3)
		foe.purify((150.0 if boss else foe.hp_max * .5 + 20) * Game.power_mult("purify")); foe = null
func _process(dt: float) -> void:
	if kind == "purify" and is_instance_valid(foe): line.link(p.model.core.global_position, foe.center(), GOLD, 5, .22 * minf(1, t * 3), .022, true, dt)

# ---- Círculo Sagrado
func sanctuary() -> void:
	if busy(): return
	if not ready_for("dome") or dome_t > 0: Sfx.play("deny", .5); return
	_pay("dome"); p.release(true); p.iframe = maxf(p.iframe, .6); p.model.shot("dome"); Sfx.play("dome", 1, 1, 0); await get_tree().create_timer(.36, false).timeout
	if p.dead or not is_inside_tree(): return
	p.dip = .6; p.cam_kick = -.12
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
		if not f is Gravedigger: f.position += d.normalized() * dt * 9.0
		if dome_hit <= 0: f.hit(11.0 * Game.power_mult("dome"), d, false, .5); Fx.spark(f.center(), GOLD, .8)
	if dome_hit <= 0: dome_hit = .5
	if dome_t <= 0: dome.queue_free()

# ---- Tiro especial
func special() -> void:
	if busy() or p.reload_t > 0 and p.reload_t < .15: return
	if charge < 100: Sfx.play("deny", .5); return
	charge = 0; p.combat_t = 2; p.reload_t = 0; p.fire_t = .9; p.model.shot("special"); p.iframe = maxf(p.iframe, .25)
	if Game.weapon == "pistol": kind = "lance"; t = 0; tickfx = 0; Sfx.play("shot_special", 1, 1, 0); Fx.sigil(p.global_position, Color(.7, .86, 1), 1.3, .9)
	else: kind = "salt"; t = 0; p.model.shot("special", 2.6)
## Sem alvo travado, procura o fantasma mais perto do centro da tela.
func _aim() -> Vector3:
	var o := p.cam.global_position; var fw := -p.cam.global_basis.z; var f := p.target; var bd := .5
	if f == null:
		for x: Foe in get_tree().get_nodes_in_group("foes"): var a := fw.angle_to(x.center() - o); if a < bd and x.spawn_t <= .3 and p.clear_line(p.global_position + Vector3.UP * 1.5, x.center()): bd = a; f = x
	return ((f.center() - o) if f else fw).normalized()
## Pistola: atravessa tudo na linha, até a parede.
func _lance() -> void:
	var c := Color(.78, .90, 1); var mz := p.model.muzzle.global_position;  var o := p.cam.global_position; var d := _aim(); var e := o + d * 45
	var h := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, e, 1)); if h: e = h.position
	d = (e - mz).normalized(); var L := mz.distance_to(e)
	for w in [.62, .30, .12]: Fx.beam(mz, e, Color(.16, .34, .62) if w > .5 else Game.COL.tech if w > .2 else Color(1.4, 1.5, 1.6), w, .34 + w * .5)
	for i in 3: Fx.sound_ring(mz + d * (.5 + i * 1.6), d, i * .03)
	var hx := Tether.new(); p.mission.add_child(hx); hx.link(mz, e, Color(.6, .85, 1), 3, .26, .05, true); var tw := hx.create_tween(); tw.tween_method(func(v): hx.mt.albedo_color = Color(v, v, v, v), 1.0, 0.0, .55); tw.tween_callback(hx.queue_free)
	for i in int(minf(6, L / 2.5)): Fx.spark(mz + d * (i + .5) * 2.5, c, .6)
	Fx.flash(mz, c, 14, 14, .35); Fx.flash(e - d * .4, c, 10, 9, .4); Fx.spark(e, c, 1.6); Fx.kick(.85); Fx.stop(.08); p.cam_kick = .09; p.velocity -= d * 5
	for f: Foe in get_tree().get_nodes_in_group("foes"):
		if f.spawn_t > .3: continue
		var q := Geometry3D.get_closest_points_between_segments(mz, e, f.global_position + Vector3.UP * .3, f.global_position + Vector3.UP * f.height)
		if q[0].distance_to(q[1]) < f.radius + .45: f.hit(Game.weapon_dmg("pistol") * 9 * p._dmg(), d, true, 4); Fx.ring(f.global_position, c, 3.2, .45, 1.6); Fx.spark(f.center(), c, 1.8)
## Shotgun: leque de sal que queima e atordoa.
func _salt() -> void:
	var mz := p.model.muzzle.global_position; var d := _aim(); var fl := Vector3(d.x, 0, d.z).normalized(); var c := Color(1, .62, .22)
	for i in 15: var v := d.rotated(Vector3.UP, randf_range(-.55, .55)).rotated(p.cam.global_basis.x, randf_range(-.12, .12)); var h := p._ray(mz, v, 9.5); Fx.beam(mz, h.pos, [c, Color(1, .9, .6), Color(1, .35, .1)][i % 3], randf_range(.05, .12), randf_range(.14, .34)); if i % 2: Fx.spark(h.pos, c, .9, .6)
	for i in 5: Fx.spark(mz + d.rotated(Vector3.UP, (i - 2) * .22) * (2.5 + i % 2 * 2), c, 1.3, .8)
	Fx.warn(p.global_position, 9, .12, c * .3, .6, atan2(fl.x, fl.z) + PI); Fx.flash(mz + d, c, 16, 15, .4); Fx.kick(1); Fx.stop(.07); p.cam_kick = .12; p.velocity -= fl * 7; p.mission.cut_orbs(p.global_position + fl * 4, 5)
	for f: Foe in get_tree().get_nodes_in_group("foes"):
		var to := f.global_position - p.global_position; to.y = 0
		if f.spawn_t <= .3 and to.length() - f.radius < 9 and (to.length() < 1.6 or fl.angle_to(to) < .62) and p.clear_line(p.global_position + Vector3.UP * 1.2, f.center()):
			f.burn = 3.5; f.hit(Game.weapon_dmg("shotgun") * 8.5 * p._dmg() * clampf(1.25 - to.length() * .05, .8, 1.2), fl, true, 5); if not f is Gravedigger: f.stun = maxf(f.stun, 1.6)
