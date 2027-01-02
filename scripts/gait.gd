class_name Gait extends RefCounted
## Locomoção por cima das poses: passos com o pé plantado, voo inclinado, de quatro e tecido com inércia.
## Tudo sai do deslocamento real do corpo, então nada desliza quando o fantasma muda de velocidade.

signal stepped(heavy: float)
## modo | crouch: joelho dobrado | bob: sobe e desce | sway: joga o peso | roll: quadril | lift: altura do pé | arm: balanço | lean: corre inclinado | cad: tamanho da passada
const STYLE := {
	crianca = { m = "walk", crouch = .03, bob = .050, sway = .035, roll = 7.0, lift = .22, arm = 30.0, lean = 12.0, cad = 1.10, w = .3 },
	carcereiro = { m = "fly", lean = 4.5, bank = 4.0, hov = .04, arm = 3.0 },
	imitador = { m = "walk", crouch = .10, bob = .030, sway = .030, roll = 5.0, lift = .15, arm = 27.0, lean = 15.0, cad = 1.10, w = .4 },
	devorador = { m = "fly", lean = 4.0, bank = 3.5, hov = .05, arm = 3.0 },
	infernal = { m = "fly", lean = 6.0, bank = 5.0, hov = .05, arm = 4.0 },
	sem_rosto = { m = "fly", lean = 4.2, bank = 3.0, hov = .03, arm = 6.0 },
	amortalhado = { m = "fly", lean = 6.0, bank = 6.0, hov = .05, arm = 5.0 },
	bruxa = { m = "fly", lean = 6.5, bank = 6.5, hov = .07, arm = 4.0 },
	ceifador = { m = "fly", lean = 6.5, bank = 5.0, hov = .05, arm = 4.5 },
	necromante = { m = "fly", lean = 5.5, bank = 5.5, hov = .05, arm = 4.0 },
	bride = { m = "fly", lean = 6.0, bank = 6.5, hov = .05, arm = 5.0 },
	cirurgiao = { m = "fly", lean = 4.0, bank = 4.0, hov = .05, arm = 2.0 },
	sineiro = { m = "fly", lean = 4.0, bank = 6.0, hov = .12, arm = 3.0 },
	mae = { m = "fly", lean = 3.0, bank = 2.5, hov = .09, arm = 2.0 },
	observer = { m = "fly", lean = 4.5, bank = 5.0, hov = .07, arm = 4.5 },
	rastejante = { m = "crawl" },
}
const D2R := PI / 180.0
var s: SpectreModel
var sk: Skeleton3D
var c: Dictionary
var mode := ""
var add := {}             # graus somados à pose
var off := Vector3.ZERO   # deslocamento do quadril
var air := 0.0            # pernas soltas no ar
var sink := 0.0           # ajoelha
var kick := 0.0           # esperneia
var vel := Vector3.ZERO   # velocidade do corpo no mundo, suavizada
var lv := Vector3.ZERO    # a mesma, vista do corpo
var acc := Vector3.ZERO
var yr := 0.0
var ph := randf()
var mv := 0.0
var run := 0.0
var t := randf() * 20
var ak := 1.0
var lp := Vector3.INF
var ly := 0.0
var dir := Vector3(0, 0, 1)
var dn := [true, true]
var hips := -1
var rest := {}            # posição de cada osso em relação ao pai
var legs := []            # {leg, shin, foot, o: quadril→coxa, a: coxa, b: canela, f: pé no modelo, n: nome}
var chains := []          # {par, at, bones, seg, p, q, side}
var sz := 1.0
var staff := false         # segura a foice na mão direita: fica de pé

