// Виньетка URP (PostFX: intensity 0.18, smoothness 0.5) — в Godot её нет, слоем поверх 3D.
// Формула URP: d = |uv − 0.5| · intensity · 3, множитель кадра = (1 − d·d)^(smoothness · 5).
shader_type canvas_item;

uniform float intensity = 0.18;
uniform float smoothness = 0.5;

void fragment() {
	vec2 d = abs(UV - 0.5) * intensity * 3.0;
	float keep = pow(clamp(1.0 - dot(d, d), 0.0, 1.0), smoothness * 5.0);
	COLOR = vec4(0.0, 0.0, 0.0, 1.0 - keep);
}
