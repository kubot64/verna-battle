extends Node
## BGM。曲は音の素材を使わず、下の SONGS（音符の列）から鳴らす。どれもこの作品のために書いた曲。
## Web版では、効果音と同じページ側の音声（window.vernaSfx）で鳴らす。iPhone も最初に画面を押すと鳴り始める。
## Web版以外（エディタで動かしたとき）は鳴らさない。
##
## 曲の書き方: 1小節は8つ（8分音符）。空白で区切り、1つが8分音符1つぶん。
##   C4 … その高さの音を鳴らす（#でシャープ、bでフラット。数字は高さの段）
##   C4+E4+G4 … 和音
##   -  … 前の音をのばす
##   .  … 休み
## 太鼓の段は k（低い太鼓）、s（小太鼓）、h（シンバル）、kh のように重ねられる。

var enabled := true
var _current := ""
var _web = null

## 1つの段: notes（音符の列）、wave（音色）、vol（大きさ）、attack（立ち上がりの秒）
const SONGS := {
	# 行き先選び: 霧の港の朝。ゆっくりした和音と、ぽつぽつ鳴るアルペジオ
	"select": {"bpm": 80, "tracks": [
		{"wave": "triangle", "vol": 0.045, "attack": 0.35, "notes":
			"D3+F3+A3+C4 - - - - - - - G3+B3+D4 - - - - - - - Bb2+D3+F3+A3 - - - - - - - A2+E3+A3+C#4 - - - - - - - D3+F3+A3+C4 - - - - - - - F3+A3+C4+E4 - - - - - - - G3+B3+D4 - - - - - - - A2+C#3+E3+A3 - - - - - - -"},
		{"wave": "sine", "vol": 0.05, "attack": 0.01, "notes":
			"D4 A4 F4 A4 C5 A4 F4 A4 G4 D5 B4 D5 G5 D5 B4 D5 F4 D5 A4 D5 F5 D5 A4 D5 E4 C#5 A4 C#5 E5 C#5 A4 C#5 D4 A4 F4 A4 C5 A4 F4 A4 F4 C5 A4 C5 E5 C5 A4 C5 G4 D5 B4 D5 G5 D5 B4 D5 A4 E5 C#5 E5 A5 E5 C#5 E5"},
		{"wave": "triangle", "vol": 0.075, "attack": 0.04, "notes":
			". . A4 - - - G4 - F4 - - - D4 - - - . . F4 - A4 - C5 - E5 - - - C#5 - - - D5 - - - A4 - - - C5 - A4 - G4 - E4 - D4 - - - G4 - B4 - A4 - - - - - - -"},
		{"wave": "sine", "vol": 0.11, "attack": 0.02, "notes":
			"D2 - - - A2 - - - G2 - - - D2 - - - Bb1 - - - F2 - - - A1 - - - E2 - - - D2 - - - A2 - - - F2 - - - C2 - - - G2 - - - D2 - - - A1 - - - E2 - - -"},
	]},
	# 港の地下倉庫を歩く: 水のしたたる暗がり。低くのびる和音に、しずくのような高い音がぽつぽつ落ちる
	"cellar": {"bpm": 84, "tracks": [
		{"wave": "triangle", "vol": 0.038, "attack": 0.6, "notes":
			"D3+F3+A3 - - - - - - - - - - - - - - - Bb2+D3+F3 - - - - - - - - - - - - - - - G2+Bb2+D3 - - - - - - - - - - - - - - - A2+C#3+E3 - - - - - - - - - - - - - - -"},
		{"wave": "sine", "vol": 0.035, "attack": 0.005, "notes":
			". . . . A5 . . . . . F5 . . . . D5 . . . . . . Bb5 . F5 . . . . . . . . . . D5 . . G5 . . . . . Bb4 . . . . . E5 . . . . . A5 . . . C#5 . . ."},
		{"wave": "triangle", "vol": 0.05, "attack": 0.12, "notes":
			"D4 - - - - - F4 - E4 - - - - - - - D4 - - - - - A3 - Bb3 - - - - - - - G3 - - - Bb3 - - - D4 - - - - - C4 - C#4 - - - - - E4 - A3 - - - - - - -"},
		{"wave": "sine", "vol": 0.11, "attack": 0.03, "notes":
			"D2 - - - - - - . D2 - . . . . A1 - Bb1 - - - - - - . Bb1 - . . . . F2 - G1 - - - - - - . G1 - . . . . D2 - A1 - - - - - - . A1 - . . . . E2 -"},
	]},
	# 霧の灯台を歩く: 霧の海を見わたす、さびしくゆったりした曲。波のように和音がふくらむ
	"lighthouse": {"bpm": 92, "tracks": [
		{"wave": "triangle", "vol": 0.04, "attack": 0.9, "notes":
			"E3+G3+B3 - - - - - - - - - - - - - - - C3+E3+A3 - - - - - - - - - - - - - - - G2+D3+B3 - - - - - - - - - - - - - - - B2+F#3+A3 - - - - - - - - - - - - - - -"},
		{"wave": "sine", "vol": 0.038, "attack": 0.01, "notes":
			"E4 . B4 . G4 . . . . . F#4 . B4 . . . A4 . . . E4 . C5 . . . . . B4 . . . D4 . G4 . B4 . . . . . A4 . . . G4 . F#4 . . . B4 . . . . . D#4 . . . F#4 ."},
		{"wave": "triangle", "vol": 0.06, "attack": 0.08, "notes":
			". . . . B4 - - - G4 - F#4 - E4 - - - . . . . C5 - - - B4 - A4 - E4 - - - . . . . D5 - - - B4 - A4 - G4 - - - F#4 - - - - - A4 - B4 - - - - - - -"},
		{"wave": "sine", "vol": 0.10, "attack": 0.05, "notes":
			"E2 - - - - - - - - - - - B1 - - - A1 - - - - - - - - - - - E2 - - - G1 - - - - - - - - - - - D2 - - - B1 - - - - - - - - - - - F#2 - - -"},
	]},
	# 沈んだ運河通りを歩く: 水の底の町のワルツ。ゆらゆらと回るオルゴールに、低い水の動き
	"canal": {"bpm": 104, "tracks": [
		{"wave": "sine", "vol": 0.05, "attack": 0.01, "notes":
			"D4 A4 F4 D5 A4 F4 . . C4 A4 F4 C5 A4 F4 . . Bb3 G4 D4 Bb4 G4 D4 . . A3 E4 C#4 A4 E4 C#4 . . D4 A4 F4 E5 A4 F4 . . C4 A4 F4 F5 C5 A4 . . Bb3 F4 D4 D5 Bb4 F4 . . A3 E4 C#4 G4 E4 C#4 . ."},
		{"wave": "triangle", "vol": 0.036, "attack": 0.7, "notes":
			"D3+F3+A3 - - - - - - - C3+F3+A3 - - - - - - - Bb2+D3+G3 - - - - - - - A2+C#3+E3 - - - - - - - D3+F3+A3 - - - - - - - C3+F3+A3 - - - - - - - Bb2+D3+F3 - - - - - - - A2+C#3+G3 - - - - - - -"},
		{"wave": "triangle", "vol": 0.06, "attack": 0.06, "notes":
			". . . . . . . . . . A4 - - G4 F4 - D4 - - - - - F4 - E4 - - - - - - - . . F4 - - A4 D5 - C5 - - - A4 - F4 - Bb4 - - A4 G4 - F4 - E4 - - - C#4 - - -"},
		{"wave": "sine", "vol": 0.11, "attack": 0.04, "notes":
			"D2 - - - - - A1 - F2 - - - - - C2 - G2 - - - - - D2 - A1 - - - - - E2 - D2 - - - - - A1 - F2 - - - - - C2 - Bb1 - - - - - F2 - A1 - - - - - E2 -"},
	]},
	# 崩れかけの坑道を歩く: 重い車輪がきしむような低い拍に、鎚を打つような短い音がこだまする
	# 止まらない歯車工場を歩く: 機械の打つ拍子の上で、重い低音とせわしない歯車の音がかみ合う
	"factory": {"bpm": 108, "tracks": [
		{"wave": "triangle", "vol": 0.10, "attack": 0.008, "notes":
			"D2 . D2 . A1 . D2 . D2 . D2 . F2 . E2 . C2 . C2 . G1 . C2 . C2 . C2 . E2 . D2 . Bb1 . Bb1 . F1 . Bb1 . Bb1 . Bb1 . D2 . C2 . A1 . A1 . E1 . A1 . A1 . C#2 . E2 . G2 ."},
		{"wave": "triangle", "vol": 0.034, "attack": 0.5, "notes":
			"D3+F3+A3 - - - - - - - D3+G3+Bb3 - - - - - - - C3+E3+G3 - - - - - - - C3+F3+A3 - - - - - - - Bb2+D3+F3 - - - - - - - Bb2+Eb3+G3 - - - - - - - A2+E3+G3 - - - - - - - A2+C#3+G3 - - - - - - -"},
		{"wave": "sine", "vol": 0.036, "attack": 0.003, "notes":
			"D5 . A4 D5 . F5 . A4 D5 . Bb4 D5 . G5 . Bb4 C5 . G4 C5 . E5 . G4 C5 . A4 C5 . F5 . A4 D5 . Bb4 D5 . F5 . Bb4 Eb5 . Bb4 Eb5 . G5 . Bb4 E5 . A4 E5 . G5 . A4 E5 . C#5 E5 . A5 . G5"},
		{"wave": "triangle", "vol": 0.056, "attack": 0.06, "notes":
			". . . . A3 - D4 - F4 - - - E4 - D4 - E4 - - - - - C4 - G3 - - - - - - - . . . . F4 - G4 - A4 - - - G4 - F4 - E4 - - - G4 - F4 - E4 - - - C#4 - - -"},
	]},
	"quarry": {"bpm": 72, "tracks": [
		{"wave": "sine", "vol": 0.12, "attack": 0.12, "notes":
			"E2 - - - - - - - B1 - - - - - - - C2 - - - - - - - G2 - - - - - - - A1 - - - - - - - E2 - - - - - - - F#2 - - - - - - - B1 - - - - - - -"},
		{"wave": "triangle", "vol": 0.032, "attack": 0.9, "notes":
			"E3+G3+B3 - - - - - - - E3+F#3+B3 - - - - - - - E3+G3+C4 - - - - - - - D3+G3+B3 - - - - - - - C3+E3+A3 - - - - - - - C3+E3+B3 - - - - - - - C#3+F#3+A#3 - - - - - - - D#3+F#3+B3 - - - - - - -"},
		{"wave": "sine", "vol": 0.050, "attack": 0.003, "notes":
			"B5 . E6 . . G5 . . F#6 . B5 . . . . . C6 . E6 . . G5 . . D6 . G5 . . . . . A5 . E6 . . C6 . . B5 . E5 . . . . . A#5 . C#6 . . F#6 . . D#6 . B5 . . . . ."},
		{"wave": "triangle", "vol": 0.044, "attack": 0.25, "notes":
			". . . . . . . . . . . . B3 - E4 - G4 - - - - - F#4 - D4 - - - - - - - . . . . E4 - - - G4 - - - B4 - - - A#4 - - - - - F#4 - D#4 - - - - - - -"},
	]},
	"pass": {"bpm": 84, "tracks": [
		{"wave": "sine", "vol": 0.11, "attack": 0.05, "notes":
			"D2 - - - - - A2 - D3 - - - A2 - - - Bb1 - - - - - F2 - Bb2 - - - F2 - - - G1 - - - - - D2 - G2 - - - D2 - - - A1 - - - - - E2 - A2 - - - E2 - C#2 -"},
		{"wave": "triangle", "vol": 0.034, "attack": 0.7, "notes":
			"D3+F3+A3 - - - - - - - D3+E3+A3 - - - - - - - D3+F3+Bb3 - - - - - - - C3+F3+Bb3 - - - - - - - D3+G3+Bb3 - - - - - - - D3+G3+A3 - - - - - - - E3+A3+D4 - - - - - - - E3+A3+C#4 - - - - - - -"},
		{"wave": "triangle", "vol": 0.040, "attack": 0.004, "notes":
			". . . . A5 . . D6 . . . . . . E5 . . . . . F5 . . Bb5 . . . . . . C6 . . . . . G5 . . D6 . . . . . . A5 . . . . . E5 . . A5 . . . . C#6 . . ."},
		{"wave": "sine", "vol": 0.075, "attack": 0.09, "notes":
			"A4 - - - - - D5 - C5 - A4 - - - - - F4 - - - - - G4 - A4 - - - - - F4 - G4 - - - - - Bb4 - A4 - G4 - F4 - - - E4 - - - - - - - C#4 - E4 - A4 - - -"},
	]},
	"mine": {"bpm": 96, "tracks": [
		{"wave": "sine", "vol": 0.12, "attack": 0.02, "notes":
			"C2 - . C2 . . G1 - C2 - . C2 . . Eb2 - Ab1 - . Ab1 . . Eb2 - Ab1 - . Ab1 . . G1 - F1 - . F1 . . C2 - F1 - . F1 . . Ab1 - G1 - . G1 . . D2 - G1 - . G1 . . B1 -"},
		{"wave": "triangle", "vol": 0.036, "attack": 0.5, "notes":
			"C3+Eb3+G3 - - - - - - - - - - - - - - - C3+Eb3+Ab3 - - - - - - - - - - - - - - - C3+F3+Ab3 - - - - - - - - - - - - - - - B2+D3+G3 - - - - - - - B2+F3+G3 - - - - - - -"},
		{"wave": "triangle", "vol": 0.05, "attack": 0.004, "notes":
			". . G5 . . . . G5 . . . . Eb5 . . . . . Ab5 . . . . Ab5 . . . . C5 . . . . . F5 . . . . F5 . . . . Ab5 . . . . . D5 . . . . D5 . . . . G5 . . ."},
		{"wave": "triangle", "vol": 0.058, "attack": 0.07, "notes":
			"G4 - - - F4 - Eb4 - C4 - - - - - - - . . Eb4 - F4 - G4 - Ab4 - - - G4 - - - F4 - - - Ab4 - G4 - F4 - - - C4 - - - D4 - - - Eb4 - D4 - B3 - - - - - - -"},
	]},
	# 通常戦闘: 速い8分の低音と太鼓で走る。短調で、主旋律は角ばった音色
	"battle": {"bpm": 140, "tracks": [
		{"drums": true, "vol": 0.16, "notes":
			"k h s h k k s h k h s h k k s h k h s h k k s h k h s h k s s s k h s h k k s h k h s h k k s h k h s h k k s h k h s h k s ks s"},
		{"wave": "triangle", "vol": 0.13, "attack": 0.005, "notes":
			"A2 A2 A3 A2 A2 A3 A2 G2 F2 F2 F3 F2 F2 F3 F2 E2 G2 G2 G3 G2 G2 G3 G2 F2 E2 E2 E3 E2 E2 E3 E2 G#2 A2 A2 A3 A2 A2 A3 A2 G2 F2 F2 F3 F2 F2 F3 F2 E2 D2 D2 D3 D2 D2 D3 D2 C2 E2 E2 E3 E2 B1 B1 E2 E2"},
		{"wave": "square", "vol": 0.028, "attack": 0.005, "notes":
			"A3+C4+E4 . . A3+C4+E4 . . A3+C4+E4 . F3+A3+C4 . . F3+A3+C4 . . F3+A3+C4 . G3+B3+D4 . . G3+B3+D4 . . G3+B3+D4 . G#3+B3+E4 . . G#3+B3+E4 . . G#3+B3+E4 . A3+C4+E4 . . A3+C4+E4 . . A3+C4+E4 . F3+A3+C4 . . F3+A3+C4 . . F3+A3+C4 . D3+F3+A3 . . D3+F3+A3 . . D3+F3+A3 . G#3+B3+E4 . . G#3+B3+E4 . . G#3+B3+E4 ."},
		{"wave": "square", "vol": 0.045, "attack": 0.01, "notes":
			"E5 - D5 C5 - B4 C5 D5 C5 - A4 - F4 - A4 C5 D5 - - B4 G4 - B4 D5 E5 - - - G#4 - B4 - A5 - G5 E5 - D5 E5 C5 F5 - E5 C5 - A4 C5 F5 E5 - D5 - A4 - F5 - E5 - - - - - B4 -"},
	]},
	# ボス戦: もっと速く重い。低音を刻み、主旋律は高く鋭く上り下りする
	"boss": {"bpm": 158, "tracks": [
		{"drums": true, "vol": 0.18, "notes":
			"k h k s k h k s k h k s k h ks s k h k s k h k s k h k s ks s ks s k h k s k h k s k h k s k h ks s k h k s k h k s ks s ks s ks ks ks s"},
		{"wave": "sawtooth", "vol": 0.05, "attack": 0.005, "notes":
			"D2 D2 D3 D2 D2 D2 D3 C3 Bb1 Bb1 Bb2 Bb1 Bb1 Bb1 Bb2 A2 C2 C2 C3 C2 C2 C2 C3 Bb2 A1 A1 A2 A1 A1 A2 A1 C#2 D2 D2 D3 D2 D2 D2 D3 C3 Bb1 Bb1 Bb2 Bb1 Bb1 Bb1 Bb2 A2 G1 G1 G2 G1 G1 G2 G1 Bb1 A1 A1 A2 A1 E2 E2 A1 A1"},
		{"wave": "sine", "vol": 0.09, "attack": 0.005, "notes":
			"D2 - - - - - - - Bb1 - - - - - - - C2 - - - - - - - A1 - - - - - - - D2 - - - - - - - Bb1 - - - - - - - G1 - - - - - - - A1 - - - - - - -"},
		{"wave": "square", "vol": 0.045, "attack": 0.008, "notes":
			"D5 - F5 - A5 - G5 F5 F5 - D5 - Bb4 - D5 F5 G5 - E5 - C5 - E5 G5 A5 - - G5 - E5 - C#5 D5 F5 A5 D6 - C6 A5 F5 Bb5 - A5 - F5 - D5 - G5 - Bb5 - D6 - Bb5 G5 A5 - - - E5 - C#5 E5"},
	]},
	# スタッフロール: 長調で、あたたかくゆったり。旅を振り返るような旋律
	"credits": {"bpm": 92, "tracks": [
		{"wave": "triangle", "vol": 0.04, "attack": 0.3, "notes":
			"C3+E3+G3 - - - - - - - A2+C3+E3 - - - - - - - F2+A2+C3 - - - - - - - G2+B2+D3 - - - - - - - C3+E3+G3 - - - - - - - E2+G2+B2 - - - - - - - F2+A2+C3 - - - - - - - G2+B2+D3 - - - - - - -"},
		{"wave": "sine", "vol": 0.045, "attack": 0.01, "notes":
			"C4 G4 E4 G4 C5 G4 E4 G4 A3 E4 C4 E4 A4 E4 C4 E4 F3 C4 A3 C4 F4 C4 A3 C4 G3 D4 B3 D4 G4 D4 B3 D4 C4 G4 E4 G4 C5 G4 E4 G4 E3 B3 G3 B3 E4 B3 G3 B3 F3 C4 A3 C4 F4 C4 A3 C4 G3 D4 B3 D4 G4 F4 D4 B3"},
		{"wave": "triangle", "vol": 0.08, "attack": 0.03, "notes":
			"E5 - - D5 C5 - D5 - E5 - - - A4 - - - F5 - E5 - D5 - C5 - D5 - - - - - G4 - E5 - - D5 C5 - E5 - G5 - - - B4 - - - A5 - G5 - F5 - E5 - D5 - - - C5 - - -"},
		{"wave": "sine", "vol": 0.1, "attack": 0.02, "notes":
			"C2 - - - G2 - - - A1 - - - E2 - - - F1 - - - C2 - - - G1 - - - D2 - - - C2 - - - G2 - - - E1 - - - B1 - - - F1 - - - C2 - - - G1 - - - D2 - - -"},
	]},
}