func _init(m: SpectreModel, k: String) -> void:
	s = m; sk = m.skel; c = STYLE[k]; mode = c.m; hips = s.bones.hips
	for b in s.bones: rest[b] = sk.get_bone_rest(s.bones[b]).origin
	for n in (["1.l", "3.r", "1.r", "3.l"] if mode == "crawl" else [".l", ".r"]):
		if not s.bones.has("foot" + n): continue
		var o: Vector3 = rest["leg" + n]; var a: Vector3 = rest["shin" + n]; var b: Vector3 = rest["foot" + n]
		legs.append({ leg = s.bones["leg" + n], shin = s.bones["shin" + n], foot = s.bones["foot" + n], o = o, a = a, b = b, f = rest.hips + o + a + b, n = n, e = Vector3.ZERO, w = Vector3.INF, from = Vector3.ZERO, u = 1.0 })
	for n in s.bones:
		if not (n.begins_with("c.") and n.ends_with(".1")): continue
		var bs := [s.bones[n]]; var i := 2
		while s.bones.has(n.trim_suffix("1") + str(i)): bs.append(s.bones[n.trim_suffix("1") + str(i)]); i += 1
		var seg: Vector3 = rest[n.trim_suffix("1") + "2"]; var p := []; var q := []; for j in bs.size(): p.append(Vector3.ZERO); q.append(Vector3.ZERO)
		chains.append({ par = sk.get_bone_parent(bs[0]), at = rest[n], bones = bs, seg = seg, len = seg.length(), p = p, q = q, g = n.substr(2, 2), side = Vector3(rest[n].x, 0, rest[n].z).normalized(), n = float(chains.size()), fresh = true })
	for n in s.bones.keys(): if n.begins_with("c."): s.bones.erase(n) # o tecido não entra nas molas das poses
	sz = rest.hips.y; staff = k == "ceifador"

static func has(k: String) -> bool: return STYLE.has(k)

## Mede o movimento real. Teletransporte não conta como velocidade.
func sense(dt: float) -> void:
	t += dt; var g := s.get_global_transform_interpolated() if s.is_inside_tree() else s.transform; var p := g.origin; var b := g.basis.orthonormalized(); var y := atan2(b.z.x, b.z.z)
	if lp == Vector3.INF or p.distance_to(lp) > maxf(.9, dt * 22): lp = p; ly = y; vel = Vector3.ZERO; acc = Vector3.ZERO; _loose()
	var v := (p - lp) / dt; var k := 1 - exp(-dt * 14); var nv := vel.lerp(v, k); acc = acc.lerp((nv - vel) / dt, 1 - exp(-dt * 7)); vel = nv; yr = lerpf(yr, clampf(wrapf(y - ly, -PI, PI) / dt, -9, 9), 1 - exp(-dt * 9)); lp = p; ly = y
	lv = b.inverse() * vel / maxf(.01, g.basis.get_scale().x); ak = lerpf(ak, 1.0 if s.stiff < 100 else .2, 1 - exp(-dt * 9))

func _loose() -> void:
	for h in chains: h.fresh = true
	for l in legs: l.w = Vector3.INF; l.e = Vector3.ZERO; l.u = 1.0

func layer(dt: float) -> void:
	add.clear(); off = Vector3.ZERO
	match mode:
		"walk": _walk(dt)
		"fly": _fly()
		"crawl": _crawl_body()

