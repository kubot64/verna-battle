extends Node
## 効果音。音の素材は使わず、起動時に波形を計算して作る。
## iPhone の Safari は、画面を一度押すまで音が出ない（最初のコマンドを押せば鳴り始める）。

const RATE := 22050

var enabled := true
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
## 戦闘の乱数（RunState.rng）は使わない。効果音で戦闘の結果が変わらないように
var _noise := RandomNumberGenerator.new()


func _ready() -> void:
	_noise.seed = 12345
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_streams["swing"] = _make(0.10, _swing)
	_streams["hit"] = _make(0.16, _hit)
	_streams["heavy"] = _make(0.34, _heavy)
	_streams["chime"] = _make(0.5, _chime)
	_streams["awaken"] = _make(0.8, _awaken)
	_streams["down"] = _make(0.4, _down)
	_streams["charge"] = _make(0.35, _charge)


## name の音を鳴らす。pitch で高さ、volume_db で大きさを変える
func play(sound: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	if not enabled or not _streams.has(sound):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[sound]
	p.pitch_scale = pitch
	p.volume_db = volume_db
	p.play()


func _make(seconds: float, fn: Callable) -> AudioStreamWAV:
	var n := int(seconds * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / RATE
		var v := clampf(fn.call(t, seconds), -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	return s


func _rand() -> float:
	return _noise.randf_range(-1.0, 1.0)


## 空を切る音（短い、こすれた雑音）
func _swing(t: float, length: float) -> float:
	var env := sin(PI * t / length)
	return _rand() * env * env * 0.28


## 当たった音（雑音の破裂と、下がっていく低い音）
func _hit(t: float, _length: float) -> float:
	var freq := lerpf(220.0, 70.0, minf(t / 0.08, 1.0))
	var thump := sin(TAU * freq * t) * exp(-t * 22.0)
	return (_rand() * exp(-t * 38.0) * 0.55 + thump * 0.75) * 0.75


## 強く当たった音（低く長い）
func _heavy(t: float, _length: float) -> float:
	var freq := lerpf(130.0, 38.0, minf(t / 0.2, 1.0))
	var thump := sin(TAU * freq * t) * exp(-t * 9.0)
	var crack := _rand() * exp(-t * 18.0)
	return clampf((thump * 1.2 + crack * 0.6) * 1.1, -0.95, 0.95)


## 共鳴の音（澄んだ和音を2つ重ねる）
func _chime(t: float, _length: float) -> float:
	var v := (sin(TAU * 880.0 * t) + 0.6 * sin(TAU * 1320.0 * t)) * exp(-t * 6.0)
	if t > 0.07:
		var t2 := t - 0.07
		v += (sin(TAU * 1174.7 * t2) + 0.5 * sin(TAU * 1760.0 * t2)) * exp(-t2 * 6.0)
	return v * 0.22


## 閃きの音（上がっていく音ときらめき）
func _awaken(t: float, length: float) -> float:
	var freq := lerpf(420.0, 1700.0, minf(t / 0.35, 1.0))
	var sweep := sin(TAU * freq * t) * (1.0 - t / length)
	var sparkle := sin(TAU * 2637.0 * t) * exp(-maxf(t - 0.35, 0.0) * 7.0) * (1.0 if t > 0.35 else 0.0)
	return (sweep * 0.25 + sparkle * 0.22)


## 倒れた音（下がっていく濁った音）
func _down(t: float, length: float) -> float:
	var freq := lerpf(260.0, 60.0, t / length)
	var sq := 1.0 if sin(TAU * freq * t) > 0.0 else -1.0
	return sq * 0.3 * (1.0 - t / length)


## 溜めの音（上がっていく低いうなり）
func _charge(t: float, length: float) -> float:
	var freq := lerpf(90.0, 260.0, t / length)
	return sin(TAU * freq * t) * (t / length) * 0.35 + _rand() * 0.05 * (t / length)
