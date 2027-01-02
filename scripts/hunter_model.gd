class_name HunterModel extends Node3D
## O Hunter: modelo esculpido e animação por poses. Pernas seguem a velocidade;
## tronco mistura mira, tiro, recarga, poder, dano e queda.

var body: SpectreModel
var gun: Node3D
var muzzle: Node3D
var core: MeshInstance3D
var core_light: OmniLight3D
var aim := 0.0
var bp := Vector2.ZERO
var ph := 0.0
var acts := {}             # ação -> [tempo, duração]
var breath := 0.0
const LEN := { shoot = .22, reload = 1.0, cast = .9, hit = .4, dodge = .55, death = 1.1, purify = 1.7, photo = 1.9, dome = 1.1, thrown = .9, absorb = .9 }
var grip := ""            # preso no ar: "lift" ou "choke"
var grip_k := 0.0
var reap := 0.0           # mão aberta puxando uma alma
var reap_k := 0.0

func _ready() -> void:
	body = SpectreModel.make("hunter", { rim_col = Color(.45, .62, 1.0), rim = .42, gain = 1.25, fade_h = .001, rough = .82, wind = .55, near_fade = 0.0, weave = .55 }); body.human = true; add_child(body)
	gun = Node3D.new(); gun.position = Vector3(.028, -.088, .012); gun.rotation.x = PI / 2; body.attach("hand.r", gun);
	var w := Node3D.new(); w.scale = Vector3.ONE * .86; body.attach("fore.l", w); var dark := Mats.solid(Color(.09, .10, .13), .3, .7); var steel := Mats.solid(Color(.30, .33, .40), .3, .7) # Soul Core no antebraço
	Mats.cyl(.060, .064, .17, dark, Vector3(.014, -.135, .032), w).rotation.x = -.22; for y in [-.06, -.21]: var t := TorusMesh.new(); t.inner_radius = .055; t.outer_radius = .074; t.rings = 18; t.ring_segments = 6; Mats.mesh(t, steel, Vector3(.014, y, .03 - y * .03), w).rotation.x = -.22
	core = Mats.sphere(.030, Mats.glow(Game.COL.tech, 2.6), Vector3(.072, -.135, .036), w); core_light = Mats.omni(Game.COL.tech, .5, 1.6, Vector3(.16, -.13, .04), w); var chip := Mats.box(Vector3(.036, .054, .01), Mats.glow(Game.COL.tech, 1.7), Vector3(.075, .18, .150), null); body.attach("chest", chip)
	set_gun(Game.weapon)

# ---- primeira pessoa: a arma tem lugar próprio e as mãos a seguram
var slide: Node3D
var mag: Node3D
var hinge: Node3D
var kind := "pistol"
var hold_r := 1.0          # quanto cada mão obedece à arma (1) ou à pose (0)
var hold_l := 1.0
const SEAT := Vector3(.028, -.088, .012)
## `at`: a arma no mundo; `lh`: para onde vai a mão esquerda em relação a ela.
func solve(dt: float, at: Transform3D, lh: Vector3, lr: Basis) -> void:
	body._process(dt); var sk := body.skel; var g := sk.global_transform.affine_inverse() * at
	_reach(".r", g * Transform3D(Basis(Vector3.RIGHT, PI / 2), SEAT).affine_inverse(), hold_r, Vector3(-.45, -1, -.35))
	_reach(".l", g * Transform3D(lr, lh), hold_l, Vector3(.5, -1, -.25))
	gun.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2), SEAT)
