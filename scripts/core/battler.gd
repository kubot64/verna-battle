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
## 技に使う気力。戦闘の始めに満タン、ターンの終わりに少し戻る
var max_ki: int = 0
var ki: int = 0
var strength: int
var agility: int
var defense: int
var weapon_atk: int
var weapon_family: String = ""
var rank: int = 1
## 画面での形と色（計算には使わない）
var shape: String = "circle"
## 図形の大きさの倍率（ボスは大きい）
var size: float = 1.0
## 1ターンに行動する回数
var actions: int = 1
var target_rule: String = "random"
var color: Color = Color(0.8, 0.8, 0.8)
var skills: Array[String] = []
## 敵の行動の重み。[{"skill": id, "weight": 数}] の形
var ai: Array = []
## ボスの仕掛け（UnitDef.gimmick と同じ）
var gimmick: Dictionary = {}
## 属性の弱点と耐性（UnitDef と同じ）
var weak: Array = []
var resist: Array = []


## 動かない置き物（木箱など）。倒さなくても勝てる
func is_prop() -> bool:
	return gimmick.get("prop", false)


func is_alive() -> bool:
	return hp > 0
