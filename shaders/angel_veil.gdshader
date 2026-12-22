// Глаза героя рядом с ангелом (scripts/angel_veil.gd), поверх кадра и под пост-эффектом.
// burn — ослепление: белое расползается от глаза ангела (eye_uv) на весь экран.
// cover — ладонь на лице: чернота, снизу под ладонью и в щели между пальцами виден пол; light — свет сквозь пальцы.
shader_type canvas_item;

uniform float burn = 0.0;
uniform vec2 eye_uv = vec2(0.5);
uniform float cover = 0.0;
uniform float light = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 px = floor(UV * vec2(320.0, 240.0));
	vec2 uv = (px + 0.5) / vec2(320.0, 240.0);
	vec3 col = vec3(0.0);
	float alpha = 0.0;
	if (cover > 0.001) {
		// Ладонь опускается сверху
		float slide = (1.0 - cover) * 1.25;
		vec2 q = uv + vec2(0.0, slide);
		// Пальцы — четыре, наискось; q.y вниз
		float slant = q.y + (q.x - 0.5) * 0.20 + 0.035 * sin(q.x * 3.1 + 0.6);
		// Нижний край ладони
		float below = smoothstep(0.70, 0.735, slant);
		float gap = 0.0;
		float skin = 0.0;
		for (int i = 0; i < 2; i++) {
			float at = 0.45 + 0.125 * float(i);
			float w = (0.010 + 0.007 * float(i)) * (0.35 + 0.65 * sin(clamp(q.x * 1.05, 0.0, 1.0) * 3.14159));
			float g = abs(slant - at);
			gap = max(gap, 1.0 - smoothstep(w * 0.6, w, g));
			skin = max(skin, exp(-max(g - w, 0.0) / 0.018));
		}
		skin = max(skin, exp(-abs(slant - 0.70) / 0.022));
		float seen = max(below, gap);
		// Края кадра темнее
		float vig = smoothstep(0.62, 0.30, abs(q.x - 0.5));
		seen *= vig;
		col = vec3(0.62, 0.13, 0.07) * skin * vig * (0.03 + light * 0.55);
		alpha = (1.0 - seen * 0.96) * smoothstep(0.0, 0.3, cover);
	}
	if (burn > 0.001) {
		float d = distance(uv * vec2(1.333, 1.0), eye_uv * vec2(1.333, 1.0));
		float b = burn * 1.9 - d * 0.75 * (1.0 - burn) + (hash(px) - 0.5) * 0.10 * (1.0 - burn);
		b = clamp(b, 0.0, 1.0);
		b = mix(b, 1.0, smoothstep(0.8, 1.0, burn));
		col = mix(col * alpha, vec3(1.0, 1.0, 0.98), b) / max(mix(alpha, 1.0, b), 0.001);
		alpha = mix(alpha, 1.0, b);
	}
	COLOR = vec4(col, alpha);
}