func _reach(s: String, to: Transform3D, w: float, pole: Vector3) -> void:
	var sk := body.skel; var b := body.bones; var up: int = b["arm" + s]; sk.set_bone_pose_position(up, sk.get_bone_rest(up).origin); if w <= 0: return
	var q0 := [sk.get_bone_pose_rotation(up), sk.get_bone_pose_rotation(b["fore" + s]), sk.get_bone_pose_rotation(b["hand" + s])]; var par := sk.get_bone_global_pose(sk.get_bone_parent(up)); var pq := par.basis.get_rotation_quaternion()
	var va: Vector3 = sk.get_bone_rest(b["fore" + s]).origin; var vb: Vector3 = sk.get_bone_rest(b["hand" + s]).origin; var a := va.length(); var c := vb.length(); var j := par * sk.get_bone_rest(up).origin; var d := to.origin - j; var far := d.length() - (a + c) * .97
	if far > 0: j += d.normalized() * far * w; sk.set_bone_pose_position(up, par.affine_inverse() * j); d = to.origin - j # o ombro acompanha o alcance
	var D := clampf(d.length(), .08, (a + c) * .998); var n := d.normalized(); var x := (a * a - c * c + D * D) / (2 * D); var k := (pole - n * pole.dot(n)).normalized() * sqrt(maxf(0, a * a - x * x)) + n * x
	var q1 := Quaternion(va.normalized(), k.normalized()); var q2 := Quaternion(vb.normalized(), (n * D - k).normalized()); var q3 := to.basis.get_rotation_quaternion()
	# o antebraço acompanha metade do giro do punho
	var ax := (n * D - k).normalized(); var rel := q3 * (q2.inverse()); var tw := Quaternion.IDENTITY; var v := Vector3(rel.x, rel.y, rel.z).dot(ax); var tl := sqrt(v * v + rel.w * rel.w); if tl > .01: tw = Quaternion(ax.x * v / tl, ax.y * v / tl, ax.z * v / tl, rel.w / tl)
	q2 = Quaternion.IDENTITY.slerp(tw, .5) * q2
	sk.set_bone_pose_rotation(up, (q0[0] as Quaternion).slerp(pq.inverse() * q1, w)); sk.set_bone_pose_rotation(b["fore" + s], (q0[1] as Quaternion).slerp(q1.inverse() * q2, w)); sk.set_bone_pose_rotation(b["hand" + s], (q0[2] as Quaternion).slerp(q2.inverse() * q3, w))

func set_layer(l: int) -> void:
	for m in find_children("*", "VisualInstance3D", true, false): if m is GeometryInstance3D: m.layers = l; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
## Visto pelos próprios olhos: só braços e arma, e fora do espelho.
var fp := false
var straight := 0.0
static var _cutm := {}
func first_person() -> void:
	fp = true; set_gun(Game.weapon); body.set_process(false); var keep := {}; for b in ["arm.l", "arm.r", "fore.l", "fore.r", "hand.l", "hand.r"]: keep[body.skel.get_bone_name(body.bones[b])] = b.begins_with("arm")
	for m: MeshInstance3D in body.skel.find_children("*", "MeshInstance3D", true, false):
		if m.skin == null or not m.mesh is ArrayMesh: continue
		if not _cutm.has(m.mesh): _cutm[m.mesh] = _cut(m.mesh, m.skin, body.skel, keep)
		if _cutm[m.mesh]: m.mesh = _cutm[m.mesh]
		else: m.visible = false

