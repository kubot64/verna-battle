shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled;
// 荷を運びこむ水路。暗い水が、ランタンの灯りを揺らして映す
#include "light.gdshaderinc"
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec4 lamp_pos[10];
uniform vec4 lamp_col[10];
uniform vec3 look = vec3(0.0, -1.0, 0.0);
// 1 なら海。うねりが大きく、岸に泡が寄せる
uniform float sea = 0.0;
varying vec3 w;

void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 a = texture(grain, w.xz * 0.16 + vec2(TIME * 0.018, TIME * 0.011)).gb - 0.5;
	vec2 b = texture(grain, w.zx * 0.29 - vec2(TIME * 0.022, -TIME * 0.015)).gb - 0.5;
	float swell = sin(w.x * 0.9 + w.z * 0.5 + TIME * 0.9) + sin(w.z * 1.3 - w.x * 0.4 + TIME * 0.7);
	vec3 n = normalize(vec3((a.x + b.x) * (0.42 + sea * 0.35) + sea * swell * 0.05, 1.0, (a.y + b.y) * (0.42 + sea * 0.35) + sea * swell * 0.04));
	vec4 lm = texture(light_map, map_uv(w.xz));
	vec3 lit = ambient_col * 2.6 + decode(lm.rgb) * 1.1 + hand_light(w, n, hand_open(w + vec3(0.0, 0.5, 0.0))) * 0.5;
	vec3 c = mix(vec3(0.075, 0.185, 0.19), vec3(0.10, 0.17, 0.205) * (1.0 + swell * 0.16), sea) * lit;
	c += beam_light(w, n) * 0.10 * sea;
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
	if (sea > 0.5) {
		// 岸の近さから、寄せる泡の筋
		float s0 = lm.a;
		float r0 = texture(grain, w.xz * 0.21).r;
		float line = smoothstep(0.80, 1.0, sin((s0 + r0 * 0.35) * 15.0 - TIME * 1.1));
		float foam = line * smoothstep(0.12, 0.5, s0) * 0.55 + smoothstep(0.72, 0.95, s0 + (r0 - 0.5) * 0.5);
		c = mix(c, vec3(0.62, 0.72, 0.74) * (lit * 0.8 + 0.05), clamp(foam, 0.0, 1.0) * 0.75);
	}
	// 波頭のきらめき
	float s = smoothstep(0.80, 0.93, texture(grain, w.xz * 0.45 + vec2(TIME * 0.03, 0.0)).r * 0.5 + texture(grain, w.zx * 0.4 - vec2(TIME * 0.026, 0.0)).r * 0.6);
	c += s * (lit * 0.10 + vec3(0.02, 0.034, 0.038));
	ALBEDO = to_screen(veil(c, w, 1.0));
}
