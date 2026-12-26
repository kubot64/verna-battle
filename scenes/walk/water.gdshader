shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled;
// 荷を運びこむ水路。暗い水が、ランタンの灯りを揺らして映す
#include "light.gdshaderinc"
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec4 lamp_pos[10];
uniform vec4 lamp_col[10];
uniform vec3 look = vec3(0.0, -1.0, 0.0);
varying vec3 w;

void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 a = texture(grain, w.xz * 0.16 + vec2(TIME * 0.018, TIME * 0.011)).gb - 0.5;
	vec2 b = texture(grain, w.zx * 0.29 - vec2(TIME * 0.022, -TIME * 0.015)).gb - 0.5;
	vec3 n = normalize(vec3((a.x + b.x) * 0.42, 1.0, (a.y + b.y) * 0.42));
	vec4 lm = texture(light_map, map_uv(w.xz));
	vec3 lit = ambient_col * 2.6 + decode(lm.rgb) * 1.1 + hand_light(w, n, hand_open(w + vec3(0.0, 0.5, 0.0))) * 0.5;
	vec3 c = vec3(0.075, 0.185, 0.19) * lit;
	// 岸の石積みのきわは、泡で明るい
	float shore = smoothstep(0.1, 0.35, texture(height_map, map_uv(w.xz)).r);
	c += shore * 0.02;
	vec3 r = reflect(look, n);
	float rl = max(dot(r.xz, r.xz), 0.001);
	for (int i = 0; i < 10; i++) {
		vec3 l = lamp_pos[i].xyz - w;
		float t = dot(l.xz, r.xz) / rl;
		if (t > 0.0) {
			vec2 m = l.xz - r.xz * t;
			float dx = dot(m, m);
			float dy = r.y * t - l.y;
			c += lamp_col[i].rgb * (exp(-dx * 14.0 - dy * dy * 2.2) * 1.3 + exp(-dx * 1.6 - dy * dy * 0.4) * 0.12);
		}
	}
	// 波頭のきらめき
	float s = smoothstep(0.80, 0.93, texture(grain, w.xz * 0.45 + vec2(TIME * 0.03, 0.0)).r * 0.5 + texture(grain, w.zx * 0.4 - vec2(TIME * 0.026, 0.0)).r * 0.6);
	c += s * (lit * 0.10 + vec3(0.02, 0.034, 0.038));
	ALBEDO = to_screen(c);
}
