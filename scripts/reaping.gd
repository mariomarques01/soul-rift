class_name Reaping extends Node3D
## A captura: a alma é arrancada do fantasma em fiapos, sobe em espiral e implode no Soul Core.

const N := 44              # fiapos de alma
const LIGHT := Color(.30, 1.0, .68)
var p: Player
var foe: Foe
var k := 0.0               # progresso 0..1, suavizado
var hot := 0.0             # segundos desde o último puxão
var power := 0.0           # intensidade geral: entra e sai suave
var t := 0.0
var beat := 0.0
var peel := 0.0
var spill := 0.0           # depois do fim, os últimos fiapos ainda chegam à mão
var at := Vector3.ZERO
var tall := 2.0
var col := LIGHT
var screamed := false
var line := Tether.new()
var mm := MultiMesh.new()
var wisps := MultiMeshInstance3D.new()
var sig: MeshInstance3D
var sig_m: ShaderMaterial
var halo: Array = []
var lamp: OmniLight3D
var seeds: Array = []

func _ready() -> void:
	top_level = true; physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(line)
	mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = Mats.quad(); mm.instance_count = N; mm.visible_instance_count = 0; wisps.multimesh = mm; wisps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; wisps.custom_aabb = AABB(Vector3.ONE * -60, Vector3.ONE * 120); wisps.top_level = true
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.vertex_color_use_as_albedo = true; m.albedo_texture = Fx._dot(); wisps.material_override = m; add_child(wisps)
	sig_m = Mats.shader("ring", { mode = 5, color = LIGHT, power = 0.0, prog = 0.0 }); sig = Mats.mesh(Mats.plane(), sig_m, Vector3.ZERO, self); sig.visible = false
	for i in 2: var hm := Mats.shader("ring", { mode = 0, color = LIGHT, power = 0.0, prog = .92 }); var h := Mats.mesh(Mats.plane(), hm, Vector3.ZERO, self); h.visible = false; halo.append([h, hm])
	for x in [sig, halo[0][0], halo[1][0]]: x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; x.top_level = true
	lamp = Mats.omni(LIGHT, 0.0, 7.0, Vector3.ZERO, self); lamp.top_level = true; lamp.visible = false
	for i in N: seeds.append([randf(), randf() * TAU, randf_range(.55, 1.0), randf_range(.5, 1.25), randf()])

func hand() -> Vector3: return p.model.core.global_position - p.cam.global_basis.z * .10
func active() -> bool: return hot > 0

## Chamado a cada quadro em que o jogador segura CAPTURAR.
func pull(f: Foe) -> void:
	if f != foe or hot <= 0: foe = f; beat = 0; peel = .15; screamed = f.cap > .4; col = LIGHT.lerp(f.tint, .30); Sfx.play("levitate", .55, 1.5); Fx.ring(f.global_position, col, 2.6, .5, 1.5)
	hot = .14; at = f.global_position; tall = f.height; k = f.cap

func _process(dt: float) -> void:
	t += dt; hot = maxf(0, hot - dt); spill = maxf(0, spill - dt); power = move_toward(power, 1.0 if hot > 0 else 0.0, dt * (5.0 if hot > 0 else 3.5)); p.model.reap = 1.0 if hot > 0 else 0.0
	if power <= 0 and spill <= 0:
		if wisps.visible: wisps.visible = false; sig.visible = false; lamp.visible = false; for h in halo: h[0].visible = false
		line.clear(); return
	wisps.visible = true; sig.visible = true; lamp.visible = power > .01; var h := hand(); var mid := at + Vector3.UP * tall * .55; var live := is_instance_valid(foe) and foe.alive
	if live and hot > 0: at = foe.global_position; mid = foe.center() + Vector3.UP * .3 * k
	# fios: um feixe trançado que engrossa
	if power > .02 and live: line.link(h, mid, col * (.55 + .5 * k) * power, 3, .10 + .16 * k, .007 + .010 * k, true, dt); line.link(h, at + Vector3.UP * tall * .86, Color(.8, 1, .92) * .55 * power, 2, .22, .005, false, 0, true)
	else: line.clear()
	_wisps(h, mid)
	# selo no chão e anéis que sobem pelo corpo
	var gy := minf(at.y, p.global_position.y) + .06; sig.global_position = Vector3(at.x, gy, at.z); sig.scale = Vector3.ONE * lerpf(1.1, 1.9, k); sig.rotation.y = -t * (.8 + 3 * k); sig_m.set_shader_parameter("prog", clampf(.25 + k * 1.1, 0, 1.1)); sig_m.set_shader_parameter("power", power * (.8 + 1.1 * k)); sig_m.set_shader_parameter("color", col)
	for i in 2:
		var u := fmod(t * (.7 + .9 * k) + .5 * i, 1.0); var n: MeshInstance3D = halo[i][0]; n.visible = power > .02; n.global_position = at + Vector3.UP * (.15 + tall * 1.05 * u); n.scale = Vector3.ONE * lerpf(1.05, .45, u * k + u * .35); halo[i][1].set_shader_parameter("power", power * sin(PI * u) * (.5 + .9 * k)); halo[i][1].set_shader_parameter("color", col)
	lamp.global_position = mid.lerp(h, .25); lamp.light_color = col; lamp.light_energy = power * (1.6 + 4.0 * k) * (.85 + .15 * sin(t * 37))
	if hot <= 0: return
	# ritmo: batidas que aceleram, silhuetas arrancadas do corpo, câmera que fecha
	beat -= dt; peel -= dt; p.fov_k = lerpf(p.fov_k, -.75 * k, minf(1, dt * 9)); p.model.core.scale = Vector3.ONE * (1 + 1.5 * k + .25 * sin(t * 30) * k)
	if beat <= 0: beat = lerpf(.36, .11, k); Sfx.play("heart", .55 + .5 * k, 1.0 + .5 * k); Fx.kick(.06 + .16 * k); Fx.spark(h.lerp(mid, .35), col, .3)
	if peel <= 0 and live: peel = lerpf(.42, .26, k); _peel(h)
	if k > .5 and not screamed and live: screamed = true; Sfx.at("scream" if foe.id in ["bride", "crianca", "bruxa", "sem_rosto", "rastejante", "infernal"] else "roar", mid, .9, .8); Sfx.play("charge", .7, 1.25)

