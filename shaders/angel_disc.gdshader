// Диск ангела: абсолютно чёрный, без тумана и света; внутри — один бледный глаз. Плоский квадрат, UV 0..1.
// lid — насколько открыт глаз (0 — только чернота), look — куда смотрит (−1..1), ring_glow — отсвет короны по краю.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform float lid = 0.0;
uniform vec2 look = vec2(0.0);
uniform float ring_glow = 0.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	p.y = -p.y;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	vec3 c = vec3(0.0);
	// Миндалевидный разрез; веки — сама чернота
	vec2 e = p / vec2(0.66, 0.44);
	float open = (1.0 - e.x * e.x) * lid;
	float inside = step(abs(e.y), open) * step(0.02, lid);
	if (inside > 0.5) {
		vec2 q = p - look * vec2(0.20, 0.10);
		float ir = length(q);
		float a = atan(q.y, q.x);
		// Белок: бледный, к краям темнеет, тонкие жилки
		float shade = 1.0 - 0.72 * pow(abs(e.y) / max(open, 0.001), 3.0) - 0.45 * e.x * e.x;
		float vein = smoothstep(0.93, 1.0, sin(a * 11.0 + sin(ir * 21.0) * 1.7)) * smoothstep(0.42, 0.8, ir);
		c = mix(vec3(1.0, 1.0, 0.95), vec3(0.55, 0.34, 0.32), vein * 0.5) * max(shade, 0.0);
		// Радужка: тонкие кольца
		float iris = 0.31;
		if (ir < iris) {
			float rings = 0.5 + 0.5 * sin(ir * 80.0 + 1.0);
			c = mix(vec3(0.16, 0.18, 0.20), vec3(0.72, 0.76, 0.80), rings);
			c *= 0.75 + 0.25 * sin(a * 37.0);
			c *= smoothstep(iris, iris - 0.07, ir) * 0.85 + 0.15;
		}
		c *= smoothstep(0.08, 0.115, ir);
	}
	c += vec3(1.0) * ring_glow * smoothstep(0.94, 1.0, r);
	ALBEDO = c;
}
