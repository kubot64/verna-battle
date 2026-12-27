// 歩くダンジョンの灯り。壁のランタンは前もって計算した絵（light_map）と頂点の値、手元のランタンだけその場で計算する。
uniform sampler2D light_map : filter_linear, repeat_disable;
uniform sampler2D light_dir : filter_linear, repeat_disable;
uniform sampler2D height_map : filter_linear, repeat_disable;
uniform vec2 map_size = vec2(42.0, 64.0);
uniform vec3 hand = vec3(0.0, 1.0, 0.0);
uniform float hand_power = 1.0;
uniform vec3 ambient_col = vec3(0.10, 0.145, 0.205);
uniform float height_scale = 4.0;
// 霧。低い所ほど濃く、手元のランタンのまわりは晴れる
uniform vec3 fog_col = vec3(0.0);
uniform float fog_power = 0.0;
// 底の見えない谷: 足もとからこれだけ下で、霧や暗がりにすっかり沈む（0 なら使わない）
uniform float abyss = 0.0;
// 灯台の回る光: xyz は出どころ、w は強さ。向きは水平の向き
uniform vec4 beam_from = vec4(0.0);
uniform vec2 beam_dir = vec2(1.0, 0.0);
// 陸のある向き。灯台は海だけを照らし、陸の側は遮る板で暗い（0 なら、どちらも照らす）
uniform vec2 beam_land = vec2(0.0);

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
		float over = texture(height_map, map_uv(q.xz)).r * height_scale - q.y;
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

// 回る光が当たっている所を明るくする
vec3 beam_light(vec3 p, vec3 n) {
	if (beam_from.w <= 0.0) { return vec3(0.0); }
	vec3 d = beam_from.xyz - p;
	float l = max(length(d.xz), 0.01);
	float c = dot(-d.xz / l, beam_dir);
	float a = smoothstep(0.955, 0.995, abs(c)) * smoothstep(4.5, 9.0, l) * (1.0 - smoothstep(34.0, 60.0, l));
	a *= 1.0 - smoothstep(0.47, 0.75, dot(-d.xz / l, beam_land));
	return vec3(1.0, 0.90, 0.66) * a * beam_from.w * (0.35 + 0.65 * max(dot(n, normalize(d)), 0.0));
}

// 底まで透ける水に沈んだ町のとき 1。水面の高さと、深みの色
uniform float pond = 0.0;
uniform float pond_y = 0.0;
uniform vec3 deep_col = vec3(0.004, 0.058, 0.046);

// 水の中の物の色: 深いほど緑に沈み、水面の揺らぎの光の網がかかる。水ぎわは濡れて暗い
vec3 sunk(vec3 c, vec3 p) {
	if (pond < 0.5) { return c; }
	float d = pond_y - p.y;
	if (d <= 0.0) {
		return c * mix(0.45, 1.0, smoothstep(0.0, 0.30, -d));
	}
	vec2 q = p.xz * 1.35;
	float a = sin(q.x + sin(q.y * 1.3 + TIME * 0.7) * 1.2 + TIME * 0.5);
	float b = sin(q.y * 1.1 + sin(q.x * 1.2 - TIME * 0.6) * 1.3 - TIME * 0.4);
	float net = pow(1.0 - abs(a * 0.5 + b * 0.5), 7.0);
	c = c * vec3(0.46, 1.25, 0.98) + net * vec3(0.030, 0.105, 0.080) * (0.02 + c * 13.0) * exp(-d * 0.35);
	return mix(deep_col, c, exp(-d * d * 0.055 - d * 0.04));
}

float fog_noise(vec2 p) {
	return 0.5 + 0.22 * sin(p.x * 0.37 + p.y * 0.21 + TIME * 0.21) + 0.17 * sin(p.y * 0.53 - p.x * 0.31 - TIME * 0.17) + 0.11 * sin((p.x + p.y) * 0.93 + TIME * 0.33);
}

// 霧をかける。灯りの当たった所は、霧も明るくなる
vec3 veil(vec3 c, vec3 p, float k) {
	c = sunk(c, p);
	if (fog_power <= 0.0) { return c; }
	float low = 1.0 - smoothstep(-1.6, 2.4, p.y - (hand.y - 1.05) * 0.65);
	float near = smoothstep(1.5, 8.5, length(p.xz - hand.xz));
	float a = clamp(low * (0.25 + 0.95 * fog_noise(p.xz)) * (0.30 + 0.70 * near) * fog_power, 0.0, 0.9) * k;
	// 塔の上から見下ろす下の景色は、霧の海に沈む
	a = max(a, smoothstep(3.0, 22.0, hand.y - 1.05 - p.y) * (0.72 + 0.4 * fog_noise(p.xz * 0.6)) * min(fog_power, 1.0));
	a = min(a, 0.97);
	if (abyss > 0.0) { a = max(a, smoothstep(1.5, abyss, hand.y - 1.05 - p.y)); }
	// 水の中には霧をかけない
	if (pond > 0.5 && p.y < pond_y - 0.01) { return c; }
	vec3 lm = texture(light_map, (p.xz + 0.5) / map_size).rgb;
	return mix(c, fog_col + lm * lm * 0.55 + beam_light(p, vec3(0.0, 1.0, 0.0)) * 0.25, a);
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
