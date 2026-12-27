shader_type canvas_item;
render_mode unshaded;
// 島の地図。描いてある模型の絵（tools/bake_island.gd）に、夜の海の動き・灯りの揺らぎ・霧・灯台の光・町の輪を重ねる。
// 粗い粒と縁の暗さは、歩くダンジョンと同じ screen.gdshader があとからかける。
uniform sampler2D art : filter_linear_mipmap, repeat_disable;
// r = 灯りで明るい割合、g = 海の岸からの近さ（陸は 0、川と湖はごく小さい値）、b = 輪を描いてよい地面
uniform sampler2D mark : filter_linear_mipmap, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec2 world_size = vec2(880.0, 1180.0);
uniform vec2 screen_size = vec2(400.0, 720.0);
uniform vec2 offset = vec2(0.0);
uniform float zoom = 1.0;
uniform float clock = 0.0;
// 地図の縦の 1px は、地面ではこれだけ縮んで見えている
uniform float squash = 0.674;
// 町の輪: xy = 場所、z = 半径（0 なら無い）、w = 1 なら水色の光る輪、2 なら選んでいる町
uniform vec4 rings[4];
// 灯台の足もとと、灯りの高さ（画面での px）。海のまんなかの向きと、光の届く幅（cos）
uniform vec2 beam = vec2(0.0);
uniform float beam_up = 60.0;
uniform vec2 beam_sea = vec2(0.0, 1.0);
uniform float beam_wide = 0.34;
// 仲間のランタン: xy = 足もと、z = 強さ
uniform vec3 hand = vec3(0.0);

void fragment() {
	vec2 p = (UV * screen_size + offset) / zoom;
	vec2 at = p / world_size;
	vec2 dx = vec2(1.0 / zoom, 0.0) / world_size;
	vec2 dy = vec2(0.0, 1.0 / zoom) / world_size;
	vec3 c = textureGrad(art, at, dx, dy).rgb;
	vec3 m = textureGrad(mark, at, dx, dy).rgb;
	vec2 g = vec2(p.x, p.y / squash) * 0.1;
	float inside = step(0.0, at.x) * step(at.x, 1.0) * step(0.0, at.y) * step(at.y, 1.0);
	m *= inside;
	// 絵のふちは、外の海の色へ溶かす
	vec2 rim = min(p, world_size - p);
	c = mix(vec3(0.008, 0.030, 0.052), c, smoothstep(0.0, 26.0, min(rim.x, rim.y)));
	float t = clock;

	// 窓とランタンの揺らぎ
	vec2 cell = floor(g / 3.0);
	float k = dot(cell, vec2(3.1, 7.7));
	c *= 1.0 + m.r * (0.06 * sin(t * 7.0 + k) + 0.05 * sin(t * 12.3 + k * 2.0));

	// 水: うねりと、月あかりのきらめき、寄せる泡
	float wet = smoothstep(0.02, 0.06, m.g) + (1.0 - inside);
	if (wet > 0.0) {
		vec2 a = texture(grain, g * 0.13 + vec2(t * 0.013, t * 0.008)).gb;
		vec2 b = texture(grain, g.yx * 0.21 - vec2(t * 0.016, -t * 0.011)).gb;
		float swell = sin(g.x * 0.5 + g.y * 0.28 + t * 0.7) + sin(g.y * 0.72 - g.x * 0.22 + t * 0.5);
		c *= 1.0 + wet * (0.10 * swell + (a.x + b.y - 1.0) * 0.55);
		float s = smoothstep(0.78, 0.93, texture(grain, g * vec2(0.16, 0.33) + vec2(t * 0.020, 0.0)).r * 0.5 + texture(grain, g.yx * vec2(0.31, 0.14) - vec2(t * 0.017, 0.0)).r * 0.6);
		c += s * wet * vec3(0.085, 0.135, 0.155);
		float s0 = clamp((m.g - 0.15) / 0.85, 0.0, 1.0);
		float r0 = texture(grain, g * 0.09).r;
		float line = smoothstep(0.80, 1.0, sin((s0 + r0 * 0.30) * 17.0 - t * 0.9));
		float foam = line * smoothstep(0.52, 0.86, s0) * 0.40 + smoothstep(0.90, 1.0, s0 + (r0 - 0.5) * 0.16) * 0.55;
		c = mix(c, vec3(0.50, 0.62, 0.66), foam * wet * inside * 0.75);
	}

	// 灯台の回る光。灯りの高さから出て、海へ下りていく。海だけを照らし、島のほうを向くあいだは消える
	vec2 to = vec2(p.x - beam.x, (p.y - beam.y) / squash);
	float far = length(to);
	for (int i = 0; i < 3; i++) {
		to.y = (p.y - beam.y + beam_up * max(1.0 - far / 170.0, 0.0)) / squash;
		far = length(to);
	}
	vec2 ray = to / max(far, 0.01);
	float way = t * 0.32;
	float lit = smoothstep(0.972, 0.9995, abs(dot(ray, vec2(cos(way), sin(way))))) * smoothstep(4.0, 24.0, far) * (1.0 - smoothstep(130.0, 360.0, far));
	lit *= smoothstep(beam_wide, beam_wide + 0.26, dot(ray, beam_sea));
	// 岬の上を通るあいだは、空中の光の筋だけがうすく見える
	float over = clamp(wet, 0.0, 1.0);
	c += lit * mix(vec3(0.200, 0.172, 0.118) * (1.0 - smoothstep(45.0, 100.0, far)), c * vec3(0.9, 0.7, 0.45) + vec3(0.300, 0.268, 0.200), over);

	// 流れる夜霧。海の上ほど濃い
	float fog = 0.5 + 0.22 * sin(g.x * 0.11 + g.y * 0.06 + t * 0.13) + 0.17 * sin(g.y * 0.15 - g.x * 0.09 - t * 0.10) + 0.13 * sin((g.x + g.y) * 0.21 + t * 0.17);
	fog = smoothstep(0.55, 1.05, fog + (texture(grain, g * 0.020 + t * 0.002).a - 0.5) * 0.3);
	c = mix(c, vec3(0.20, 0.285, 0.335), fog * mix(0.10, 0.26, clamp(wet, 0.0, 1.0)) * (1.0 - m.r * 0.7));

	// 仲間のランタンの明るみ
	float h = length(vec2(p.x - hand.x, (p.y - hand.y) / squash));
	float warm = hand.z * pow(max(1.0 - h / 46.0, 0.0), 1.6);
	c += warm * (c * vec3(1.5, 0.95, 0.45) + vec3(0.07, 0.036, 0.012));

	// 町の輪。地面にだけ描くので、建物や木のうしろに隠れる
	for (int i = 0; i < 4; i++) {
		vec4 q = rings[i];
		if (q.z <= 0.0) { continue; }
		float d = length(vec2(p.x - q.x, (p.y - q.y) / squash)) - q.z;
		float thick = 1.5 / zoom;
		float edge = 1.0 - smoothstep(thick * 0.5, thick * 1.5, abs(d));
		float show = mix(0.22, 1.0, m.b);
		if (q.w < 1.5) {
			float pulse = 0.5 + 0.5 * sin(t * 3.0);
			c += vec3(0.30, 0.86, 0.95) * show * (edge * (0.55 + 0.35 * pulse) + (1.0 - smoothstep(0.0, 15.0, abs(d))) * (0.16 + 0.16 * pulse));
		} else {
			c = mix(c, vec3(0.98, 0.90, 0.72), edge * show * 0.85);
		}
	}
	COLOR = vec4(c, 1.0);
}
