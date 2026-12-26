// 地下倉庫の灯り。壁のランタンは前もって計算した絵（light_map）と頂点の値、手元のランタンだけその場で計算する。
uniform sampler2D light_map : filter_linear, repeat_disable;
uniform sampler2D light_dir : filter_linear, repeat_disable;
uniform sampler2D height_map : filter_linear, repeat_disable;
uniform vec2 map_size = vec2(42.0, 64.0);
uniform vec3 hand = vec3(0.0, 1.0, 0.0);
uniform float hand_power = 1.0;
uniform vec3 ambient_col = vec3(0.10, 0.145, 0.205);

vec2 map_uv(vec2 p) { return (p + 0.5) / map_size; }

float flick(vec3 p) {
	vec2 c = floor(p.xz / 5.0);
	float k = dot(c, vec2(3.1, 7.7));
	return 0.95 + 0.035 * sin(TIME * 7.0 + k) + 0.03 * sin(TIME * 12.3 + k * 2.0);
}

vec3 ambient_at(vec3 n) {
	return ambient_col * (0.62 + 0.38 * n.y + 0.30 * max(0.0, dot(n, vec3(0.35, 0.2, 0.92))));
}

// p から手元のランタンまで、壁や積み荷にさえぎられないか
float hand_open(vec3 p) {
	vec3 d = hand - p;
	float v = 1.0;
	for (int i = 1; i < 11; i++) {
		vec3 q = p + d * (float(i) / 11.0);
		float over = texture(height_map, map_uv(q.xz)).r * 4.0 - q.y;
		v = min(v, 1.0 - smoothstep(0.0, 0.28, over));
	}
	return v;
}

vec3 hand_light(vec3 p, vec3 n, float open) {
	vec3 d = hand - p;
	float l = length(d);
	float k = clamp(1.0 - l * l / 72.0, 0.0, 1.0);
	float e = 2.7 * k * k / (0.55 + l * l * 0.30);
	return vec3(1.0, 0.60, 0.27) * e * max(0.08 + 0.92 * dot(n, d / max(l, 0.01)), 0.0) * open * hand_power * (0.96 + 0.04 * sin(TIME * 9.0));
}

vec3 decode(vec3 c) { return c * c * 4.0; }

vec3 tone(vec3 c) {
	c *= 0.92;
	vec3 t = clamp((c * (2.51 * c + 0.03)) / (c * (2.43 * c + 0.59) + 0.14), 0.0, 1.0);
	t = pow(t, vec3(1.0 / 2.12));
	t = mix(t, t * t * (3.0 - 2.0 * t), 0.3);
	float l = dot(t, vec3(0.3, 0.59, 0.11));
	t = mix(vec3(l), t, 1.14);
	t = mix(t, t * vec3(0.92, 0.99, 1.07), (1.0 - smoothstep(0.05, 0.4, l)) * 0.7);
	return max(t, vec3(0.0));
}

// 画面にそのまま出したい色を、描画の側の変換に合わせて戻す
vec3 to_screen(vec3 c) {
	c = tone(c);
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}
