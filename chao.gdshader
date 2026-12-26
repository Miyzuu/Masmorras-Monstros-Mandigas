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

vec2 h2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}
float ruido(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i).x, h2(i + vec2(1, 0)).x, f.x), mix(h2(i + vec2(0, 1)).x, h2(i + vec2(1, 1)).x, f.x), f.y);
}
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
vec2 gira(vec2 v, float a) {
	return vec2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a));
}
// normal da textura (GL, +Y para cima na imagem) levada para o plano xz do mundo
vec2 inclina(sampler2D tex, vec2 uv, float a) {
	vec2 t = texture(tex, uv).rg * 2.0 - 1.0;
	return gira(vec2(t.x, -t.y), -a);
}

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	// duas amostras giradas, trocadas por ruído, escondem a repetição
	float troca = smoothstep(0.46, 0.54, fbm(mundo * 0.35 + 50.0));
	vec2 u1 = mundo / 2.6, u2 = gira(mundo, 2.1) / 3.1 + 0.37;
	vec3 barro = pow(mix(texture(barro_cor, u1).rgb, texture(barro_cor, u2).rgb, troca), vec3(2.2)) / barro_media;
	float cavado = mix(texture(barro_arm, u1).r, texture(barro_arm, u2).r, troca);
	vec2 barro_n = mix(inclina(barro_normal, u1, 0.0), inclina(barro_normal, u2, 2.1), troca);
	vec2 u3 = mundo / 3.4, u4 = gira(mundo, 0.5) / 4.3 + 0.61;
	vec3 fina = pow(mix(texture(areia_cor, u3).rgb, texture(areia_cor, u4).rgb, troca), vec3(2.2)) / areia_media;
	vec2 areia_n = mix(inclina(areia_normal, u3, 0.0), inclina(areia_normal, u4, 0.5), troca);

	// só claro e escuro: o matiz da textura mancharia a paleta
	barro = mix(vec3(dot(barro, vec3(0.333))), barro, 0.5);
	fina = vec3(mix(0.97, dot(fina, vec3(0.333)), 0.9));
	// grão em três tamanhos: areia, torrão e mancha de terreno
	float g1 = texture(grao, mundo / 1.9).r - 0.5, g2 = texture(grao, gira(mundo, 1.1) / 5.3).r - 0.5;
	float mancha = fbm(mundo * 0.45 + 70.0) - 0.5;
	vec2 grao_n = inclina(grao_normal, mundo / 1.9, 0.0) + inclina(grao_normal, gira(mundo, 1.1) / 5.3, 1.1) * 0.6;
	// cascalho miúdo, mais denso em algumas áreas
	float cascalho = smoothstep(0.17, 0.24, texture(grao, gira(mundo, 2.3) / 2.9).r - 0.5 + mancha * 0.25);

	float e = estrada(mundo);
	float h = altura(mundo, e), d = 0.03;
	vec2 px = mundo + vec2(d, 0), pz = mundo + vec2(0, d);
	vec2 morro = vec2(h - altura(px, estrada(px)), h - altura(pz, estrada(pz))) / d;
	// a areia enche primeiro as fendas
	e = smoothstep(0.12, 0.88, e + (0.75 - cavado) * 0.45 * smoothstep(0.0, 0.3, e));
	// rachado forte só em manchas; no resto ele fica gasto
	float forca = mix(0.3, 0.9, smoothstep(0.5, 0.72, fbm(mundo * 0.22 + 3.0)));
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
	ALBEDO = cor * texture(oclusao, (mundo - area.xy) / (area.zw - area.xy)).r;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
