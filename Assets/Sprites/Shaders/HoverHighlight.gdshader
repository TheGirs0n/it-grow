// Подсветка при наведении: мягкое тёплое свечение по контуру картинки
// и лёгкое осветление самой картинки. Управляется из HoverHighlight.gd.
shader_type canvas_item;

// 0 — подсветки нет, 1 — полная (плавно меняется твином)
uniform float highlight : hint_range(0.0, 1.0) = 0.0;
uniform vec4 glow_color : source_color = vec4(1.0, 0.86, 0.42, 1.0);
// Толщина свечения в пикселях текстуры (скрипт пересчитывает из экранных пикселей)
uniform float glow_width = 20.0;
// Насколько осветлять саму картинку
uniform float brighten = 0.12;

const int RINGS = 4;
const int SAMPLES = 12;

// Во fragment() COLOR уже умножен на текстуру, а снаружи картинки её альфа 0 —
// ореол там пропал бы. Поэтому цвет вершины (modulate) передаём отдельно.
varying vec4 vertex_color;

void vertex() {
	vertex_color = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	// Без подсветки COLOR не трогаем: он уже правильный
	if (highlight > 0.001) {
		// Размер пикселя считаем сами: в Compatibility TEXTURE_PIXEL_SIZE бывает нулевым
		vec2 pixel_size = 1.0 / vec2(textureSize(TEXTURE, 0));
		// Ореол: на каждом кольце смотрим, какая доля точек попадает на картинку.
		// Ближние кольца дают яркий край, дальние — мягкое затухание.
		float halo = 0.0;
		for (int r = 1; r <= RINGS; r++) {
			float radius = glow_width * float(r) / float(RINGS);
			float ring = 0.0;
			for (int i = 0; i < SAMPLES; i++) {
				float angle = (float(i) + 0.5 * float(r)) * 6.2831853 / float(SAMPLES);
				vec2 offset = vec2(cos(angle), sin(angle)) * radius * pixel_size;
				ring += texture(TEXTURE, UV + offset).a;
			}
			float coverage = clamp(ring / (float(SAMPLES) * 0.5), 0.0, 1.0);
			float falloff = 1.0 - float(r - 1) / float(RINGS) * 0.85;
			halo = max(halo, coverage * falloff);
		}
		halo *= (1.0 - tex.a) * highlight * glow_color.a;

		vec3 lit = tex.rgb + glow_color.rgb * brighten * highlight;
		float alpha = tex.a + halo;
		vec3 rgb = alpha > 0.0 ? (lit * tex.a + glow_color.rgb * halo) / alpha : lit;
		COLOR = vec4(rgb, alpha) * vertex_color;
	}
}
