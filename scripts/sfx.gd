extends Node
## Sons com variações, posição no espaço e limite de vozes. Música com transição suave.

const LOOPS := ["loop_mansion", "loop_bunker", "loop_rift", "loop_church", "loop_hospital", "loop_combat"]
## nome -> quantas gravações diferentes existem (nome_1, nome_2...)
const MANY := { shot = 3, shotgun = 3, hit = 3, step = 5, scream = 3, sting = 2, whisper = 3 }
const ONE := ["beep", "flat", "tube", "drawer", "wheels", "zap", "paddle", "cloth", "shell", "bell", "thunder", "reload", "reload_shotgun", "empty", "slash", "crit", "hurt", "dodge", "ghost_die", "teleport", "charge", "capture", "reward", "burst", "slam", "portal", "heart", "creak", "lock", "ui", "ui_ok", "deny", "pickup", "roar", "growl", "breath", "laugh", "cry", "choke", "gasp", "door_slam", "knock", "glass", "bodyfall", "push", "levitate", "purify", "dome", "chain", "warp", "exorcism_1", "exorcism_2", "imago", "flash_charge", "flash_pop", "ash", "sizzle"]
var bank := {}
var voices: Array[AudioStreamPlayer] = []
var near: Array[AudioStreamPlayer3D] = []
var loops := {}
var want := {}
var last := {}
var lastv := {}
var vi := 0
var ni := 0
var hush := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in ONE: bank[n] = [load("res://assets/sfx/%s.wav" % n)]
	for n in MANY: bank[n] = range(1, MANY[n] + 1).map(func(i): return load("res://assets/sfx/%s_%d.wav" % [n, i]))
	for i in 14: var p := AudioStreamPlayer.new(); add_child(p); voices.append(p)
	for i in 12:
		var p := AudioStreamPlayer3D.new(); p.unit_size = 5.0; p.max_distance = 48; p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE; p.panning_strength = 1.3; p.attenuation_filter_cutoff_hz = 20500; add_child(p); near.append(p)
	for n in LOOPS:
		var s: AudioStreamWAV = load("res://assets/sfx/%s.wav" % n).duplicate()
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0; s.loop_end = int(s.get_length() * s.mix_rate) - 1
		var p := AudioStreamPlayer.new(); p.stream = s; p.volume_db = -60; add_child(p); loops[n] = p; want[n] = 0.0

## Nunca repete a mesma gravação duas vezes seguidas.
func _pick(n: String) -> AudioStream:
	var a: Array = bank[n]; var i := randi() % a.size()
	if a.size() > 1 and i == int(lastv.get(n, -1)): i = (i + 1) % a.size()
	lastv[n] = i; return a[i]
func _free(n: String) -> bool:
	var now := Time.get_ticks_msec()
	if now - int(last.get(n, -999)) < 35: return false
	last[n] = now; return true

func play(n: String, vol := 1.0, pitch := 1.0, vary := 0.06) -> void:
	if not _free(n): return
	var p := voices[vi]; vi = (vi + 1) % voices.size()
	p.stream = _pick(n); p.volume_db = linear_to_db(maxf(0.0001, vol * Game.opt.sfx)); p.pitch_scale = pitch * randf_range(1.0 - vary, 1.0 + vary); p.play()

## Som no mundo: vem do lado certo e enfraquece com a distância.
func at(n: String, pos: Vector3, vol := 1.0, pitch := 1.0) -> void:
	var c := get_viewport().get_camera_3d()
	if c == null or c.global_position.distance_to(pos) > 45.0 or not _free(n): return
	var p := near[ni]; ni = (ni + 1) % near.size()
	p.global_position = pos; p.stream = _pick(n); p.volume_db = linear_to_db(maxf(0.0001, vol * Game.opt.sfx)); p.pitch_scale = pitch * randf_range(.95, 1.05); p.play()

## Interrompe um som longo (engasgo, levitação) quando o motivo acaba.
func cut(n: String) -> void:
	for p in voices: if p.playing and p.stream in bank[n]: p.stop()

## Cala a música por um instante: o silêncio anuncia o susto.
func duck(t: float) -> void: hush = t

func music(n: String, combat := 0.0) -> void:
	for k in LOOPS: want[k] = 1.0 if k == n else 0.0
	want.loop_combat = combat

func _process(dt: float) -> void:
	hush = maxf(0, hush - dt)
	for k in loops:
		var p: AudioStreamPlayer = loops[k]; var w: float = want[k] * Game.opt.music * (0.0 if hush > 0 else 1.0)
		var v := move_toward(db_to_linear(p.volume_db), w, dt * (2.0 if hush > 0 else 0.6))
		if v > 0.002 and not p.playing: p.play()
		elif v <= 0.002 and p.playing: p.stop()
		p.volume_db = linear_to_db(maxf(0.0005, v))
