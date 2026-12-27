shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled, cull_disabled;
// 空中を舞う粉: 坑道の土ぼこり、峠の雪、採掘場の結晶のきらめき。
// 仲間のまわりの箱の中を、はしまで行ったら反対側から出てくるように回す（粒の場所は1つも覚えない）
uniform vec3 center = vec3(0.0);
uniform vec3 box = vec3(26.0, 18.0, 26.0);
// 流れた道のり。風の強さが変わっても飛ばないよう、毎コマ足したものを受け取る
uniform vec3 drift = vec3(0.0);
uniform vec3 tint = vec3(0.4);
uniform float size = 0.05;
// 流れる向きへ伸ばす長さ（画面の上での向き）
uniform vec2 streak = vec2(0.0);
// 見せる粒の割合
uniform float amount = 1.0;
// 1 なら、またたく
uniform float twinkle = 0.0;
// ランタンの近くで明るくなる強さ
uniform vec3 hand = vec3(0.0);
uniform float warm = 0.0;
varying vec2 at;
varying vec3 col;

void vertex() {
	vec3 seed = COLOR.rgb;
	vec3 sway = vec3(sin(TIME * 0.9 + seed.y * 40.0), sin(TIME * 0.6 + seed.x * 50.0) * 0.5, cos(TIME * 0.8 + seed.z * 45.0)) * 0.35;
	vec3 p = mod(seed * box + drift * (0.7 + 0.6 * seed.z) + sway - center, box) - box * 0.5;
	vec3 q = abs(p) / (box * 0.5);
	float edge = 1.0 - smoothstep(0.75, 1.0, max(q.x, max(q.y, q.z)));
	vec3 w = p + center;
	at = UV * 2.0 - 1.0;
	float s = size * (0.6 + 0.9 * seed.x) * step(COLOR.a, amount);
	vec4 v = VIEW_MATRIX * vec4(w, 1.0);
	v.xy += at * s + streak * at.y * (0.6 + 0.8 * seed.y);
	float k = mix(1.0, pow(0.5 + 0.5 * sin(TIME * (1.5 + seed.y * 2.5) + seed.x * 60.0), 6.0), twinkle);
	float l = length(w - hand);
	col = (tint * k + vec3(1.0, 0.55, 0.22) * warm * exp(-l * l * 0.16)) * edge;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float a = max(1.0 - length(at), 0.0);
	ALBEDO = col * a * a;
}