const NOTE_INDEX := {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}

var _compiled: Dictionary = {}


func _ready() -> void:
	if OS.has_feature("web"):
		# 効果音の仕組み（Sfx）が先にページへ入れた window.vernaSfx を使う
		_web = JavaScriptBridge.get_interface("vernaSfx")


## name の曲を鳴らす（同じ曲が鳴っていれば何もしない）。空なら止める
func play(name: String) -> void:
	if name == _current:
		return
	_current = name
	if _web == null:
		return
	if name == "" or not SONGS.has(name):
		_web.playSong("")
		return
	_web.playSong(JSON.stringify(_compile(name)))


func set_enabled(on: bool) -> void:
	enabled = on
	if _web != null:
		_web.setBgmOn(on)


## 曲を、8分音符ごとの出来事の列にする。
## 出来事は ["t", 音の高さ（MIDI）, 長さ（8分音符の数）, 大きさ, 音色, 立ち上がり] か ["d", 種類, 0, 大きさ]
func _compile(name: String) -> Dictionary:
	if _compiled.has(name):
		return _compiled[name]
	var song: Dictionary = SONGS[name]
	var length := 0
	var tracks: Array = []
	for tr in song["tracks"]:
		var tokens: PackedStringArray = str(tr["notes"]).split(" ", false)
		tracks.append(tokens)
		length = maxi(length, tokens.size())
	var steps: Array = []
	for i in length:
		steps.append([])
	for t in song["tracks"].size():
		var tr: Dictionary = song["tracks"][t]
		var tokens: PackedStringArray = tracks[t]
		if tokens.size() != length:
			push_error("曲 %s の %d 段目の長さが合いません（%d / %d）" % [name, t + 1, tokens.size(), length])
		for i in tokens.size():
			var tok: String = tokens[i]
			if tok == "-" or tok == ".":
				continue
			if tr.get("drums", false):
				for c in tok:
					steps[i].append(["d", c, 0, float(tr["vol"])])
				continue
			var hold := 1
			while i + hold < tokens.size() and tokens[i + hold] == "-":
				hold += 1
			for n in tok.split("+"):
				steps[i].append(["t", _midi(n), hold, float(tr["vol"]), str(tr["wave"]), float(tr["attack"])])
	var result := {"bpm": song["bpm"], "steps": steps}
	_compiled[name] = result
	return result


## "C#4" や "Bb2" を MIDI の番号にする（C4 = 60）
func _midi(note: String) -> int:
	var base: int = NOTE_INDEX[note[0]]
	var rest := note.substr(1)
	if rest.begins_with("#"):
		base += 1
		rest = rest.substr(1)
	elif rest.begins_with("b"):
		base -= 1
		rest = rest.substr(1)
	return (int(rest) + 1) * 12 + base
