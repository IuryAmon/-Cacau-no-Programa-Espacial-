shader_type canvas_item;

// --- FIO COM ENERGIA: A COR ---
//
// Troca o vermelho do desenho pelo verde, pixel a pixel, conforme a energia
// passa. "limiares" diz a que distância da caixa está cada pixel vermelho
// (-1 = não é fio nem luz) e "frente" é até onde a energia já chegou. Quem
// monta um e anda com a outra é o painel_de_laser.gd.

uniform sampler2D limiares : filter_nearest, repeat_disable;
uniform float frente = -1000.0;

void fragment() {
	float limiar = texture(limiares, UV).r;
	if (limiar >= 0.0 && frente >= limiar) {
		COLOR.rgb = COLOR.grb;
	}
}
