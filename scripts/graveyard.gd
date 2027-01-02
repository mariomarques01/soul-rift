class_name Graveyard extends Node3D
## O cemitério: três corredores entre covas, sem cerca. Os mortos saem da terra enquanto o caçador atravessa.
## Coordenadas locais: a praça do Coveiro fica na origem; o caçador chega pelo sul (z = 76) e anda para o norte.

const LANES := [-9.6, 0.0, 9.6]
const LANE_W := 1.75       # meia largura do corredor
const ROWS := 4            # covas por quadra
const PITCH := 2.7
const BLOCK := 13.2        # quadra + travessa
const Z0 := 20.0           # começo das covas
const START := Vector3(0, 0, 76)
const AREA := Rect2(-16.5, -17.0, 33.0, 97.0)
const DOOR := Vector3(0, 0, -16.3) # boca da cripta
const ZONES := [66.0, 53.0, 40.0, 27.0] # onde cada leva desperta
const DEEP := 1.5
const LIT := Color(.28, 1.0, .60)
const WARM := Color(1, .6, .3)

var m: Mission
var rng := RandomNumberGenerator.new()
var tombs: Array = []      # covas que se abrem: {pos, yaw, node, lid, slab, used}
var lamps: Array = []
var next := 0              # próxima leva
var alive := 0
var busy := false          # há uma leva em pé
var woke := false          # o Coveiro já levantou
var idle := 2.5
var bell := 5.0
var mood := 0.0
var fog_wall: Node3D
static var _kit := {}

static func build(mission: Mission, at: Vector3) -> Graveyard:
	var g := Graveyard.new(); g.m = mission; g.position = at; mission.add_child(g); g._make(); return g

# ---- cenário
func _make() -> void:
	rng.seed = 5; var plots := []
	for b in 4:
		for r in ROWS:
			for l in LANES: for s in [-1, 1]: plots.append({ x = l + s * (LANE_W + 1.3), z = Z0 + 1.35 + b * BLOCK + r * PITCH, side = s, block = b })
	# em cada quadra, as covas que vão se abrir: as mais perto do corredor central e algumas dos lados
	for b in 4:
		var c: Array = plots.filter(func(p): return p.block == b and absf(p.x) < 4); var o: Array = plots.filter(func(p): return p.block == b and absf(p.x) > 4 and absf(p.x) < 9)
		for a in [c, o]: for i in range(a.size() - 1, 0, -1): var j := rng.randi() % (i + 1); var sw: Dictionary = a[i]; a[i] = a[j]; a[j] = sw
		for p in c.slice(0, 5) + o.slice(0, 2): p.hole = true
	_ground(plots); _graves(plots); _trees(); _plaza(); _lights(); _mist()
	var l := DirectionalLight3D.new(); l.light_color = Color(.62, .76, 1); l.light_energy = 1.0; l.rotation = Vector3(-.75, PI - .4, 0); l.shadow_enabled = Game.opt.quality > 0; l.directional_shadow_max_distance = 34; l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; add_child(l)

