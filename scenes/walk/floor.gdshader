shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled;
// 敷石の床。濡れた所はランタンの灯りを映す。歩く者の影もここで落とす
#include "light.gdshaderinc"
uniform sampler2D paving : filter_linear_mipmap, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec4 lamp_pos[10];
uniform vec4 lamp_col[10];
// 歩く者: x, z, 太さ, 背の高さ
uniform vec4 bodies[14];
uniform int body_count = 0;
uniform vec3 look = vec3(0.0, -1.0, 0.0);
varying vec3 w;

void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec4 ft = texture(paving, w.xz * 0.25);
	vec4 lm = texture(light_map, map_uv(w.xz));
	float rough = texture(grain, w.xz * 0.11).a + texture(grain, w.xz * 0.37).a * 0.4;
	float wet = smoothstep(0.44, 0.56, lm.a + (rough - 0.6) * 0.42 - ft.a * 0.12);
	// COLOR.a が 1 なら石畳でなく、草や土
	vec4 g1 = texture(grain, w.xz * 0.31);
	vec4 g2 = texture(grain, w.zx * 0.13 + 0.37);
	float turf = COLOR.a;
	wet *= 1.0 - turf * 0.55;
	vec3 n = normalize(mix(vec3((ft.g - 0.5) * 1.5, 1.0, (ft.b - 0.5) * 1.5), vec3((g1.g - 0.5) * 1.3, 1.0, (g1.b - 0.5) * 1.3), turf));
	vec2 rp = vec2(sin(w.x * 7.0 + TIME * 1.7) + sin(w.z * 9.0 - TIME * 1.3), sin(w.z * 8.0 + TIME * 1.5) + sin(w.x * 6.0 - TIME * 1.9)) * 0.012;
	n = normalize(mix(n, vec3(rp.x, 1.0, rp.y), wet));
	vec3 alb = COLOR.rgb * mix(ft.r * 1.45, g1.r * g2.r * 2.1, turf) * mix(1.0, 0.36, wet);
	vec3 dir = texture(light_dir, map_uv(w.xz)).rgb * 2.0 - 1.0;
	// 影: 手元のランタンと床のあいだに、だれかの体があるか
	float shade = 1.0;
	float foot = 1.0;
	vec2 to = hand.xz - w.xz;
	float len2 = max(dot(to, to), 0.001);
	for (int i = 0; i < body_count; i++) {
		vec4 b = bodies[i];
		vec2 o = b.xy - w.xz;
		float t = clamp(dot(o, to) / len2, 0.0, 1.0);
		float d = length(o - to * t);
		float up = t * (hand.y - w.y);
		shade = min(shade, mix(1.0, smoothstep(b.z * 0.55, b.z * (1.0 + (1.0 - t) * 0.6), d), (1.0 - smoothstep(b.w * 0.7, b.w, up)) * step(b.z * 0.6, length(b.xy - hand.xz))));
		foot = min(foot, 0.45 + 0.55 * smoothstep(b.z * 0.4, b.z * 1.5, length(o)));
	}
	vec3 lit = ambient_at(n) + decode(lm.rgb) * flick(w) * max(0.0, 0.25 + 1.05 * dot(n, normalize(dir + vec3(0.0, 0.001, 0.0))));
	lit *= foot;
	lit += hand_light(w, n, hand_open(w + vec3(0.0, 0.05, 0.0)) * shade);
	lit += beam_light(w, n);
	vec3 c = alb * lit * 1.25;
	if (wet > 0.02) {
		vec3 r = reflect(look, n);
		float rl = max(dot(r.xz, r.xz), 0.001);
		vec3 refl = vec3(0.0);
		for (int i = 0; i < 10; i++) {
			vec3 l = lamp_pos[i].xyz - w;
			float t = dot(l.xz, r.xz) / rl;
			if (t > 0.0) {
				vec2 m = l.xz - r.xz * t;
				float dx = dot(m, m);
				float dy = r.y * t - l.y;
				refl += lamp_col[i].rgb * (exp(-dx * 42.0 - dy * dy * 8.0) * 1.7 + exp(-dx * 3.2 - dy * dy * 0.9) * 0.14);
			}
		}
		c += refl * wet * foot + wet * ambient_col * 0.32;
	}
	ALBEDO = to_screen(veil(c, w, 1.0));
}