## Balanço do corpo no passo. `ph` é a passada: o pé esquerdo pisa em 0, o direito em meio.
func _walk(dt: float) -> void:
	var L: float = legs[0].a.length() + legs[0].b.length(); var v := Vector2(lv.x, lv.z).length(); var turn := absf(yr) * .22 if v < 1.0 else 0.0
	if v > .25: dir = dir.lerp(Vector3(lv.x, 0, lv.z) / v, 1 - exp(-dt * 10)).normalized()
	run = lerpf(run, smoothstep(1.7 * L, 4.6 * L, v), 1 - exp(-dt * 8)); mv = lerpf(mv, maxf(smoothstep(.06, .55, v), smoothstep(.1, .5, turn) * .55) * (1 - air), 1 - exp(-dt * 10))
	var st: float = L * lerpf(1.15, 2.25, run) * c.cad * lerpf(.55, 1.0, smoothstep(0, 1.1 * L, v)); ph = fposmod(ph + minf(maxf(v / st, turn), 4.6) * dt, 1.0)
	var duty := lerpf(.62, .40, run); var S := duty * st; var h0: float = rest.hips.y + legs[0].o.y - legs[0].f.y; var w := TAU * ph; var mid := TAU * (ph - duty * .5)
	var lat := absf(legs[0].f.x - legs[0].o.x) + c.sway * L as float; var need := h0 - sqrt(maxf(.05, pow(.985 * L, 2) - pow(S * .5, 2) - lat * lat)); var low := maxf(L * c.crouch * (.5 + .5 * mv), need * mv) + sink * L
	off = Vector3((c.sway * L * cos(mid)) * mv + sin(t * .7) * .012 * L * (1 - mv), -low - c.bob * L * (1 + cos(2 * (w - lerpf(.06, duty * .5, run) * TAU))) * .5 * mv * (1 + run * .7) + sin(t * 1.9) * .004 * L, 0)
	var r: float = c.roll * mv; var k := mv * ak; var lean: float = c.lean * run + clampf(acc.dot(vel.normalized()) if v > .2 else 0.0, -12, 12) * .55; var fw := clampf(dir.z, -1, 1)
	var yaw := -7.0 * cos(w) * mv * fw * (1 + .5 * run)
	add.hips = Vector3(lean * .35 * fw, yaw, r * cos(mid) - lean * .3 * dir.x)
	add.chest = Vector3(lean * .65 * fw + 2.0 * cos(2 * w) * k + sin(t * 1.9) * 1.2, -yaw * 2.1, -r * 1.5 * cos(mid) - clampf(yr, -4, 4) * 2.0 * mv)
	add.head = Vector3(-lean * .75 * fw - 1.5 * cos(2 * w - .6) * k, yaw * .9 + clampf(yr, -5, 5) * 3.0, r * .5 * cos(mid))
	var A: float = c.arm * (1 + .7 * run) * k * (fw if absf(fw) > .3 else .3)
	for q in [[".l", 1.0], [".r", -1.0]]:
		var a := cos(w - .35) * q[1] as float; add["arm" + q[0]] = Vector3(a * A + 20 * k * (1 - .5 * run), 0, 3.0 * run * q[1]); add["fore" + q[0]] = Vector3(-A * (.30 + .55 * maxf(0, -cos(w - .75) * q[1])) + (12 - 34 * run) * k, 0, 0); add["hand" + q[0]] = Vector3(-A * .35 * cos(w - 1.2) * q[1], 0, 0); add["fing" + q[0]] = Vector3(-14 - 8 * sin(t * 1.3 + q[1]), 0, 0)

## Voo: o corpo cai para onde vai, faz a curva de lado e os braços ficam para trás.
func _fly() -> void:
	var fw := clampf(lv.z * c.lean, -15, 30); var sd := clampf(lv.x * c.bank, -17, 17); var k := ak; var turn := clampf(yr * 3.2, -12, 12); var ax := clampf((s.global_basis.inverse() * acc).z if s.is_inside_tree() else 0.0, -16, 16) * .55
	off = Vector3(sin(t * .83) * .6, sin(t * 1.55) + .5 * sin(t * 2.3 + 1), cos(t * .71) * .4) * c.hov; fw += ax * .6
	add.hips = Vector3(fw * .62, 0, -sd * .6 - turn * .5); add.chest = Vector3(fw * .30 + sin(t * 1.4) * 1.5, turn * .5, -sd * .35 - turn * .3); add.head = Vector3(-fw * .80, turn * .8, sd * .7 + turn * .5)
	for q in [[".l", 1.0], [".r", -1.0]]:
		var d := clampf(lv.z * c.arm, -12, 34) * k; var i: float = q[1]; add["arm" + q[0]] = Vector3(d + sin(t * 1.25 + i) * 3.5, 0, (absf(d) * .22 + 2.5 * sin(t * .9 + i * .7)) * i - sd * .25); add["fore" + q[0]] = Vector3(-d * .25 + sin(t * 1.25 + i - .9) * 4.5, 0, 0); add["hand" + q[0]] = Vector3(d * .45 + sin(t * 1.25 + i - 1.7) * 7.0, 0, 0); add["fing" + q[0]] = Vector3(-10 + sin(t * 1.25 + i - 2.4) * 11.0 - (20 if k < .6 else 0), 0, 0)
		add["leg" + q[0]] = Vector3(clampf(lv.z * 2, -10, 9) + 2 + sin(t * 1.1 + i * 1.3) * 5, 0, 0); add["shin" + q[0]] = Vector3(8 + clampf(lv.z * 2, 0, 9) + sin(t * 1.1 + i * 1.3 - .8) * 6, 0, 0); add["foot" + q[0]] = Vector3(34, 0, 0)

