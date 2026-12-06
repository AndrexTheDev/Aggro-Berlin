// ============================================================
// water.gdshader — Berliner Gewässer (Phase 13)
// ------------------------------------------------------------
// Eigener Code. Muster aus freien Quellen (MIT):
//  * ocean3d-lite: EINE Wellenfunktion für Grafik und Physik.
//    Die zwei Vertex-Wellen sind zahlenmäßig identisch zu
//    WaterLib.WAVE_A / WAVE_B — Auftrieb sitzt auf der Fläche,
//    die man sieht.
//  * taillight pixelated water: eigene sync_time-Uniform statt
//    TIME. Godot setzt TIME nach 3600 s zurück -> Wellensprung.
// ------------------------------------------------------------
// iGPU-GESETZ: KEIN hint_screen_texture / hint_depth_texture.
// Transparente Materialien mit Screen-Read kosten einen
// Backbuffer-Copy; auf der Zielhardware verboten. Tiefe wird
// über die Wellenhöhe und eine Fresnel-Kante angedeutet, die
// feine Kräuselung lebt nur in der Normale (kein Mesh-Detail).
// ------------------------------------------------------------
// Fläche darf NICHT rotiert/skaliert werden (Wellen rechnen in
// Weltkoordinaten). Größe über PlaneMesh.size, Unterteilung
// über subdivide_width/depth — LOD-abhängig im Streamer.
// ============================================================
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform float sync_time = 0.0;
// (Phase 36) Eigene, gekachelte Kräuselung — ersetzt bei has_normal_map>0.5
// das Sinus-Paar. Feine Physik (WaterLib) bleibt unangetastet (0.012 m).
uniform sampler2D water_normal_map : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float has_normal_map = 0.0;
uniform vec4 shallow_color : source_color = vec4(0.13, 0.24, 0.30, 0.86);
uniform vec4 deep_color : source_color = vec4(0.05, 0.11, 0.17, 0.94);
uniform vec4 crest_color : source_color = vec4(0.42, 0.55, 0.58, 1.0);
uniform float ripple_strength = 0.55;
uniform float sparkle : hint_range(0.0, 1.0) = 0.35;

// Muss zu WaterLib.WAVE_A / WAVE_B passen.
const vec4 WAVE_A = vec4(1.0, 0.0, 0.060, 16.0);
const float SPEED_A = 0.90;
const vec4 WAVE_B = vec4(0.6, 0.8, 0.035, 8.0);
const float SPEED_B = 1.45;

varying float v_crest;
varying vec3 v_world;

float wave_h(vec2 p, float t) {
	float ka = TAU / WAVE_A.w;
	float kb = TAU / WAVE_B.w;
	float ha = WAVE_A.z * sin(dot(p, WAVE_A.xy) * ka + t * SPEED_A);
	float hb = WAVE_B.z * sin(dot(p, WAVE_B.xy) * kb + t * SPEED_B);
	return ha + hb;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = wave_h(wp.xz, sync_time);
	VERTEX.y += h;
	// Analytische Normale der beiden groben Wellen.
	float e = 0.5;
	float hx = wave_h(wp.xz + vec2(e, 0.0), sync_time) - wave_h(wp.xz - vec2(e, 0.0), sync_time);
	float hz = wave_h(wp.xz + vec2(0.0, e), sync_time) - wave_h(wp.xz - vec2(0.0, e), sync_time);
	NORMAL = normalize(vec3(-hx / (2.0 * e), 1.0, -hz / (2.0 * e)));
	v_crest = clamp(h * 8.0 + 0.5, 0.0, 1.0);
	v_world = wp;
}

void fragment() {
	// Feine Kräuselung: eigene Normal-Textur (Phase 36) oder Sinus-Fallback.
	// Amplitude 0.012 m -> für den Auftrieb vernachlässigbar, deshalb
	// rechnet WaterLib sie bewusst nicht mit (dokumentiert).
	float t = sync_time;
	float r1;
	float r2;
	vec3 ripple;
	if (has_normal_map > 0.5) {
		vec2 wuv1 = v_world.xz * 0.055 + vec2(t * 0.021, t * 0.014);
		vec2 wuv2 = v_world.xz * 0.118 - vec2(t * 0.017, t * 0.025);
		vec3 t1 = texture(water_normal_map, wuv1).rgb * 2.0 - 1.0;
		vec3 t2 = texture(water_normal_map, wuv2).rgb * 2.0 - 1.0;
		vec2 xy = (t1.xy + t2.xy) * 0.5 * (0.55 + 0.45 * ripple_strength);
		ripple = normalize(vec3(xy, 1.0));
		r1 = t1.x;
		r2 = t2.y;
	} else {
		r1 = sin(dot(v_world.xz, vec2(0.9, 0.4)) * 2.4 + t * 2.6);
		r2 = sin(dot(v_world.xz, vec2(-0.3, 0.95)) * 4.8 + t * 3.4);
		ripple = normalize(vec3(r1 * 0.30 * ripple_strength, r2 * 0.30 * ripple_strength, 1.0));
	}
	// NORMAL_MAP ist Tangent-Space (+Z heraus) und damit eindeutig.
	// NORMAL in fragment() wäre View-Space — die Wellen-Normale aus
	// vertex() bleibt deshalb unangetastet.
	NORMAL_MAP = ripple;
	NORMAL_MAP_DEPTH = 1.0;

	// Tiefe Andeutung ohne Depth-Buffer: Kamm hell, Tal dunkel.
	vec3 base = mix(deep_color.rgb, shallow_color.rgb, v_crest);
	ALBEDO = mix(base, crest_color.rgb, smoothstep(0.72, 1.0, v_crest) * 0.5);
	ALPHA = mix(deep_color.a, shallow_color.a, v_crest);
	ROUGHNESS = 0.12;
	METALLIC = 0.25;
	SPECULAR = 0.6;
	// Sonnenfunkeln auf Kämmen (billig, kein Post-Prozess).
	float glint = pow(max(0.0, r1 * r2), 8.0) * sparkle * v_crest;
	EMISSION = vec3(glint * 0.35, glint * 0.38, glint * 0.40);
}
