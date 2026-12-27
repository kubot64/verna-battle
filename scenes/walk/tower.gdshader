shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled;
// 灯台の塔。遠くからは小さく、霧にかすんで、陸のうしろに見える（場所と大きさは walk_scene.gd が決める）
#include "light.gdshaderinc"
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
// 0 なら本当の場所、1 ならいちばん遠い見え方
uniform float away = 0.0;
uniform vec3 look = vec3(0.0, -1.0, 0.0);
uniform float sea_y = 0.0;
// 遠いとき、根もとが粒になって消える高さの範囲
uniform vec2 melt = vec2(1.0, 13.0);
varying vec3 w;
varying vec3 wn;
varying vec3 baked;

void vertex() {
	// 灯りは本当の場所で計算する
	w = VERTEX;
	wn = NORMAL;
	baked = CUSTOM0.rgb;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	// 遠いあいだは、奥行きを海の面のすぐ手前までつぶす。陸はどれも海より手前なので、塔はそのうしろになる
	float to_sea = ((MODEL_MATRIX * vec4(VERTEX, 1.0)).y - sea_y) / -look.y;
	v.z -= max(to_sea, 0.0) * 0.994 * smoothstep(0.0, 0.05, away);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 a = abs(n);
	vec2 uv = a.y > 0.6 ? w.xz : (a.x > a.z ? w.zy : w.xy);
	float g = mix(texture(grain, uv * 0.47).r, 0.69, away);
	vec3 alb = COLOR.rgb * g * 1.45;
	// 上ほど灯室の光を受けて明るい
	vec3 lit = ambient_at(n) * (1.25 + 0.9 * smoothstep(3.0, 26.0, w.y)) + decode(baked) * flick(w);
	lit += hand_light(w, n, 1.0) * (1.0 - away);
	vec3 c = alb * lit * 1.25 + COLOR.rgb * COLOR.a * 1.9;
	// 霧: 根もとほど濃く、ところどころを薄い霧が流れる
	float drift = fog_noise(vec2(w.x - w.z, w.y * 1.6) * 0.8);
	float down = max(hand.y - 1.05 - w.y, 0.0);
	float low = 1.0 - smoothstep(0.0, mix(4.5, 15.0, away), w.y - 1.0);
	float f = low * mix(0.45 * drift, 0.75, away) + away * (0.30 + 0.25 * drift);
	f = max(f, smoothstep(2.0, 20.0, down) * (0.65 + 0.5 * drift));
	// 遠い塔の根もとは、霧の中へ粒になって溶けこむ
	vec2 px = floor(FRAGCOORD.xy);
	float dot4 = fract(52.9829189 * fract(dot(px, vec2(0.06711056, 0.00583715))));
	if (away > 0.0 && smoothstep(melt.x, melt.y, w.y + (drift - 0.5) * 5.0) + (1.0 - min(away * 6.0, 1.0)) < dot4) { discard; }
	ALBEDO = to_screen(mix(c, fog_col * mix(1.0, 0.9, away), clamp(f, 0.0, 0.96) * (1.0 - COLOR.a * 0.75)));
}
