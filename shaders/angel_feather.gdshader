// Перья ангела (CLAUDE.md §4): тот же PS1-вид, что у psx_lit (nearest, туман, предел света psx_light_max).
// Крылья и хвост двигают кости (scripts/angel_rig.gd); здесь — только мелочь поверх:
//   sway, sway_time — концы перьев дрожат каждый сам (COLOR.r — насколько далеко от крыла, COLOR.g — фаза);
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
uniform float sway = 1.0;
uniform float sway_time = 0.0;
uniform float floor_y = -1000.0;
uniform vec4 wall_plane = vec4(0.0, 1.0, 0.0, -1000.0);

uniform vec3 eye_world = vec3(0.0);
uniform float leak = 0.0;
uniform float leak_radius = 0.36;

varying float eye_dist;

void vertex() {
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	float loose = COLOR.r * COLOR.r * sway;
	float ph = COLOR.g * 6.283;
	if (is_tail) {
		p.x += sin(sway_time * 1.7 + ph - COLOR.r * 4.0) * 0.06 * loose;
		p.z += sin(sway_time * 1.3 + ph * 1.3 - COLOR.r * 3.0) * 0.05 * loose;
	} else {
		p.z += sin(sway_time * 2.1 + ph) * 0.06 * loose;
		p.x += sin(sway_time * 1.6 + ph * 1.7) * 0.02 * loose;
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
