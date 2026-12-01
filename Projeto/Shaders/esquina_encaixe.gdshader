shader_type canvas_item;

uniform sampler2D entrada : source_color, filter_linear, repeat_enable;
uniform sampler2D saida : source_color, filter_linear, repeat_enable;
// Origem UV e variação horizontal por largura da esquina. O intervalo Y é
// o recorte completo da peça convencional, do topo da calçada à base.
uniform vec4 uv_entrada;
uniform vec4 uv_saida;
uniform vec4 cor_entrada : source_color = vec4(1.0);
uniform vec4 cor_saida : source_color = vec4(1.0);
uniform float altura_travessa;
uniform vec2 abertura;
// Linhas medidas nas texturas, em frações da altura da imagem.
uniform vec4 linhas_esquina = vec4(0.40393013, 0.54148472, 0.77074236, 0.81659389);
uniform vec3 linhas_estrada = vec3(0.23076923, 0.61538462, 0.69230769);

varying vec4 tinta;

void vertex() {
	tinta = COLOR;
}

void fragment() {
	float y = (UV.y - altura_travessa) / (1.0 - altura_travessa);
	float origem_y;
	if (y < 0.0) {
		origem_y = mix(0.0, linhas_esquina.x, UV.y / altura_travessa);
	} else if (y < linhas_estrada.x) {
		origem_y = mix(linhas_esquina.x, linhas_esquina.y, y / linhas_estrada.x);
	} else if (y < linhas_estrada.y) {
		origem_y = mix(linhas_esquina.y, linhas_esquina.z, (y - linhas_estrada.x) / (linhas_estrada.y - linhas_estrada.x));
	} else if (y < linhas_estrada.z) {
		origem_y = mix(linhas_esquina.z, linhas_esquina.w, (y - linhas_estrada.y) / (linhas_estrada.z - linhas_estrada.y));
	} else {
		origem_y = mix(linhas_esquina.w, 1.0, (y - linhas_estrada.z) / (1.0 - linhas_estrada.z));
	}
	vec4 esquina = tinta * texture(TEXTURE, vec2(UV.x, origem_y));
	if (y >= 0.0) {
		vec4 uv_reta = UV.x < 0.5 ? uv_entrada : uv_saida;
		vec2 amostra = uv_reta.xy + vec2(UV.x * uv_reta.z, y * uv_reta.w);
		vec4 reta = UV.x < 0.5 ? cor_entrada * texture(entrada, amostra) : cor_saida * texture(saida, amostra);
		// A parte central contém a abertura da travessa e suas calçadas curvas.
		float peso = smoothstep(0.0, 0.25, min(UV.x, 1.0 - UV.x));
		if (y >= linhas_estrada.y && y <= linhas_estrada.z) {
			// Nas laterais a marcação mantém a mesma fase da pista convencional.
			float dentro = min(UV.x - abertura.x, abertura.y - UV.x);
			peso = step(0.0, dentro);
		}
		esquina = mix(reta, esquina, peso);
	}
	COLOR = esquina;
}
