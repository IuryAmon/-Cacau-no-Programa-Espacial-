shader_type canvas_item;
render_mode unshaded, blend_add;

// --- FIO COM ENERGIA: O BRILHO ---
//
// Vai num segundo desenho por cima do fio (ver fio_energia.gdshader) e só SOMA
// luz: as luzinhas vermelhas piscando à espera, a cabeça clara da energia
// correndo, e depois os pulsos verdes que continuam passando.

uniform sampler2D limiares : filter_nearest, repeat_disable;
uniform float frente = -1000.0;

void fragment() {
	vec4 arte = texture(TEXTURE, UV);
	float limiar = texture(limiares, UV).r;
	bool luzinha = arte.r > 0.6;
	float depois = frente - limiar;
	vec3 cor = vec3(0.0);

	if (limiar >= 0.0 && depois >= 0.0) {
		float cabeca = exp(-floor(depois) / 7.0);
		float pulso = step(fract((limiar - floor(TIME * 40.0)) / 48.0), 0.12);
		float forca = luzinha ? 0.5 : arte.r * (0.2 + 0.8 * pulso);
		cor = vec3(0.05, 0.75, 0.08) * forca + vec3(0.6, 1.0, 0.65) * cabeca;
	} else if (limiar >= 0.0 && luzinha) {
		cor = vec3(1.0, 0.06, 0.04) * (0.12 + 0.3 * step(fract(TIME * 0.8), 0.5));
	}
	COLOR = vec4(cor, arte.a);
}