## Chão recortado em volta das covas abertas: dá para ver o caixão lá embaixo.
func _ground(plots: Array) -> void:
	Mats.collider(Vector3(150, 1, 190), Vector3(0, -.5, 30), self); var soil := Mats.room(4, Color(.060, .072, .055), Color(.125, .11, .09)); var path := Mats.room(3, Color(.10, .105, .115), Color(.17, .17, .18)); var wall := Mats.room(4, Color(.055, .040, .030), Color(.10, .075, .055))
	var xs := [-70.0, -20.0, 20.0, 70.0]
	for l in LANES: for v in [-LANE_W - 2.3, -LANE_W - .3, -LANE_W, LANE_W, LANE_W + .3, LANE_W + 2.3]: xs.append(l + v)
	xs.sort()
	for k in 7: # faixas separadas: cada uma só recebe as luzes por perto
		var a: float = [-60.0, -17.0, Z0 - 1.5][k] if k < 3 else Z0 - 1.5 + (k - 2) * BLOCK; var b: float = [-17.0, Z0 - 1.5, Z0 - 1.5 + BLOCK][k] if k < 3 else a + BLOCK
		if k == 6: b = 120
		var hs := plots.filter(func(p): return p.has("hole") and p.z > a and p.z < b); var zs := [a, b]
		for p in hs: for v in [p.z - .56, p.z + .56]: if not v in zs: zs.append(v)
		if k >= 2: for q in range(1, int((b - a) / 4)): zs.append(a + q * 4.0 + .013)
		zs.sort(); var sf := [SurfaceTool.new(), SurfaceTool.new(), SurfaceTool.new()]; var used := [false, false, false]
		for s in sf: s.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in xs.size() - 1:
			for j in zs.size() - 1:
				var c := Vector2(xs[i] + xs[i + 1], zs[j] + zs[j + 1]) / 2; if hs.any(func(p): return absf(c.x - p.x) < 1 and absf(c.y - p.z) < .56): continue
				var road: bool = c.y > Z0 - 1.5 and c.y < 84 and LANES.any(func(l): return absf(c.x - l) < LANE_W); var w := int(road); used[w] = true; _quad(sf[w], Vector3(xs[i], 0, zs[j]), Vector3(xs[i + 1] - xs[i], 0, 0), Vector3(0, 0, zs[j + 1] - zs[j]), Vector3.UP)
		for p in hs:
			used[2] = true; var x0: float = p.x - 1.0; var z0: float = p.z - .56; var d := Vector3(0, -DEEP, 0)
			_quad(sf[2], Vector3(x0, 0, z0), Vector3(2, 0, 0), d, Vector3.BACK); _quad(sf[2], Vector3(x0, 0, z0 + 1.12), Vector3(2, 0, 0), d, Vector3.FORWARD); _quad(sf[2], Vector3(x0, 0, z0), Vector3(0, 0, 1.12), d, Vector3.RIGHT); _quad(sf[2], Vector3(x0 + 2, 0, z0), Vector3(0, 0, 1.12), d, Vector3.LEFT); _quad(sf[2], Vector3(x0, -DEEP, z0), Vector3(2, 0, 0), Vector3(0, 0, 1.12), Vector3.UP)
		for q in 3: if used[q]: Mats.mesh(sf[q].commit(), [soil, path, wall][q], Vector3.ZERO, self).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
static func _quad(s: SurfaceTool, o: Vector3, u: Vector3, v: Vector3, n: Vector3) -> void:
	var a := [o, o + u, o + u + v, o, o + u + v, o + v]; if u.cross(v).dot(n) > 0: a = [o, o + u + v, o + u, o, o + v, o + u + v]
	for p in a: s.set_normal(n); s.add_vertex(p)

## Repete um modelo pronto numa só chamada de desenho.
func _many(n: String, xf: Array, tint: Color) -> void:
	if xf.is_empty(): return
	var o := Mats.prop(n, self, Vector3.ZERO, 0, 1, false, tint); var src: MeshInstance3D = o.find_children("*", "MeshInstance3D", true, false)[0] if not o is MeshInstance3D else o; _multi(src.mesh, src.get_surface_override_material(0), xf); o.queue_free()
func _multi(me: Mesh, mat: Material, xf: Array, shadow := true) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = me; mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i])
	var i := MultiMeshInstance3D.new(); i.multimesh = mm; i.material_override = mat; if not shadow: i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(i)

