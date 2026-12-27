shader_type spatial;
// Chão do sertão: terra rachada (textura CC0), caminho de areia batida e areia correndo com o vento (+X).
uniform sampler2D caminho : filter_linear, repeat_disable; // 20x16 células, 2 de borda
uniform float celula = 1.25;
uniform vec3 terra_a : source_color;
uniform vec3 terra_b : source_color;
uniform vec3 areia_a : source_color;
uniform vec3 areia_b : source_color;
// em sRGB, convertida à mão: com source_color a cor chegava sem converter neste renderizador
uniform sampler2D barro_cor : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D barro_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D barro_arm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D areia_cor : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D areia_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
// cor média linear de cada textura: dividir por ela deixa só o detalhe e mantém a paleta
uniform vec3 barro_media;
uniform vec3 areia_media;
uniform sampler2D grao : repeat_enable, filter_linear_mipmap_anisotropic; // ruído fino, média 0,5
uniform sampler2D grao_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 area; // limite andável, em metros: x0, z0, x1, z1
uniform sampler2D oclusao : hint_default_white, repeat_disable, filter_linear; // assada pela versão em C++; branca na outra
varying vec2 mundo;
// Ultra (ver ultra.gd): o olhar entra no chão até bater na altura da textura, e a fenda tem parede, fundo e sombra
uniform sampler2D barro_bri : repeat_enable, filter_linear_mipmap_anisotropic; // brilho: placa batida pega luz, fenda é fosca
uniform sampler2D areia_bri : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D barro_alt : repeat_enable, filter_linear_mipmap;
uniform sampler2D areia_alt : repeat_enable, filter_linear_mipmap;
uniform vec3 luz = vec3(0.0, 1.0, 0.0);
const float FUNDO = 0.075; // m da fenda mais funda

#ifdef ULTRA
vec2 h2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}
float ruido(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i).x, h2(i + vec2(1, 0)).x, f.x), mix(h2(i + vec2(0, 1)).x, h2(i + vec2(1, 1)).x, f.x), f.y);
}
#else
// o mesmo sorteio, guardado em tabela (texturas/sorteio.gd): uma leitura no lugar de quatro senos
uniform sampler2D sorteio : repeat_enable, filter_linear;
float ruido(vec2 p) {
	vec2 i = floor(p), f = p - i;
	return textureLod(sorteio, (i + f * f * (3.0 - 2.0 * f) + 0.5) / 1024.0, 0.0).r;
}
#endif
float fbm(vec2 p) {
	return ruido(p) * 0.55 + ruido(p * 2.1 + 7.0) * 0.28 + ruido(p * 4.3 + 19.0) * 0.17;
}
float estrada(vec2 p) {
	vec2 torto = vec2(fbm(p * 0.9), fbm(p * 0.9 + 31.0)) - 0.5;
	float m = texture(caminho, (p / celula + 2.5 + torto * 0.9) / vec2(20.0, 16.0)).r;
	return smoothstep(0.12, 0.85, m + (fbm(p * 5.0) - 0.5) * 0.4);
}
float altura(vec2 p, float e) {
	return fbm(p * 1.4) * 0.05 - e * 0.04;
}
// inclinação das ondulações do terreno
vec2 relevo(vec2 p, float e) {
	const float d = 0.03;
	float h = altura(p, e);
	vec2 px = p + vec2(d, 0), pz = p + vec2(0, d);
	return vec2(h - altura(px, estrada(px)), h - altura(pz, estrada(pz))) / d;
}
vec2 gira(vec2 v, float a) {
	return vec2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a));
}
vec2 vira(vec2 rg, float a) {
	vec2 t = rg * 2.0 - 1.0;
	return gira(vec2(t.x, -t.y), -a);
}
// normal da textura (GL, +Y para cima na imagem) levada para o plano xz do mundo
vec2 inclina(sampler2D tex, vec2 uv, vec2 base, float a) {
	return vira(textureGrad(tex, uv, dFdx(base), dFdy(base)).rg, a);
}
#ifdef ULTRA
// quanto o chão desce em p, de 0 a 1. O topo das placas fica plano: os pés não flutuam
float cava(vec2 p, float troca, float barro, float areia, vec4 g) {
	float a = 0.0, desce = 0.0; // só lê o que conta: o resultado é o mesmo
	if (barro > 0.0) {
		if (troca < 1.0) a += textureGrad(barro_alt, p / 2.6, g.xy / 2.6, g.zw / 2.6).r * (1.0 - troca);
		if (troca > 0.0) a += textureGrad(barro_alt, gira(p, 2.1) / 3.1 + 0.37, g.xy / 3.1, g.zw / 3.1).r * troca;
		desce = barro * (0.9 * (1.0 - smoothstep(0.08, 0.6, a)) + 0.1 * (1.0 - a));
	}
	if (areia > 0.0) desce += areia * (1.0 - textureGrad(areia_alt, p / 3.4, g.xy / 3.4, g.zw / 3.4).r);
	return desce;
}
#endif

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	// duas amostras giradas, trocadas por ruído, escondem a repetição
	float troca = smoothstep(0.46, 0.54, fbm(mundo * 0.35 + 50.0));
	// rachado forte só em manchas; no resto ele fica gasto
	float forca = mix(0.3, 0.9, smoothstep(0.5, 0.72, fbm(mundo * 0.22 + 3.0)));
	vec2 chega = mundo; // onde o olhar toca o chão
	float claro = 1.0;
