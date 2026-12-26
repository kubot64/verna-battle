shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled;
// 動く者と、動く物（門の格子など）
#include "light.gdshaderinc"
uniform vec3 look = vec3(0.0, -1.0, 0.0);
varying vec3 w;
varying vec3 wn;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = normalize(wn);
	vec2 uv = map_uv(w.xz);
	vec3 dir = normalize(texture(light_dir, uv).rgb * 2.0 - 1.0 + vec3(0.0, 0.001, 0.0));
	vec3 lit = ambient_at(n) * 1.9 + decode(texture(light_map, uv).rgb) * flick(w) * (0.4 + 1.1 * max(0.0, dot(n, dir)));
	vec3 h = hand_light(w, n, 1.0) + hand_light(w, normalize(hand - w), 1.0) * 0.18;
	// ランタンのすぐそばでも白く飛ばない
	lit += h / (1.0 + dot(h, vec3(0.3, 0.6, 0.1)) * 0.9);
	lit /= 1.0 + dot(lit, vec3(0.3, 0.6, 0.1)) * 0.22;
	lit += beam_light(w, n) * 0.6;
	float rim = pow(1.0 - clamp(dot(n, -look), 0.0, 1.0), 2.2);
	vec3 c = COLOR.rgb * lit * 1.3 + rim * vec3(0.40, 0.55, 0.80) * 0.30 * (0.35 + 0.65 * max(0.0, n.y + 0.3));
	ALBEDO = to_screen(veil(c, w, 0.35) + COLOR.rgb * COLOR.a * 1.9);
}
