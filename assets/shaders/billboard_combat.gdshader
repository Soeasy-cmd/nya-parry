shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, fog_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.95, 0.85, 1.0);

// Subtle, proportion-preserving anime polish (NO rubber-band stretching!)
uniform float breathe_speed = 2.6;
uniform float breathe_amp = 0.012;
uniform float walk_phase = 0.0;
uniform float walk_amount : hint_range(0.0, 1.0) = 0.0;

uniform float lean_x : hint_range(-0.30, 0.30) = 0.0;
uniform float squash_y : hint_range(0.90, 1.08) = 1.0;
uniform float crouch_offset : hint_range(-0.45, 0.25) = 0.0;
uniform float torso_twist : hint_range(-0.25, 0.25) = 0.0;
uniform float roll_rad : hint_range(-0.65, 0.65) = 0.0; // Clean rigid-body 2D tilt around feet (zero rubber stretch!)
uniform float hover_y : hint_range(-0.5, 1.2) = 0.0;    // Clean vertical levitation / kneel drop
uniform float flip_x = 1.0;                             // +1.0 normal, -1.0 clean horizontal mirror for alternating left/right slashes!
uniform float vel_sway : hint_range(-0.5, 0.5) = 0.0;
uniform float hit_shake : hint_range(0.0, 0.20) = 0.0;

uniform float phase2_corruption : hint_range(0.0, 1.0) = 0.0;
uniform vec4 corruption_rim : source_color = vec4(0.1, 0.9, 1.0, 1.0);
uniform float alpha_mult : hint_range(0.0, 1.0) = 1.0;
uniform bool y_billboard = true;

void vertex() {
	float h_fac = clamp(1.0 - UV.y, 0.0, 1.0);
	float upper_mask = smoothstep(0.25, 0.80, h_fac);
	float head_mask = smoothstep(0.72, 0.98, h_fac);
	vec3 pos = VERTEX;

	// Clean rigid-feeling footwork bounce (tiny crisp hop, never stretches legs!)
	float stride_bob = abs(sin(walk_phase)) * 0.09 * walk_amount;
	pos.y += stride_bob;

	// Very subtle living breath & hair inertia
	pos.y += sin(TIME * breathe_speed) * breathe_amp * upper_mask;
	pos.x -= vel_sway * 0.08 * head_mask;

	// Gentle anticipation lean & subtle recoil (strictly clamped to keep anime proportions crisp!)
	float clamped_sq = clamp(squash_y, 0.91, 1.06);
	pos.x += clamp(lean_x, -0.22, 0.22) * upper_mask;
	pos.y = max(0.0, pos.y * clamped_sq + clamp(crouch_offset, -0.35, 0.18));
	pos.x *= (1.0 - abs(clamp(torso_twist, -0.22, 0.22)) * 0.14 * upper_mask);

	// Rigid-body tilt around feet pivot (gives Phase 2 hovering/lunging/knockdown drama with ZERO distortion!)
	pos.x *= (flip_x < 0.0 ? -1.0 : 1.0);
	if (abs(roll_rad) > 0.001) {
		float cr = cos(roll_rad);
		float sr = sin(roll_rad);
		vec2 rxy = vec2(pos.x * cr - pos.y * sr, pos.x * sr + pos.y * cr);
		pos.xy = rxy;
	}
	pos.y += hover_y;

	// Crisp impact vibration
	if (hit_shake > 0.001) {
		pos.x += sin(TIME * 95.0) * hit_shake;
	}

	VERTEX = pos;

	if (y_billboard) {
		vec3 cam_z = normalize(vec3(INV_VIEW_MATRIX[2].x, 0.0, INV_VIEW_MATRIX[2].z));
		vec3 cam_x = normalize(cross(vec3(0.0, 1.0, 0.0), cam_z));
		mat4 mat_world = mat4(
			vec4(cam_x * length(MODEL_MATRIX[0].xyz), 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(cam_z * length(MODEL_MATRIX[2].xyz), 0.0),
			MODEL_MATRIX[3]
		);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat_world;
	}
}

void fragment() {
	vec2 uv = UV;
	float hair_mask = smoothstep(0.45, 0.95, 1.0 - uv.y);
	uv.x += sin(TIME * 4.0 + uv.y * 10.0) * 0.0022 * hair_mask;

	vec4 tex = texture(albedo_tex, uv);
	if (tex.a < 0.14) {
		discard;
	}
	// Crisp alpha hardening: interior body pixels become 100% solid opaque while outer 1px hair edges stay silky!
	float solid_a = smoothstep(0.14, 0.42, tex.a);

	// Slight anime contrast/vibrancy lift so characters ALWAYS pop crisply over dark 3D arenas
	vec3 col = pow(max(tex.rgb, vec3(0.0)), vec3(0.95)) * tint_color.rgb;

	if (phase2_corruption > 0.01) {
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		vec3 dark_col = mix(vec3(luma * 0.65), col * 0.88, 0.60);
		float edge_pulse = (0.5 + 0.5 * sin(TIME * 5.2 + uv.y * 9.0)) * 0.24;
		col = mix(col, dark_col + corruption_rim.rgb * edge_pulse, phase2_corruption);
	}

	col = mix(col, flash_color.rgb * 1.45, flash_amount);
	ALBEDO = col;
	ALPHA = solid_a * alpha_mult;
}
