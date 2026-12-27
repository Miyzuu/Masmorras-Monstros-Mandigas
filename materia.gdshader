shader_type spatial;
render_mode blend_mix, depth_draw_opaque;
// Corpo sólido das magias (gelo, vidro, pele, brasa), com a mesma luz, sombra e texturas PBR do mapa.
uniform vec3 cor : source_color;
uniform vec3 sombra : source_color; // cor das fendas e do lado que a luz não alcança
uniform vec3 borda : source_color; // luz de contorno
uniform float aceso = 0.0; // parte que brilha sozinha
uniform float aspero = 0.85;
uniform float geada = 0.0; // gelo: fosco no pé, liso e fundo no corpo
uniform float escala = 1.6; // repetições da textura por metro
uniform float relevo = 1.0;
uniform sampler2D cor_t : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_t : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D uso_t : filter_linear_mipmap, repeat_enable; // R oclusão, G aspereza
uniform vec3 ceu : source_color;
uniform vec3 horizonte : source_color;
varying vec3 onde;
varying vec3 cara; // no espaço da peça, já sem a escala
varying mat3 gira; // da peça ao mundo, só rotação; no vértice a matriz inclui a instância
varying float altura;

void vertex() {
	altura = VERTEX.y + 0.5;
	onde = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	vec3 grande = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	cara = NORMAL / grande;
	gira = mat3(MODEL_MATRIX[0].xyz / grande.x, MODEL_MATRIX[1].xyz / grande.y, MODEL_MATRIX[2].xyz / grande.z);
}

void fragment() {
	// três planos: as peças não têm UV
	vec3 peso = pow(abs(normalize(cara)), vec3(4.0));
	peso /= peso.x + peso.y + peso.z;
	vec2 a = onde.zy * escala, b = onde.xz * escala, c = onde.xy * escala;
	vec3 tex = texture(cor_t, a).rgb * peso.x + texture(cor_t, b).rgb * peso.y + texture(cor_t, c).rgb * peso.z;
	vec3 uso = texture(uso_t, a).rgb * peso.x + texture(uso_t, b).rgb * peso.y + texture(uso_t, c).rgb * peso.z;
	vec2 na = texture(normal_t, a).xy * 2.0 - 1.0, nb = texture(normal_t, b).xy * 2.0 - 1.0, nc = texture(normal_t, c).xy * 2.0 - 1.0;
	vec3 torta = vec3(0.0, -na.y, na.x) * peso.x + vec3(nb.x, 0.0, -nb.y) * peso.y + vec3(nc.x, -nc.y, 0.0) * peso.z; // o verde das texturas aponta para -V
	vec3 n = normalize(normalize(cara) + torta * relevo * mix(1.0, 0.35, geada));
	vec3 olhar = PROJECTION_MATRIX[3][3] == 1.0 ? vec3(0.0, 0.0, 1.0) : VIEW; // isométrica: o olhar é um só
	NORMAL = normalize((VIEW_MATRIX * vec4(gira * n, 0.0)).xyz) * (FRONT_FACING ? 1.0 : -1.0);
	float grao = dot(tex, vec3(0.333));
	float quina = pow(1.0 - clamp(dot(NORMAL, olhar), 0.0, 1.0), 3.0);
	float fosco = geada * smoothstep(0.55, 0.0, altura + (grao - 0.4) * 0.5);
	vec3 base = mix(sombra, cor, mix(smoothstep(0.02, 0.35, grao * uso.r), 0.55 + 0.45 * n.y, geada * 0.7));
	base = mix(base, vec3(0.86, 0.93, 0.97), fosco * 0.8);
	ALBEDO = base * (1.0 - aceso);
	AO = uso.r;
	AO_LIGHT_AFFECT = 0.8;
	ROUGHNESS = mix(aspero, 0.75, fosco) * mix(1.0, uso.g, 0.5);
	SPECULAR = mix(0.5, 0.75, geada);
	// o mapa não tem sonda de reflexo: o liso devolve a cor do céu, como a água
	vec3 volta = (INV_VIEW_MATRIX * vec4(reflect(-olhar, NORMAL), 0.0)).xyz;
	vec3 espelho = mix(horizonte, ceu, smoothstep(-0.1, 0.7, volta.y)) * (1.0 - aspero) * (1.0 - fosco);
	EMISSION = espelho * mix(0.35, 1.0, quina) + borda * quina * 0.25 * (1.0 - aspero) + cor * geada * (1.0 - fosco) * ceu * 0.25 + mix(sombra, cor, grao) * aceso * 1.8;
}
