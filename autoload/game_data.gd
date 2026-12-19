extends Node
## 起動時に data/ のJSONを読み込み、どこからでも GameData.data で使えるようにする。

const DataLoader = preload("res://scripts/data/data_loader.gd")

var data: DataLoader


func _ready() -> void:
	data = DataLoader.new()
	data.load_all()
	print("データを読み込みました: 技 %d、敵 %d、味方 %d、編成 %d" % [
		data.skills.size(), data.enemies.size(), data.party.size(), data.encounters.size()])