#ifdef ULTRA
	forca = max(forca, 0.6);
	float perto = 1.0 - smoothstep(10.0, 17.0, length(VERTEX));
	if (perto > 0.0) {
		vec4 g = vec4(dFdx(mundo), dFdy(mundo));
		float cheia = estrada(mundo);
		float de_barro = mix(0.45, 1.0, smoothstep(0.6, 0.9, forca)) * (1.0 - smoothstep(0.1, 0.6, cheia));
		float de_areia = 0.35 * smoothstep(0.2, 0.8, cheia);
		vec3 v = (INV_VIEW_MATRIX * vec4(PROJECTION_MATRIX[3][3] == 1.0 ? vec3(0.0, 0.0, -1.0) : normalize(VERTEX), 0.0)).xyz;
		float desce = max(-v.y, 0.12);
		vec2 anda = v.xz / desce * FUNDO * perto;
		float passo = 1.0 / mix(30.0, 12.0, desce), f = 0.0, antes = 0.0;
		float h = cava(mundo, troca, de_barro, de_areia, g);
		for (int i = 0; i < 32 && f < h; i++) {
			antes = h - f;
			f += passo;
			h = cava(mundo + anda * f, troca, de_barro, de_areia, g);
		}
		f = max(0.0, f - passo * clamp((f - h) / max(f - h + antes, 0.0001), 0.0, 1.0));
		chega = mundo + anda * f;
		vec2 raio = luz.xz / max(luz.y, 0.2) * FUNDO;
		float tapa = 0.0;
		for (int i = 1; i <= 8; i++) {
			float k = float(i) / 8.0;
			tapa = max(tapa, f * (1.0 - k) - cava(chega + raio * f * k, troca, de_barro, de_areia, g));
		}
		claro = 1.0 - perto * (0.5 * smoothstep(0.02, 0.2, tapa) + 0.4 * smoothstep(0.25, 1.0, f));
	}
#endif
	// só lê a textura que aparece: quase todo ponto é só barro ou só areia, e de um giro só
	vec2 gx = dFdx(mundo), gy = dFdy(mundo);
	vec2 u1 = chega / 2.6, u2 = gira(chega, 2.1) / 3.1 + 0.37, u3 = chega / 3.4, u4 = gira(chega, 0.5) / 4.3 + 0.61;
	vec4 g1a = vec4(gx, gy) / 2.6, g2a = vec4(gira(gx, 2.1), gira(gy, 2.1)) / 3.1, g3a = vec4(gx, gy) / 3.4, g4a = vec4(gira(gx, 0.5), gira(gy, 0.5)) / 4.3;
	float e = estrada(mundo), cavado = 0.0, brilho_barro = 0.0, brilho_areia = 0.0;
#ifdef ULTRA
	vec2 morro = relevo(mundo, e);
#else
	// as ondas têm de 17 a 70 cm: somem só onde um ponto da tela já cobre uma inteira
	float miudo = 1.0 - smoothstep(0.35, 0.7, max(length(gx), length(gy)));
	vec2 morro = miudo > 0.0 ? relevo(mundo, e) * miudo : vec2(0.0);
