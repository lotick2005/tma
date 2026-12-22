// Перья ангела (CLAUDE.md §4, scripts/angel.gd): тот же PS1-вид, что у psx_lit (nearest, туман, предел света
// psx_light_max), плюс живость в вершинах — без костей:
//   flap, flap_lag — взмах: крыло гнётся дугой от корня, концы запаздывают (рад);
//   swing          — висячие перья отводятся вперёд (+) или назад (−), сильнее всего — длинные «пальцы» (рад);
//   curl           — «пальцы» сжимаются внутрь (рад);
//   tail_mid, tail_tip — на сколько отстали середина и конец хвоста (м, в осях модели);
//   floor_y        — ниже пола перья не уходят, а ложатся на него; wall_plane — упираются в стену и гнутся вдоль неё.
// leak — свет глаза, пробивающийся в щели между перьями (тёмные тексели — щели) рядом с диском eye_world.
shader_type spatial;
render_mode specular_disabled, skip_vertex_transform;

global uniform float psx_snap_pixels;
global uniform vec4 psx_fog_color;
global uniform float psx_fog_start;
global uniform float psx_fog_end;
global uniform float psx_light_max;

uniform sampler2D albedo_texture : source_color, filter_nearest, repeat_enable, hint_default_white;
// Текстуры тёмные: во сколько раз ярче, и сколько светится само (силуэт в тумане).
uniform float gain = 2.4;
uniform float dark_gap = 0.26;
uniform float self_glow = 0.09;
uniform float rim = 0.2;
// Туман скрывает ангела дальше, чем стены: во столько раз.
uniform float fog_reach = 2.5;

uniform bool is_tail = false;
uniform float arm_len = 2.3;
uniform float hang_from = 0.45;
uniform float hang_len = 1.8;
uniform float flap = 0.0;
uniform float flap_lag = 0.0;
uniform float swing = 0.0;
uniform float curl = 0.0;
uniform float sway = 0.0;
uniform vec3 tail_mid = vec3(0.0);
uniform vec3 tail_tip = vec3(0.0);
uniform float floor_y = -1000.0;
uniform vec4 wall_plane = vec4(0.0, 1.0, 0.0, -1000.0);

uniform vec3 eye_world = vec3(0.0);
uniform float leak = 0.0;
uniform float leak_radius = 0.36;

varying float eye_dist;

vec2 rot(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

void vertex() {
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	if (is_tail) {
		float t = clamp((-p.y - 0.4) / 1.95, 0.0, 1.0);
		vec3 off = tail_mid * 4.0 * t * (1.0 - t) + tail_tip * t * (2.0 * t - 1.0);
		p += off * step(0.0001, t);
		// Пряди живут каждая сама
		float ph = p.x * 9.0 + p.z * 7.0;
		p.x += sin(TIME * 1.7 + ph - t * 4.0) * 0.07 * t * sway;
		p.z += sin(TIME * 1.3 + ph * 1.3 - t * 3.0) * 0.06 * t * sway;
	} else {
		float s = clamp(-p.x / arm_len, 0.0, 1.0);
		float h = clamp((hang_from - p.y) / hang_len, 0.0, 1.0) * clamp(-p.x / (arm_len * 0.55), 0.0, 1.0);
		// «Пальцы»: дальняя половина, ниже остальных
		float f = smoothstep(0.45, 1.0, h);
		float ph = p.x * 6.0 + p.z * 5.0;
		float a = swing * h + sway * h * h * 0.09 * sin(TIME * 2.1 + ph);
		// Висячие перья — вокруг линии крыла (ось X): низ вперёд (+Z)
		p.yz = vec2(hang_from, 0.0) + rot(p.yz - vec2(hang_from, 0.0), -a);
		n.yz = rot(n.yz, -a);
		// Сжать «пальцы» внутрь
		float c = curl * f * f;
		vec2 pivot = vec2(-arm_len * 0.82, -0.15);
		p.xy = pivot + rot(p.xy - pivot, c);
		n.xy = rot(n.xy, c);
		// Взмах — вокруг корня, концы запаздывают
		float w = -(flap * s + flap_lag * (s * s * 0.6 + h * h * 0.8));
		p.xy = rot(p.xy, w);
		n.xy = rot(n.xy, w);
	}
	vec3 world = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	float d = dot(wall_plane.xyz, world) - wall_plane.w;
	if (d < 0.04) {
		world += wall_plane.xyz * (0.04 - d * 0.97);
	}
	float under = floor_y + 0.03 - world.y;
	if (under > 0.0) {
		world.y += under * 0.96;
	}
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * n);
	eye_dist = distance(world, eye_world);
	vec4 clip = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	if (psx_snap_pixels > 0.0 && clip.w > 0.0) {
		vec2 grid = VIEWPORT_SIZE * 0.5 / psx_snap_pixels;
		clip.xy = round(clip.xy / clip.w * grid) / grid * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	// Вблизи — честный nearest; вдали четыре выборки на пиксель, иначе перья рябят (мипмапов нет)
	vec2 dx = dFdx(UV) * 0.25;
	vec2 dy = dFdy(UV) * 0.25;
	vec3 tex = (texture(albedo_texture, UV + dx + dy).rgb + texture(albedo_texture, UV + dx - dy).rgb
		+ texture(albedo_texture, UV - dx + dy).rgb + texture(albedo_texture, UV - dx - dy).rgb) * 0.25;
	float lum = dot(tex, vec3(0.3, 0.59, 0.11));
	// Контраст перо — щель сохраняем: поднимаем светлое, тёмное остаётся тёмным
	// и уводим в холодный пепел, чтобы светильник не красил перья в рыжее
	tex = mix(tex, vec3(lum), 0.6) * vec3(0.99, 1.0, 1.02);
	vec3 albedo = tex * gain * 0.82 * mix(0.12, 1.0, smoothstep(0.01, dark_gap, lum));
	albedo /= 1.0 + 0.5 * albedo;
	float mist = smoothstep(psx_fog_start, psx_fog_end * fog_reach, length(VERTEX));
	ALBEDO = albedo * (1.0 - mist);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec3 glow = albedo * (self_glow + rim * edge) * vec3(0.9, 0.95, 1.0);
	float gap = 1.0 - smoothstep(0.03, 0.16, lum);
	float near_eye = exp(-eye_dist * eye_dist / (leak_radius * leak_radius));
	glow += leak * near_eye * (gap * 1.3 + albedo * 0.35);
	EMISSION = mix(glow, psx_fog_color.rgb, mist);
}

void light() {
	// Перо просвечивает: свет чуть заходит за край
	float ndl = clamp((dot(NORMAL, LIGHT) + 0.15) / 1.15, 0.0, 1.0);
	vec3 c = LIGHT_COLOR / PI * ATTENUATION * ndl;
	float m = max(c.r, max(c.g, c.b));
	// Светильник героя его почти не берёт: ангел светится своим
	float warm = smoothstep(0.1, 0.5, (LIGHT_COLOR.r - LIGHT_COLOR.b) / max(LIGHT_COLOR.r, 0.0001));
	c = mix(c, vec3(m) * vec3(0.62, 0.55, 0.5), warm);
	DIFFUSE_LIGHT += mix(1.0, 0.45, warm) * c * min(1.0, psx_light_max / max(m, 0.0001));
}
