shader_type canvas_item;
render_mode unshaded;

// --- CLARÃO EM PIXEL ART ---
//
// Uma estrela de energia que troca de forma a cada quadro: a bola que cresce na
// boca do CanhaoLaser e o choque do raio contra a parede. Vai num ColorRect; o
// centro é o meio do retângulo, e "raio" (em pixels de arte) é o tamanho.

uniform vec2 tamanho = vec2(54.0, 54.0);
uniform float tamanho_pixel = 2.0;
uniform float quadros_por_segundo : hint_range(1.0, 30.0) = 15.0;
uniform float raio = 5.0;
// 0 = bola lisa, 1 = estrela cheia de pontas.
uniform float pontas : hint_range(0.0, 1.0) = 0.6;
uniform float estouro : hint_range(0.0, 1.0) = 0.0;

uniform vec4 cor_nucleo : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 cor_meio : source_color = vec4(0.976, 0.514, 0.514, 1.0);
uniform vec4 cor_borda : source_color = vec4(1.0, 0.0, 0.0, 1.0);
uniform vec4 cor_halo : source_color = vec4(1.0, 0.0, 0.0, 0.3);

float sorteio(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 celulas = floor(tamanho / tamanho_pixel);
	vec2 p = floor(UV * tamanho / tamanho_pixel) + 0.5 - celulas * 0.5;
	float quadro = floor(TIME * quadros_por_segundo);
	float d = length(p);

	// Cada fatia do círculo sorteia o próprio comprimento a cada quadro.
	float fatia = floor((atan(p.y, p.x) / TAU + 0.5) * 14.0);
	float ponta = sorteio(vec2(fatia, quadro));
	float r = raio * mix(1.0, 0.55 + 0.75 * ponta * ponta, pontas);

	vec4 cor = vec4(0.0);
	if (raio > 0.3) {
		if (d < r * 0.5) {
			cor = cor_nucleo;
		} else if (d < r * 0.74) {
			cor = cor_meio;
		} else if (d < r) {
			cor = cor_borda;
		} else if (d < r + 1.5) {
			cor = cor_halo;
		}
	}
	cor.rgb = mix(cor.rgb, vec3(1.0), estouro * step(0.5, cor.a));
	COLOR = cor;
}
