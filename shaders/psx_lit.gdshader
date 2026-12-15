// PS1-материал: дрожание вершин в экранных координатах, аффинные текстуры, nearest, туман по вершинам.
// Все настройки — глобальные параметры шейдеров (Настройки проекта → Shader Globals), общие для всех материалов:
//   psx_snap_pixels — шаг сетки привязки вершин в пикселях внутреннего разрешения (0 — выкл, 1 — как на PS1);
//   psx_affine      — 0 — правильная перспектива, 1 — текстуры полностью аффинные (плывут);
//   psx_affine_near — ближе этого расстояния (м) аффинность плавно гаснет, чтобы вплотную у стены не было каши;
//   psx_fog_color, psx_fog_start, psx_fog_end — цвет тумана и где он начинается и где закрывает всё (м);
//   psx_light_max   — сколько максимум даёт один источник света: вплотную к огню нет белого пятна;
//   psx_ao_strength, psx_warm_strength — сила запечённого света в вершинах (0 — выкл, 1 — как запечено).
// Запечённый свет (scripts/vertex_light.gd): COLOR.rgb — затенение (множитель albedo), COLOR.a — 1 − тепло
// (тёплое пятно у огня, добавляется как свет). У моделей без цвета вершин COLOR белый — ничего не меняется.
// near_discard (у материала) — своё тело героя не рисуется ближе этого к камере.
shader_type spatial;
render_mode specular_disabled;

global uniform float psx_snap_pixels;
global uniform float psx_affine;
global uniform float psx_affine_near;
global uniform vec4 psx_fog_color;
global uniform float psx_fog_start;
global uniform float psx_fog_end;
global uniform float psx_light_max;
global uniform float psx_ao_strength;
global uniform float psx_warm_strength;
global uniform float psx_daylight_fill;

// Цвет и сила тёплых пятен (огонь — как Glows.FIRE).
const vec3 WARM_COLOR = vec3(1.0, 0.58, 0.22);
const float WARM_GAIN = 0.85;

uniform sampler2D albedo_texture : source_color, filter_nearest_mipmap, repeat_enable, hint_default_white;
uniform vec4 albedo_color : source_color = vec4(1.0);
// Собственная подсветка 0..1 (руки и светильник в кадре подсвечивает огонь).
uniform bool cloth_wind = false;
uniform bool bloodied = false;
uniform float key_glint = 0.0;
uniform float self_illum : hint_range(0.0, 1.0) = 0.0;
// 1 — подсветка сверху ярче, снизу темнее (светильник); 0 — ровная по всей поверхности (тело, руки).
uniform float self_illum_shade : hint_range(0.0, 1.0) = 1.0;
// Цвет подсветки: для рук — цвет огня.
uniform vec3 self_illum_color : source_color = vec3(1.0);
// Не рисовать то, что ближе этого расстояния к камере, м (0 — выкл). Только для своего тела героя:
// камера в голове, и шея, плечи, голова изнутри не должны попадать в кадр (тень рисует отдельный меш).
uniform float near_discard = 0.0;
// Не рисовать пиксели текстуры прозрачнее этого (0 — выкл). Для следов крови: край — дизером в самой текстуре.
uniform float alpha_cut = 0.0;
// Сдвиг к камере вдоль луча, м: base + k × расстояние, не больше 0,12 (0 — выкл). Только у плоского на полу
// (пелены, зерно, монеты — PropLibrary.flat_material): не мерцает с плитами при дрожании вершин (полировка демо 8).
uniform float depth_pull_base = 0.0;
uniform float depth_pull_k = 0.0;

// xy — UV, умноженные на w; z — сам w. Деление во fragment() убирает перспективную коррекцию.
varying vec3 affine_uv;
varying float affine_k;

varying vec3 daylight;

