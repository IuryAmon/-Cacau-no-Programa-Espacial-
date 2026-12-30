shader_type canvas_item;
render_mode unshaded;

// --- FEIXE DO CANHÃO A LASER (PIXEL ART) ---
//
// O raio do CanhaoLaser: a paleta do feixe_laser.gdshader (vermelho / rosa /
// branco), só que com COMEÇO e FIM que andam, espessura que muda e a mira que
// avisa antes do disparo. Quem escreve estes números a cada quadro é o script
// (canhao_laser.gd); os valores padrão são o raio firme, para ver no editor.
//
// Camadas, de baixo para cima:
//   mira       durante a carga: duas linhas fracas que se fecham no eixo e um
//              tracejado correndo para a parede. Não machuca, só avisa.
//   fios       dois fios de eletricidade que escapam do raio em trechos soltos
//   raio       halo, vermelho, rosa e núcleo branco, em pixels de arte
//   pulsos     engrossam o raio e correm para a parede

uniform vec2 tamanho = vec2(898.0, 54.0);
// Pixels de tela por pixel de arte (os tiles do jogo estão em 2x).
uniform float tamanho_pixel = 2.0;
uniform float quadros_por_segundo : hint_range(1.0, 30.0) = 15.0;

group_uniforms Raio;
// Do eixo até a borda, em pixels de arte. 0 = sem raio.
uniform float meia_espessura = 3.0;
// Onde o raio termina e onde começa (px de tela a partir da boca).
uniform float cabeca = 100000.0;
uniform float cauda = 0.0;
// 1 = tudo branco (o estalo do disparo).
uniform float estouro : hint_range(0.0, 1.0) = 0.0;

group_uniforms Mira;
// 0 = apagada; subindo até 1, as duas linhas se fecham no eixo.
uniform float mira : hint_range(0.0, 1.0) = 0.0;

group_uniforms Cores;
uniform vec4 cor_nucleo : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 cor_meio : source_color = vec4(0.976, 0.514, 0.514, 1.0);
uniform vec4 cor_borda : source_color = vec4(1.0, 0.0, 0.0, 1.0);
uniform vec4 cor_halo : source_color = vec4(1.0, 0.0, 0.0, 0.3);
uniform vec4 cor_fio : source_color = vec4(1.0, 0.72, 0.72, 0.95);

group_uniforms Energia;
uniform float velocidade_pulso = 820.0;
uniform float espacamento_pulso = 210.0;
// Até onde os fios de eletricidade se afastam do eixo (pixels de arte).
uniform float alcance_fio = 10.0;
// Quanto do comprimento tem fio a cada quadro.
uniform float chance_fio : hint_range(0.0, 1.0) = 0.42;

float sorteio(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Altura do fio na coluna x: pontos sorteados a cada 6 px, ligados por retas.
float fio(float x, float quadro, float semente) {
	float n = floor(x / 6.0);
	float a = sorteio(vec2(n + semente, quadro));
	float b = sorteio(vec2(n + 1.0 + semente, quadro));
	return (mix(a, b, fract(x / 6.0)) * 2.0 - 1.0) * alcance_fio;
}

void fragment() {
	vec2 grade = floor(UV * tamanho / tamanho_pixel);
	float altura = grade.y + 0.5 - floor(tamanho.y / tamanho_pixel) * 0.5;
	float d = abs(altura);
	float x = grade.x * tamanho_pixel;
	float quadro = floor(TIME * quadros_por_segundo);
	vec4 cor = vec4(0.0);

	// --- Mira ---
	if (mira > 0.001) {
		float forca = min(mira * 2.5, 1.0) * (0.7 + 0.3 * sorteio(vec2(quadro, 5.0)));
		float vao = floor((1.0 - mira) * 9.0 + 0.5);
		if (abs(d - vao) < 0.5) {
			cor = vec4(cor_borda.rgb, 0.4 * forca);
		}
		float traco = step(fract((x - TIME * 700.0) / 28.0), 0.5);
		if (d < 0.5) {
			vec4 linha = vec4(mix(cor_borda.rgb, cor_meio.rgb, mira), mix(0.25, 0.9, traco) * forca);
			cor = linha.a > cor.a ? linha : cor;
		}
	}

	// --- Raio ---
	float ate_a_ponta = min(cabeca - x, x - cauda) / tamanho_pixel;
	if (meia_espessura > 0.05 && ate_a_ponta >= 0.0) {
		float trecho = floor(grade.x / 3.0);
		float engorda = step(0.8, sorteio(vec2(trecho, quadro)));
		float fase = fract((x - TIME * velocidade_pulso) / espacamento_pulso);
		// Um caroço redondo: gordo no meio, afinando para os dois lados.
		float pulso = fase < 0.2 ? sin(fase * 5.0 * PI) : 0.0;
		float meia = meia_espessura + max(engorda, pulso * 2.0);
		// As pontas afinam: sai do cano como um cone e não termina quadrado.
		meia = min(meia, ate_a_ponta + 1.5);

		// Fios de eletricidade, em trechos sorteados.
		for (int i = 0; i < 2; i++) {
			float semente = float(i) * 37.0;
			float tem = step(1.0 - chance_fio, sorteio(vec2(floor(grade.x / 17.0) + semente, quadro + 3.0)));
			float aqui = fio(grade.x, quadro, semente);
			float inclinacao = abs(fio(grade.x + 1.0, quadro, semente) - aqui);
			if (tem > 0.5 && abs(altura - aqui) <= max(0.5, inclinacao * 0.5)) {
				cor = mix(cor_fio, cor_borda, float(i));
			}
		}

		if (d < meia * 0.45) {
			cor = cor_nucleo;
		} else if (d < meia * 0.78) {
			cor = mix(cor_meio, cor_nucleo, step(0.55, pulso));
		} else if (d <= meia) {
			cor = cor_borda;
		} else if (d <= meia + 1.0) {
			cor = cor.a > 0.5 ? cor : cor_halo;
		} else if (d <= meia + 2.0 && mod(grade.x + grade.y + quadro, 2.0) < 0.5) {
			// O halo termina em pontilhado, como as sombras do cenário.
			cor = cor.a > 0.5 ? cor : cor_halo * vec4(1.0, 1.0, 1.0, 0.6);
		}
		cor.rgb = mix(cor.rgb, vec3(1.0), estouro * step(0.5, cor.a));
	}

	COLOR = cor;
}
