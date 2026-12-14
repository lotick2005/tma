// Дым частицами (полировка демо 11: печь гончара) — для CPUParticles3D (один MultiMesh — один вызов отрисовки,
// работает в Compatibility). Квадрат всегда к камере, мягкий круглый клуб (texture), цвет и прозрачность — COLOR
// частицы (рамп CPUParticles3D: внизу тёплый от огня, выше серый, к концу тает). Туман — как в psx_lit: по вершинам,
// клуб в тумане растворяется в его цвете.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

global uniform vec4 psx_fog_color;
global uniform float psx_fog_start;
global uniform float psx_fog_end;

uniform sampler2D puff_texture : source_color, filter_linear, hint_default_white;
// Насколько дым темнее/светлее цвета частицы во тьме и днём — общий множитель.
uniform float density = 1.0;

varying float fog_k;

void vertex() {
	// Билборд частицы с сохранением её масштаба (как у BaseMaterial3D, billboard particles)
	mat4 mv = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	mv = mv * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	// Разные фазы завихрения. Расчёт на вершинах, без дополнительных текстур.
	float phase = float(INSTANCE_ID) * 2.39996 + TIME * 0.57;
	float a = phase + 0.42 * sin(phase * 1.7);
	VERTEX.xy = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
	mv[3].x += (sin(phase) + 0.38 * sin(phase * 2.7)) * length(mv[0].xyz) * 0.19;
	MODELVIEW_MATRIX = mv;
	vec3 view_pos = (mv * vec4(VERTEX, 1.0)).xyz;
	fog_k = clamp((length(view_pos) - psx_fog_start) / max(psx_fog_end - psx_fog_start, 0.001), 0.0, 1.0);
}

void fragment() {
	vec4 t = texture(puff_texture, UV);
	ALBEDO = mix(COLOR.rgb, psx_fog_color.rgb, fog_k);
	ALPHA = t.a * COLOR.a * density * (1.0 - fog_k * 0.8);
}