func _graves(plots: Array) -> void:
	var kinds := ["grave_A", "grave_B", "gravestone", "gravemarker_A", "grave_A_destroyed"]; var stone := Mats.room(4, Color(.15, .16, .18), Color(.30, .31, .35)); var dirt := Mats.room(4, Color(.085, .062, .045), Color(.15, .115, .085)); var wood := Mats.solid(Color(.16, .085, .05), .7)
	for b in 4:
		var hd := {}; var mounds := []; var slabs := []; var boxes := []; var kerb := []
		for k in kinds: hd[k] = []
		for p in plots.filter(func(q): return q.block == b):
			var k: String = kinds[rng.randi() % 5]; var yaw: float = -PI / 2 * p.side; var hx: float = p.x + p.side * 1.28; var at := Vector3(p.x, 0, p.z)
			hd[k].append(Transform3D(Basis(Vector3.UP, yaw + rng.randf_range(-.09, .09)).rotated(Vector3.BACK, rng.randf_range(-.07, .07)).scaled(Vector3.ONE * (.62 if k in ["grave_A", "grave_B", "grave_A_destroyed"] else .85)), Vector3(hx, -.02, p.z))); Mats.collider(Vector3(.35, 1.15, .95), Vector3(hx, .57, p.z), self); Mats.collider(Vector3(2.1, .6, 1.2), Vector3(p.x, .3, p.z), self)
			for s in [-1, 1]: kerb.append(Transform3D(Basis.from_scale(Vector3(2.3, .16, .12)), at + Vector3(0, .05, .66 * s)))
			kerb.append(Transform3D(Basis.from_scale(Vector3(.12, .16, 1.44)), at + Vector3(-1.13 * p.side, .05, 0)))
			if p.has("hole"): _tomb(p, at, rng.randf() < .5, stone, dirt, wood); continue
			var r := rng.randf()
			if r < .45: mounds.append(Transform3D(Basis(Vector3.UP, rng.randf_range(-.06, .06)).scaled_local(Vector3(1.0, rng.randf_range(.20, .32), .52)), at))
			elif r < .8: slabs.append(Transform3D(Basis(Vector3.UP, rng.randf_range(-.03, .03)).scaled_local(Vector3(2.0, .2, 1.12)), at + Vector3.UP * .16))
			else: mounds.append(Transform3D(Basis.from_scale(Vector3(1.0, .15, .54)), at)); boxes.append(Transform3D(Basis(Vector3.UP, rng.randf_range(-.12, .12)).rotated(Vector3.BACK, rng.randf_range(-.10, .10)), at + Vector3.UP * -.12)) # caixão que a chuva desenterrou
		for k in kinds: _many(k, hd[k], Color(.55, .57, .66))
		_multi(_mound(), dirt, mounds, false); var bx := BoxMesh.new(); _multi(bx, stone, slabs); _multi(bx, stone, kerb, false); _multi(_coffin(true), wood, boxes)

## Cova com caixão de verdade, coberta por laje ou por terra.
func _tomb(p: Dictionary, at: Vector3, slab: bool, stone: Material, dirt: Material, wood: Material) -> void:
	var n := Node3D.new(); n.position = at; n.rotation.y = 0.0 if p.side > 0 else PI; add_child(n); var box := Mats.mesh(_coffin(false), wood, Vector3(0, -DEEP + .02, 0), n); box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var lid := Mats.mesh(_coffin_lid(), wood, Vector3(0, -DEEP + .50, 0), n); lid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var top: Array = []
	if slab: for s in [-1, 1]: top.append(Mats.box(Vector3(.995, .2, 1.18), stone, Vector3(.5 * s, .16, 0), n))
	else: var h := Mats.mesh(_mound(), dirt, Vector3.ZERO, n); h.scale = Vector3(1.04, .30, .60); top.append(h)
	tombs.append({ pos = at, node = n, lid = lid, top = top, slab = slab, side = p.side, used = false })

static func _mound() -> ArrayMesh: # monte de terra irregular
	if _kit.has("mound"): return _kit.mound
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_smooth_group(0)
	for i in 16: for j in 5: for q in [[i, j], [i, j + 1], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i + 1, j]]: s.add_vertex(_mp(q[0], q[1]))
	s.index(); s.generate_normals(); _kit.mound = s.commit(); return _kit.mound
static func _mp(i: int, j: int) -> Vector3:
	var r := j / 5.0; var a := TAU * i / 16; var c := Vector2(cos(a), sin(a)); c *= lerpf(1.0, 1.0 / maxf(absf(c.x), absf(c.y)), .72) * r
	return Vector3(c.x, (1 - pow(r, 2.6)) * (1 + .16 * sin(a * 3 + r * 7) * r) - .02, c.y)
