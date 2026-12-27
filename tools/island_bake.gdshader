shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled;
// エルダ島の模型を描く（tools/bake_island.gd だけが使う）。色の調子は歩くダンジョンと同じ light.gdshaderinc。
// 遊ぶときには動かさないので、月あかりの影も灯りの影も、1点ずつ丁寧に計算する。
#include "res://scenes/walk/light.gdshaderinc"
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D high : filter_linear, repeat_disable;
uniform float high_max = 14.0;
uniform float high_low = -1.6;
uniform vec2 field = vec2(88.0, 175.0);
uniform vec4 lamp_at[128];
uniform vec4 lamp_rgb[128];
uniform int lamp_n = 0;
uniform vec3 look = vec3(0.0, -0.674, -0.738);
// 0 = 地面、1 = 置き物と山、2 = 水
uniform int kind = 0;
// 0 = 絵、1 = 高さ、2 = 重ねる動きのための印
uniform int pass_no = 0;
uniform vec3 moon_dir = vec3(-0.70, 0.62, 0.22);
uniform vec3 moon_col = vec3(0.60, 0.70, 0.86);
varying vec3 w;
varying vec3 wn;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
}

float ground(vec2 p) {
	return texture(high, p / field).r * (high_max - high_low) + high_low;
}

float open_to(vec3 p, vec3 dir, float far, int steps, float soft) {
	float v = 1.0;
	for (int i = 1; i <= steps; i++) {
		float t = far * float(i) / float(steps);
		vec3 q = p + dir * t;
		v = min(v, 1.0 - smoothstep(0.0, soft * (0.25 + t * 0.10), ground(q.xz) - q.y));
	}
	return v;
}

float hollow(vec3 p, vec3 n) {
	float o = 0.0;
	for (int i = 0; i < 10; i++) {
		float a = float(i) * 0.6283;
		float up = 0.0;
		for (int k = 1; k < 5; k++) {
			float t = 0.28 * float(k * k);
			up = max(up, (ground(p.xz + vec2(cos(a), sin(a)) * t) - p.y) / t);
		}
		o += 1.0 - up / sqrt(1.0 + up * up);
	}
	return mix(0.25, 1.0, o / 10.0);
}

