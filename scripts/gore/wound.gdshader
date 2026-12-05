// ============================================================
// Wund-Shader (Phase 2) — 12 Treffer-Sphären als vec4-Uniform-Array.
// KEINE Render-Targets, kein RenderTexture, kein Decal-Node.
// PERFORMANCE: 12 Distanz-Tests im Fragment (frühes break bei
// wound_count), 1 Shader-Programm für alle NPCs, Uniform-Array
// = 12*16 = 192 Byte pro verwundetem NPC. Vertex-Colors als Albedo.
// xyz = Trefferposition (Rig-lokal), w = Radius (0 = inaktiv).
// ============================================================
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 wounds[12];
uniform int wound_count = 0;
uniform mat4 rig_from_world = mat4(1.0);
uniform vec4 wound_core : source_color = vec4(0.22, 0.015, 0.015, 1.0);
uniform vec4 wound_rim : source_color = vec4(0.42, 0.05, 0.03, 1.0);
uniform float roughness_base = 0.85;

varying vec3 rig_pos;

void vertex() {
	// Mesh-lokal -> Welt -> Rig-lokal, damit Wunden am Körper "kleben".
	rig_pos = (rig_from_world * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 base = COLOR.rgb;
	float core = 0.0;
	float rim = 0.0;
	for (int i = 0; i < 12; i++) {
		if (i >= wound_count) {
			break;
		}
		float r = max(wounds[i].w, 0.0001);
		float d = distance(rig_pos, wounds[i].xyz);
		float c = 1.0 - smoothstep(r * 0.40, r * 0.78, d);
		float ring = (1.0 - smoothstep(r * 0.78, r, d)) - c;
		core = max(core, c);
		rim = max(rim, max(ring, 0.0));
	}
	vec3 col = mix(base, wound_rim.rgb, clamp(rim, 0.0, 1.0));
	col = mix(col, wound_core.rgb, clamp(core, 0.0, 1.0));
	ALBEDO = col;
	// Feuchte Wunde glänzt stärker (kein echter Specular-Map-Aufwand).
	ROUGHNESS = mix(roughness_base, 0.30, clamp(core, 0.0, 1.0));
	METALLIC = 0.0;
}
