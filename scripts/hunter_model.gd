class_name HunterModel extends Node3D
## O Hunter: modelo esculpido e animação por poses. Pernas seguem a velocidade;
## tronco mistura mira, tiro, lâmina, recarga, poder, dano e queda.

var body: SpectreModel
var gun: Node3D
var blade: Node3D
var muzzle: Node3D
var core: MeshInstance3D
var core_light: OmniLight3D
var aim := 0.0
var bp := Vector2.ZERO
var ph := 0.0
var acts := {}             # ação -> [tempo, duração]
var breath := 0.0
const LEN := { shoot = .22, reload = 1.0, cast = .9, melee = .62, melee2 = .62, hit = .4, dodge = .55, death = 1.1 }

func _ready() -> void:
	body = SpectreModel.make("hunter", { rim_col = Color(.45, .62, 1.0), rim = .42, gain = 1.25, fade_h = .001, rough = .82, wind = .55, near_fade = 0.0, weave = .55 }); body.human = true; add_child(body)
	gun = Node3D.new(); gun.position = Vector3(.028, -.088, .012); gun.rotation.x = PI / 2; body.attach("hand.r", gun); blade = make_blade(); blade.position = Vector3(.028, -.088, .012); blade.rotation.x = 2.3; blade.visible = false; body.attach("hand.r", blade)
	var w := Node3D.new(); w.scale = Vector3.ONE * .86; body.attach("fore.l", w); var dark := Mats.solid(Color(.09, .10, .13), .3, .7); var steel := Mats.solid(Color(.30, .33, .40), .3, .7) # Soul Core no antebraço
	Mats.cyl(.060, .064, .17, dark, Vector3(.014, -.135, .032), w).rotation.x = -.22; for y in [-.06, -.21]: var t := TorusMesh.new(); t.inner_radius = .055; t.outer_radius = .074; t.rings = 18; t.ring_segments = 6; Mats.mesh(t, steel, Vector3(.014, y, .03 - y * .03), w).rotation.x = -.22
	core = Mats.sphere(.030, Mats.glow(Game.COL.tech, 2.6), Vector3(.072, -.135, .036), w); core_light = Mats.omni(Game.COL.tech, .5, 1.6, Vector3(.16, -.13, .04), w); var chip := Mats.box(Vector3(.036, .054, .01), Mats.glow(Game.COL.tech, 1.7), Vector3(.075, .18, .150), null); body.attach("chest", chip)
	set_gun(Game.weapon)

static func make_gun(id: String) -> Node3D:
	var g := Node3D.new(); var dark := Mats.solid(Color(.1, .11, .15), .35, .6); var steel := Mats.solid(Color(.34, .37, .45), .3, .7); var gl := Mats.glow(Game.WEAPONS[id].color, 2.4); var mz := Marker3D.new(); mz.name = "Muzzle"
	# cano aponta para +Z local
	if id == "pistol":
		Mats.box(Vector3(.1, .15, .5), dark, Vector3(0, .1, .2), g); Mats.box(Vector3(.115, .05, .36), steel, Vector3(0, .17, .2), g); Mats.box(Vector3(.09, .24, .12), dark, Vector3(0, -.05, 0), g)
		for z in [.1, .2, .3]: Mats.box(Vector3(.125, .035, .045), gl, Vector3(0, .1, z), g)
		Mats.cyl(.045, .045, .1, gl, Vector3(0, .1, .47), g).rotation.x = PI / 2; mz.position = Vector3(0, .1, .55)
	else:
		for x in [-.06, .06]: Mats.cyl(.06, .06, .8, steel, Vector3(x, .12, .45), g).rotation.x = PI / 2; Mats.cyl(.045, .045, .03, gl, Vector3(x, .12, .86), g).rotation.x = PI / 2
		Mats.box(Vector3(.2, .17, .36), dark, Vector3(0, .09, .05), g); Mats.box(Vector3(.16, .1, .3), Mats.solid(Color(.24, .13, .08)), Vector3(0, .02, .42), g); Mats.box(Vector3(.1, .2, .42), Mats.solid(Color(.24, .13, .08)), Vector3(0, -.03, -.28), g)
		for z in [-.05, .05, .15]: Mats.box(Vector3(.215, .09, .03), gl, Vector3(0, .1, z), g)
		mz.position = Vector3(0, .12, .9)
	g.add_child(mz); return g