## Cada fiapo nasce num ponto do corpo, gira em volta do eixo e termina na palma.
func _wisps(h: Vector3, mid: Vector3) -> void:
	var cam := p.cam; var base := at + Vector3.UP * .1; var d := h - mid; var L := maxf(.3, d.length()); var ax := d / L; var s := ax.cross(Vector3.UP).normalized(); var u := s.cross(ax); var n := int(N * (.45 if Game.opt.quality == 0 else 1.0)); mm.visible_instance_count = n
	for i in n:
		var q: Array = seeds[i]; var v := fmod(q[0] + t * (.55 + .75 * k) * q[2], 1.0); var a := _path(v, q, base, h, mid, ax, s, u, L); var b := _path(minf(1, v + .055), q, base, h, mid, ax, s, u, L); var dir := b - a; var len := clampf(dir.length() * 1.15, .05, .55); dir = dir.normalized() if dir.length() > .001 else ax
		var side := dir.cross(cam.global_position - a).normalized(); var w: float = .034 * q[3] * (1.2 - .7 * v) * (1 + k); var al := smoothstep(0, .12, v) * (1 - smoothstep(.93, 1, v)) * maxf(power, minf(1, spill * 2.5)) * (.35 + .65 * k); var c := col.lerp(Color(.9, 1, .97), q[4] * .6) * al * 1.5
		mm.set_instance_transform(i, Transform3D(Basis(side * w, dir * len, side.cross(dir)), a)); mm.set_instance_color(i, Color(c.r, c.g, c.b, al))
func _path(v: float, q: Array, base: Vector3, h: Vector3, mid: Vector3, ax: Vector3, s: Vector3, u: Vector3, L: float) -> Vector3:
	var o := base + Vector3(cos(q[1]) * .34, tall * q[4], sin(q[1]) * .34); var f := v * v * (3 - 2 * v); var r: float = sin(PI * minf(1, v * 1.08)) * (.30 + .22 * k) * q[2] * minf(1, L / 2.5); var an: float = q[1] + v * 9.5 + t * 2.0
	return o.lerp(mid, minf(1, v * 2.2)).lerp(h, f * v) + (s * cos(an) + u * sin(an)) * r

## Silhueta da alma descolando do corpo e sendo sugada.
func _peel(h: Vector3) -> void:
	if Game.opt.quality == 0 or not "body" in foe: return
	var g := Fx.afterimage(foe.get("body"), col, .5); if g == null: return
	var w := g.create_tween().set_parallel(); w.tween_property(g, "global_position", g.global_position.lerp(h, .55), .5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); w.tween_property(g, "scale", g.scale * .45, .5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)

## O fim: o corpo estica, torce e é engolido pela mão. `f` já está morto; some quando chega.
func swallow(f: Foe) -> void:
	hot = 0; spill = 1.0; k = 1; at = f.global_position; tall = f.height; col = LIGHT.lerp(f.tint, .30); foe = null; var o := f.global_position; var b0 := f.global_basis.orthonormalized(); var mid0 := f.height * .55; p.combat_t = maxf(p.combat_t, 1.0); p.model.shot("absorb"); Sfx.play("capture", 1.0, .9); Sfx.at("scream", f.center(), .8, 1.35)
	var w := f.create_tween(); w.tween_method(func(v: float):
		var h := hand(); var e := v * v; var c := (o + Vector3.UP * (mid0 + .35 * sin(PI * v))).lerp(h, e); var d := (h - c); d = d.normalized() if d.length() > .05 else -p.cam.global_basis.z; var sq := (1 - e) * (1 - .35 * v); var st := (1 - e) * (1 + 1.3 * sin(PI * minf(1, v * 1.1)))
		var up := Vector3.UP.slerp(d, smoothstep(.05, .6, v)) if d.dot(Vector3.UP) > -.98 else d; var x := up.cross(b0.z).normalized(); var bs := Basis(x, up, x.cross(up).normalized()).rotated(up, v * v * 7.0); f.global_transform = Transform3D(bs.scaled_local(Vector3(maxf(.02, sq * .8), maxf(.02, st), maxf(.02, sq * .8))), c - bs.y * mid0 * st)
		if f.mat: f.mat.set_shader_parameter("soul", 1.0); f.mat.set_shader_parameter("add_col", Vector3(col.r, col.g, col.b) * (.35 + .5 * v)); f.mat.set_shader_parameter("dissolve", .55 * v)
		, 0.0, 1.0, .62)
	w.tween_callback(func(): _gulp(); f.queue_free())
func _gulp() -> void:
	var h := hand(); Fx.flash(h, col, 9, 9, .5); Fx.spark(h - p.cam.global_basis.z * .7, col, .32, .4); Fx.ring(p.global_position, col, 4.5, .7, 1.5); Fx.kick(.55); Fx.stop(.05); Sfx.play("burst", .55, 1.5); Sfx.play("reward", .9); p.cam_kick = -.035; p.fov_k = .7
	var c: MeshInstance3D = p.model.core; c.scale = Vector3.ONE * 3.2; c.create_tween().tween_property(c, "scale", Vector3.ONE, .7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	if p.mission and "hud" in p.mission and p.mission.hud: p.mission.hud.soul_flash = 1.0
