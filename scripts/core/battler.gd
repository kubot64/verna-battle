extends RefCounted
## 戦闘中の味方・敵1体。画面は持たない。

const SIDE_PARTY := 0
const SIDE_ENEMY := 1

## 戦闘の中で1体ずつ違う識別子（"p0", "e1" など）
var uid: String
## 元になった定義のID
var def_id: String
var name: String
var side: int = SIDE_PARTY

var max_hp: int
var hp: int
var strength: int
var agility: int
var defense: int
var weapon_atk: int
var weapon_family: String = ""
var rank: int = 1
## 画面での形と色（計算には使わない）
var shape: String = "circle"
var color: Color = Color(0.8, 0.8, 0.8)
var skills: Array[String] = []
## 敵の行動の重み。[{"skill": id, "weight": 数}] の形
var ai: Array = []


func is_alive() -> bool:
	return hp > 0
