// Comum ao desenho (massa.gdshader) e à sombra (massa_sombra.gdshader).
// Matéria solta das magias: chama, água, lava, poeira, fumaça. Cada instância é um pedaço com volume, luz e borda macia,
// que nasce, segue a lei do modo e se desfaz. O sorteio sai do INSTANCE_ID, sem dados por instância.
uniform int modo = 0; // 0 fonte (jato com peso), 1 redemoinho, 2 estouro
uniform float t = 0.0; // s desde o começo
uniform float semente = 0.0; // para uma magia não sair igual à outra
uniform float vida = 0.8;
uniform float emite = 0.8; // s em que nascem pedaços novos
uniform vec3 cores[5] : source_color; // do nascimento ao fim
uniform vec2 tam = vec2(0.3, 0.1); // raio ao nascer e no fim, em m
uniform float estica = 1.0; // comprimento na direção do movimento
uniform float opaco = 0.8;
uniform float mole = 0.5; // largura da borda macia
uniform float raio = 0.2; // da boca, ou do pé do redemoinho
uniform float vel = 5.0;
uniform vec2 cone = vec2(0.0, 0.2); // ângulo mínimo e máximo com a vertical
uniform float peso = -9.8;
uniform float fecha = 1.0; // quanto resta da largura no fim
uniform float alto = 4.0;
uniform float topo = 0.8; // raio do redemoinho no alto
uniform float giro = 7.0;
uniform float curva = 0.3;
uniform float alcance = 1.5;
uniform float sobe = 1.0;
uniform float achata = 0.6;
uniform float base = 0.05; // altura do nó sobre o chão
varying float idade;
varying float sorteio;
varying vec3 cara;
varying vec3 dentro;
varying float no_alto; // m acima do chão
varying float altura; // acima do chão, em m: a borda some antes de cortar no solo

float h(float n) { return fract(sin(n * 12.9898 + 4.1414) * 43758.5453); }

float ruido(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n = dot(i, vec3(1.0, 57.0, 113.0));
	return mix(mix(mix(h(n), h(n + 1.0), f.x), mix(h(n + 57.0), h(n + 58.0), f.x), f.y),
		mix(mix(h(n + 113.0), h(n + 114.0), f.x), mix(h(n + 170.0), h(n + 171.0), f.x), f.y), f.z);
}

vec3 lugar(float a, vec4 s) {
	float seg = a * vida, volta = s.x * TAU;
	if (modo == 0) {
		float ang = mix(cone.x, cone.y, sqrt(s.y));
		float v = vel * mix(1.0, 0.4, s.z * s.z);
		vec2 lado = vec2(cos(volta), sin(volta));
		vec2 xz = lado * (raio * sqrt(s.w) + sin(ang) * v * seg) * mix(1.0, fecha, a);
		return vec3(xz.x, cos(ang) * v * seg + 0.5 * peso * seg * seg, xz.y);
	}
	if (modo == 1) {
		float y = pow(a, 0.8), r = mix(raio, topo, pow(y, 1.5)) * mix(0.65, 1.1, s.y);
		volta += giro * seg * mix(1.3, 0.7, y) + y * 2.0;
		vec2 eixo = vec2(sin(y * 3.2 + t * 1.7), cos(y * 2.4 + t * 1.3) - 1.0) * curva * y;
		return vec3(cos(volta) * r + eixo.x, y * alto * mix(0.75, 1.05, s.z), sin(volta) * r + eixo.y);
	}
	vec3 rumo = normalize(vec3(cos(volta), mix(0.0, 1.6, s.y) * achata, sin(volta)));
	return rumo * alcance * mix(0.25, 1.0, sqrt(s.z)) * (1.0 - exp(-4.0 * a)) / 0.982 + vec3(0.0, sobe * a * mix(0.6, 1.1, s.w), 0.0);
}

void vertex() {
	float id = float(INSTANCE_ID) + 1.0 + semente;
	float primeiro = h(id) * min(vida, emite);
	float vez = floor((t - primeiro) / vida);
	float nasceu = primeiro + vez * vida;
	idade = (t - nasceu) / vida;
	sorteio = h(id * 1.7 + vez * 13.1);
	vec4 s = vec4(h(id * 2.3 + vez * 7.7), h(id * 3.1 + vez * 5.3), h(id * 4.7 + vez * 3.9), h(id * 5.9 + vez * 2.1));
	if (vez < 0.0 || nasceu > emite) {
		VERTEX = vec3(0.0);
		idade = 1.0;
	} else {
		vec3 p = lugar(idade, s), rumo = lugar(idade + 0.02, s) - p;
		rumo = length(rumo) > 0.0001 ? normalize(rumo) : vec3(0.0, 1.0, 0.0);
		float grande = mix(tam.x, tam.y, idade) * mix(0.45, 1.4, pow(h(id * 6.7), 2.0)) * smoothstep(0.0, 0.08, idade);
		dentro = VERTEX * 1.7 + sorteio * 40.0;
		vec3 v = VERTEX * (0.72 + 0.56 * ruido(dentro + idade * 1.5));
		v += rumo * dot(v, rumo) * (estica - 1.0);
		vec3 n = NORMAL - rumo * dot(NORMAL, rumo) * (1.0 - 1.0 / estica);
		VERTEX = p + v * grande;
		no_alto = VERTEX.y + base;
		altura = (VERTEX.y + base) / max(grande, 0.05);
		cara = normalize((MODEL_MATRIX * vec4(n, 0.0)).xyz);
		NORMAL = normalize(n);
	}
}

// Quanto o pedaço cobre neste ponto, sem a opacidade: a borda some, o fim da vida rói por dentro.
float cobre(float frente) {
	float some = smoothstep(0.5, 1.0, idade) * 0.95;
	return smoothstep(some, some + mole, frente) * smoothstep(-0.1, mix(0.0, 0.9, mole), altura);
}