const SHAPE := [Vector2(-.92, .22), Vector2(.42, .44), Vector2(.92, .27), Vector2(.92, -.27), Vector2(.42, -.44), Vector2(-.92, -.22)] # cabeça para a lápide
static func _prism(s: SurfaceTool, k: float, y0: float, y1: float, top: bool) -> void:
	for i in 6:
		var a: Vector2 = SHAPE[i] * k; var b: Vector2 = SHAPE[(i + 1) % 6] * k; var n := Vector3(a.x + b.x, 0, a.y + b.y).normalized(); var e := b - a; n = Vector3(e.y, 0, -e.x).normalized() * signf(Vector3(e.y, 0, -e.x).dot(n)); _quad(s, Vector3(a.x, y0, a.y), Vector3(e.x, 0, e.y), Vector3(0, y1 - y0, 0), n)
		if top:
			var t := [Vector3(0, y1, 0), Vector3(a.x, y1, a.y), Vector3(b.x, y1, b.y)]; 
			if (t[1] - t[0]).cross(t[2] - t[0]).y > 0: t = [t[0], t[2], t[1]]
			for v in t: s.set_normal(Vector3.UP); s.add_vertex(v)
static func _coffin(closed: bool) -> ArrayMesh:
	var k := "cof%s" % closed; if _kit.has(k): return _kit[k]
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); _prism(s, 1.0, 0, .46, false); _prism(s, .93, .05, .06, true)
	if closed: _prism(s, 1.05, .46, .54, true); _cross(s, .54)
	_kit[k] = s.commit(); return _kit[k]
static func _coffin_lid() -> ArrayMesh:
	if _kit.has("lid"): return _kit.lid
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); _prism(s, 1.05, 0, .08, true); _cross(s, .08); _kit.lid = s.commit(); return _kit.lid
static func _cross(s: SurfaceTool, y: float) -> void:
	for r in [Rect2(-.5, -.045, 1.1, .09), Rect2(.22, -.22, .09, .44)]: _quad(s, Vector3(r.position.x, y + .03, r.position.y), Vector3(r.size.x, 0, 0), Vector3(0, 0, r.size.y), Vector3.UP); _quad(s, Vector3(r.position.x, y, r.end.y), Vector3(r.size.x, 0, 0), Vector3(0, .03, 0), Vector3.BACK); _quad(s, Vector3(r.position.x, y, r.position.y), Vector3(r.size.x, 0, 0), Vector3(0, .03, 0), Vector3.FORWARD)

func _trees() -> void:
	var a := { tree_dead_large = [], tree_dead_medium = [], gravestone = [] }
	for i in 54: # nas laterais e atrás da praça, cada vez mais longe
		var s := -1 if i % 2 else 1; var d := rng.randf_range(17.5, 34); var z := rng.randf_range(-24, 88); var k: String = ["tree_dead_large", "tree_dead_medium", "gravestone", "tree_dead_large"][rng.randi() % 4]; a[k].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * (rng.randf_range(1.2, 2.2) if k != "gravestone" else 1.1)), Vector3(d * s, 0, z)))
	for i in 12: var x := rng.randf_range(-16, 16); a.tree_dead_large.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.3, 2.1)), Vector3(x + signf(x) * 5, 0, -rng.randf_range(21, 36)))); a.tree_dead_medium.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 1.6), Vector3(rng.randf_range(-16, 16), 0, rng.randf_range(83, 92))))
	for k in a: _many(k, a[k], Color(.34, .36, .46))

func _plaza() -> void:
	Mats.prop("crypt", self, Vector3(0, 0, -23), 0, 2.0, false, Color(.5, .52, .62)); for s in [-1, 1]: Mats.prop("shrine_candles", self, Vector3(14 * s, 0, 2), -PI / 2 * s, 1.3)
	var g := Mats.mesh(Mats.plane(), Mats.shader("ring", { mode = 5, color = LIT, prog = 1.0, power = .22 }), Vector3(0, .03, 0), self); g.scale = Vector3(9, 1, 9); g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 11: var a := PI + lerpf(-1.9, 1.9, i / 10.0); var d := rng.randf_range(14.6, 16); var p := Vector3(sin(a) * d, 0, cos(a) * d); if absf(p.x) > 3.5: Mats.prop(["grave_A", "grave_B", "gravestone", "gravemarker_A", "grave_A_destroyed"][i % 5], self, p, a + PI, 1.1, false, Color(.55, .57, .66))

