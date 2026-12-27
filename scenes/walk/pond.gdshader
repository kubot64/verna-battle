shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// 底まで透ける緑の水の、水面だけ。ランタンを映し、岸や建物のきわに白い線を引く（水の中の色は light.gdshaderinc の sunk）
#include "light.gdshaderinc"
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec4 lamp_pos[10];
uniform vec4 lamp_col[10];
uniform vec3 look = vec3(0.0, -1.0, 0.0);
varying vec3 w;

void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float high(vec2 p) { return step(-0.3, texture(height_map, map_uv(p)).r); }

void fragment() {
	vec2 a = texture(grain, w.xz * 0.16 + vec2(TIME * 0.018, TIME * 0.011)).gb - 0.5;
	vec2 b = texture(grain, w.zx * 0.29 - vec2(TIME * 0.022, -TIME * 0.015)).gb - 0.5;
	vec3 n = normalize(vec3((a.x + b.x) * 0.5, 1.0, (a.y + b.y) * 0.5));
	vec4 lm = texture(light_map, map_uv(w.xz));
	vec3 lit = ambient_col * 0.9 + decode(lm.rgb) * 0.55 + hand_light(w, n, hand_open(w + vec3(0.0, 0.4, 0.0))) * 0.35;
	// 夜空の明るみを薄く映す
	vec3 c = vec3(0.10, 0.24, 0.20) * lit * 0.02;
	float al = 0.0;
	vec3 r = reflect(look, n);
	float rl = max(dot(r.xz, r.xz), 0.001);
	for (int i = 0; i < 10; i++) {
		vec3 l = lamp_pos[i].xyz - w;
		float t = dot(l.xz, r.xz) / rl;
		if (t > 0.0) {
			vec2 m = l.xz - r.xz * t;
			float dx = dot(m, m);
			float dy = r.y * t - l.y;
			c += lamp_col[i].rgb * (exp(-dx * 14.0 - dy * dy * 2.2) * 1.2 + exp(-dx * 1.6 - dy * dy * 0.4) * 0.10);
		}
	}
	// 岸のきわの白い線。ゆっくり寄せては引く
	float q = texture(grain, w.xz * 0.33 + TIME * 0.01).r;
	float s = 0.10 + 0.06 * sin(TIME * 1.1 + q * 9.0);
	float near = max(max(high(w.xz + vec2(s, 0.0)), high(w.xz - vec2(s, 0.0))), max(high(w.xz + vec2(0.0, s)), high(w.xz - vec2(0.0, s))));
	float s2 = s + 0.30;
	float wide = max(max(high(w.xz + vec2(s2, 0.0)), high(w.xz - vec2(s2, 0.0))), max(high(w.xz + vec2(0.0, s2)), high(w.xz - vec2(0.0, s2))));
	float foam = near * 0.75 + (wide - near) * smoothstep(0.62, 0.85, q) * 0.4;
	c += vec3(0.62, 0.86, 0.76) * (lit + 0.06) * foam;
	al += foam * 0.5;
	float k = smoothstep(0.80, 0.93, texture(grain, w.xz * 0.45 + vec2(TIME * 0.03, 0.0)).r * 0.5 + texture(grain, w.zx * 0.4 - vec2(TIME * 0.026, 0.0)).r * 0.6);
	c += k * (lit * 0.12 + vec3(0.02, 0.045, 0.036));
	// 水の下の影が見えるように、ごく薄い明るみは捨てて、照り返しだけ残す
	c = max(c - vec3(0.016, 0.022, 0.020), vec3(0.0));
	ALBEDO = to_screen(c);
	ALPHA = clamp(al, 0.0, 1.0);
}
