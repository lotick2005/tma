shader_type spatial;
render_mode cull_disabled, specular_disabled;
global uniform float psx_snap_pixels;
global uniform vec4 psx_fog_color;
global uniform float psx_fog_start;
global uniform float psx_fog_end;
global uniform float psx_light_max;
uniform sampler2D hide_tex : source_color, filter_nearest, repeat_disable;
uniform float scorch = -0.3;
varying float height;

void vertex() {
	height = VERTEX.y;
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
}
void light() {
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 c = LIGHT_COLOR / PI * ATTENUATION * ndl;
	float m = max(c.r, max(c.g, c.b));
	DIFFUSE_LIGHT += c * min(1.0, psx_light_max / max(m, 0.0001));
}