func _lights() -> void:
	for p in [Vector3(2.9, 0, 77), Vector3(-2.2, 0, 71.5), Vector3(2.2, 0, 58.3), Vector3(-2.2, 0, 45.1), Vector3(2.2, 0, 31.9), Vector3(-3, 0, 17.6), Vector3(3, 0, 17.6), Vector3(-12, 0, -10), Vector3(12, 0, -10)]:
		Mats.prop("post_lantern", self, p, -PI / 2 * signf(p.x), 1.05); var l := Mats.omni(WARM, 2.4, 9.5, p + Vector3(-1.0 * signf(p.x), 2.6, 0), self); l.distance_fade_enabled = true; l.distance_fade_begin = 26; l.distance_fade_length = 8; lamps.append(l)

func _mist() -> void:
	for z in [-4.0, 30.0, 64.0]: for q in [[Color(.3, .42, .5), .42, .25], [Color(.2, .4, .36), .28, .7]]: var n := Mats.mesh(Mats.plane(), Mats.shader("mist", { color = q[0], amount = q[1] }), Vector3(0, q[2], z), self); n.scale = Vector3(24, 1, 24); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for q in [[Vector3(-19.5, 0, 31), PI / 2, 60.0], [Vector3(19.5, 0, 31), -PI / 2, 60.0], [Vector3(0, 0, 82.5), PI, 24.0]]: _veil(q[0], q[1], q[2], 4.2, Color(.085, .125, .16), .80)
func _veil(p: Vector3, yaw: float, w: float, ht: float, c: Color, a: float) -> Node3D:
	var n := Mats.mesh(Mats.quad(), Mats.shader("veil", { color = c, amount = a }), p + Vector3.UP * ht, self); n.rotation.y = yaw; n.scale = Vector3(w, ht, 1); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return n

# ---- travessia
func here() -> Vector3: return m.player.global_position - global_position
func tick(dt: float) -> void:
	if m.player.dead: return
	var z := here().z; mood = move_toward(mood, 1.0 if busy or woke else 0.0, dt * 1.6); bell -= dt
	for i in lamps.size(): var l: OmniLight3D = lamps[i]; l.light_color = WARM.lerp(LIT, mood); l.light_energy = (2.4 + .5 * mood) * (1 - (.10 + .45 * mood) * maxf(0, sin(m.time * (9 + i) + i * 2.1)) * (1.0 if sin(m.time * 2.3 + i) > .2 else .2))
	if woke: return
	if bell <= 0: bell = randf_range(7, 12); Sfx.play(["whisper", "knock", "creak", "cry"].pick_random(), .45, .8)
	if busy:
		for f: Foe in get_tree().get_nodes_in_group("foes"):
			var h := global_position + Vector3(clampf(here().x, -9, 9) * .6, 0, clampf(z - 2, 4, 74)); f.home = f.home.move_toward(Vector3(h.x, f.home.y, h.z), dt * 3.5) # acompanham o caçador pelos corredores
			var d := f.to_player(); if f.weak and d.length() > 4.5: f.position += d.normalized() * 2.2 * dt # enfraquecido entre as covas: deriva até dar para capturar
		if alive <= 0: busy = false; idle = 2.0; m.fighting = false; Sfx.music("loop_rift", .0); Sfx.play("reward", .5, .8); m._goal()
		return
	idle -= dt
	if next < ZONES.size():
		if z < ZONES[next]: _rouse()
		elif idle <= 0 and z - ZONES[next] > 5: idle = randf_range(3.5, 6); _wraith_pass(z)
	elif z < 11: _wake()

## Uma leva desperta: parte sai das tumbas, parte se forma na névoa do corredor.
func _rouse() -> void:
	var r: Array = m.roster; var plan: Array = [[["minion", 1], [r[0], 1]], [[r[1], 1], [r[0], 0]], [["minion", 1], ["minion", 1], [r[2], 1]], [[r[3], 1], [r[1], 0]]][next]
	if m.first_run and next == 1: plan.pop_back()
	if Game.threat >= 4 and next == 3: plan.append(["minion", 1])
	next += 1; busy = true; alive = plan.size(); m.fighting = true; m.wave = []; m.wave_alive = 1; m.wave_t = 9e9; m._goal(); Sfx.play("lock", .6, .6); Sfx.play("door_slam", .5, .7); Fx.kick(.25); Sfx.music("loop_rift", .85)
	if not m.tips.has("tomb"): m.tips.tomb = true; m.hud.toast("A terra está se mexendo. Olhe as tumbas acesas.", LIT, 4)
	var t := .2
	for q in plan: var k: String = q[0]; var tomb: bool = q[1] == 1; m.later(t, func(): (_burst(k) if tomb else _form(k))); t += 1.5