## Nova malha só com os triângulos presos aos ossos pedidos (do braço, apenas a metade perto do cotovelo).
static func _cut(src: ArrayMesh, skin: Skin, sk: Skeleton3D, keep: Dictionary) -> ArrayMesh:
	var ok := {}
	for i in skin.get_bind_count(): # o recurso pode dar o osso por nome ou por índice
		var n := String(skin.get_bind_name(i)); if n == "" and skin.get_bind_bone(i) >= 0: n = sk.get_bone_name(skin.get_bind_bone(i))
		if keep.has(n): ok[i] = skin.get_bind_pose(i) if keep[n] else null
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		var a := src.surface_get_arrays(s); var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var B: PackedInt32Array = a[Mesh.ARRAY_BONES]; var W: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]; var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var per := B.size() / V.size(); var map := PackedInt32Array(); map.resize(V.size()); map.fill(-2); var used := PackedInt32Array(); var idx := PackedInt32Array()
		for v in V.size():
			var t := 0.0
			for k in per:
				var w := W[v * per + k]; var b := B[v * per + k]
				if w > 0 and ok.has(b): if ok[b] == null or -(ok[b] * V[v]).y > .10 or (ok[b] * V[v]).y > .10: t += w
			if t > .5: map[v] = -1
		for i in range(0, I.size(), 3):
			if map[I[i]] == -2 or map[I[i + 1]] == -2 or map[I[i + 2]] == -2: continue
			for j in 3:
				var v := I[i + j]; if map[v] == -1: map[v] = used.size(); used.append(v)
				idx.append(map[v])
		if idx.is_empty(): continue
		var o := []; o.resize(Mesh.ARRAY_MAX)
		for c in Mesh.ARRAY_MAX:
			if a[c] == null: continue
			if c == Mesh.ARRAY_INDEX: o[c] = idx; continue
			var n: int = a[c].size() / V.size(); var q = a[c].duplicate(); q.resize(used.size() * n)
			for i in used.size(): for k in n: q[i * n + k] = a[c][used[i] * n + k]
			o[c] = q
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o)
	return out if out.get_surface_count() else null

func set_gun(id: String) -> void:
	for c in gun.get_children(): c.free()
	var g: Node3D = Guns.make(id); g.scale = Vector3.ONE * (.62 if fp else .68); gun.add_child(g); muzzle = Guns.muzzle(g); slide = g.get_node_or_null("Slide"); mag = g.get_node_or_null("Mag"); hinge = g.get_node_or_null("Break"); kind = id
	if fp: set_layer(1 << 11)

func shot(n: String, sp := 1.0) -> void:
	acts[n] = [0.0, LEN[n] / maxf(.1, sp)]

func _u(n: String) -> float: return clampf(acts[n][0] / acts[n][1], 0, 1) if acts.has(n) else -1.0
static func _bell(u: float) -> float: return sin(PI * clampf(u, 0, 1)) if u >= 0 else 0.0
static func _mix(a: Dictionary, b: Dictionary, k: float) -> void:
	for n in b: a[n] = a.get(n, Vector3.ZERO).lerp(b[n], k)

const IDLE := { chest = Vector3(3, 0, 0), head = Vector3(-2, 0, 0), "arm.l" = Vector3(-4, 0, 5), "arm.r" = Vector3(-10, 0, -6), "fore.l" = Vector3(-16, 0, 0), "fore.r" = Vector3(-28, 0, 0) }
const AIM := { chest = Vector3(4, -14, 0), head = Vector3(-2, 14, 0), "arm.r" = Vector3(-82, 10, 0), "fore.r" = Vector3(-8, 4, 0), "hand.r" = Vector3(0, 0, 0), "arm.l" = Vector3(-72, -38, 0), "fore.l" = Vector3(-30, -14, 0), "hand.l" = Vector3(-10, 0, 0) }

# os mesmos gestos, pensados para quem olha de dentro
const AIM_FP := { chest = Vector3(0, -6, 0), head = Vector3.ZERO, "arm.r" = Vector3(-80, 10, 0), "fore.r" = Vector3(-10, 4, 0), "hand.r" = Vector3(0, 0, 0), "arm.l" = Vector3(-65, -40, 0), "fore.l" = Vector3(-28, -20, 0), "hand.l" = Vector3(-6, 0, 0) }
const PURIFY_FP := { chest = Vector3(0, 10, 0), "arm.l" = Vector3(-84, -10, 0), "fore.l" = Vector3(-6, 0, 0), "hand.l" = Vector3(-58, 0, 0), "arm.r" = Vector3(-52, 0, -30), "fore.r" = Vector3(-60, 0, 0) }

