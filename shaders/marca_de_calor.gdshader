shader_type canvas_item;
render_mode unshaded;

// --- MARCA DE CALOR (PIXEL ART) ---
//
// O pedaço de parede que o CanhaoLaser esquenta: incandescente no meio, vai do
// branco ao vermelho escuro e some esfriando de fora para dentro. A borda
// ESQUERDA do retângulo é a face da parede.

uniform vec2 tamanho = vec2(14.0, 54.0);
uniform float tamanho_pixel = 2.0;
// 0 = parede fria (nada aparece), 1 = em brasa.
uniform float calor : hint_range(0.0, 1.0) = 0.0;

float sorteio(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 celulas = floor(tamanho / tamanho_pixel);
	vec2 grade = floor(UV * tamanho / tamanho_pixel);
	vec2 p = vec2(grade.x / celulas.x, (grade.y + 0.5 - celulas.y * 0.5) / (celulas.y * 0.5));
	float t = calor * 1.25 - length(p) - 0.22 * sorteio(grade);

	vec4 cor = vec4(0.0);
	if (t > 0.72) {
		cor = vec4(1.0, 0.93, 0.8, 1.0);
	} else if (t > 0.48) {
		cor = vec4(1.0, 0.56, 0.3, 1.0);
	} else if (t > 0.24) {
		cor = vec4(0.93, 0.16, 0.1, 0.95);
	} else if (t > 0.0) {
		cor = vec4(0.5, 0.05, 0.09, 0.7);
	}
	COLOR = cor;
}