func _enlist(f: Foe) -> void: f.gone.connect(func(_f, _c): alive -= 1)
## A tumba mais bem colocada: à frente do caçador, nem colada nem longe.
func _pick() -> Dictionary:
	var p := here(); var fw := -m.player.cam.global_basis.z; fw.y = 0; fw = fw.normalized(); var b := {}; var bs := 1e9
	for t in tombs:
		if t.used: continue
		var d: Vector3 = t.pos - p; d.y = 0; var L := d.length(); if L < 2.6 or L > 17: continue
		var s := absf(L - 6.0) + (1 - fw.dot(d / L)) * 7 + randf() * 1.5; if s < bs: bs = s; b = t
	return b

func _burst(k: String) -> void:
	var t := _pick(); if t.is_empty(): _form(k); return
	t.used = true; var at: Vector3 = global_position + t.pos; var n: Node3D = t.node; m.hud.warn_from(n)
	# 1. treme, e a luz vaza pelas frestas
	var lamp := Mats.omni(LIT, 0, 6.5, Vector3(0, .2, 0), n); var glow := Mats.mesh(Mats.plane(), Mats.shader("ring", { mode = 3, color = LIT, power = 0.0 }), Vector3(0, .07, 0), n); glow.scale = Vector3(2.0, 1, 1.5); glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var gm: ShaderMaterial = glow.material_override
	Sfx.at("knock", at, 1.2, .7); Sfx.at("charge", at, .8, .6); Fx.warn(at, 1.6, 1.15, LIT); var home: Array = t.top.map(func(o): return o.position)
	var w := n.create_tween(); w.tween_method(func(v: float):
		for i in t.top.size(): t.top[i].position = home[i] + Vector3(randf_range(-1, 1) * .03, absf(sin(v * 46)) * .07 * v, randf_range(-1, 1) * .03) * (.4 + v)
		lamp.light_energy = 4.5 * v * v; gm.set_shader_parameter("power", 1.5 * v); if randf() < .2: Fx.spark(at + Vector3(randf_range(-.9, .9), .2, randf_range(-.5, .5)), LIT, .35, 1.2), 0.0, 1.0, 1.15)
	w.tween_callback(func(): _blast(t, at, lamp, gm); _rise(k, at, n))

## 2. explode: laje partida ou terra pelos ares, tampa do caixão voando, coluna de almas.
func _blast(t: Dictionary, at: Vector3, lamp: OmniLight3D, gm: ShaderMaterial) -> void:
	var n: Node3D = t.node; boom(at, 1.0)
	for i in t.top.size():
		var o: Node3D = t.top[i]
		if not t.slab: o.queue_free(); continue
		var s := signf(o.position.x); _toss(o, Vector3(.9 * s, 0, 1.25 * (1 if i % 2 else -1)), 1.5, Vector3(.5 * s, .7, 1.2 * s), .13)
	_toss(t.lid, Vector3(-1.0, 0, -1.35), 2.6, Vector3(-.35, .5, PI + .25), .22)
	var w := n.create_tween(); w.tween_property(lamp, "light_energy", 9.0, .06); w.tween_property(lamp, "light_energy", 1.1, 1.4); w.parallel().tween_method(func(v): gm.set_shader_parameter("power", v), 3.0, .7, 1.4); w.tween_interval(14); w.tween_property(lamp, "light_energy", 0.0, 3.0); w.tween_callback(lamp.queue_free)
	_wisps(n, 1.0, 8.0)
## Arremesso em arco até pousar no chão ao lado.
func _toss(o: Node3D, d: Vector3, h: float, rot: Vector3, floor_y: float) -> void:
	var a := o.position; var b := Vector3(a.x + d.x, floor_y, a.z + d.z); var r0 := o.rotation; var w := o.create_tween(); w.tween_method(func(v: float): o.position = a.lerp(b, v) + Vector3.UP * 4 * h * v * (1 - v); o.rotation = r0 + rot * v + Vector3(0, 0, TAU * v if h > 2 else 0.0), 0.0, 1.0, .75 + h * .1); w.tween_callback(func(): Sfx.at("bodyfall", o.global_position, .8, .8); Fx.kick(.12))

