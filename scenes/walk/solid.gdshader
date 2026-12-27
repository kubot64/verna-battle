shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled;
// 壁と置き物。灯りは頂点ごとに計算ずみ（CUSTOM0）
#include "light.gdshaderinc"
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
varying vec3 w;
varying vec3 wn;
varying vec3 baked;
// まわる歯車では、ざらつきの模様も一緒に回す
varying vec3 o;
varying vec3 on;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = mat3(MODEL_MATRIX) * NORMAL;
	o = VERTEX;
	on = NORMAL;
	baked = CUSTOM0.rgb;
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 a = abs(on);
	vec2 uv = a.y > 0.6 ? o.xz : (a.x > a.z ? o.zy : o.xy);
	vec4 g = texture(grain, uv * 0.47);
	vec2 b = (g.gb - 0.5) * 1.1;
	vec3 m = normalize(n + (a.y > 0.6 ? vec3(b.x, 0.0, b.y) : (a.x > a.z ? vec3(0.0, -b.y, b.x) : vec3(b.x, -b.y, 0.0))));
	vec3 alb = COLOR.rgb * g.r * 1.45;
	vec3 lit = ambient_at(m) + decode(baked) * flick(w) * (0.8 + 0.4 * dot(m, normalize(n + vec3(0.2, 0.6, 0.3))));
	lit += hand_light(w, m, hand_open(w + n * 0.12));
	lit += beam_light(w, m);
	ALBEDO = to_screen(veil(alb * lit * 1.25 + COLOR.rgb * COLOR.a * 1.9, w, 1.0));
}
