extends Node
## 効果音。音の素材は使わず、起動時に波形を計算して作る。
##
## Web版（とくに iPhone の Safari）では Godot の音声を通さず、ブラウザの Web Audio で直接鳴らす。
## - Safari は、画面を押したその瞬間の処理の中で AudioContext を始めないと音が出ない。
##   Godot の入力処理はその瞬間より後に動くので、ページ側（JavaScript）で押下を受けて始める。
## - iOS 17 以降は navigator.audioSession を "playback" にして、消音スイッチがオンでも鳴るようにする。
##   それより古い iOS では、消音スイッチがオンだと鳴らない。

const RATE := 22050

var enabled := true
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
## 戦闘の乱数（RunState.rng）は使わない。効果音で戦闘の結果が変わらないように
var _noise := RandomNumberGenerator.new()
## Web版で音を鳴らすページ側の窓口（Web以外では null）
var _web = null

const WEB_AUDIO_JS := """
(function () {
	if (window.vernaSfx) { return; }
	var S = { ctx: null, buffers: {}, pending: {} };
	function setSession() {
		try { if (navigator.audioSession) { navigator.audioSession.type = 'playback'; } } catch (e) {}
	}
	function build(name) {
		var p = S.pending[name];
		var buf = S.ctx.createBuffer(1, p.data.length, p.rate);
		buf.getChannelData(0).set(p.data);
		S.buffers[name] = buf;
	}
	function ensure() {
		if (!S.ctx) {
			var C = window.AudioContext || window.webkitAudioContext;
			if (!C) { return null; }
			setSession();
			S.ctx = new C();
			for (var k in S.pending) { build(k); }
		}
		return S.ctx;
	}
	function unlock() {
		var ctx = ensure();
		if (!ctx) { return; }
		// 押した瞬間に作った音声は、すぐ動いていることがある。そのときも待っていた曲を始める
		if (!ctx._vernaWatch) {
			ctx._vernaWatch = true;
			ctx.onstatechange = function () { if (ctx.state === 'running' && !B.song) { startSong(); } };
		}
		if (ctx.state === 'running' && B.want && !B.song) { startSong(); }
		if (ctx.state !== 'running') {
			setSession();
			var r = ctx.resume();
			if (r && r.then) { r.then(startSong); }
			var b = ctx.createBuffer(1, 1, 22050);
			var src = ctx.createBufferSource();
			src.buffer = b;
			src.connect(ctx.destination);
			src.start(0);
		}
	}
	['touchstart', 'touchend', 'pointerdown', 'pointerup', 'mousedown', 'keydown', 'click'].forEach(function (ev) {
		document.addEventListener(ev, unlock, { capture: true, passive: true });
	});
	S.add = function (name, b64, rate) {
		var bin = atob(b64);
		var n = bin.length >> 1;
		var f = new Float32Array(n);
		for (var i = 0; i < n; i++) {
			var v = bin.charCodeAt(2 * i) | (bin.charCodeAt(2 * i + 1) << 8);
			if (v >= 32768) { v -= 65536; }
			f[i] = v / 32768;
		}
		S.pending[name] = { data: f, rate: rate };
		if (S.ctx) { build(name); }
	};
	S.play = function (name, rate, gain) {
		var ctx = S.ctx;
		if (!ctx || ctx.state !== 'running') { return; }
		var buf = S.buffers[name];
		if (!buf) { return; }
		var src = ctx.createBufferSource();
		src.buffer = buf;
		src.playbackRate.value = rate;
		var g = ctx.createGain();
		g.gain.value = gain;
		src.connect(g);
		g.connect(ctx.destination);
		src.start(0);
	};
	// --- BGM: 曲は音の素材ではなく、音符の列から鳴らす（Bgm.gd が作って渡す） ---
	var B = { want: null, song: null, timer: null, next: 0, step: 0, on: true, gain: null, noise: null };
	S.bgm = B;
	function bgmOut() {
		if (!B.gain) {
			B.gain = S.ctx.createGain();
			B.gain.gain.value = B.on ? 1 : 0;
			B.gain.connect(S.ctx.destination);
		}
		return B.gain;
	}
	function noiseBuf() {
		if (!B.noise) {
			var n = S.ctx.sampleRate * 0.5;
			B.noise = S.ctx.createBuffer(1, n, S.ctx.sampleRate);
			var d = B.noise.getChannelData(0);
			var seed = 7;
			for (var i = 0; i < n; i++) { seed = (seed * 16807) % 2147483647; d[i] = seed / 1073741823.5 - 1; }
		}
		return B.noise;
	}
	function tone(ev, t, sd) {
		var ctx = S.ctx;
		var o = ctx.createOscillator();
		o.type = ev[4];
		o.frequency.value = 440 * Math.pow(2, (ev[1] - 69) / 12);
		var g = ctx.createGain();
		var vol = ev[3], atk = ev[5], len = ev[2] * sd;
		g.gain.setValueAtTime(0, t);
		g.gain.linearRampToValueAtTime(vol, t + atk);
		g.gain.setTargetAtTime(vol * 0.6, t + atk, 0.15);
		var end = t + Math.max(len * 0.92, atk + 0.02);
		g.gain.setTargetAtTime(0, end, 0.04);
		o.connect(g); g.connect(bgmOut());
		o.start(t); o.stop(end + 0.3);
	}
	function drum(kind, vol, t) {
		var ctx = S.ctx;
		if (kind === 'k') {
			var o = ctx.createOscillator();
			o.frequency.setValueAtTime(130, t);
			o.frequency.exponentialRampToValueAtTime(42, t + 0.12);
			var g = ctx.createGain();
			g.gain.setValueAtTime(vol, t);
			g.gain.exponentialRampToValueAtTime(0.001, t + 0.25);
			o.connect(g); g.connect(bgmOut()); o.start(t); o.stop(t + 0.3);
			return;
		}
		var src = ctx.createBufferSource();
		src.buffer = noiseBuf();
		var f = ctx.createBiquadFilter();
		f.type = kind === 'h' ? 'highpass' : 'bandpass';
		f.frequency.value = kind === 'h' ? 7000 : 1800;
		var g2 = ctx.createGain();
		var dur = kind === 'h' ? 0.04 : 0.14;
		g2.gain.setValueAtTime(vol * (kind === 'h' ? 0.5 : 1), t);
		g2.gain.exponentialRampToValueAtTime(0.001, t + dur);
		src.connect(f); f.connect(g2); g2.connect(bgmOut());
		src.start(t); src.stop(t + dur + 0.05);
	}
	function tick() {
		try { tickInner(); } catch (e) {}
	}
	function tickInner() {
		var ctx = S.ctx, song = B.song;
		if (!ctx || !song || ctx.state !== 'running') { return; }
		var sd = 60 / song.bpm / 2;
		if (B.next < ctx.currentTime) { B.next = ctx.currentTime + 0.05; }
		while (B.next < ctx.currentTime + 0.25) {
			var evs = song.steps[B.step % song.steps.length];
			for (var i = 0; i < evs.length; i++) {
				var ev = evs[i];
				if (ev[0] === 't') { tone(ev, B.next, sd); } else { drum(ev[1], ev[3], B.next); }
			}
			B.next += sd;
			B.step++;
		}
	}
	function startSong() {
		if (B.timer) { clearInterval(B.timer); B.timer = null; }
		B.song = null;
		if (!S.ctx || S.ctx.state !== 'running' || !B.want) { return; }
		B.song = B.want;
		B.step = 0;
		B.next = S.ctx.currentTime + 0.1;
		B.timer = setInterval(tick, 25);
	}
	S.playSong = function (json) {
		B.want = json ? JSON.parse(json) : null;
		startSong();
	};
	S.setBgmOn = function (on) {
		B.on = on;
		if (B.gain) { B.gain.gain.setTargetAtTime(on ? 1 : 0, S.ctx.currentTime, 0.05); }
	};
	S.state = function () { return S.ctx ? S.ctx.state : 'none'; };
	setSession();
	window.vernaSfx = S;
})();
"""


