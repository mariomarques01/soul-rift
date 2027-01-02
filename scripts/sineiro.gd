class_name Sineiro extends Chief
## Chefe da Igreja: o Sineiro, preso à corda do próprio sino. Luta com o sino na corrente;
## quando o sino crava no chão ele fica exposto.

const IDLE := { chest = Vector3(8, 0, 0), head = Vector3(14, 0, 24), "arm.l" = Vector3(-14, 0, 14), "fore.l" = Vector3(-26, 0, 0), "arm.r" = Vector3(-46, 0, -20), "fore.r" = Vector3(-50, 0, 0) }
const LIFT := { chest = Vector3(-18, 0, 0), head = Vector3(-10, 0, 20), jaw = Vector3(20, 0, 0), "arm.l" = Vector3(-158, 0, 14), "fore.l" = Vector3(-20, 0, 0) }
const DOWN := { chest = Vector3(44, 0, 0), head = Vector3(-22, 0, 16), jaw = Vector3(14, 0, 0), "arm.l" = Vector3(-58, 0, 6), "fore.l" = Vector3(-10, 0, 0) }
const SPIN := { chest = Vector3(10, 0, 0), head = Vector3(-6, 0, 24), jaw = Vector3(24, 0, 0), "arm.l" = Vector3(-30, 0, 78), "fore.l" = Vector3(-10, 0, 0), "arm.r" = Vector3(-88, 0, -8), "fore.r" = Vector3(-4, 0, 0) }
const CALL := { chest = Vector3(-10, 0, 0), head = Vector3(-26, 0, 22), jaw = Vector3(26, 0, 0), "arm.l" = Vector3(-50, 0, 66), "fore.l" = Vector3(-30, 0, 0), "hand.l" = Vector3(-24, 0, 0) }
const LIMP := { chest = Vector3(26, 0, 0), head = Vector3(34, 0, 30), "arm.l" = Vector3(-26, 0, 4), "fore.l" = Vector3(-4, 0, 0) }
const DIVE := { chest = Vector3(30, 0, 0), head = Vector3(-34, 0, 10), jaw = Vector3(28, 0, 0), "arm.l" = Vector3(-120, 0, 24), "fore.l" = Vector3(-14, 0, 0), "hand.l" = Vector3(-30, 0, 0) }

var mace: MeshInstance3D
var links: MultiMeshInstance3D
var rope: MeshInstance3D
var goal := Vector3.ZERO   # para onde o sino vai
var haste := 7.0
var aim := Vector3.ZERO
var from := Vector3.ZERO
var spin := 0.0
var lamp: OmniLight3D

