shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled, cull_disabled;
// ランタンのまわりの、にじむ光。いつも画面を向く
uniform vec3 tint = vec3(1.0, 0.50, 0.18);
uniform vec3 look = vec3(0.0, -1.0, 0.0);
uniform float sea_y = 0.0;
uniform float sink = 0.0;
varying float k;
varying vec2 at;

void vertex() {
	at = VERTEX.xy * 2.0;
	k = 0.92 + 0.08 * sin(TIME * 7.0 + MODEL_MATRIX[3].x * 3.0 + MODEL_MATRIX[3].z * 5.0);
	// 視点のほうへ少し寄せて、壁にめりこまないようにする
	vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	c.xy += VERTEX.xy * length(MODEL_MATRIX[0].xyz);
	// 遠い塔の灯りは、塔と同じだけ奥へ沈める（tower.gdshader）
	float to_sea = max((MODEL_MATRIX[3].y - sea_y) / -look.y, 0.0);
	c.z += mix(1.2, 0.3 - to_sea * 0.99, sink);
	POSITION = PROJECTION_MATRIX * c;
}

void fragment() {
	float d = length(at);
	float a = pow(max(1.0 - d, 0.0), 1.7) * 0.22 + pow(max(1.0 - d * 2.2, 0.0), 1.6) * 0.45;
	ALBEDO = tint * a * k;
}