## Terra, pó, pedra e luz: serve às tumbas e ao Coveiro.
func boom(at: Vector3, k: float) -> void:
	Sfx.at("slam", at, 1.3, .8 / k); Sfx.at("burst", at, 1, .7); Fx.kick(.45 * k); Fx.flash(at + Vector3.UP, LIT, 9, 10 * k, .5); Fx.ring(at, LIT, 3.4 * k, .6, 1.8); Fx.ring(at, Color(.5, .45, .35), 5.0 * k, .8, .8); Fx.pillar(at, LIT, .9 * k, 6.0 * k, .95); Fx.sigil(at, LIT, 1.7 * k, 2.4); Fx.spark(at + Vector3.UP * .4, LIT, 1.5, 1.6)
	var low: bool = Game.opt.quality == 0
	for e in 2: # torrões e poeira
		var q := CPUParticles3D.new(); var qm: Mesh
		if e == 0: var bm := BoxMesh.new(); bm.size = Vector3(.11, .08, .12); qm = bm
		else: var qd := QuadMesh.new(); qd.size = Vector2(1.1, 1.1); qm = qd
		q.mesh = qm; q.one_shot = true; q.explosiveness = .95; q.amount = ([18, 7] if low else [44, 14])[e]; q.lifetime = 1.5; q.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; q.emission_box_extents = Vector3(.8, .1, .45) * k; q.direction = Vector3.UP; q.spread = 38 if e == 0 else 80; q.initial_velocity_min = (3.0 if e == 0 else .6) * k; q.initial_velocity_max = (7.5 if e == 0 else 2.2) * k; q.gravity = Vector3(0, -12 if e == 0 else .3, 0); q.damping_max = 0.0 if e == 0 else 2.0; q.scale_amount_min = .5; q.scale_amount_max = 1.7 * k; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if e == 0: q.angular_velocity_min = -400; q.angular_velocity_max = 400; q.particle_flag_rotate_y = true; q.material_override = Mats.solid(Color(.13, .095, .07), 1.0)
		else: var g := Gradient.new(); g.set_color(0, Color(.34, .30, .25, .55)); g.set_color(1, Color(.16, .20, .19, 0)); q.color_ramp = g; q.material_override = Fx.ash_mat(2)
		add_child(q); q.global_position = at + Vector3.UP * .1; q.emitting = true; q.create_tween().tween_callback(q.queue_free).set_delay(2.4)
## Fiapos verdes subindo da cova aberta.
func _wisps(n: Node3D, k: float, dur: float) -> void:
	var q := CPUParticles3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(.10, .34); q.mesh = qm; q.amount = 8 if Game.opt.quality == 0 else 18; q.lifetime = 1.8; q.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; q.emission_box_extents = Vector3(.8, .1, .4) * k; q.direction = Vector3.UP; q.spread = 10; q.gravity = Vector3(0, .5, 0); q.initial_velocity_min = .5; q.initial_velocity_max = 1.6; q.tangential_accel_min = -1.2; q.tangential_accel_max = 1.2; q.scale_amount_min = .4; q.scale_amount_max = 1.2; q.material_override = Fx.ash_mat(1); q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var g := Gradient.new(); g.set_color(0, Color(.3, 1.5, .8, .9)); g.set_color(1, Color(.05, .5, .3, 0)); q.color_ramp = g; n.add_child(q); q.position.y = -.3; var w := q.create_tween(); w.tween_interval(dur); w.tween_callback(func(): q.emitting = false); w.tween_interval(2); w.tween_callback(q.queue_free)

## 3. o morto sobe de dentro do caixão.
func _rise(k: String, at: Vector3, _n: Node3D) -> void:
	if m.over or m.player.dead: return
	var f := _spawn(k, at); _enlist(f)
	if k == "minion": f.spawn_t = 1.5; return
	f.rise = 1.5; f.spawn_t = 1.5; f.position.y = f.home.y - 2.4; f.reset_physics_interpolation(); var d := f.to_player(); f.rotation.y = atan2(d.x, d.z); if "body" in f and Wraith.P.has("scream"): f.get("body").set_pose(Wraith.P.scream, 60)
	Sfx.at("scream" if k in ["bride", "crianca", "bruxa", "sem_rosto", "rastejante", "infernal"] else "roar", at, 1, .85)
