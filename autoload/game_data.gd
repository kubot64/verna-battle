extends Node
## 起動時に data/ のJSONを読み込み、どこからでも GameData.data で使えるようにする。

const DataLoader = preload("res://scripts/data/data_loader.gd")

var data: DataLoader
## 書き出したときの版（tools/build_web.sh が data/build.json に書く）。手元で動かすときは "dev"
var build_id: String = "dev"


func _ready() -> void:
	data = DataLoader.new()
	data.load_all()
	if FileAccess.file_exists("res://data/build.json"):
		var info: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/build.json"))
		if typeof(info) == TYPE_DICTIONARY:
			build_id = str(info.get("build", "dev"))
	print("データを読み込みました: 技 %d、敵 %d、味方 %d、編成 %d" % [
		data.skills.size(), data.enemies.size(), data.party.size(), data.encounters.size()])