#endif
	if (troca < 1.0) cavado += textureGrad(barro_arm, u1, g1a.xy, g1a.zw).r * (1.0 - troca);
	if (troca > 0.0) cavado += textureGrad(barro_arm, u2, g2a.xy, g2a.zw).r * troca;
	// a areia enche primeiro as fendas
	e = smoothstep(0.12, 0.88, e + (0.75 - cavado) * 0.45 * smoothstep(0.0, 0.3, e));
	vec3 barro = vec3(0.0), fina = vec3(0.0);
	vec2 barro_n = vec2(0.0), areia_n = vec2(0.0);
	if (e < 1.0) {
		if (troca < 1.0) {
			barro += textureGrad(barro_cor, u1, g1a.xy, g1a.zw).rgb * (1.0 - troca);
			barro_n += vira(textureGrad(barro_normal, u1, g1a.xy, g1a.zw).rg, 0.0) * (1.0 - troca);
			brilho_barro += textureGrad(barro_bri, u1, g1a.xy, g1a.zw).r * (1.0 - troca);
		}
		if (troca > 0.0) {
			barro += textureGrad(barro_cor, u2, g2a.xy, g2a.zw).rgb * troca;
			barro_n += vira(textureGrad(barro_normal, u2, g2a.xy, g2a.zw).rg, 2.1) * troca;
			brilho_barro += textureGrad(barro_bri, u2, g2a.xy, g2a.zw).r * troca;
		}
		barro = pow(barro, vec3(2.2)) / barro_media;
	}
	if (e > 0.0) {
		if (troca < 1.0) {
			fina += textureGrad(areia_cor, u3, g3a.xy, g3a.zw).rgb * (1.0 - troca);
			areia_n += vira(textureGrad(areia_normal, u3, g3a.xy, g3a.zw).rg, 0.0) * (1.0 - troca);
		}
		if (troca > 0.0) {
			fina += textureGrad(areia_cor, u4, g4a.xy, g4a.zw).rgb * troca;
			areia_n += vira(textureGrad(areia_normal, u4, g4a.xy, g4a.zw).rg, 0.5) * troca;
		}
		fina = pow(fina, vec3(2.2)) / areia_media;
		brilho_areia = textureGrad(areia_bri, u3, g3a.xy, g3a.zw).r;
	}

	// só claro e escuro: o matiz da textura mancharia a paleta
	barro = mix(vec3(dot(barro, vec3(0.333))), barro, 0.5);
	fina = vec3(mix(0.97, dot(fina, vec3(0.333)), 0.9));
	// grão em três tamanhos: areia, torrão e mancha de terreno
	float g1 = texture(grao, mundo / 1.9).r - 0.5, g2 = texture(grao, gira(mundo, 1.1) / 5.3).r - 0.5;
	float mancha = fbm(mundo * 0.45 + 70.0) - 0.5;
	vec2 grao_n = inclina(grao_normal, mundo / 1.9, mundo / 1.9, 0.0) + inclina(grao_normal, gira(mundo, 1.1) / 5.3, gira(mundo, 1.1) / 5.3, 1.1) * 0.6;
	// cascalho miúdo, mais denso em algumas áreas
	float cascalho = smoothstep(0.17, 0.24, texture(grao, gira(mundo, 2.3) / 2.9).r - 0.5 + mancha * 0.25);

	vec3 terra = mix(terra_a, terra_b, fbm(mundo * 0.8)) * mix(vec3(1.0), barro * mix(0.45, 1.0, cavado) * 1.15, forca);
	vec3 areia = mix(areia_a, areia_b, fbm(mundo * 1.3 + 5.0)) * fina;
	terra *= 1.0 + g1 * 0.55 + g2 * 0.4 + mancha * 0.2;
	areia *= 1.0 + g1 * 0.3 + g2 * 0.15 + mancha * 0.15;
	vec3 cor = mix(terra, areia, e);
	cor *= mix(1.0, 0.6 + g1, cascalho * mix(0.6, 0.3, e));
	vec2 inclinado = morro + mix(barro_n * forca, areia_n * 1.0, e) + grao_n * mix(0.3, 0.2, e);
	vec3 n = normalize(vec3(inclinado.x, 1.0, inclinado.y));
	// véus de areia rasteira
	float veu = fbm(vec2(mundo.x * 0.4 - TIME * 1.2, mundo.y * 1.3 + sin(mundo.x * 0.6 + TIME * 0.4) * 0.4));
	cor = mix(cor, areia_a, smoothstep(0.5, 0.9, veu) * 0.22);
	// fora do limite, a terra some na poeira
	vec2 fora = max(max(area.xy - mundo, mundo - area.zw), vec2(0.0));
	cor = mix(cor, areia_a, smoothstep(0.0, 6.0, length(fora) + (fbm(mundo * 0.6) - 0.5) * 2.0) * 0.8);
	ALBEDO = cor * claro * texture(oclusao, (mundo - area.xy) / (area.zw - area.xy)).r;
	ROUGHNESS = clamp(mix(mix(1.0, brilho_barro, forca), brilho_areia, e) + g1 * 0.12, 0.45, 1.0);
	SPECULAR = 0.3;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