func _crawl_body() -> void:
	var v := Vector2(lv.x, lv.z).length(); var g := smoothstep(.2, 1.5, v); var q := t * (3 + v * 2.2)
	off = Vector3(sin(q * .5) * .03 * g, -.06 - sink + sin(q) * .025 * g + sin(t * 1.7) * .015, 0); add.hips = Vector3(clampf(-acc.dot(s.global_basis.z) * .5, -9, 9), sin(q * .5) * 4 * g, -clampf(lv.x, -3, 3) * 2.5 + sin(q * .5) * 2.5 * g); add.chest = Vector3(sin(q) * 2 * g, clampf(yr, -4, 4) * 3, 0); add.head = Vector3(sin(t * 2.1) * 4, clampf(yr, -4, 4) * 5 + sin(t * 1.1) * 7, sin(t * 1.3) * 5); add.tail = Vector3(sin(q - 1.2) * 5 * g + sin(t * 1.5) * 4, -sin(q * .5 - 1) * 8 * g, 0)

## Depois das poses: pernas por cinemática inversa e tecido.
func solve(dt: float) -> void:
	sk.set_bone_pose_position(hips, rest.hips + off)
	if legs and mode != "fly":
		var hq := sk.get_bone_pose_rotation(hips); var hp: Vector3 = rest.hips + off
		if mode == "walk": _steps(hq, hp)
		else: _paws(dt, hq, hp)
	if staff: var h: int = s.bones["hand.r"]; var up := sk.get_bone_global_pose(sk.get_bone_parent(h)).basis.get_rotation_quaternion().inverse() * Quaternion.from_euler(Vector3(5 + lv.z * 1.5 + 2 * sin(t * 1.2), 0, 2 * sin(t * .9)) * D2R); sk.set_bone_pose_rotation(h, sk.get_bone_pose_rotation(h).slerp(up, smoothstep(.25, .95, ak)))
	if chains: _cloth(dt)

func _ik(l: Dictionary, hq: Quaternion, hp: Vector3, tg: Vector3, pole: Vector3, fq: Quaternion) -> void:
	var j: Vector3 = hp + hq * (l.o as Vector3); var d := tg - j; var a: float = l.a.length(); var b: float = l.b.length(); var D := clampf(d.length(), absf(a - b) + .02, (a + b) * .998); var n := d.normalized()
	var x := (a * a - b * b + D * D) / (2 * D); var y := sqrt(maxf(0, a * a - x * x)); var k := (pole - n * pole.dot(n)).normalized() * y + n * x
	var q1 := Quaternion((l.a as Vector3).normalized(), k.normalized()); var q2 := Quaternion((l.b as Vector3).normalized(), (n * D - k).normalized())
	sk.set_bone_pose_rotation(l.leg, hq.inverse() * q1); sk.set_bone_pose_rotation(l.shin, q1.inverse() * q2); sk.set_bone_pose_rotation(l.foot, q2.inverse() * fq)

