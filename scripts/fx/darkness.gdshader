shader_type canvas_item;
render_mode blend_mul;

// 暗道暗场：屏幕空间硬边压暗（3 档可读光带），
// 玩家周围 72px 可读，解谜后区域提亮，不用抖动/抗锯齿/动态 2D 光照。
uniform float dark_strength = 0.65;
uniform vec2 player_screen = vec2(320.0, 180.0);
uniform vec4 warm_rect = vec4(-4000.0, -4000.0, 0.0, 0.0);
uniform float warm_strength = 0.25;
uniform vec4 exit_rect = vec4(-4000.0, -4000.0, 0.0, 0.0);
uniform vec3 cold_tint = vec3(0.30, 0.38, 0.58);
uniform float readable_radius = 72.0;

void fragment() {
	vec2 px = UV * vec2(640.0, 360.0);
	float d = length(px - player_screen);
	float band = 1.0;
	if (d < readable_radius) {
		band = 0.0;
	} else if (d < readable_radius + 24.0) {
		band = 0.34;
	} else if (d < readable_radius + 48.0) {
		band = 0.67;
	}
	float strength = dark_strength;
	if (px.x >= warm_rect.x && px.x <= warm_rect.x + warm_rect.z && px.y >= warm_rect.y && px.y <= warm_rect.y + warm_rect.w && warm_rect.z > 0.0) {
		strength = min(strength, warm_strength);
	}
	if (px.x >= exit_rect.x && px.x <= exit_rect.x + exit_rect.z && px.y >= exit_rect.y && px.y <= exit_rect.y + exit_rect.w && exit_rect.z > 0.0) {
		strength = 0.0;
	}
	float local = strength * band;
	vec3 mul = mix(vec3(1.0), cold_tint, local);
	COLOR = vec4(mul, 1.0);
}