static func make_blade() -> Node3D:
	var n := Node3D.new(); Mats.cyl(.03, .035, .32, Mats.solid(Color(.1, .08, .12)), Vector3.ZERO, n); Mats.box(Vector3(.16, .03, .1), Mats.solid(Color(.7, .55, .25), .3, .7), Vector3(0, .17, 0), n)
	Mats.box(Vector3(.025, 1.15, .09), Mats.glow(Color("b6ffe0"), 1.5), Vector3(0, .75, 0), n); Mats.box(Vector3(.05, 1.1, .03), Mats.glow(Game.COL.soul, 2.4), Vector3(0, .74, .05), n); return n

func set_gun(id: String) -> void:
	for c in gun.get_children(): c.free()
	var g := make_gun(id); g.scale = Vector3.ONE * .68; gun.add_child(g); muzzle = g.get_node("Muzzle")

func shot(n: String, sp := 1.0) -> void:
	acts[n] = [0.0, LEN[n] / maxf(.1, sp)]
	if n.begins_with("melee"): gun.visible = false; blade.visible = true
	elif n in ["shoot", "reload"]: gun.visible = true; blade.visible = false

func _u(n: String) -> float: return clampf(acts[n][0] / acts[n][1], 0, 1) if acts.has(n) else -1.0
static func _bell(u: float) -> float: return sin(PI * clampf(u, 0, 1)) if u >= 0 else 0.0
static func _mix(a: Dictionary, b: Dictionary, k: float) -> void:
	for n in b: a[n] = a.get(n, Vector3.ZERO).lerp(b[n], k)

const IDLE := { chest = Vector3(3, 0, 0), head = Vector3(-2, 0, 0), "arm.l" = Vector3(-4, 0, 5), "arm.r" = Vector3(-10, 0, -6), "fore.l" = Vector3(-16, 0, 0), "fore.r" = Vector3(-28, 0, 0) }
const AIM := { chest = Vector3(4, -14, 0), head = Vector3(-2, 14, 0), "arm.r" = Vector3(-82, 10, 0), "fore.r" = Vector3(-8, 4, 0), "hand.r" = Vector3(0, 0, 0), "arm.l" = Vector3(-72, -38, 0), "fore.l" = Vector3(-30, -14, 0), "hand.l" = Vector3(-10, 0, 0) }

