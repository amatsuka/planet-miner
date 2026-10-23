// Палитра MarsBase (PROJECT_FACTS §3): цвет и свечение — ячейкой текстуры 8×8 по UV, эмиссия всегда.
// Сплющивание базы в плоскость разреза (GDD §2): мировая z сжимается к df_cut_z.
// df_depth_squash: 0 — 3D, 0.95 — 2D (глубина 1 → 0.05). Нормали не трогаем: свет остаётся как в 3D.
shader_type spatial;
render_mode world_vertex_coords;

global uniform float df_cut_z;
global uniform float df_depth_squash;

uniform sampler2D albedo_map : source_color, filter_nearest;
uniform sampler2D emission_map : source_color, filter_nearest;
uniform float emission_energy = 2.5;
uniform float roughness = 0.85; // Smoothness 0.15 в Unity

void vertex() {
	VERTEX.z = mix(VERTEX.z, df_cut_z, df_depth_squash);
}

void fragment() {
	ALBEDO = texture(albedo_map, UV).rgb;
	EMISSION = texture(emission_map, UV).rgb * emission_energy;
	ROUGHNESS = roughness;
}