void vertex() {
	if (cloth_wind) {
		float phase = TIME * 1.63 + UV2.y * 3.4 - UV2.x * 2.1;
		VERTEX.xz += UV2.x * UV2.x * vec2(0.026 * sin(phase), 0.045 * sin(phase + 1.2) + 0.019 * sin(phase * 2.2));
	}
	// Свет от неба на верхних гранях и от мостовой снизу. Считаем на вершинах.
	float up = clamp((MODEL_NORMAL_MATRIX * NORMAL).y, -1.0, 1.0);
	vec3 sky_fill = vec3(0.105, 0.125, 0.16);
	vec3 stone_fill = vec3(0.175, 0.092, 0.037);
	daylight = mix(stone_fill, sky_fill, up * 0.5 + 0.5) * psx_daylight_fill;
	vec3 view_pos = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 pulled = view_pos;
	if (depth_pull_base > 0.0) {
		float vd = length(view_pos);
		pulled -= view_pos / max(vd, 0.001) * min(depth_pull_base + depth_pull_k * vd, min(0.12, vd * 0.5));
	}
	vec4 clip = PROJECTION_MATRIX * vec4(pulled, 1.0);
	if (psx_snap_pixels > 0.0 && clip.w > 0.0) {
		// NDC -1..1 → сетка с шагом psx_snap_pixels пикселей
		vec2 grid = VIEWPORT_SIZE * 0.5 / psx_snap_pixels;
		vec2 ndc = clip.xy / clip.w;
		clip.xy = round(ndc * grid) / grid * clip.w;
	}
	POSITION = clip;
	affine_uv = vec3(UV * clip.w, clip.w);
	// Вплотную (до psx_affine_near) — без аффинности, к 2×psx_affine_near — в полную силу
	affine_k = psx_affine * clamp(clip.w / max(psx_affine_near, 0.001) - 1.0, 0.0, 1.0);
	// Туман по расстоянию до камеры, как на PS1 — считается в вершинах

}

void fragment() {
	if (near_discard > 0.0 && length(VERTEX) < near_discard) {
		discard;
	}
	vec2 uv = mix(UV, affine_uv.xy / affine_uv.z, affine_k);
	vec4 tex = texture(albedo_texture, uv);
	if (alpha_cut > 0.0 && tex.a < alpha_cut) {
		discard;
	}
	// Итог = свет × albedo + emission, поэтому так получается mix(освещённый цвет, туман, fog_k)
	// Туман на фрагмент, чтобы на длинных стенах не светились дальние углы.
	float mist = smoothstep(psx_fog_start, psx_fog_end, length(VERTEX));
	vec3 albedo = tex.rgb * albedo_color.rgb;
	if (bloodied) {
		vec2 p = floor(UV2 * 90.0) / 90.0;
		float grain = fract(sin(dot(p, vec2(75.31, 37.61))) * 723.1);
		float d = min(length(p * vec2(1.25, 0.8)), length(p - vec2(-0.09, 0.11)) + 0.064);
		float stain = 1.0 - smoothstep(0.09, 0.159, d + grain * 0.065);
		if (grain > 0.955 && d < 0.3) { stain = 0.9; }
		albedo = mix(albedo, vec3(0.29, 0.024, 0.028) * (0.55 + albedo.r * 0.7), stain);
	}
	// Запечённый свет в вершинах: затенение умножает albedo (и свет светильника тоже), тепло — добавочный свет
	vec3 baked = clamp(mix(vec3(1.0), COLOR.rgb, psx_ao_strength), 0.0, 1.0);
	float warm = (1.0 - COLOR.a) * psx_warm_strength;
	ALBEDO = albedo * baked * (1.0 - mist);
	float shade = mix(1.0, 0.3 + 0.7 * clamp(NORMAL.y * 0.5 + 0.5, 0.0, 1.0), self_illum_shade);
	vec3 glow = albedo * self_illum * shade * self_illum_color + albedo * baked * warm * WARM_COLOR * WARM_GAIN;
	// Затенение в углах и туман влияют и на отражённый свет.
	glow += albedo * baked * daylight;
	EMISSION = mix(glow + key_glint * vec3(1.0, 0.81, 0.46), psx_fog_color.rgb, mist);
}

// Ламберт, но вклад одного источника ограничен psx_light_max. Ограничиваем всю тройку RGB
// одним множителем, чтобы тёплый свет вблизи не выгорал в белый.
void light() {
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 c = LIGHT_COLOR / PI * ATTENUATION * ndl;
	float m = max(c.r, max(c.g, c.b));
	DIFFUSE_LIGHT += c * min(1.0, psx_light_max / max(m, 0.0001));
}
