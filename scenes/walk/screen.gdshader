shader_type canvas_item;
// 3Dの絵を画面に出す。粗い粒のまま、縁を暗く落とす
uniform vec2 shift = vec2(0.0);
uniform float fade = 1.0;
uniform float flash = 0.0;

float b2(vec2 a) { a = floor(a); return fract(a.x / 2.0 + a.y * a.y * 0.75); }
float b8(vec2 a) { return ((b2(0.25 * a) * 0.25 + b2(0.5 * a)) * 0.25 + b2(a)); }

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 uv = UV + shift;
	// 粒の境目だけをなめらかにする
	vec2 p = uv * size;
	vec2 f = fwidth(p);
	vec2 q = floor(p) + clamp(fract(p) / max(f, vec2(0.0001)), 0.0, 0.5) + clamp((fract(p) - 1.0) / max(f, vec2(0.0001)) + 0.5, 0.0, 0.5);
	vec3 c = texture(TEXTURE, clamp(q / size, vec2(0.0), vec2(1.0))).rgb;
	vec2 v = (UV - 0.5) * vec2(1.0, 0.92);
	c *= 1.0 - smoothstep(0.36, 0.86, length(v) * 1.1) * 0.6;
	float n = 34.0;
	c = floor(c * n + b8(floor(p))) / n;
	COLOR = vec4(mix(c * fade, vec3(1.0, 0.96, 0.88), flash), 1.0);
}
