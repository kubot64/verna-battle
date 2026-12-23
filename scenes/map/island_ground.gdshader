shader_type canvas_item;
render_mode unshaded;
// 島の地面と海を1枚で描く（island_art.gd が一度だけ使う）。
// 海岸・川・湖までの距離と、なめらかな乱数から、起伏の陰・草地・砂漠・砂浜・崖・波打ち際の色を決める。
// 座標は地図の px（world.json の size）。光は左上から。

const int MAX_COAST = 160;
const int MAX_ISLE = 40;
const int MAX_WATER = 80;
const int MAX_RANGE = 16;

uniform vec2 world_size = vec2(880.0, 1180.0);
uniform vec2 coast[MAX_COAST];
uniform int coast_n = 0;
uniform vec2 isle[MAX_ISLE];
uniform int isle_n = 0;
// 川と湖: xy = 点、z = 半径、w = 1 なら次の点とつなぐ
uniform vec4 water[MAX_WATER];
uniform int water_n = 0;
uniform vec2 range_line[MAX_RANGE];
uniform int range_n = 0;
// 砂漠: xy = 中心、zw = 半径
uniform vec4 desert = vec4(145.0, 696.0, 110.0, 155.0);

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p, int octaves) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < octaves; i++) {
		sum += noise(p) * amp;
		p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.03 + vec2(17.3, 9.1);
		amp *= 0.5;
	}
	return sum;
}

float seg_dist(vec2 p, vec2 a, vec2 b) {
	vec2 e = b - a;
	vec2 w = p - a;
	return length(w - e * clamp(dot(w, e) / max(dot(e, e), 0.001), 0.0, 1.0));
}

// 島の内側が正の距離
float coast_dist(vec2 p) {
	float d = 1e9;
	float s = 1.0;
	vec2 b = coast[coast_n - 1];
	for (int i = 0; i < coast_n; i++) {
		vec2 a = coast[i];
		d = min(d, seg_dist(p, a, b));
		bool up = p.y >= a.y;
		bool down = p.y < b.y;
		bool side = (b.x - a.x) * (p.y - a.y) > (b.y - a.y) * (p.x - a.x);
		if ((up && down && side) || (!up && !down && !side)) {
			s = -s;
		}
		b = a;
	}
	return -s * d;
}

float isle_dist(vec2 p) {
	float d = 1e9;
	float s = 1.0;
	vec2 b = isle[isle_n - 1];
	for (int i = 0; i < isle_n; i++) {
		vec2 a = isle[i];
		d = min(d, seg_dist(p, a, b));
		bool up = p.y >= a.y;
		bool down = p.y < b.y;
		bool side = (b.x - a.x) * (p.y - a.y) > (b.y - a.y) * (p.x - a.x);
		if ((up && down && side) || (!up && !down && !side)) {
			s = -s;
		}
		b = a;
	}
	return -s * d;
}

// 川・湖の岸までの距離（外が正）
float water_dist(vec2 p) {
	float d = 1e9;
	for (int i = 0; i < water_n; i++) {
		vec4 a = water[i];
		if (a.w > 0.5) {
			vec4 b = water[i + 1];
			vec2 e = b.xy - a.xy;
			float t = clamp(dot(p - a.xy, e) / max(dot(e, e), 0.001), 0.0, 1.0);
			d = min(d, length(p - a.xy - e * t) - mix(a.z, b.z, t));
		} else {
			d = min(d, length(p - a.xy) - a.z);
		}
	}
	return d;
}

float range_near(vec2 p) {
	float d = 1e9;
	for (int i = 0; i < range_n - 1; i++) {
		d = min(d, seg_dist(p, range_line[i], range_line[i + 1]));
	}
	return 1.0 - smoothstep(14.0, 92.0, d + (noise(p / 26.0) - 0.5) * 34.0);
}

float desert_in(vec2 p) {
	float e = 1.0 - length((p - desert.xy) / desert.zw);
	e += (fbm(p / 46.0, 3) - 0.44) * 0.42;
	return smoothstep(-0.04, 0.14, e);
}

// 起伏の高さ（陰をつけるためだけに使う）
float height(vec2 p, float mountain, float sand) {
	float hills = fbm(p / 95.0, 4) * 26.0 + fbm(p / 22.0 + 40.0, 2) * 2.6;
	float ridged = (1.0 - abs(fbm(p / 40.0 + 7.0, 4) * 2.0 - 0.95)) * 34.0;
	// 砂丘: 風で並んだ、とぎれとぎれの波
	vec2 q = p + vec2(fbm(p / 48.0, 3), fbm(p / 48.0 + 9.0, 3)) * 62.0;
	float wave = fract((q.x * 0.45 + q.y) / 17.0);
	float dunes = (wave < 0.68 ? wave / 0.68 : (1.0 - wave) / 0.32) * 4.4 * smoothstep(0.30, 0.75, noise(p / vec2(34.0, 20.0) + 2.0));
	return mix(mix(hills, ridged, mountain), dunes + hills * 0.35, sand);
}

