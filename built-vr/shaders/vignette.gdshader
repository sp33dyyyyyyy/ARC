shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled, skip_vertex_transform;

uniform float strength : hint_range(0.0, 1.0) = 0.0;
varying vec2 uv_v;

void vertex() {
	uv_v = UV;
	// Full-screen quad in clip space, drawn per eye.
	POSITION = vec4(VERTEX.xy * 2.0, 0.0, 1.0);
}

void fragment() {
	float d = length(uv_v - vec2(0.5)) * 1.6;
	float edge = smoothstep(1.0 - strength * 0.6, 1.0, d);
	ALBEDO = vec3(0.0);
	ALPHA = edge * strength;
}