func _ready() -> void:
	_noise.seed = 12345
	if OS.has_feature("web"):
		JavaScriptBridge.eval(WEB_AUDIO_JS, true)
		_web = JavaScriptBridge.get_interface("vernaSfx")
	else:
		for i in 10:
			var p := AudioStreamPlayer.new()
			add_child(p)
			_players.append(p)
	_streams["swing"] = _make(0.10, _swing)
	_streams["hit"] = _make(0.16, _hit)
	_streams["slash"] = _make(0.22, _slash)
	_streams["punch"] = _make(0.22, _punch)
	_streams["shot"] = _make(0.32, _shot)
	_streams["bite"] = _make(0.18, _bite)
	_streams["thud"] = _make(0.3, _thud)
	_streams["heal"] = _make(0.6, _heal)
	_streams["heal_cast"] = _make(0.25, _heal_cast)
	_streams["heavy"] = _make(0.34, _heavy)
	_streams["chime"] = _make(0.5, _chime)
	_streams["awaken"] = _make(0.8, _awaken)
	_streams["down"] = _make(0.4, _down)
	_streams["charge"] = _make(0.35, _charge)
	_streams["link"] = _make(0.32, _link)
	_streams["finish"] = _make(0.75, _finish)
	_streams["storm"] = _make(1.0, _storm)
	if _web != null:
		for sound in _streams:
			_web.add(sound, Marshalls.raw_to_base64(_streams[sound].data), RATE)


