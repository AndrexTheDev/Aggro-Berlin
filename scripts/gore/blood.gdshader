// ============================================================
// Blut-Decal-Shader (Phase 2) — MultiMesh-Ring-Buffer (max 150).
// PERFORMANCE: 1 MultiMeshInstance3D = 1 Draw Call für ALLE 150
// Blutflecken. Pro-Instanz-Farbe (COLOR) variiert Ton/Alpha.
// unshaded + depth_draw_never: keine Lichtkosten, kein Depth-Konflikt.
// Keine Render-Targets, keine echten Decal-Nodes (teuer auf iGPU).
// ============================================================
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, unshaded;

uniform sampler2D splat : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.34, 0.02, 0.02, 1.0);

void fragment() {
	vec4 t = texture(splat, UV);
	float a = t.a * COLOR.a;
	if (a < 0.04) {
		discard;
	}
	ALBEDO = tint.rgb * t.rgb * COLOR.rgb;
	ALPHA = a;
}
