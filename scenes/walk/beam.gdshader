shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled, cull_disabled;
// 灯台から伸びて回る光の帯。霧の中に見える
varying vec2 at;

void vertex() { at = UV; }

void fragment() {
	float side = 1.0 - abs(at.x * 2.0 - 1.0);
	float a = pow(side, 1.5) * pow(1.0 - at.y, 1.3) * smoothstep(0.0, 0.04, at.y);
	ALBEDO = vec3(1.0, 0.88, 0.62) * a * 0.085;
}