## name の音を鳴らす。pitch で高さ、volume_db で大きさを変える
func play(sound: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	if not enabled or not _streams.has(sound):
		return
	if _web != null:
		_web.play(sound, pitch, db_to_linear(volume_db))
		return
	if _players.is_empty():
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


## 共鳴が1つつながった音（短く明るい一音。鳴らす側で、つながるほど高くする）
func _link(t: float, _length: float) -> float:
	return (sin(TAU * 784.0 * t) + 0.4 * sin(TAU * 1568.0 * t) + 0.15 * sin(TAU * 2352.0 * t)) * exp(-t * 11.0) * 0.24


## 共鳴の決めの一撃（腹に響く低音と破裂、あとに残る金属の響き）
func _finish(t: float, length: float) -> float:
	var sub := sin(TAU * (34.0 * t + 96.0 * (1.0 - exp(-t * 14.0)) / 14.0)) * exp(-t * 4.6)
	var body := sin(TAU * (70.0 * t + 150.0 * (1.0 - exp(-t * 22.0)) / 22.0)) * exp(-t * 11.0)
	var crack := _rand() * exp(-t * 26.0)
	var ring := (sin(TAU * 1046.5 * t) + 0.6 * sin(TAU * 1568.0 * t)) * exp(-t * 5.5)
	# スマホの小さなスピーカーでも重さが分かるよう、低音をひずませて倍音を足す
	return clampf(sub * 0.6 + tanh(body * 2.4) * 0.6 + crack * 0.55 + ring * 0.09, -0.97, 0.97) * minf((length - t) * 12.0, 1.0)


## 火の嵐が通り抜ける音（低いうなりの風と、はぜる炎。まんなかでいちばん強くなる）
var _storm_low := 0.0
var _storm_mid := 0.0
func _storm(t: float, length: float) -> float:
	if t <= 0.0:
		_storm_low = 0.0
		_storm_mid = 0.0
	var k := t / length
	var swell := pow(sin(PI * clampf(k * 0.92 + 0.04, 0.0, 1.0)), 1.3)
	_storm_mid += (_rand() - _storm_mid) * (0.10 + 0.22 * swell)
	_storm_low += (_storm_mid - _storm_low) * 0.12
	var gust := 0.75 + 0.25 * sin(TAU * 11.0 * t)
	var growl := sin(TAU * (58.0 + 26.0 * swell) * t) * 0.25
	var crackle := _rand() * (0.35 if fposmod(t * 23.0, 1.0) < 0.06 else 0.0)
	return clampf((_storm_low * 2.2 + _storm_mid * 0.9) * gust * swell + (growl + crackle) * swell, -0.95, 0.95) * minf((length - t) * 10.0, 1.0)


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


## 刃物の音（高く鋭いこすれと、金属の響き）
func _slash(t: float, _length: float) -> float:
	var hiss := _rand() * exp(-t * 30.0) * (0.5 + 0.5 * sin(TAU * 3000.0 * t))
	var ring := sin(TAU * lerpf(2400.0, 1700.0, minf(t / 0.1, 1.0)) * t) * exp(-t * 18.0)
	return hiss * 0.45 + ring * 0.22


## 拳や蹴りの音（詰まった低い打撃音）
func _punch(t: float, _length: float) -> float:
	var freq := lerpf(170.0, 55.0, minf(t / 0.06, 1.0))
	var body := sin(TAU * freq * t) * exp(-t * 26.0)
	var smack := _rand() * exp(-t * 90.0)
	return clampf(body * 0.95 + smack * 0.5, -0.95, 0.95)


## 銃の音（乾いた破裂と、短い響き）
func _shot(t: float, _length: float) -> float:
	var crack := _rand() * exp(-t * 70.0)
	var boom := sin(TAU * lerpf(110.0, 60.0, minf(t / 0.1, 1.0)) * t) * exp(-t * 14.0)
	var tail := _rand() * exp(-t * 9.0) * 0.12
	return clampf(crack * 0.8 + boom * 0.6 + tail, -0.95, 0.95)


## かみつく音（短い二度の噛み合わせ）
func _bite(t: float, _length: float) -> float:
	var v := 0.0
	for start in [0.0, 0.07]:
		if t >= start:
			var u: float = t - start
			v += (_rand() * 0.6 + sin(TAU * 900.0 * u) * 0.4) * exp(-u * 60.0)
	return v * 0.6


## 鈍器の音（重く鈍い打撃と、ほこりっぽい雑音）
func _thud(t: float, _length: float) -> float:
	var body := sin(TAU * lerpf(95.0, 40.0, minf(t / 0.15, 1.0)) * t) * exp(-t * 11.0)
	var dust := _rand() * exp(-t * 20.0) * 0.35
	return clampf(body * 1.05 + dust, -0.95, 0.95)


## 回復した音（やわらかく上がる三つの音）
func _heal(t: float, _length: float) -> float:
	var v := 0.0
	var notes := [[0.0, 659.3], [0.09, 830.6], [0.18, 987.8]]
	for n in notes:
		if t >= n[0]:
			var u: float = t - n[0]
			v += sin(TAU * n[1] * u) * exp(-u * 7.0)
	return v * 0.16


## 回復を使う音（小さなきらめき）
func _heal_cast(t: float, length: float) -> float:
	return sin(TAU * lerpf(880.0, 1320.0, t / length) * t) * (1.0 - t / length) * 0.12
