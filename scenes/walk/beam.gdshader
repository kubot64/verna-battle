shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled, cull_disabled;
// 灯台から伸びて回る光の帯。霧の中に見える
// 陸のある向き。そちらを向くあいだは消える（light.gdshaderinc の beam_land と同じ）
uniform vec2 beam_land = vec2(0.0);
varying vec2 at;
varying float open;

void vertex() {
	at = UV;
	// 帯のまんなかの向き。帯は x の向きに伸びている
	vec2 way = normalize((MODEL_MATRIX * vec4(sign(VERTEX.x), 0.0, 0.0, 0.0)).xz);
	open = 1.0 - smoothstep(0.47, 0.75, dot(way, beam_land));
}

void fragment() {
	float side = 1.0 - abs(at.x * 2.0 - 1.0);
	float a = pow(side, 1.5) * pow(1.0 - at.y, 1.3) * smoothstep(0.0, 0.04, at.y);
	ALBEDO = vec3(1.0, 0.88, 0.62) * a * open * 0.085;
}