vec3 raw(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 a = abs(n);
	vec2 uv = a.y > 0.6 ? w.xz : (a.x > a.z ? w.zy : w.xy);
	vec4 g = texture(grain, uv * 0.47);
	vec4 g2 = texture(grain, uv.yx * 0.13 + 0.37);
	vec2 b = (g.gb - 0.5) * (kind == 0 ? 1.3 : 0.9);
	vec3 m = normalize(n + (a.y > 0.6 ? vec3(b.x, 0.0, b.y) : (a.x > a.z ? vec3(0.0, -b.y, b.x) : vec3(b.x, -b.y, 0.0))));
	vec3 alb = COLOR.rgb * mix(g.r, g.r * g2.r * 1.45, kind == 0 ? 0.6 : 0.4) * 1.45;
	float glow = kind == 1 ? COLOR.a : 0.0;
	if (kind == 0) {
		// 道: 踏みかためた明るい土。ふちは草にかすれ、わだちが2本
		float d = UV.x + (g.a - 0.5) * 1.6;
		float road = (1.0 - smoothstep(2.4, 3.6, d)) * smoothstep(0.0, 0.5, w.y);
		vec3 dirt = vec3(0.74, 0.55, 0.345) * (0.72 + g.r * 0.55);
		dirt *= mix(0.80, 1.0, smoothstep(0.25, 0.75, abs(UV.x - 1.35)));
		alb = mix(alb * mix(0.72, 1.0, smoothstep(3.0, 6.5, d)), dirt, road);
	}
	float moon = 0.0;
	vec3 md = normalize(moon_dir);
	vec3 from = w + n * 0.10;
	if (pass_no != 1) {
		moon = max(dot(m, md), 0.0) * open_to(from, md, 15.0, 90, 0.5);
	}
	float ao = hollow(w + vec3(0.0, 0.05, 0.0), n);
	vec3 lit = ambient_at(m) * ao + moon_col * moon;
	vec3 warm = vec3(0.0);
	vec3 refl = vec3(0.0);
	vec3 wave = normalize(vec3((texture(grain, w.xz * 0.19).gb - 0.5).x * 0.5, 1.0, (texture(grain, w.zx * 0.31).gb - 0.5).y * 0.5));
	vec3 r = reflect(look, wave);
	for (int i = 0; i < lamp_n; i++) {
		vec3 d = lamp_at[i].xyz - w;
		float l = length(d);
		float reach = lamp_at[i].w;
		if (kind == 2) {
			float rl = max(dot(r.xz, r.xz), 0.001);
			float t = dot(d.xz, r.xz) / rl;
			if (t > 0.0 && l < 9.0) {
				vec2 o = d.xz - r.xz * t;
				float dx = dot(o, o);
				float dy = r.y * t - d.y;
				refl += lamp_rgb[i].rgb * min(lamp_rgb[i].a, 2.0) * (1.0 - smoothstep(4.0, 9.0, l)) * (exp(-dx * 9.0 - dy * dy * 0.8) * 0.75 + exp(-dx * 1.4 - dy * dy * 0.3) * 0.10);
			}
		}
		if (l > reach) { continue; }
		vec3 u = d / max(l, 0.01);
		float k = 1.0 - (l / reach) * (l / reach);
		float e = lamp_rgb[i].a * k * k / (0.6 + l * l * 0.42);
		float v = open_to(from, u, max(l - 0.35, 0.05), 14, 0.35);
		warm += lamp_rgb[i].rgb * e * max(0.16 + 0.9 * dot(m, u), 0.0) * (0.14 + 0.86 * v);
	}
	lit += warm;
	vec3 c = alb * lit * 1.25;
	if (kind == 2) {
		// 海: 岸に近いほど浅い青緑。月あかりが、うねりの背を細く照らす
		float shore = COLOR.r;
		float river = COLOR.g;
		float pool = COLOR.b;
		vec3 deep = mix(vec3(0.030, 0.066, 0.092), vec3(0.055, 0.155, 0.165), smoothstep(0.35, 1.0, shore));
		deep = mix(deep, vec3(0.085, 0.185, 0.215), river);
		deep = mix(deep, vec3(0.03, 0.26, 0.19), pool);
		float swell = texture(grain, w.xz * vec2(0.055, 0.11)).a * 0.6 + texture(grain, w.xz * vec2(0.15, 0.31) + 0.4).a * 0.4;
		c = deep * (0.75 + 0.55 * swell) * (0.55 + 0.45 * open_to(w + vec3(0.0, 0.05, 0.0), md, 9.0, 50, 0.6)) * mix(1.0, ao, 0.6);
		c += deep * warm * 2.2 + refl;
	}
	c += COLOR.rgb * glow * 1.9;
	// 低い所と水の上に、うすい夜霧
	float low = 1.0 - smoothstep(-0.2, 3.4, w.y);
	c = mix(c, fog_col, clamp(low * fog_power * (0.5 + 0.5 * texture(grain, w.xz * 0.021).a), 0.0, 0.8));
	if (pass_no == 1) {
		ALBEDO = raw(vec3(clamp((w.y - high_low) / (high_max - high_low), 0.0, 1.0)));
	} else if (pass_no == 2) {
		// r = 灯りで明るい割合、g = 海の岸からの近さ（陸は 0）、b = 印の輪を描いてよい地面
		vec3 lum = vec3(0.3, 0.59, 0.11);
		float part = dot(alb * warm * 1.25 + (kind == 2 ? refl : vec3(0.0)) + COLOR.rgb * glow * 0.6, lum);
		float sea = kind == 2 ? mix(0.15 + 0.85 * COLOR.r, 0.08, step(0.5, max(COLOR.g, COLOR.b))) : 0.0;
		// この描き方では、書いた値がそのまま絵に入る
		ALBEDO = vec3(clamp(part / (part + 0.05), 0.0, 1.0), sea, kind == 1 ? 0.0 : 1.0);
	} else {
		ALBEDO = to_screen(c);
	}
}
