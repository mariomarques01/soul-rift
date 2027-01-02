class_name SpectreModel extends Node3D
## Entidade esculpida com ossos: poses por nome, misturadas com mola, mais respiração e espasmos.

var skel: Skeleton3D
var mat: ShaderMaterial
var pre: ShaderMaterial    # assombração: camada de profundidade por baixo da translúcida
const SOLID := ["hunter", "bride", "sem_rosto", "crianca"] # o resto usa o shader translúcido
var bones := {}
var rest := {}
var cur := {}
var vel := {}
var pose := {}
var t := randf() * 10
var twitch := 0.0
var stiff := 70.0
var gait: Gait             # passos, voo e tecido
var human := false         # sem espasmos nem tremor de espectro
static var _res := {}

static func make(n: String, params: Dictionary) -> SpectreModel:
	var s := SpectreModel.new(); if not _res.has(n): _res[n] = load("res://assets/spectres/%s.glb" % n)
	var m: Node3D = _res[n].instantiate(); s.add_child(m); s.skel = m.find_children("*", "Skeleton3D", true, false)[0]; var gh := not n in SOLID; s.mat = Mats.shader("ghost" if gh else "spectre", params)
	if gh: s.pre = Mats.shader("ghost_depth", { fade_h = params.get("fade_h", 0.0) }); s.pre.render_priority = -1; s.pre.next_pass = s.mat
	var tx := "res://assets/spectres/%s_skin" % n
	if ResourceLoader.exists(tx + ".png"): s.mat.set_shader_parameter("use_tex", 1.0); s.mat.set_shader_parameter("skin_tex", load(tx + ".png")); if ResourceLoader.exists(tx + "_n.png"): s.mat.set_shader_parameter("skin_n", load(tx + "_n.png")); s.mat.set_shader_parameter("fabric_n", load("res://assets/spectres/fabric_n.png")); s.mat.set_shader_parameter("lace_tex", load("res://assets/spectres/lace.png"))
	for i: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false): i.material_override = s.pre if gh else s.mat; i.extra_cull_margin = 1.5
	for b in s.skel.get_bone_count(): var k := s.skel.get_bone_name(b).replace("_", "."); s.bones[k] = b; s.cur[k] = Vector3.ZERO; s.vel[k] = Vector3.ZERO
	if Gait.has(n): s.gait = Gait.new(s, n)
	return s

func attach(bone: String, n: Node3D) -> void:
	if bone == "chest" and bones.has("upper"): bone = "upper"; n.position -= skel.get_bone_rest(bones.upper).origin # o peito é a metade de cima da coluna
	var a := BoneAttachment3D.new(); a.bone_name = skel.get_bone_name(bones[bone]); skel.add_child(a); a.add_child(n)

## Solta da memória os fantasmas que não estão nesta missão.
static func keep(ids: Array) -> void:
	for k in _res.keys(): if Wraith.T.has(k) and not k in ids: _res.erase(k)

## Ângulos em graus por osso. `.l` é espelhado para `.r` quando só um lado é dado.
func set_pose(p: Dictionary, k := 70.0) -> void:
	stiff = k; pose = p.duplicate()
	for b in p: if b.ends_with(".l") and not p.has(b.replace(".l", ".r")): pose[b.replace(".l", ".r")] = Vector3(p[b].x, -p[b].y, -p[b].z)

## Pose já completa para os dois lados (Hunter).
func set_raw(p: Dictionary, k: float) -> void: stiff = k; pose = p

## Tranco de dor: tronco e cabeça vão para trás e os braços abrem; a mola traz de volta.
func flinch(k: float, side := 0.0) -> void:
	for b in bones:
		var v := Vector3.ZERO
		if b == "chest": v = Vector3(-300, 130 * side, -170 * side)
		elif b == "head": v = Vector3(-420, 0, 260 * side)
		elif b == "hips": v = Vector3(-90, 0, 0)
		elif b.begins_with("arm"): v = Vector3(150, 0, 190 if b.ends_with("l") else -190)
		elif b.begins_with("fore"): v = Vector3(-240, 0, 0)
		if v != Vector3.ZERO: vel[b] = (vel[b] + v * k).limit_length(700)

func _process(dt: float) -> void:
	if pre: for k in ["dissolve", "alpha"]: var v = mat.get_shader_parameter(k); if v != null: pre.set_shader_parameter(k, v)
	dt = minf(dt, .033); t += dt; twitch = maxf(0, twitch - dt); if not human and randf() < dt * .28: twitch = .16
	if gait: gait.sense(dt); gait.layer(dt)
	for b in bones:
		if b == "root": continue
		var g: Vector3 = pose.get(b, Vector3.ZERO); var n := float(bones[b]); if not human: g += Vector3(sin(t * 1.3 + n), sin(t * .9 + n * 2), sin(t * 1.1 + n * 3)) * (3.0 if b.begins_with("fore") or b.begins_with("hand") else 1.6)
		if twitch > 0 and (b == "head" or b.begins_with("hand")): g += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 13
		vel[b] += ((g - cur[b]) * stiff - vel[b] * 2 * sqrt(stiff) * .8) * dt; cur[b] += vel[b] * dt
		var e: Vector3 = cur[b]
		if gait:
			if b == "upper": e = cur.chest + gait.add.get("chest", Vector3.ZERO)
			else: e += gait.add.get(b, Vector3.ZERO)
			if b == "upper" or b == "chest" and bones.has("upper"): e *= .5
		skel.set_bone_pose_rotation(bones[b], Quaternion.from_euler(e * PI / 180.0))
	if gait: gait.solve(dt)