void fragment() {
	vec2 p = UV * world_size;
	vec2 q = p + (vec2(fbm(p / 40.0, 3), fbm(p / 40.0 + 31.0, 3)) - 0.44) * 20.0
		+ (vec2(noise(p / 7.0), noise(p / 7.0 + 13.0)) - 0.5) * 3.4;
	float shore = max(coast_dist(q), isle_dist(q));
	vec2 wq = p + (vec2(noise(p / 13.0), noise(p / 13.0 + 5.0)) - 0.5) * 5.0;
	float inland = water_dist(wq);
	// 川の水と海の水をなめらかにつなぐ（河口が自然に開く）
	float k = 9.0;
	float mixing = clamp(0.5 + 0.5 * (inland - shore) / k, 0.0, 1.0);
	float d = mix(inland, shore, mixing) - k * mixing * (1.0 - mixing);

	float mountain = range_near(p);
	float sand = desert_in(p);

	// --- 陸 ---
	const float STEP = 1.6;
	float h0 = height(p, mountain, sand);
	float hx = height(p + vec2(STEP, 0.0), mountain, sand);
	float hy = height(p + vec2(0.0, STEP), mountain, sand);
	vec3 n = normalize(vec3(h0 - hx, h0 - hy, STEP * 1.15));
	float lit = dot(n, normalize(vec3(-0.6, -0.7, 0.85)));
	float shade = clamp(0.5 + (lit - 0.677) * 1.15, 0.0, 1.0);

	float moist = fbm(p / 130.0 + 3.0, 4) + 0.10 * smoothstep(40.0, 0.0, inland) - 0.16 * (1.0 - smoothstep(0.0, 0.75, length((p - desert.xy) / desert.zw) - 1.0));
	vec3 land = mix(vec3(0.60, 0.58, 0.35), vec3(0.36, 0.48, 0.27), smoothstep(0.26, 0.60, moist));
	land = mix(land, vec3(0.50, 0.57, 0.33), smoothstep(0.52, 0.72, fbm(p / 38.0 + 60.0, 3)) * 0.55);
	// 北は少し冷たい色へ
	land = mix(land, vec3(0.50, 0.55, 0.42), 0.45 * (1.0 - smoothstep(0.08, 0.34, p.y / world_size.y)));
	land = mix(land, mix(vec3(0.45, 0.43, 0.37), vec3(0.60, 0.57, 0.50), fbm(p / 14.0, 3)), mountain * 0.9);
	land = mix(land, mix(vec3(0.80, 0.68, 0.44), vec3(0.88, 0.78, 0.55), noise(p / 50.0)), sand);
	land *= mix(vec3(0.70, 0.73, 0.79), vec3(1.24, 1.20, 1.08), shade);
	land *= 0.96 + 0.08 * noise(p / 2.2);

	// 岸: 海は砂浜か崖、川と湖は細い岸
	float sea_side = 1.0 - smoothstep(-2.0, 10.0, shore - inland);
	float cliff = smoothstep(0.50, 0.60, fbm(p / 80.0 + 21.0, 2) + 0.18 * (1.0 - smoothstep(0.05, 0.26, p.y / world_size.y)));
	float beach_w = mix(2.4, mix(9.0, 4.5, cliff) * (0.7 + 0.6 * noise(p / 18.0)), sea_side);
	vec3 beach = mix(vec3(0.52, 0.50, 0.32), mix(vec3(0.89, 0.81, 0.60), vec3(0.47, 0.43, 0.38) * (0.75 + 0.6 * noise(p / vec2(2.6, 6.0))), cliff), sea_side);
	land = mix(beach, land, smoothstep(beach_w * 0.6, beach_w * 1.35, d));
	land *= mix(0.72, 1.0, smoothstep(-0.5, 1.6, d));

	// --- 水 ---
	float deep = clamp(-shore / 95.0 + (fbm(p / 70.0 + 11.0, 3) - 0.44) * 0.5, 0.0, 1.0);
	vec3 sea = mix(vec3(0.31, 0.59, 0.61), vec3(0.17, 0.38, 0.49), smoothstep(0.0, 0.32, deep));
	sea = mix(sea, vec3(0.095, 0.20, 0.32), smoothstep(0.22, 0.95, deep));
	// さざ波
	float ripple = noise(vec2(p.x / 15.0 + noise(p / 24.0) * 3.0, p.y / 2.6));
	sea += (ripple - 0.5) * 0.035;
	vec3 river = mix(vec3(0.33, 0.56, 0.62), vec3(0.17, 0.37, 0.50), smoothstep(0.0, 15.0, -inland));
	river += (noise(p / vec2(5.0, 3.0)) - 0.5) * 0.05;
	vec3 wet = mix(river, sea, smoothstep(-6.0, 12.0, -shore));
	// 波打ち際の泡（岸に沿う3本。沖へ行くほど薄く途切れる）
	float wob = (noise(p / 17.0) - 0.5) * 5.0;
	float foam = (1.0 - smoothstep(0.6, 2.6, abs(d + 1.4))) * 0.85;
	foam += (1.0 - smoothstep(0.5, 1.7, abs(shore + 9.0 + wob))) * 0.42 * smoothstep(0.35, 0.6, noise(p / 21.0 + 4.0));
	foam += (1.0 - smoothstep(0.4, 1.5, abs(shore + 18.0 + wob * 1.6))) * 0.24 * smoothstep(0.45, 0.65, noise(p / 26.0 + 8.0));
	foam *= mix(0.22, 1.0, smoothstep(-8.0, 3.0, -shore));
	wet = mix(wet, vec3(0.93, 0.97, 0.96), clamp(foam, 0.0, 0.9));

	vec3 col = mix(wet, land, smoothstep(-0.6, 0.6, d));
	// 古地図の手ざわり: 紙の粒と、しみ、少しの黄ばみ
	col *= 0.965 + 0.07 * hash(floor(p * 1.6));
	col *= 0.95 + 0.10 * fbm(p / 210.0 + 70.0, 3);
	col = mix(col, col * vec3(1.05, 0.98, 0.84), 0.55);
	// 絵のふちは、地図のまわりの海の色（world_map.gd の SEA）へ溶かす
	vec2 rim = min(p, world_size - p);
	col = mix(vec3(0.09, 0.17, 0.27), col, smoothstep(0.0, 46.0, min(rim.x, rim.y)));
	COLOR = vec4(col, 1.0);
}
