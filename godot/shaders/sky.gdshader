// Небо MarsBase.unity: на экране — цвет фона камеры, в свет окружения — Trilight (небо, экватор, земля).
// Фон не цветом Environment: в Compatibility фон Color/Clear Color со свечением выбеливает кадр (§10).
shader_type sky;

uniform vec3 background : source_color = vec3(0.36, 0.62, 0.95);
uniform vec3 sky_color : source_color = vec3(0.55, 0.66, 0.85);
uniform vec3 equator_color : source_color = vec3(0.62, 0.52, 0.48);
uniform vec3 ground_color : source_color = vec3(0.45, 0.28, 0.18);

void sky() {
	if (AT_CUBEMAP_PASS) {
		COLOR = EYEDIR.y > 0.0 ? mix(equator_color, sky_color, EYEDIR.y) : mix(equator_color, ground_color, -EYEDIR.y);
	} else {
		COLOR = background;
	}
}