const PHOTO_FP := { chest = Vector3(0, 8, 0), "arm.l" = Vector3(-66, -14, 0), "fore.l" = Vector3(-34, -8, 0), "hand.l" = Vector3(-10, 0, 0), "arm.r" = Vector3(-46, 0, -34), "fore.r" = Vector3(-56, 0, 0) }

func drive(v: Vector2, aiming: bool, dt: float) -> void:
	bp = bp.lerp(v.limit_length(1.3), minf(1, dt * 12)); aim = move_toward(aim, 1.0 if aiming else 0.0, dt * 6); breath += dt; var sp := minf(1, bp.length()); ph = wrapf(ph + dt * (5.5 + 6.0 * sp) * (1.0 if bp.y > -.2 else -1.0), 0, TAU)
	var p := IDLE.duplicate(); p.chest += Vector3(sin(breath * 1.7) * 1.2, 0, 0); var fw := clampf(absf(bp.y), 0, 1); var sd := clampf(bp.x, -1, 1); var y := 0.0
	for s in [1, -1]: # passada: balanço, joelho e pé, com fase oposta
		var k := ".l" if s > 0 else ".r"; var a := ph + (0.0 if s > 0 else PI); var sw := sin(a); var up := maxf(0, cos(a))
		p["leg" + k] = Vector3((-sw * 40 * fw - 10 * sp), 0, sw * 24 * sd - s * 2.0); p["shin" + k] = Vector3((up * 74 + 10) * sp * maxf(.55, fw), 0, 0); p["foot" + k] = Vector3((sw * 16) * fw - 4 * sp, 0, 0)
		if aim < 1: p["arm" + k] += Vector3(sw * 34 * fw * sp, 0, 0); p["fore" + k] += Vector3(-34 * sp, 0, 0)
	y = -absf(sin(ph)) * .035 * sp - .012 * sp; p.chest += Vector3(11 * bp.y * sp, sin(ph) * 7 * fw * sp, -5 * sd); p.head += Vector3(-7 * bp.y * sp, 0, 0); p.hips = Vector3(4 * bp.y * sp, -sin(ph) * 6 * fw * sp, -3 * sd); p.coat = Vector3(30 * bp.y * sp + sin(ph * 2) * 4 * sp + 2, 0, 16 * sd)
	_mix(p, AIM_FP if fp else AIM, smoothstep(0, 1, aim))
	var u := _u("shoot"); if u >= 0: var k := pow(1 - u, 2.0); p["arm.r"] += Vector3(-15 * k, 0, 0); p["hand.r"] = Vector3(-16 * k, 0, 0); p.chest += Vector3(-5 * k, 0, 0)
	u = _u("reload"); if u >= 0: var k := _bell(u); _mix(p, { "arm.r" = Vector3(-46, 14, 0), "fore.r" = Vector3(-62, 20, 0), "hand.r" = Vector3(-22, 0, 24), "arm.l" = Vector3(-42, -30, 0), "fore.l" = Vector3(-74 - 14 * sin(u * 18), -26, 0), head = Vector3(16, 8, 0) }, minf(1, k * 1.6))
	u = _u("cast"); if u >= 0: _mix(p, { chest = Vector3(-6, 22, 0), "arm.l" = Vector3(-96, 8, 8), "fore.l" = Vector3(-10, 0, 0), "hand.l" = Vector3(-46, 0, 0), "arm.r" = Vector3(18, 0, -22), head = Vector3(-6, -14, 0) }, minf(1, _bell(u) * 1.7))
	u = _u("purify"); if u >= 0: _mix(p, { chest = Vector3(-10, 16, 0), head = Vector3(-10, -12, 0), "arm.l" = Vector3(-104 + 4 * sin(breath * 40), 4, 6), "fore.l" = Vector3(-4, 0, 0), "hand.l" = Vector3(-62, 0, 0), "arm.r" = Vector3(-30, 0, -46), "fore.r" = Vector3(-66, 0, 0), "leg.l" = Vector3(-20, 0, 4), "shin.l" = Vector3(18, 0, 0), "leg.r" = Vector3(18, 0, -6), coat = Vector3(26, 0, 0) }, minf(1, _bell(u) * 2.6))
	if fp and u >= 0: _mix(p, PURIFY_FP, minf(1, _bell(u) * 2.8)); p["arm.l"] += Vector3(3 * sin(breath * 40), 0, 0)
	reap_k = move_toward(reap_k, reap, dt * 6)
	if reap_k > 0: # braço estendido, palma aberta, resistindo ao puxão
		var k := smoothstep(0, 1, reap_k); _mix(p, PURIFY_FP if fp else { chest = Vector3(-6, 16, 0), head = Vector3(-4, -12, 0), "arm.l" = Vector3(-96, 4, 6), "fore.l" = Vector3(-4, 0, 0), "hand.l" = Vector3(-62, 0, 0), "arm.r" = Vector3(-30, 0, -40), "fore.r" = Vector3(-60, 0, 0) }, k); p["arm.l"] += Vector3(2.2 * sin(breath * 43), 1.5 * sin(breath * 31), 0) * k; p["hand.l"] += Vector3(5 * sin(breath * 37), 0, 6 * sin(breath * 23)) * k
	u = _u("absorb"); if u >= 0: # fecha o punho e traz a alma ao peito
		var c := smoothstep(.55, .78, u); _mix(p, { chest = Vector3(lerpf(0, 8, c), 10, 0), "arm.l" = Vector3(lerpf(-86, -58, c), -14, 0), "fore.l" = Vector3(lerpf(-8, -58, c), -14 * c, 0), "hand.l" = Vector3(lerpf(-58, 22, c), 0, 0), "arm.r" = Vector3(-52, 0, -30), "fore.r" = Vector3(-60, 0, 0) }, minf(1, _bell(u) * 2.6))
	u = _u("photo"); if u >= 0: _mix(p, PHOTO_FP if fp else { chest = Vector3(-4, 10, 0), head = Vector3(4, -6, 0), "arm.l" = Vector3(-76, -22, 0), "fore.l" = Vector3(-52, -20, 0), "hand.l" = Vector3(-10, 0, 0), "arm.r" = Vector3(-30, 0, -40), "fore.r" = Vector3(-60, 0, 0) }, minf(1, _bell(u) * 2.6))
	u = _u("dome"); if u >= 0: # ergue o punho e crava no chão
		var c := smoothstep(.22, .42, u); _mix(p, { chest = Vector3(lerpf(-22, 44, c), 0, 0), head = Vector3(lerpf(-26, -18, c), 0, 0), "arm.l" = Vector3(lerpf(-172, -58, c), 0, 8), "fore.l" = Vector3(lerpf(-16, -4, c), 0, 0), "arm.r" = Vector3(lerpf(-20, 24, c), 0, -34), "leg.l" = Vector3(-76 * c, 0, 0), "shin.l" = Vector3(82 * c, 0, 0), "leg.r" = Vector3(6 * c, 0, 0), "shin.r" = Vector3(88 * c, 0, 0) }, minf(1, _bell(u) * 2.4)); y -= .40 * c * minf(1, _bell(u) * 2.4)
	u = _u("thrown"); if u >= 0: var k := minf(1, _bell(u) * 2.2); _mix(p, { chest = Vector3(-34, 0, 0), head = Vector3(26, 0, 0), "arm.l" = Vector3(-88, 0, 26), "arm.r" = Vector3(-80, 0, -30), "fore.l" = Vector3(-14, 0, 0), "leg.l" = Vector3(-52, 0, 8), "leg.r" = Vector3(-34, 0, -8), "shin.l" = Vector3(30, 0, 0), "shin.r" = Vector3(16, 0, 0), coat = Vector3(-34, 0, 0) }, k); y -= .1 * k
	grip_k = move_toward(grip_k, 1.0 if grip else 0.0, dt * 5)
	if grip_k > 0: # pendurado: pernas chutam; no estrangulamento as mãos vão ao pescoço
		var q := breath * (11.0 if grip == "choke" else 2.4); var kick := 26.0 if grip == "choke" else 9.0; var f := { chest = Vector3(-14 + 4 * sin(q * .7), 5 * sin(q * .5), 4 * sin(q * .6)), head = Vector3(-26, 8 * sin(q * .8), 0), "leg.l" = Vector3(-14 + kick * sin(q), 0, 6), "leg.r" = Vector3(-8 - kick * sin(q + .6), 0, -6), "shin.l" = Vector3(30 + kick * cos(q), 0, 0), "shin.r" = Vector3(26 - kick * cos(q + .6), 0, 0), "foot.l" = Vector3(34, 0, 0), "foot.r" = Vector3(34, 0, 0), coat = Vector3(8 * sin(q * .5), 0, 0) }
		f.merge({ "arm.l" = Vector3(-58, 0, -24), "fore.l" = Vector3(-122, -30, 0), "hand.l" = Vector3(-20, 0, 0), "arm.r" = Vector3(-58, 0, 24), "fore.r" = Vector3(-122, 30, 0), "hand.r" = Vector3(-20, 0, 0) } if grip == "choke" else { "arm.l" = Vector3(-24 + 8 * sin(q), 0, 52), "fore.l" = Vector3(-22, 0, 0), "arm.r" = Vector3(-18 - 8 * sin(q), 0, -56), "fore.r" = Vector3(-26, 0, 0) }); _mix(p, f, grip_k); gun.visible = grip_k < .5
	elif not gun.visible: gun.visible = true
	u = _u("hit"); if u >= 0: var k := _bell(u); p.chest += Vector3(-20 * k, 14 * k, 0); p.head += Vector3(-16 * k, 0, 0)
	u = _u("dodge"); if u >= 0: var k := minf(1, _bell(u) * 1.6); _mix(p, { chest = Vector3(40, 0, 0), head = Vector3(-26, 0, 0), hips = Vector3(14, 0, 0), "leg.l" = Vector3(-74, 0, 0), "shin.l" = Vector3(84, 0, 0), "leg.r" = Vector3(30, 0, 0), "shin.r" = Vector3(44, 0, 0), "arm.l" = Vector3(38, 0, 18), "arm.r" = Vector3(34, 0, -18), coat = Vector3(52, 0, 0) }, k); y -= .26 * k
	u = _u("death"); var fall := 0.0
	if u >= 0: fall = smoothstep(.1, .85, u); _mix(p, { chest = Vector3(-10, 0, 8), head = Vector3(-20, 24, 0), "leg.l" = Vector3(-28, 0, 6), "shin.l" = Vector3(46, 0, 0), "leg.r" = Vector3(-6, 0, -8), "shin.r" = Vector3(10, 0, 0), "arm.l" = Vector3(-30, 0, 58), "arm.r" = Vector3(-20, 0, -66), coat = Vector3.ZERO }, fall)
	body.position = Vector3(0, y + .14 * fall, 0); body.rotation.x = -PI / 2 * fall; body.set_raw(p, 420.0)
	# a arma aponta para onde se olha, com o coice por cima
	if fp: straight = move_toward(straight, 0.0 if grip or reap > 0 or acts.has("absorb") or acts.has("reload") or acts.has("purify") or acts.has("photo") or acts.has("cast") or acts.has("dome") or not aiming else 1.0, dt * 6)
	for n in acts.keys(): acts[n][0] += dt; if acts[n][0] >= acts[n][1] and n != "death": acts.erase(n)

func tint(c: Color) -> void: body.mat.set_shader_parameter("add_col", Vector3(c.r, c.g, c.b))
func core_color(c: Color, e: float) -> void: core.material_override = Mats.glow(c, snappedf(e, .5)); core_light.light_color = c; core_light.light_energy = .35 * e
