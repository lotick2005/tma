shader_type spatial;
render_mode cull_disabled, specular_disabled;
global uniform float psx_snap_pixels;
global uniform vec4 psx_fog_color;
global uniform float psx_fog_start;
global uniform float psx_fog_end;
global uniform float psx_light_max;
uniform sampler2D hide_tex : source_color, filter_nearest, repeat_disable;
uniform float scorch = -0.3;
// Внутри горит светильник: кожа просвечивает, на ней — тень того, кто склонился над лежащим.
uniform float lit = 0.0;
// Из мира — в оси палатки (вход к −Z, низ — 0): у модели свои оси.
uniform mat4 to_tent = mat4(1.0);
const vec3 LAMP = vec3(0.12, 0.42, 1.05);
varying float height;
varying vec3 at;

float capsule(vec2 p, vec2 a, vec2 b, float r) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)) - r;
}

// Тень на передней стенке: луч от светильника через плоскость z = PLANE. Кто-то склонился над лежащим и поправляет одеяло.
const float PLANE = -0.45;
float figure(vec3 p, float t) {
	float k = (PLANE - LAMP.z) / min(p.z - LAMP.z, -0.001);
	if (k <= 0.0 || k >= 1.0) {
		return 0.0;
	}
	vec2 s = mix(LAMP.xy, p.xy, k);
	float bow = 0.05 * sin(t * 0.8) + 0.03 * sin(t * 0.37);
	vec2 hip = vec2(-0.42, 0.36);
	vec2 neck = vec2(-0.08 + bow, 0.76 - bow * 0.8);
	float d = capsule(s, hip, neck, 0.13);
	d = min(d, capsule(s, vec2(-0.45, 0.0), hip, 0.15));
	d = min(d, length(s - neck - vec2(0.13, 0.08)) - 0.085);
	vec2 hand = vec2(0.3 + 0.06 * sin(t * 1.3), 0.34 + 0.04 * sin(t * 1.9));
	d = min(d, capsule(s, neck - vec2(0.03, 0.06), hand, 0.035));
	d = min(d, capsule(s, vec2(-0.05, 0.13), vec2(0.8, 0.13), 0.12));
	return 1.0 - smoothstep(-0.012, 0.022, d);
}

void vertex() {
	height = VERTEX.y;
	at = (to_tent * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 2.4 + MODEL_MATRIX[3].x + VERTEX.z * 1.7 + height * 2.0;
	VERTEX.xz += COLOR.r * vec2(0.04*sin(t), 0.075*cos(t)+0.02*sin(t*2.7));
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX,1.0);
	if (psx_snap_pixels > 0.0 && clip.w > 0.0) {
		vec2 grid = VIEWPORT_SIZE * 0.5 / psx_snap_pixels;
		clip.xy = round(clip.xy / clip.w * grid) / grid * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	vec3 hide = texture(hide_tex, UV).rgb;
	float burn = smoothstep(height-0.18, height+0.07, scorch-hide.r*0.5);
	float fog = smoothstep(psx_fog_start, psx_fog_end, length(VERTEX));
	ALBEDO = hide * mix(1.0,0.045,burn) * (1.0-fog);
	EMISSION = psx_fog_color.rgb * fog;
	if (lit > 0.0) {
		vec3 d = at - LAMP;
		float glow = lit * (0.9 + 0.1 * sin(TIME * 9.0) * sin(TIME * 5.3)) / (0.75 + dot(d, d) * 0.1);
		float shade = figure(at, TIME);
		EMISSION += (hide * 2.1 + 0.07) * vec3(1.0, 0.56, 0.24) * glow * (1.0 - 0.97 * shade) * (1.0 - 0.6 * fog);
	}
}
void light() {
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 c = LIGHT_COLOR / PI * ATTENUATION * ndl;
	float m = max(c.r, max(c.g, c.b));
	DIFFUSE_LIGHT += c * min(1.0, psx_light_max / max(m, 0.0001));
}