static func model() -> SpectreModel: return SpectreModel.make("sineiro", { rim_col = Game.ENTITIES.sineiro.color, rim = .7, gain = 1.15, fade_h = .8 })
func _init() -> void: id = "sineiro"; hp_max = Game.ENTITIES.sineiro.hp; radius = .95; height = 2.9; can_capture = false; big = true; tint = Game.ENTITIES.sineiro.color
func _ready() -> void:
	body = model(); add_child(body); mat = body.mat; body.set_pose(LIMP, 60); lamp = Mats.omni(Church.PALE, 2.0, 9, Vector3(0, 3.0, 1.5), self)
	mace = Mats.mesh(Church.bell(), Church.bronze(), Vector3.ZERO, self); mace.top_level = true; mace.scale = Vector3.ONE * .72; mace.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; links = Soulfx.chain(self, tint)
	var c := CylinderMesh.new(); c.top_radius = .04; c.bottom_radius = .04; c.height = 1; c.radial_segments = 7; c.rings = 1; rope = Mats.mesh(c, Church.cord(), Vector3.ZERO, self); rope.top_level = true; rope.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.position.y = 12; mace.visible = false; create_tween().tween_property(body, "position:y", 0.0, 1.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
func voices() -> Array: return ["breath", "growl", "choke"]
func bone(k: String) -> Vector3: return body.skel.global_transform * body.skel.get_bone_global_pose(body.bones[k]).origin

func _process(dt: float) -> void:
	if not alive or not is_inside_tree(): return
	var h := bone("hand.r"); if not mace.visible: mace.visible = true; mace.global_position = h + Vector3.DOWN
	if state in ["idle", "rest", "rage"] and not exposed > 0: goal = h + Vector3(sin(st * 2.1) * .35, -1.25, cos(st * 1.7) * .25) + global_basis.x * -.35
	mace.global_position = mace.global_position.lerp(goal, 1 - exp(-dt * haste)); mace.global_position.y = maxf(mace.global_position.y, home.y - .05); var top := mace.global_position + mace.global_basis.y.normalized() * 1.15
	var up := (h - mace.global_position).normalized() if mace.global_position.y > home.y + .1 else Vector3(.25, 1, .1).normalized(); if up.y < -.2: up = -up
	var z := Vector3(0, 0, 1) if absf(up.z) < .9 else Vector3.RIGHT; var q := Basis(up.cross(z).normalized(), up, up.cross(z).normalized().cross(up)).orthonormalized(); mace.global_basis = Basis(mace.global_basis.orthonormalized().get_rotation_quaternion().slerp(q.get_rotation_quaternion(), minf(1, dt * 10))).scaled(Vector3.ONE * .72)
	Soulfx.lay(links, h, top, .12, 0.0)
	var a := bone("head") - Vector3.UP * .08; var b := Vector3(lerpf(home.x, a.x, .5), home.y + 15.2, lerpf(home.z, a.z, .5)); var d := b - a; var y := d.normalized(); var x := y.cross(Vector3.BACK).normalized(); rope.global_transform = Transform3D(Basis(x, d, x.cross(y)), (a + b) / 2)

func die(c: bool) -> void:
	if c or pure: for q in [mace, links, rope]: q.visible = false
	super.die(c)
func _enrage() -> void: body.set_pose(CALL, 90); Sfx.play("bell", 1.2, .6, 0); Sfx.play("roar", .8, 1.2); mission.church_root.flash(1.0)
func _fall() -> void: body.set_pose(LIMP, 30); Sfx.play("bell", 1, .45, 0); Sfx.play("choke", 1.1, .8); goal = global_position + global_basis.x * -1.5; goal.y = home.y; create_tween().tween_property(body, "position:y", -.12, .6)
func weak_move(_dt: float) -> void: body.rotation.z = .07 * sin(st * 1.3)

func _pick() -> void:
	var o := ["martelo", "toque", "forca", "pendulo"]; if to_player().length() < 6: o.append("giro")
	if phase >= 2: o.append("bancos")
	o.erase(last); last = o.pick_random(); did = false; n = 0; yaw = atan2(to_player().x, to_player().z); go(last)
	match last:
		"martelo": body.set_pose(LIFT, 70); Sfx.at("growl", center(), 1, .8)
		"giro": body.set_pose(SPIN, 70); Sfx.at("chain", center(), 1.2, .8); Fx.warn(global_position, 4.6, .95)
		"toque": body.set_pose(LIFT, 60); Sfx.at("charge", center(), 1.1, .7)
		"forca": body.set_pose(CALL, 60); Sfx.at("choke", center(), 1.2, .7)
		"bancos": body.set_pose(CALL, 60); Sfx.at("levitate", center(), 1.1, .9)
		"pendulo": body.set_pose(DIVE, 60); Sfx.at("creak", center(), 1.4, .8)

func think(dt: float) -> void:
	dt *= speed_k; cool -= dt; var d := to_player(); var L := d.length(); var f := d.normalized(); haste = 7.0; lamp.light_energy = 2.0 * (1 + .12 * sin(st * 11))
	if state != "pendulo": body.position.y = lerpf(body.position.y, 0, minf(1, dt * 5)); body.rotation.z = lerpf(body.rotation.z, 0, minf(1, dt * 5))
	match state:
		"idle":
			face(d, dt, 4); body.set_pose(IDLE, 30); glide((f * clampf(L - 5.4, -1, 1) + Vector3(f.z, 0, -f.x) * side * .7) * (2.0 + .5 * phase), dt, 3)
			if cool <= 0: side = -side; _pick()
		"rage":
			if not did and st > .7:
				did = true; for i in phase: var a := TAU * i / phase + randf(); mission.spawn_minion(global_position + Vector3(cos(a), 0, sin(a)) * 4)
				if phase == 3: mission.church_root.dark()
			if st > 1.7: cool = .8; go("idle")
		"martelo": # o sino sobe sobre você e despenca; o último crava no chão
			var per := 1.30 - .08 * phase; var i := int(st / per); var u := fmod(st, per) / per; var tot := 1 + phase
			if i >= tot: body.set_pose(DOWN, 40); exposed = 2.2; rest(2.2); Sfx.at("breath", center(), 1.3, .8); return
			if n == i * 2: n += 1; body.set_pose(LIFT, 120); aim = mission._in_arena(player.global_position + player.velocity * .25); Fx.warn(aim, 2.3, per * .74)
			face(aim - global_position, dt, 8)
			if u < .74: haste = 9.0; goal = aim + Vector3.UP * 5.0
			else: haste = 34.0; goal = aim
			if u >= .74 and n == i * 2 + 1: n += 1; body.set_pose(DOWN, 200); mission.later(.08, func(): _slam(aim, 2.3, 22))
		"giro": # o sino gira em volta dele: recue
			face(Vector3(sin(yaw + spin), 0, cos(yaw + spin)), dt, 20); var go_on := st > .95; spin += dt * (2.0 if not go_on else 9.5); haste = 26.0; var r := 1.4 if not go_on else 3.7; goal = global_position + Vector3(sin(yaw + spin - .5), 0, cos(yaw + spin - .5)) * r + Vector3.UP * (1.9 if not go_on else .9)
			if go_on:
				glide(f * 2.9, dt, 3); if int((st - .95) / .33) >= n: n += 1; Sfx.at("slash", center(), .9, .6); Fx.ring(global_position, tint, 4.4, .35, 1.0); if L < 4.6: player.hurt(dmg(15), f)
			if st > 2.9: exposed = 1.5; body.set_pose(LIMP, 50); rest(1.5)
		"toque": # badaladas: pule cada onda com a esquiva
			goal = global_position + Vector3.UP * 3.7 + Vector3(sin(st * 8) * .5, 0, 0); haste = 12
			if n < 1 + phase and st > .9 + .72 * n: n += 1; Sfx.play("bell", 1.1, .8 + .06 * n, 0); Fx.kick(.45); mission.shockwave(global_position, 13, dmg(15), 9.0); Soulfx.shell(mission, mace.global_position, Church.GOLD, 2.6, .5)
			if st > 1.5 + .72 * (1 + phase): rest(.7)
		"forca": # laços despencam do teto
			face(d, dt, 3)
			if n < 3 + phase * 2 and st > .4 + .30 * n: n += 1; var at: Vector3 = mission._in_arena(player.global_position + (player.velocity * .5 if n % 2 else Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)))); Fx.warn(at, 1.25, .95, tint); mission.later(.95, func(): _noose(at))
			if st > .4 + .30 * (3 + phase * 2) + .9: rest(.5)
		"bancos":
			face(d, dt, 3); if n < phase and st > .4 + .8 * n: n += 1; mission.church_root.hurl(global_position + Vector3(randf_range(-6, 6), 0, 14), 18, .9)
			if st > 1.6 + .8 * phase: rest(.5)
		"pendulo": # sobe pela corda e atravessa a arena balançando
			if st < .8: body.position.y = lerpf(0, 4.2, smoothstep(0, .8, st)); face(d, dt, 8); aim = f; from = global_position; goal = bone("hand.r") + Vector3.DOWN
			elif not did:
				did = true; aim = f if f.length() > .1 else global_basis.z; from = global_position; for i in 5: Fx.warn(mission._in_arena(from + aim * (L - 3.4 + i * 1.9)), 1.5, .55 + .06 * i, tint)
				Sfx.at("scream", center(), 1, .7)
			elif st > 1.35 and st < 2.15:
				var u := (st - 1.35) / .8; var to: Vector3 = from + aim * minf(13.0, maxf(8.0, (home - from).dot(aim) + 8.0)); var v := from.lerp(to, smoothstep(0, 1, u)); position = Vector3(v.x, position.y, v.z); body.position.y = 4.2 * absf(2 * u - 1); body.rotation.z = .5 * (u - .5) * side; rotation.y = atan2(aim.x, aim.z); haste = 20; goal = global_position - aim * .8 + Vector3.UP * .9
				if n == 0 and L < 1.9: n = 1; Fx.kick(.5); player.hurt(dmg(24), aim)
			elif st >= 2.15: body.position.y = lerpf(body.position.y, 0, minf(1, dt * 6)); if st > 2.5: exposed = 1.1; rest(1.1)
		"rest": if st > cool: cool = .7 / phase; go("idle")
func _slam(at: Vector3, r: float, v: float) -> void:
	if not alive or weak: return
	Sfx.play("bell", 1.0, 1.15, 0); Sfx.at("slam", at, 1.3, .8); Fx.kick(.65); Fx.ring(at, Church.GOLD, r * 1.7, .5, 1.9); Soulfx.crack(mission, at, tint, r * 1.5, 2.0); Soulfx.smoke(mission, at, Color(.30, .29, .28), .9, 5, .9); Soulfx.motes(mission, at + Vector3.UP * .2, Color(.22, .21, .20, 1), 26, Vector2(.12, .10), { initial_velocity_min = 3.0, initial_velocity_max = 8.0, gravity = Vector3(0, -13, 0), spread = 70.0 }, 0); if phase >= 2: mission.shockwave(at, 6, dmg(10), 8); if player.global_position.distance_to(at) < r: player.hurt(dmg(v), (player.global_position - at).normalized())
func _noose(at: Vector3) -> void:
	if not alive: return
	Church.noose(mission, at, tint); if player.global_position.distance_to(at) < 1.25: player.hurt(dmg(15), Vector3.ZERO); player.velocity *= .2; Sfx.play("choke", .8)
