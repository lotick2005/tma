// Корона вокруг диска ангела (рваная, как у затмения) и ореол за телом: добавочный свет, туман её не закрывает.
// inner — где начинается кольцо (доля половины квадрата), thickness — толщина кольца, rays — длина лучей.
// billboard — ореол всегда повёрнут к камере (сзади лучи бьют из-за перьев).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float power = 0.0;
uniform float inner = 0.4;
uniform float thickness = 0.05;
uniform float rays = 0.35;
uniform float haze = 0.0;
uniform bool billboard = false;
uniform vec3 tint : source_color = vec3(0.92, 0.96, 1.0);

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.545);
}

float noise(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}

void vertex() {
	if (billboard) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	}
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	// Угол по кругу без шва: 0..n, n целое
	float u = atan(p.y, p.x) / 6.2831853 + 0.5;
	float a1 = mix(noise(u * 90.0 + TIME * 0.6), noise((u - 1.0) * 90.0 + TIME * 0.6), smoothstep(0.92, 1.0, u));
	float a2 = mix(noise(u * 17.0 - TIME * 0.35), noise((u - 1.0) * 17.0 - TIME * 0.35), smoothstep(0.92, 1.0, u));
	float d = max(r - inner, 0.0);
	float ring = exp(-d / thickness) * step(inner, r);
	float ray = pow(a1, 3.0) * (0.35 + a2) * exp(-d / max(rays * (0.25 + a2 * a2), 0.001)) * step(inner, r);
	float soft = haze * pow(max(1.0 - r, 0.0), 2.2);
	float edge = smoothstep(1.0, 0.8, r);
	ALBEDO = tint * (ring + ray * 0.8 + soft) * power * edge;
}
