shader_type spatial;
// ============================================================
// clothing.gdshader — Klamotten-Zonen für das GLB-Rig (Phase 70)
// ------------------------------------------------------------
// Das Spieler-Modell (cody, CC0) ist EIN Skinned-Mesh mit EINER
// Surface. Statt fünf Materialien färbt dieser Shader nach der
// Bind-Pose: Höhe (Kopf / Oberteil / Hose) und Armachse (Ärmel /
// Haut). VERTEX ist in vertex() ungeskinnt -> die Zonen bleiben
// stabil, egal wie die Animation das Skelett verbiegt.
// Kosten: 1 Surface wie vorher, keine Textur, kein Screen-Read.
// ============================================================

uniform vec3 col_top : source_color = vec3(0.16, 0.16, 0.18);
uniform vec3 col_bottom : source_color = vec3(0.18, 0.24, 0.38);
uniform vec3 col_skin : source_color = vec3(0.82, 0.64, 0.52);
uniform vec3 col_outer : source_color = vec3(0.30, 0.33, 0.26);
// 1 = Jacke liegt über dem Oberteil (Rumpf + Ärmel in Jackenfarbe).
uniform float outer_on = 0.0;
// Anteil der Armlänge, den der Ärmel bedeckt (0.40 T-Shirt … 0.95 lang).
uniform float sleeve = 0.95;
// Mantel reicht so weit unter die Taille (m).
uniform float coat = 0.0;

// Bind-Pose-Maße des Spielers (cody, 1,89 m): Hüfte 0,96 / Hals 1,51,
// Schulter (0,19 | 1,46) -> Hand (0,58 | 1,07), Rumpf breiter als 0,24.
uniform float y_waist = 0.96;
uniform float y_neck = 1.52;
uniform float arm_x = 0.27;
uniform vec2 arm_from = vec2(0.19, 1.46);
uniform vec2 arm_to = vec2(0.58, 1.07);

varying vec3 v_bind;

void vertex() {
	v_bind = VERTEX;
}

void fragment() {
	vec3 c = mix(col_top, col_outer, outer_on);
	float ax = abs(v_bind.x);
	if (ax >= arm_x) {
		// Arm: Ärmel bis sleeve, danach Haut (Unterarm/Hand).
		vec2 d = arm_to - arm_from;
		float t = clamp(dot(vec2(ax, v_bind.y) - arm_from, d) / dot(d, d), 0.0, 1.0);
		if (t >= sleeve) {
			c = col_skin;
		}
	} else if (v_bind.y > y_neck) {
		c = col_skin;
	} else if (v_bind.y < y_waist - coat) {
		c = col_bottom;
	}
	ALBEDO = c;
	ROUGHNESS = 0.8;
}