func _form(k: String) -> void: # condensa na névoa, no meio do corredor
	if m.over or m.player.dead: return
	var p := here(); var fw := -m.player.cam.global_basis.z; var z := clampf(p.z + (-7.0 if fw.z < .3 else 7.0), 14, 78); var at := global_position + Vector3(LANES.reduce(func(a, b): return a if absf(a - p.x) < absf(b - p.x) else b), 0, z); Fx.pillar(at, LIT, .7, 4, 1.0); Fx.sigil(at, LIT, 1.5, 1.6); Sfx.at("portal", at, .7, 1.3); _enlist(_spawn(k, at))
func _spawn(k: String, at: Vector3) -> Foe:
	if k != "minion": return m.spawn(k, at, at, 11)
	var f := Minion.new(); m.add_child(f); f.setup(m, m.player, at); f.home = at; f.bounds = 12; f.gone.connect(m._foe_gone); return f

## Vulto que cruza o corredor lá na frente e some: não luta, só avisa.
func _wraith_pass(z: float) -> void:
	var c := m.roster.filter(func(q): return Wraith.T.has(q) and not q in SpectreModel.SOLID); if c.is_empty(): return
	var k: String = c.pick_random()
	var b := Wraith.model(k); add_child(b); var s := 1.0 if randf() < .5 else -1.0; var zz := z - randf_range(11, 15); b.position = Vector3(4.6 * s, 0, zz); b.rotation.y = -PI / 2 * s; b.set_pose(Wraith.P.idle); var a0 = b.mat.get_shader_parameter("alpha"); var top: float = .75 * (a0 if a0 != null else 1.0); Sfx.at("whisper", b.global_position, 1, .9)
	var w := b.create_tween(); w.tween_method(func(v: float): b.position = Vector3(lerpf(4.6, -4.6, v) * s, .1 + .08 * sin(v * 12), zz); b.mat.set_shader_parameter("alpha", top * sin(PI * v)), 0.0, 1.0, 3.2); w.tween_callback(b.queue_free)

## A praça: a névoa fecha o caminho de volta e o Coveiro arrebenta a décima terceira cova.
func _wake() -> void:
	woke = true; m.player.area = Rect2(-16.5, -17, 33, 32.5); fog_wall = _veil(Vector3(0, 0, 17.2), PI, 19, .1, Color(.10, .42, .27), .95); fog_wall.create_tween().tween_method(func(v: float): fog_wall.scale.y = v; fog_wall.position.y = v, .1, 4.0, 1.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT); Sfx.play("door_slam", .8, .6)
	var at := global_position + Vector3(0, 0, -4)
	for i in 5: m.later(.28 * i, func(): Fx.kick(.15 + .08 * i); Fx.ring(at, LIT, 2.0 + i, .5, 1.2); Sfx.at("knock", at, 1.2, .6 + .05 * i); Fx.spark(at + Vector3(randf_range(-1, 1), .2, randf_range(-1, 1)), Color(.5, .45, .35), .9, .8))
	m.later(1.45, func(): boom(at, 2.0); m.wake_boss(at))
func open_crypt() -> void:
	var c := Color(1, .55, .2); var at := global_position + Vector3(0, 0, -17.5); Sfx.play("door_slam", 1.1, .5); Sfx.play("creak", 1, .5); Fx.kick(.7); Fx.flash(at + Vector3.UP * 2, c, 12, 14, 1.0); Fx.ring(at, c, 6, 1.0, 2); Mats.omni(c, 3.5, 11, Vector3(0, 2.2, -16.5), self); Soulfx.crack(m, at + Vector3(0, 0, 2), c, 3.5, 5); Soulfx.smoke(m, at, Color(.35, .28, .22), 1.3, 7, 1.8)
func open_back() -> void:
	m.player.area = AREA; if is_instance_valid(fog_wall): var w := fog_wall.create_tween(); w.tween_property(fog_wall, "scale:y", .05, 1.5); w.parallel().tween_property(fog_wall, "position:y", .05, 1.5); w.tween_callback(fog_wall.queue_free)
	mood = 0; woke = true; for l in lamps: l.light_color = WARM
