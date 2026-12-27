shader_type spatial;
render_mode unshaded, cull_disabled;
global uniform float psx_snap_pixels;
global uniform vec4 psx_fog_color;
global uniform float psx_fog_start;
global uniform float psx_fog_end;
uniform vec3 fires[4];
uniform int fire_count = 0;
// world XZ, age (0..1), amplitude
uniform vec4 rings[4];
varying vec3 world;
varying float swell;

float wave(vec2 point) {
	float sum = 0.0;
	for (int i=0; i<4; i++) {
		vec4 r = rings[i];
		if (r.w > 0.0) {
			float d = length(point-r.xy) - r.z*2.15;
			float fade = 1.0-smoothstep(0.0,0.42,abs(d));
			sum += cos(26.0*d)*fade*r.w*(1.0-r.z);
		}
	}
	return sum;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	swell = sin(dot(world.xz,vec2(2.4,1.5))+TIME*1.7)
		+ 0.58*cos(dot(world.xz,vec2(-1.6,3.8))-TIME*1.21);
	VERTEX.y += 0.012*swell + 0.019*clamp(wave(world.xz),-2.0,2.0);
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX,1.0);
	if (psx_snap_pixels > 0.0 && clip.w > 0.0) {
		vec2 grid = VIEWPORT_SIZE*0.5/psx_snap_pixels;
		clip.xy = round(clip.xy/clip.w*grid)/grid*clip.w;
	}
	POSITION = clip;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD - world;
	float ripple = wave(world.xz);
	float chop = sin(world.z*32.0 + world.x*3.1 + swell*2.7 + TIME*2.6);
	chop += 0.52*sin(world.x*13.0-world.z*21.0-TIME*1.5);
	vec3 water = vec3(0.012,0.022,0.036)*(1.0+0.19*swell+0.13*chop)
		+ vec3(0.055,0.079,0.103)*max(0.0,ripple);
	for (int i=0; i<4; i++) {
		if (i >= fire_count) { break; }
		vec3 fire = fires[i]-world;
		vec2 axis = fires[i].xz-CAMERA_POSITION_WORLD.xz;
		axis /= max(0.001,length(axis));
		float side = dot(fire.xz,vec2(-axis.y,axis.x));
		float along = dot(fire.xz,axis);
		float offset = side + 0.064*chop + 0.055*swell + 0.16*ripple;
		float width = 0.094 + 0.052*chop + 0.025*abs(swell);
		float strip = 1.0-smoothstep(0.0,width*1.9,abs(offset));
		float glint = smoothstep(-0.9,1.3,chop+0.55*ripple);
		float distance_fade = smoothstep(-0.2,0.16,along)*(1.0-smoothstep(0.3,5.6,along));
		float mirror = abs(eye.y)*along - fire.y*length(eye.xz);
		float intensity = distance_fade*(0.24+0.76/(1.0+0.35*mirror*mirror));
		water += vec3(1.0,0.46,0.14)*intensity*strip*(0.18+0.78*glint);
	}
	float mist = smoothstep(psx_fog_start,psx_fog_end,length(VERTEX));
	ALBEDO = mix(min(water,vec3(0.96)),psx_fog_color.rgb,mist);
}