func _steps(hq: Quaternion, hp: Vector3) -> void:
	var gt := s.get_global_transform_interpolated() if s.is_inside_tree() else s.transform; var inv := gt.affine_inverse()
	var L: float = legs[0].a.length() + legs[0].b.length(); var v := Vector2(lv.x, lv.z).length(); var duty := lerpf(.62, .40, run); var S: float = duty * L * lerpf(1.15, 2.25, run) * c.cad * lerpf(.55, 1.0, smoothstep(0, 1.1 * L, v)); if v < .25: S *= smoothstep(.02, .25, v)
	for i in 2:
		var l: Dictionary = legs[i]; var p := fposmod(ph + .5 * i, 1.0); var x := 0.0; var y := 0.0; var toe := 0.0; var on := p < duty
		if on: # pé no chão: anda para trás na velocidade exata do corpo; no fim, o calcanhar sobe
			var q := p / duty; x = .5 - q; toe = 34 * smoothstep(.68, 1, q) - 14 * (1 - smoothstep(0, .16, q)); y = .10 * L * smoothstep(.68, 1, q)
		else:
			var q := (p - duty) / (1 - duty); x = -.5 + q * q * (3 - 2 * q); y = c.lift * (1 + run * 1.1) * L * pow(sin(PI * q), .8) + .10 * L * (1 - smoothstep(0, .45, q)); toe = lerpf(34, -14, smoothstep(.1, .85, q)) + 20 * run * sin(PI * q)
		if on and not dn[i] and mv > .35 and air < .3: stepped.emit(c.w * (1 + run))
		var sd := 1.0 if i == 0 else -1.0; var g: Vector3 = l.f + dir * (x * S * mv) + Vector3.UP * y * mv; if on: # preso ao ponto do chão onde pisou, mesmo nas curvas
			if not dn[i] or l.w == Vector3.INF: l.w = gt * (g + l.e * .3)
			var e: Vector3 = inv * (l.w as Vector3) - g; e.y = 0; l.e = e.limit_length(.32 * L) * smoothstep(.1, .4, mv)
			g += l.e
		else: g += l.e * (1 - smoothstep(0, .8, (p - duty) / (1 - duty)))
		dn[i] = on; g.z -= sink * L * (.55 if i else -.15); if i and sink > 0: g.y += sink * L * .25; toe += 60 * sink
		var fq := Quaternion.from_euler(Vector3(toe * mv * clampf(dir.z + .15, -1, 1), sd * 8, 0) * D2R)
		if air > .01: # pendurado ou saltando
			var j: Vector3 = hp + hq * (l.o as Vector3); var e := j + Vector3(l.f.x - j.x, -L * (.90 - .10 * i), -clampf(lv.z * .05, -.3, .5) * L - .08 * L) + Vector3(.10 * cos(t * 7 + i), .16 * maxf(0, sin(t * 11 + i * 2.4)), .30 * sin(t * 9 + i * PI)) * kick * L; g = g.lerp(e, air); fq = fq.slerp(Quaternion(Vector3.RIGHT, .7), air)
		_ik(l, hq, hp, g, Vector3(sd * .22, 0, 1), fq)

## De quatro: cada mão e pé fica preso a um ponto do chão e só sai quando ficou para trás; em diagonal, dois de cada vez.
func _paws(dt: float, hq: Quaternion, hp: Vector3) -> void:
	var g := s.get_global_transform_interpolated() if s.is_inside_tree() else s.transform; var inv := g.affine_inverse(); var v := vel.length(); var dur := clampf(.30 / maxf(v, .1), .075, .20); var fl := Vector3(vel.x, 0, vel.z)
	var busy := [false, false]; for i in legs.size(): if legs[i].u < 1: busy[i / 2] = true
	var far := [0.0, 0.0]
	for i in legs.size():
		var l: Dictionary = legs[i]; var hm: Vector3 = g * (l.f as Vector3); if l.w == Vector3.INF or l.w.distance_to(hm) > 1.6: l.w = hm; l.u = 1.0
		if l.u >= 1: far[i / 2] = maxf(far[i / 2], l.w.distance_to(hm + fl * dur * .5))
	var who := 0 if far[0] > far[1] else 1; var lim := .16 + .05 * minf(v, 4)
	if not busy[0] and not busy[1] and far[who] > lim: for i in 2: var l: Dictionary = legs[who * 2 + i]; l.u = -.12 * i; l.from = l.w
	for i in legs.size():
		var l: Dictionary = legs[i]; var hm: Vector3 = g * (l.f as Vector3); var up := 0.0
		if l.u < 1:
			var was: float = l.u; l.u = minf(1, l.u + dt / dur); var q := smoothstep(0, 1, l.u); l.w = (l.from as Vector3).lerp(hm + fl * dur * 1.3, q); up = sin(PI * clampf(l.u, 0, 1)) * .30
			if was < 1 and l.u >= 1 and i % 2 == 0: stepped.emit(.5)
		if s.pose.has("leg" + l.n): continue # a pose manda nesta pata
		var tg: Vector3 = inv * (l.w as Vector3); tg.y = l.f.y + up
		if air > .01: tg = tg.lerp(hp + hq * ((l.f - rest.hips) * Vector3(.8, .55, .9) + Vector3(0, .12 * sin(t * 13 + i * 2) * (1 + 2 * kick), 0)), air)
		var out := Vector3(l.a.x, 0, l.a.z).normalized(); _ik(l, hq, hp, tg, Vector3.UP * 1.0 + out * .45, Quaternion.IDENTITY)

