extends HBoxContainer
## 左上に置く、効果音とBGMのあり/なしの切り替え


func _ready() -> void:
	add_theme_constant_override("separation", 2)
	_add("効果音", func(): return Sfx.enabled, func(on):
		Sfx.enabled = on
		if on:
			Sfx.play("hit"))
	_add("BGM", func(): return Bgm.enabled, func(on): Bgm.set_enabled(on))


func _add(label: String, getter: Callable, setter: Callable) -> void:
	var b := Button.new()
	b.flat = true
	b.add_theme_font_size_override("font_size", 12)
	b.modulate = Color(1, 1, 1, 0.6)
	b.text = "%s %s" % [label, "あり" if getter.call() else "なし"]
	b.pressed.connect(func():
		setter.call(not getter.call())
		RunState.save_settings()
		b.text = "%s %s" % [label, "あり" if getter.call() else "なし"])
	add_child(b)