func drive(v: Vector2, aiming: bool, dt: float) -> void:
	bp = bp.lerp(v.limit_length(1.3), minf(1, dt * 12)); aim = move_toward(aim, 1.0 if aiming else 0.0, dt * 6); breath += dt; var sp := minf(1, bp.length()); ph = wrapf(ph + dt * (5.5 + 6.0 * sp) * (1.0 if bp.y > -.2 else -1.0), 0, TAU)
	var p := IDLE.duplicate(); p.chest += Vector3(sin(breath * 1.7) * 1.2, 0, 0); var fw := clampf(absf(bp.y), 0, 1); var sd := clampf(bp.x, -1, 1); var y := 0.0
	for s in [1, -1]: # passada: balanço, joelho e pé, com fase oposta
		var k := ".l" if s > 0 else ".r"; var a := ph + (0.0 if s > 0 else PI); var sw := sin(a); var up := maxf(0, cos(a))
		p["leg" + k] = Vector3((-sw * 40 * fw - 10 * sp), 0, sw * 24 * sd - s * 2.0); p["shin" + k] = Vector3((up * 74 + 10) * sp * maxf(.55, fw), 0, 0); p["foot" + k] = Vector3((sw * 16) * fw - 4 * sp, 0, 0)
		if aim < 1: p["arm" + k] += Vector3(sw * 34 * fw * sp, 0, 0); p["fore" + k] += Vector3(-34 * sp, 0, 0)
	y = -absf(sin(ph)) * .035 * sp - .012 * sp; p.chest += Vector3(11 * bp.y * sp, sin(ph) * 7 * fw * sp, -5 * sd); p.head += Vector3(-7 * bp.y * sp, 0, 0); p.hips = Vector3(4 * bp.y * sp, -sin(ph) * 6 * fw * sp, -3 * sd); p.coat = Vector3(30 * bp.y * sp + sin(ph * 2) * 4 * sp + 2, 0, 16 * sd)
	_mix(p, AIM, smoothstep(0, 1, aim))
	var u := _u("shoot"); if u >= 0: var k := pow(1 - u, 2.0); p["arm.r"] += Vector3(-15 * k, 0, 0); p["hand.r"] = Vector3(-16 * k, 0, 0); p.chest += Vector3(-5 * k, 0, 0)
	u = _u("reload"); if u >= 0: var k := _bell(u); _mix(p, { "arm.r" = Vector3(-46, 14, 0), "fore.r" = Vector3(-62, 20, 0), "hand.r" = Vector3(-22, 0, 24), "arm.l" = Vector3(-42, -30, 0), "fore.l" = Vector3(-74 - 14 * sin(u * 18), -26, 0), head = Vector3(16, 8, 0) }, minf(1, k * 1.6))
	u = _u("cast"); if u >= 0: _mix(p, { chest = Vector3(-6, 22, 0), "arm.l" = Vector3(-96, 8, 8), "fore.l" = Vector3(-10, 0, 0), "hand.l" = Vector3(-46, 0, 0), "arm.r" = Vector3(18, 0, -22), head = Vector3(-6, -14, 0) }, minf(1, _bell(u) * 1.7))
	for n in ["melee", "melee2"]: # preparação, corte rápido, retorno
		u = _u(n); if u < 0: continue
		var c := smoothstep(.16, .46, u); var s := 1.0 if n == "melee" else -1.0; var w := minf(1, minf(u * 9, (1 - u) * 4)); _mix(p, { chest = Vector3(10 * c, lerpf(-48, 46, c) * s, 0), head = Vector3(0, lerpf(34, -28, c) * s, 0), "arm.r" = Vector3(lerpf(-112, -62, c), lerpf(-58, 62, c) * s, 0), "fore.r" = Vector3(lerpf(-62, -8, c), 0, 0), "hand.r" = Vector3(lerpf(-30, 24, c), 0, 0), "arm.l" = Vector3(12, 0, 26) }, w)
	u = _u("hit"); if u >= 0: var k := _bell(u); p.chest += Vector3(-20 * k, 14 * k, 0); p.head += Vector3(-16 * k, 0, 0)
	u = _u("dodge"); if u >= 0: var k := minf(1, _bell(u) * 1.6); _mix(p, { chest = Vector3(40, 0, 0), head = Vector3(-26, 0, 0), hips = Vector3(14, 0, 0), "leg.l" = Vector3(-74, 0, 0), "shin.l" = Vector3(84, 0, 0), "leg.r" = Vector3(30, 0, 0), "shin.r" = Vector3(44, 0, 0), "arm.l" = Vector3(38, 0, 18), "arm.r" = Vector3(34, 0, -18), coat = Vector3(52, 0, 0) }, k); y -= .26 * k
	u = _u("death"); var fall := 0.0
	if u >= 0: fall = smoothstep(.1, .85, u); _mix(p, { chest = Vector3(-10, 0, 8), head = Vector3(-20, 24, 0), "leg.l" = Vector3(-28, 0, 6), "shin.l" = Vector3(46, 0, 0), "leg.r" = Vector3(-6, 0, -8), "shin.r" = Vector3(10, 0, 0), "arm.l" = Vector3(-30, 0, 58), "arm.r" = Vector3(-20, 0, -66), coat = Vector3.ZERO }, fall)
	body.position = Vector3(0, y + .14 * fall, 0); body.rotation.x = -PI / 2 * fall; body.set_raw(p, 420.0)
	for n in acts.keys(): acts[n][0] += dt; if acts[n][0] >= acts[n][1] and n != "death": acts.erase(n)
	if blade.visible and not acts.has("melee") and not acts.has("melee2"): blade.visible = false; gun.visible = true

func tint(c: Color) -> void: body.mat.set_shader_parameter("add_col", Vector3(c.r, c.g, c.b))
func core_color(c: Color, e: float) -> void: core.material_override = Mats.glow(c, snappedf(e, .5)); core_light.light_color = c; core_light.light_energy = .35 * e