## Tecido, véu, mangas e cauda: pontos com inércia no mundo, puxados de volta à forma e segurados por um cone.
func _cloth(dt: float) -> void:
	var g := (s.get_global_transform_interpolated() if s.is_inside_tree() else s.transform) * sk.transform; var gi := g.basis.orthonormalized(); var sc := g.basis.get_scale().x; var last := -1; var pw := Transform3D.IDENTITY; var pb := Basis.IDENTITY; var spd := vel.length(); var legq := [0.0, 0.0]
	if mode == "walk": for i in 2: var d: Vector3 = sk.get_bone_pose_rotation(legs[i].leg) * (legs[i].a as Vector3).normalized(); legq[i] = d.z
	var flut := (.010 + .012 * minf(spd, 5)) * sz; var e1 := exp(-dt * 3.0)
	for h in chains:
		if h.par != last: last = h.par; pw = g * sk.get_bone_global_pose(last); pb = pw.basis.orthonormalized()
		var o: Vector3 = pw * (h.at as Vector3); var b := pb; var len: float = h.len * sc; var tail: bool = h.g == "tl"; var K: float = 85.0 if h.g == "sk" else 60.0
		for j in h.bones.size():
			var r: Vector3 = b * (h.seg as Vector3) * sc
			if h.g == "sk" and mode == "walk" and j == 0: # a coxa empurra o pano da frente e o de trás
				var w := clampf(.5 + h.side.x * .8, 0, 1); var z: float = legq[0] * w + legq[1] * (1 - w); var push := maxf(0, z * signf(h.side.z)) * absf(h.side.z) * signf(h.side.z) + z * .25; r = (r + gi.z * push * len * .85).normalized() * len
			if tail: r += gi.x * sin(t * 2.3 - j * .9) * (.05 + .05 * j) * len + gi.z * sin(t * 1.7 - j * .8) * .05 * len
			r = (r + Vector3.DOWN * len * .18).normalized() * len; var tg := o + r; var x: Vector3 = h.p[j]
			if h.fresh: x = tg; h.q[j] = vel
			else:
				var u: Vector3 = h.q[j]; u *= e1; u += (tg - x) * K * dt; u = u.lerp(vel, 1 - exp(-dt * 5.5)); var a: float = t * (4.2 + spd * .7) - j * 1.3 + h.n * 2.1; u += (gi.x * sin(a) + gi.z * cos(a * .83)) * flut * K * dt; h.q[j] = u; x += u * dt
			var f := (x - o).normalized(); var ca := f.dot(r) / len; var lim := .62 if h.g != "tl" else .45 # cone: nunca vira do avesso
			if ca < lim: var side := (f - r / len * ca).normalized(); f = r / len * lim + side * sqrt(1 - lim * lim); h.q[j] = (h.q[j] as Vector3).lerp(vel, .3)
			x = o + f * len; h.p[j] = x
			var q := Quaternion((h.seg as Vector3) / (h.len as float), (b.inverse() * f).normalized()); sk.set_bone_pose_rotation(h.bones[j], q); b = b * Basis(q); o = x
		h.fresh = false
