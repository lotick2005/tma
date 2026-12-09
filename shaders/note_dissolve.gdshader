shader_type canvas_item;
// Оригинал записки растворяется в перевод (CLAUDE.md §6): дизеринг по пикселям экрана 320×240, матрица Байера 4×4.
// t = 0 — виден только оригинал (invert = true), t = 1 — только перевод (invert = false).

uniform float t : hint_range(0.0, 1.0) = 1.0;
uniform bool invert = false;

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[y * 4 + x]) + 0.5) / 16.0;
}

void fragment() {
	float b = bayer4(floor(FRAGCOORD.xy));
	bool show = invert ? (b >= t) : (b < t);
	if (!show) {
		discard;
	}
}
