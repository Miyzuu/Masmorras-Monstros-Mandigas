shader_type spatial;
// Qualidade Ultra: pedra, barro e madeira com fundura de verdade. O olhar entra na superfície até bater na altura
// da textura, então fendas e juntas têm parede, fundo e sombra própria. Mesmos valores de mapa.material().
uniform vec4 tinta; // sem conversão de cor, como o StandardMaterial faz neste renderizador
uniform sampler2D cor_t : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_t : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D arm_t : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D altura_t : repeat_enable, filter_linear_mipmap;
uniform sampler2D sujeira_t : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float escala = 1.0; // repetições por metro
uniform vec3 desvio;
uniform vec3 desvio_sujeira;
uniform float relevo = 1.0;
uniform float metal = 0.0;
uniform float aspero = 1.0;
uniform float fundo = 0.03; // da textura inteira: 0,03 numa repetição de 1 m são 3 cm
uniform bool no_mundo = false;
uniform vec3 luz = vec3(0.0, 1.0, 0.0); // para onde está o sol ou a lua
varying vec3 lugar;
varying vec3 face;
varying vec3 olhar;
varying vec3 sol;

void vertex() {
	mat3 m = mat3(MODEL_MATRIX);
	vec3 mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 v = PROJECTION_MATRIX[3][3] == 1.0 ? -INV_VIEW_MATRIX[2].xyz : mundo - CAMERA_POSITION_WORLD;
	lugar = no_mundo ? mundo : VERTEX;
	face = no_mundo ? m * NORMAL : NORMAL;
	olhar = no_mundo ? v : inverse(m) * v;
	sol = no_mundo ? luz : inverse(m) * luz;
}

// posição no plano de cada eixo; o Y sobe na imagem
vec2 plano(vec3 p, int eixo) {
	return eixo == 0 ? vec2(p.z, -p.y) : (eixo == 1 ? vec2(p.x, p.z) : vec2(p.x, -p.y));
}

float cava(vec2 uv, vec2 gx, vec2 gy) {
	return 1.0 - textureGrad(altura_t, uv, gx, gy).r;
}

void camada(int eixo, float peso, vec3 n, float perto, inout vec3 cor, inout vec3 orm, inout vec3 torto, inout float claro) {
	vec2 uv = plano(lugar * escala + desvio, eixo);
	vec2 gx = dFdx(uv), gy = dFdy(uv);
	float frente = n[eixo] < 0.0 ? -1.0 : 1.0;
	float f = 0.0;
	if (perto > 0.0 && peso > 0.25) {
		float desce = max(-olhar[eixo] * frente, length(olhar) * 0.3);
		vec2 anda = plano(olhar, eixo) / desce * fundo * perto;
		float passos = mix(22.0, 9.0, desce / length(olhar));
		float passo = 1.0 / passos, antes = 0.0, h = cava(uv, gx, gy);
		for (int i = 0; i < 24 && f < h; i++) {
			antes = h - f;
			f += passo;
			h = cava(uv + anda * f, gx, gy);
		}
		f -= passo * clamp((f - h) / max(f - h + antes, 0.0001), 0.0, 1.0);
		uv += anda * f;
		// sombra da própria fenda
		float sobe = sol[eixo] * frente;
		if (sobe > 0.02) {
			vec2 raio = plano(sol, eixo) / max(sobe, length(sol) * 0.25) * fundo;
			float tapa = 0.0;
			for (int i = 1; i <= 7; i++) {
				float k = float(i) / 7.0;
				tapa = max(tapa, f * (1.0 - k) - cava(uv + raio * f * k, gx, gy));
			}
			claro -= peso * perto * 0.55 * smoothstep(0.02, 0.22, tapa);
		}
		claro -= peso * perto * 0.45 * smoothstep(0.35, 1.0, f);
	}
	cor += peso * textureGrad(cor_t, uv, gx, gy).rgb;
	orm += peso * textureGrad(arm_t, uv, gx, gy).rgb;
	vec2 t = (textureGrad(normal_t, uv, gx, gy).rg * 2.0 - 1.0) * relevo * peso;
	torto += eixo == 0 ? vec3(0.0, t.y, t.x) : (eixo == 1 ? vec3(t.x, 0.0, -t.y) : vec3(t.x, t.y, 0.0));
}

void fragment() {
	vec3 n = normalize(face);
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z;
	float perto = 1.0 - smoothstep(9.0, 15.0, length(VERTEX));
	vec3 cor = vec3(0.0), orm = vec3(0.0), torto = vec3(0.0);
	float claro = 1.0;
	for (int i = 0; i < 3; i++) {
		if (w[i] > 0.03) {
			camada(i, w[i], n, perto, cor, orm, torto, claro);
		}
	}
	vec3 p2 = lugar * 0.4 + desvio_sujeira;
	vec4 suja = texture(sujeira_t, plano(p2, 0)) * w.x + texture(sujeira_t, plano(p2, 1)) * w.y + texture(sujeira_t, plano(p2, 2)) * w.z;
	cor = mix(cor, cor * suja.rgb, suja.a);
	ALBEDO = cor * tinta.rgb * COLOR.rgb * max(claro, 0.35);
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.8;
	ROUGHNESS = orm.g * aspero;
	METALLIC = metal;
	vec3 fim = normalize(n + torto);
	NORMAL = normalize((VIEW_MATRIX * vec4(no_mundo ? fim : normalize(mat3(MODEL_MATRIX) * fim), 0.0)).xyz);
}
