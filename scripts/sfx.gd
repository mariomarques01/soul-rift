extends Node
## Sons com limite de vozes e música com transição suave.

const LOOPS := ["loop_mansion", "loop_bunker", "loop_rift", "loop_combat"]
var bank := {}
var voices: Array[AudioStreamPlayer] = []
var loops := {}
var want := {}
var last := {}
var vi := 0
var hush := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in ["shot","shotgun","reload","empty","slash","hit","crit","hurt","dodge","step","scream","ghost_die","teleport","charge","capture","reward","burst","slam","portal","heart","whisper","creak","lock","ui","ui_ok","deny","pickup","roar","sting"]:
		bank[n] = load("res://assets/sfx/%s.wav" % n)
	for i in 16:
		var p := AudioStreamPlayer.new(); add_child(p); voices.append(p)
	for n in LOOPS:
		var s: AudioStreamWAV = load("res://assets/sfx/%s.wav" % n).duplicate()
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0; s.loop_end = int(s.get_length() * s.mix_rate) - 1
		var p := AudioStreamPlayer.new(); p.stream = s; p.volume_db = -60; add_child(p); loops[n] = p; want[n] = 0.0

func play(n: String, vol := 1.0, pitch := 1.0, vary := 0.06) -> void:
	var now := Time.get_ticks_msec()
	if now - int(last.get(n, -999)) < 35: return
	last[n] = now
	var p := voices[vi]; vi = (vi + 1) % voices.size()
	p.stream = bank[n]; p.volume_db = linear_to_db(maxf(0.0001, vol * Game.opt.sfx)); p.pitch_scale = pitch * randf_range(1.0 - vary, 1.0 + vary); p.play()

## Som no mundo: volume pela distância até a câmera.
func at(n: String, pos: Vector3, vol := 1.0, pitch := 1.0) -> void:
	var c := get_viewport().get_camera_3d()
	var d := c.global_position.distance_to(pos) if c else 0.0
	if d < 45.0: play(n, vol / (1.0 + d * d * 0.008), pitch)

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
