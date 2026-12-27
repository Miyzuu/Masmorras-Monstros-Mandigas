// Base visual do mapa em C++: formas de alta densidade e oclusão ambiente por raios.
// Usa só a interface C do Godot (gdextension_interface.h, gerada pelo próprio 4.7.2), sem godot-cpp.
#include "gdextension_interface.h"
#include "elementos.h"
#include <algorithm>
#include <atomic>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <random>
#include <thread>
#include <unordered_map>
#include <vector>

struct V { float x, y, z; };
struct Cor { float r, g, b, a; };
static V operator+(V a, V b) { return {a.x + b.x, a.y + b.y, a.z + b.z}; }
static V operator-(V a, V b) { return {a.x - b.x, a.y - b.y, a.z - b.z}; }
static V operator*(V a, float s) { return {a.x * s, a.y * s, a.z * s}; }
static float dot(V a, V b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static V cruz(V a, V b) { return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x}; }
static float tam(V a) { return std::sqrt(dot(a, a)); }
static V uni(V a) { float l = tam(a); return l > 1e-9f ? a * (1 / l) : V{0, 1, 0}; }
static float mix(float a, float b, float t) { return a + (b - a) * t; }
static float lim(float v, float a, float b) { return std::min(std::max(v, a), b); }
static float suave(float a, float b, float v) { float t = lim((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); }
static Cor mix(Cor a, Cor b, float t) { return {mix(a.r, b.r, t), mix(a.g, b.g, t), mix(a.b, b.b, t), mix(a.a, b.a, t)}; }
static Cor hex(uint32_t h) { return {(h >> 16 & 255) / 255.f, (h >> 8 & 255) / 255.f, (h & 255) / 255.f, 1}; }
static Cor cinza(float o) { return {o, o, o, 1}; }
static const float PI = 3.14159265f;

// ---------- ruído ----------
static uint32_t mistura(int x, int y, int z, uint32_t s) {
	uint32_t h = uint32_t(x) * 374761393u + uint32_t(y) * 668265263u + uint32_t(z) * 2147483647u + s * 1274126177u;
	h = (h ^ (h >> 13)) * 1274126177u;
	return h ^ (h >> 16);
}
static float grad(int x, int y, int z, uint32_t s, float a, float b, float c) {
	uint32_t h = mistura(x, y, z, s) & 15;
	float u = h < 8 ? a : b, v = h < 4 ? b : (h == 12 || h == 14 ? a : c);
	return ((h & 1) ? -u : u) + ((h & 2) ? -v : v);
}
static float ruido(V p, uint32_t s) { // Perlin, cerca de -1 a 1
	int i = int(std::floor(p.x)), j = int(std::floor(p.y)), k = int(std::floor(p.z));
	float x = p.x - i, y = p.y - j, z = p.z - k;
	auto f = [](float t) { return t * t * t * (t * (t * 6 - 15) + 10); };
	float u = f(x), v = f(y), w = f(z);
	auto g = [&](int a, int b, int c) { return grad(i + a, j + b, k + c, s, x - a, y - b, z - c); };
	return mix(mix(mix(g(0, 0, 0), g(1, 0, 0), u), mix(g(0, 1, 0), g(1, 1, 0), u), v),
			mix(mix(g(0, 0, 1), g(1, 0, 1), u), mix(g(0, 1, 1), g(1, 1, 1), u), v), w);
}
static float fbm(V p, uint32_t s, int oitavas) {
	float t = 0, a = 1, n = 0;
	for (int i = 0; i < oitavas; i++, a *= 0.5f, p = p * 2.03f) { t += ruido(p, s + i) * a; n += a; }
	return t / n;
}

// ---------- malha ----------
struct Malha {
	std::vector<V> p, n;
	std::vector<Cor> c;
	std::vector<int32_t> i;
	int ponto(V v, Cor cor) { p.push_back(v); c.push_back(cor); return int(p.size()) - 1; }
	void tri(int a, int b, int d) { i.push_back(a); i.push_back(b); i.push_back(d); }
	void soldar() { // junta vértices de mesma posição, para a normal passar pelas quinas
		std::unordered_map<uint64_t, int> visto;
		std::vector<int> novo(p.size());
		std::vector<V> q;
		std::vector<Cor> d;
		for (size_t k = 0; k < p.size(); k++) {
			auto e = [](float f) { return uint64_t(int64_t(std::lround(f * 20000)) & 0x1FFFFF); }; // passo de 0,05 mm
			uint64_t chave = e(p[k].x) | e(p[k].y) << 21 | e(p[k].z) << 42;
			auto r = visto.emplace(chave, int(q.size()));
			if (r.second) { q.push_back(p[k]); d.push_back(c[k]); }
			novo[k] = r.first->second;
		}
		for (auto &k : i) k = novo[k];
		p.swap(q); c.swap(d);
	}
	void normais() { // Godot: face da frente em sentido horário
		n.assign(p.size(), V{0, 0, 0});
		for (size_t k = 0; k + 2 < i.size(); k += 3) {
			V f = cruz(p[i[k + 2]] - p[i[k]], p[i[k + 1]] - p[i[k]]);
			for (int j = 0; j < 3; j++) n[i[k + j]] = n[i[k + j]] + f;
		}
		for (auto &v : n) v = uni(v);
	}
};
static Malha M;
static std::mt19937 sorte;
static float acaso(float a, float b) { return a + (b - a) * (sorte() / 4294967296.f); }

// Seis faces de um cubo de lado 2, com nx,ny,nz divisões; f recebe a posição e devolve ponto e cor.
template <class F>
static void cubo(int nx, int ny, int nz, F f) {
	int n[3] = {nx, ny, nz};
	for (int eixo = 0; eixo < 3; eixo++)
		for (int s = -1; s <= 1; s += 2) {
			int a = (eixo + 1) % 3, b = (eixo + 2) % 3, base = int(M.p.size());
			for (int j = 0; j <= n[b]; j++)
				for (int i = 0; i <= n[a]; i++) {
					float v[3];
					v[eixo] = float(s); v[a] = 2.f * i / n[a] - 1; v[b] = 2.f * j / n[b] - 1;
					Cor cor;
					V p = f(V{v[0], v[1], v[2]}, cor);
					M.ponto(p, cor);
				}
			for (int j = 0; j < n[b]; j++)
				for (int i = 0; i < n[a]; i++) {
					int q = base + j * (n[a] + 1) + i, r = q + 1, t = q + n[a] + 1, u = t + 1;
					if (s > 0) { M.tri(q, t, u); M.tri(q, u, r); } else { M.tri(q, u, t); M.tri(q, r, u); }
				}
		}
}

static void talhado(uint32_t s, V t, float chanfro, float rugas) {
	V h = t * 0.5f;
	float r = std::min(chanfro, std::min(t.x, std::min(t.y, t.z)) * 0.4f);
	V d = {h.x - r, h.y - r, h.z - r};
	auto div = [](float l) { return int(lim(l / 0.016f, 3, 60)); };
	V desvio = {float(s % 97) * 3.1f, float(s % 53) * 1.7f, float(s % 31) * 2.3f};
	cubo(div(t.x), div(t.y), div(t.z), [&](V c, Cor &cor) {
		V v = {c.x * h.x, c.y * h.y, c.z * h.z}, w = v + desvio;
		V q = {lim(v.x, -d.x, d.x), lim(v.y, -d.y, d.y), lim(v.z, -d.z, d.z)};
		V fora = uni(v - q);
		float fx = h.x - std::fabs(v.x), fy = h.y - std::fabs(v.y), fz = h.z - std::fabs(v.z);
		float borda = fx + fy + fz - std::max(fx, std::max(fy, fz));
		float onda = fbm(w * 5.f, s, 4), fino = fbm(w * 38.f, s + 9, 3);
		float lasca = suave(0.12f, 0.4f, fbm(w * 9.f, s + 20, 3)) * (1 - suave(0.0f, 0.06f, borda)); // quina quebrada
		float furo = suave(0.3f, 0.5f, ruido(w * 30.f, s + 31));
		float risco = 1 - suave(0.0f, 0.035f, std::fabs(fbm(w * 3.2f, s + 44, 3))); // fenda fina
		cor = cinza(lim(1 + onda * 0.25f + fino * 0.18f, 0.4f, 1.15f) * (1 - furo * 0.15f) * (1 - risco * 0.45f) * mix(0.5f, 1, suave(0.0f, 0.05f, borda)));
		return q + fora * (r + rugas * (onda * 1.8f + fino * 0.12f - furo * 0.05f - risco * 0.6f - lasca * 1.8f));
	});
}

static void rocha(uint32_t s, int n) {
	cubo(n, n, n, [&](V c, Cor &cor) {
		V v = uni(c) * 0.5f;
		float grande = fbm(v * 1.9f, s, 3), medio = fbm(v * 6.f, s + 7, 4), fino = fbm(v * 26.f, s + 13, 3);
		float fenda = 1 - suave(0.0f, 0.06f, std::fabs(fbm(v * 2.4f, s + 21, 3)));
		float nivel = (v.y + fbm(v * 1.6f, s + 30, 2) * 0.13f) * 7.5f, fr = nivel - std::floor(nivel);
		float camada = suave(0.0f, 0.25f, fr) - suave(0.7f, 1.0f, fr); // degraus de arenito
		float miudo = n < 40 ? 0.5f : 1; // malha pequena não resolve o relevo fino
		float k = 1 + grande * 0.75f + (medio * 0.17f + fino * 0.04f + camada * 0.028f - fenda * 0.09f) * miudo;
		cor = cinza(lim(0.85f + fino * 0.6f * miudo + camada * 0.15f, 0.35f, 1.1f) * (1 - fenda * 0.45f));
		V p = v * k;
		return V{p.x, p.y * 0.75f, p.z};
	});
}

static void tronco(uint32_t s, float alto, float raio) {
	int lados = raio > 0.025f ? 30 : 12, aneis = int(lim(alto / 0.018f, 4, 110));
	V desvio = {s * 1.37f, s * 0.71f, 0};
	for (int k = 0; k <= aneis + 2; k++) { // o primeiro e o último anel fecham as pontas
		int m = k == 0 ? 0 : std::min(k - 1, aneis);
		float y = alto * (float(m) / aneis - 0.5f), larg = (k == 0 || k == aneis + 2) ? 0 : mix(raio, raio * 0.86f, float(m) / aneis);
		float tx = ruido(V{y * 1.3f, 9, 0} + desvio, s) * raio * 0.9f, tz = ruido(V{y * 1.3f, 0, 9} + desvio, s) * raio * 0.9f;
		for (int j = 0; j < lados; j++) {
			float a = 2 * PI * j / lados, cx = std::cos(a), cz = std::sin(a);
			float fibra = fbm(V{cx * 5, y * 5, cz * 5} + desvio, s, 3), no = suave(0.35f, 0.6f, ruido(V{cx * 1.2f, y * 6, cz * 1.2f} + desvio, s + 3));
			float r = larg * (1 + fibra * 0.3f + no * 0.25f);
			M.ponto({cx * r + tx, y, cz * r + tz}, cinza(lim(0.9f + fibra * 0.9f, 0.3f, 1.1f) * (1 - no * 0.4f)));
		}
	}
	for (int k = 0; k < aneis + 2; k++)
		for (int j = 0; j < lados; j++) {
			int a = k * lados + j, b = k * lados + (j + 1) % lados;
			M.tri(a, b + lados, a + lados);
			M.tri(a, b, b + lados);
		}
}

// ---------- plantas ----------
static const Cor VERDE = hex(0x8b9468), ESCURO = hex(0x4a5238), ESPINHO = hex(0xb9ad8c);
static void folha(V a, V b, V c, Cor ca, Cor cb, Cor cc) { int i = M.ponto(a, ca); M.ponto(b, cb); M.ponto(c, cc); M.tri(i, i + 1, i + 2); }

static void tubo(const std::vector<V> &pt, float raio, float raio_fim, int lados, int passos, int gomos, Cor claro, Cor escuro, float pe = 0) {
	std::vector<V> cv; // curva de Bézier com as mesmas tangentes da versão em GDScript
	int m = int(pt.size());
	for (int i = 0; i + 1 < m; i++) {
		V t0 = (pt[std::min(i + 1, m - 1)] - pt[std::max(i - 1, 0)]) * (1 / 6.f), t1 = (pt[std::min(i + 2, m - 1)] - pt[i]) * (1 / 6.f);
		V a = pt[i], b = a + t0, d = pt[i + 1], c = d - t1;
		for (int k = i ? 1 : 0; k <= 24; k++) {
			float t = k / 24.f, u = 1 - t;
			cv.push_back(a * (u * u * u) + b * (3 * u * u * t) + c * (3 * u * t * t) + d * (t * t * t));
		}
	}
	std::vector<float> ac(1, 0.f);
	for (size_t i = 1; i < cv.size(); i++) ac.push_back(ac.back() + tam(cv[i] - cv[i - 1]));
	float total = ac.back(), ponta = gomos ? raio_fim : 0;
	auto em = [&](float s) {
		size_t i = std::min(size_t(std::max<ptrdiff_t>(1, std::upper_bound(ac.begin(), ac.end(), s) - ac.begin())), cv.size() - 1);
		return cv[i - 1] + (cv[i] - cv[i - 1]) * lim((s - ac[i - 1]) / std::max(ac[i] - ac[i - 1], 1e-6f), 0, 1);
	};
	std::vector<float> dist;
	for (int i = 0; i <= passos; i++) dist.push_back((total - ponta) * i / passos);
	if (gomos) for (int i = 1; i <= 8; i++) dist.push_back(total - ponta + ponta * std::sin(i * PI / 16));
	V u = {0, 0, 0};
	uint32_t s0 = sorte();
	float ultima = -1;
	int base = int(M.p.size());
	struct Areola { V p, fora, eixo; float r; };
	std::vector<Areola> ar;
	for (float s : dist) {
		V t = uni(em(std::min(s + 0.02f, total)) - em(std::max(s - 0.02f, 0.f)));
		if (dot(u, u) == 0) u = uni(cruz(t, V{0.31f, 0.2f, 0.93f}));
		u = uni(u - t * dot(u, t));
		V v = cruz(t, u), centro = em(s);
		float r = mix(raio, raio_fim, s / total);
		if (gomos) r *= 1 + 0.05f * std::sin(s * 19) + 0.012f * std::sin(s * 125); // estrangulamento e rugas da pele
		if (ponta > 0 && s > total - ponta) { float k = (s - total + ponta) / ponta; r *= std::sqrt(std::max(0.f, 1 - k * k)); }
		bool areola = gomos && s - ultima > 0.032f;
		if (areola) ultima = s;
		for (int j = 0; j < lados; j++) {
			float a = 2 * PI * j / lados, crista = gomos ? std::cos(a * gomos) * 0.5f + 0.5f : 1;
			V dir = u * std::cos(a) + v * std::sin(a);
			float pele = fbm((centro + dir * r) * 34.f, s0, 3);
			float perfil = gomos ? 0.7f + 0.3f * std::pow(crista, 0.8f) + pele * 0.03f : 1 + pele * 0.35f;
			bool no = areola && crista > 0.95f;
			V p = centro + dir * (r * (perfil + (no ? 0.035f : 0)));
			Cor cor = mix(escuro, claro, gomos ? crista : acaso(0, 1));
			if (gomos) {
				cor = mix(cor, mix(hex(0x5a4b3c), hex(0x8a745c), crista), 1 - suave(pe * 0.75f, pe + 0.01f, centro.y)); // pé lenhoso
				cor = mix(cor, hex(0x8d7a4c), suave(0.25f, 0.5f, fbm((centro + dir * r) * 9.f, s0 + 5, 3)) * 0.55f); // manchas secas
				if (no) cor = mix(cor, ESPINHO, 0.45f);
			}
			float k = 1 + pele * 0.5f;
			cor.r *= k; cor.g *= k; cor.b *= k;
			M.ponto(p, cor);
			if (no && centro.y > pe) ar.push_back({p, dir, t, r});
		}
	}
	for (int i = 0; i + 1 < int(dist.size()); i++)
		for (int j = 0; j < lados; j++) {
			int a = base + i * lados + j, b = base + i * lados + (j + 1) % lados;
			M.tri(a, a + lados, b + lados);
			M.tri(a, b + lados, b);
		}
	for (auto &e : ar) { // nove espinhos por aréola
		float comp = lim(e.r * 0.27f, 0.018f, 0.036f);
		V lado = cruz(e.eixo, e.fora);
		for (int k = 0; k < 9; k++) {
			float a = 2 * PI * k / 8 + acaso(-0.25f, 0.25f);
			V d = k == 8 ? e.fora : uni(e.fora * 0.65f + lado * std::cos(a) + e.eixo * std::sin(a));
			V l = uni(cruz(d, e.fora + e.eixo * 0.3f)) * 0.0016f;
			folha(e.p - l, e.p + d * (comp * acaso(0.75f, k == 8 ? 1.7f : 1.15f)), e.p + l, ESPINHO, hex(0xd6c9a4), ESPINHO);
		}
	}
}

static V gira(V d, float a) { return {d.x * std::cos(a) + d.z * std::sin(a), d.y, -d.x * std::sin(a) + d.z * std::cos(a)}; }
static void galho(V p, V d, float comp, float raio, int nivel) {
	V torto = V{acaso(-1, 1), acaso(-0.4f, 0.6f), acaso(-1, 1)} * (comp * 0.18f), fim = p + d * comp;
	tubo({p, p + d * (comp * 0.5f) + torto, fim}, raio, raio * 0.6f, nivel > 2 ? 10 : 5, nivel > 2 ? 9 : 4, 0, hex(0x998e7c), hex(0x625042));
	if (!nivel) return;
	for (int i = 0; i < (nivel > 3 ? 3 : 2); i++)
		galho(fim, uni(d + V{acaso(-1, 1), acaso(-0.2f, 0.7f), acaso(-1, 1)} * 0.75f), comp * 0.68f, raio * 0.6f, nivel - 1);
}
static void planta(int forma) {
	if (forma == 3) { // mandacaru
		tubo({{0, -0.1f, 0}, {0.03f, 1.1f, 0}, {-0.02f, 2.3f, 0.03f}}, 0.15f, 0.125f, 64, 110, 8, VERDE, ESCURO, 0.85f);
		int n = 4 + sorte() % 2;
		for (int i = 0; i < n; i++) {
			float y = acaso(0.95f, 1.4f), a = 2 * PI * i / n + acaso(-0.3f, 0.3f), alto = acaso(0.65f, 0.95f), fora = acaso(0.34f, 0.46f);
			V d = {std::cos(a), 0, std::sin(a)}, meio = d * (fora * 0.72f) + V{0, y + alto * 0.42f, 0};
			tubo({d * 0.05f + V{0, y, 0}, d * (fora * 0.45f) + V{0, y + 0.13f, 0}, meio, d * fora + V{0, y + alto, 0}}, 0.07f, 0.08f, 48, 48, 6, VERDE, ESCURO);
			if (i % 2 == 0) {
				V e = gira(d, 0.9f);
				tubo({meio, meio + e * 0.12f + V{0, 0.1f, 0}, meio + e * 0.17f + V{0, 0.42f, 0}}, 0.055f, 0.06f, 36, 24, 6, VERDE, ESCURO);
			}
			if (i % 3 == 1) {
				V p = d * (fora + 0.045f) + V{0, y + alto * 0.82f, 0};
				tubo({p, p + d * 0.048f + V{0, 0.02f, 0}, p + d * 0.088f + V{0, 0.048f, 0}}, 0.04f, 0.032f, 20, 8, 5, hex(0xb5483c), hex(0x7c2a2c));
			}
		}
	} else if (forma == 4) { // xique-xique
		for (int i = 0; i < 11; i++) {
			V d = gira({1, 0, 0}, 2 * PI * i / 11 + acaso(-0.25f, 0.25f));
			float al = i % 3 ? acaso(0.3f, 0.6f) : acaso(0.06f, 0.2f), alto = acaso(0.34f, 0.62f);
			tubo({d * 0.05f - V{0, 0.08f, 0}, d * (al * 0.75f) + V{0, 0.07f, 0}, d * al + V{0, alto * 0.5f, 0}, d * (al * 1.06f) + V{0, alto, 0}}, 0.052f, 0.058f, 42, 34, 6, hex(0x969a72), ESCURO, 0.05f);
		}
	} else if (forma == 5) { // cacto com flor
		float b[3][5] = {{0, 0, 0, 0.62f, 0.19f}, {0.27f, 0, 0.12f, 0.36f, 0.13f}, {-0.2f, 0, 0.2f, 0.28f, 0.11f}};
		for (auto &k : b) {
			V p = {k[0], k[1], k[2]}, topo = p + V{0.02f, k[3], 0};
			tubo({p - V{0, 0.08f, 0}, topo}, k[4], k[4], 80, 36, 10, VERDE, ESCURO);
			for (int i = 0; i < 27; i++) { // três voltas de pétalas curvas
				int volta = i / 9;
				V d = gira({1, 0, 0}, 2 * PI * i / 9 + volta * 0.23f), l = cruz(d, V{0, 1, 0}) * (k[4] * 0.17f), o = topo - V{0, 0.02f, 0};
				V fim = o + d * (k[4] * (0.7f - volta * 0.2f)) + V{0, k[4] * (0.5f + volta * 0.2f), 0}, meio = o + (fim - o) * 0.6f + V{0, k[4] * 0.1f, 0};
				Cor miolo = hex(0xf0b45c), pet = hex(0xd0583a), pta = hex(0xf07a4e);
				folha(o, meio, meio - l, miolo, pta, pet); folha(meio - l, meio, fim, pet, pta, pta);
				folha(o, meio + l, meio, miolo, pet, pta); folha(meio, meio + l, fim, pta, pet, pta);
			}
		}
	} else if (forma == 6) {
		for (int i = 0; i < 5; i++) galho({0, 0, 0}, uni({std::cos(i * 1.26f), 1.3f, std::sin(i * 1.26f)}), 0.52f, 0.036f, 5);
	} else if (forma == 7) { // bola de gravetos
		auto g = [] { return acaso(-1, 1) + acaso(-1, 1) + acaso(-1, 1); };
		for (int i = 0; i < 170; i++) {
			V e = uni({g(), g(), g()}), p = uni(cruz(e, V{g(), g(), g()})), q = cruz(e, p);
			float r = acaso(0.22f, 0.4f), giro = acaso(1.2f, 2.8f);
			std::vector<V> pts;
			for (int k = 0; k < 6; k++) {
				float a = giro * k / 5;
				pts.push_back((p * std::cos(a) + q * std::sin(a)) * (r + acaso(-0.05f, 0.05f)) + e * acaso(-0.06f, 0.06f));
			}
			tubo(pts, 0.0065f, 0.0025f, 5, 14, 0, hex(0x9b693d), hex(0x604027));
		}
	} else { // capim
		for (int i = 0; i < 48; i++) {
			V d = gira({1, 0, 0}, acaso(0, 2 * PI)), l = cruz(d, V{0, 1, 0}) * 0.0045f, o = d * acaso(0, 0.06f);
			float alto = acaso(0.09f, 0.26f), cai = acaso(0.4f, 0.9f);
			Cor c = mix(hex(0x8f7340), hex(0xc9a865), acaso(0, 1));
			for (int k = 0; k < 5; k++) {
				auto em = [&](float t) { return o + d * (alto * cai * t * t) + V{0, alto * (t - 0.25f * t * t), 0}; };
				float a = k / 5.f, b = (k + 1) / 5.f;
				auto luz = [&](float t) { return Cor{c.r * mix(0.45f, 1, t), c.g * mix(0.45f, 1, t), c.b * mix(0.45f, 1, t), 1}; };
				folha(em(a) - l * (1 - a), em(b) - l * (1 - b), em(b) + l * (1 - b), luz(a), luz(b), luz(b));
				folha(em(a) - l * (1 - a), em(b) + l * (1 - b), em(a) + l * (1 - a), luz(a), luz(b), luz(a));
			}
		}
	}
}

// ---------- oclusão: BVH e raios ----------
struct Tri { V a, e1, e2; };
struct No { V lo, hi; int ini, qtd, dir, eixo; };
static std::vector<Tri> T;
static std::vector<No> B;
static V menor(V a, V b) { return {std::min(a.x, b.x), std::min(a.y, b.y), std::min(a.z, b.z)}; }
static V maior(V a, V b) { return {std::max(a.x, b.x), std::max(a.y, b.y), std::max(a.z, b.z)}; }
static int montar(int ini, int fim) {
	int id = int(B.size());
	B.push_back({});
	V lo = {1e9f, 1e9f, 1e9f}, hi = {-1e9f, -1e9f, -1e9f};
	for (int i = ini; i < fim; i++) {
		V b = T[i].a + T[i].e1, c = T[i].a + T[i].e2;
		lo = menor(lo, menor(T[i].a, menor(b, c))); hi = maior(hi, maior(T[i].a, maior(b, c)));
	}
	int qtd = fim - ini, dir = 0, eixo = 0;
	if (qtd > 6) {
		V d = hi - lo;
		int e = d.x > d.y ? (d.x > d.z ? 0 : 2) : (d.y > d.z ? 1 : 2), meio = (ini + fim) / 2;
		eixo = e;
		auto k = [e](const Tri &t) { V c = t.a * 3.f + t.e1 + t.e2; return e == 0 ? c.x : e == 1 ? c.y : c.z; };
		std::nth_element(T.begin() + ini, T.begin() + meio, T.begin() + fim, [&](const Tri &a, const Tri &b) { return k(a) < k(b); });
		montar(ini, meio);
		dir = montar(meio, fim);
		qtd = 0;
	}
	B[id] = {lo, hi, ini, qtd, dir, eixo};
	return id;
}
static float bate(V o, V d, float alcance) { // distância do primeiro triângulo, ou o alcance
	V inv = {1 / (std::fabs(d.x) < 1e-7f ? 1e-7f : d.x), 1 / (std::fabs(d.y) < 1e-7f ? 1e-7f : d.y), 1 / (std::fabs(d.z) < 1e-7f ? 1e-7f : d.z)};
	int pilha[64], topo = 0;
	float perto = alcance;
	if (!B.empty()) pilha[topo++] = 0;
	while (topo) {
		int id = pilha[--topo];
		const No &n = B[id];
		float x0 = (n.lo.x - o.x) * inv.x, x1 = (n.hi.x - o.x) * inv.x, y0 = (n.lo.y - o.y) * inv.y, y1 = (n.hi.y - o.y) * inv.y, z0 = (n.lo.z - o.z) * inv.z, z1 = (n.hi.z - o.z) * inv.z;
		float a = std::max(std::max(std::min(x0, x1), std::min(y0, y1)), std::max(std::min(z0, z1), 0.f));
		float b = std::min(std::min(std::max(x0, x1), std::max(y0, y1)), std::min(std::max(z0, z1), perto));
		if (a > b) continue;
		if (!n.qtd) { // visita antes o lado de onde o raio vem
			bool volta = (n.eixo == 0 ? d.x : n.eixo == 1 ? d.y : d.z) < 0;
			pilha[topo++] = volta ? id + 1 : n.dir;
			pilha[topo++] = volta ? n.dir : id + 1;
			continue;
		}
		for (int i = n.ini; i < n.ini + n.qtd; i++) {
			const Tri &t = T[i];
			V p = cruz(d, t.e2);
			float det = dot(t.e1, p);
			if (std::fabs(det) < 1e-12f) continue;
			V s = o - t.a;
			float u = dot(s, p) / det;
			if (u < 0 || u > 1) continue;
			V q = cruz(s, t.e1);
			float v = dot(d, q) / det;
			if (v < 0 || u + v > 1) continue;
			float k = dot(t.e2, q) / det;
			if (k > 0 && k < perto) perto = k;
		}
	}
	return perto;
}
static float aberto(V p, V n, float alcance, uint32_t s) { // 1 = céu livre, 0 = fechado
	const int RAIOS = 28;
	V u = uni(std::fabs(n.y) < 0.9f ? cruz(n, V{0, 1, 0}) : cruz(n, V{1, 0, 0})), v = cruz(n, u), o = p + n * 0.004f;
	float fecha = 0, gira0 = (s * 2654435761u >> 8) / 16777216.f;
	for (int i = 0; i < RAIOS; i++) {
		float k = (i + 0.5f) / RAIOS, r = std::sqrt(k), a = 2 * PI * (i * 0.618034f + gira0);
		V d = u * (r * std::cos(a)) + v * (r * std::sin(a)) + n * std::sqrt(1 - k);
		float t = bate(o, d, alcance), peso = 1;
		if (d.y < 0 && o.y > 0 && -o.y / d.y < t) { t = -o.y / d.y; peso = 0.6f; } // o chão devolve parte da luz
		fecha += peso * (1 - t / alcance);
	}
	return 1 - fecha / RAIOS;
}

// ---------- ligação com o Godot ----------
static GDExtensionInterfaceGetProcAddress proc;
static GDExtensionClassLibraryPtr lib;
template <class F> static F pega(const char *nome) { return reinterpret_cast<F>(proc(nome)); }
static const GDExtensionVariantType INT = GDEXTENSION_VARIANT_TYPE_INT, REAL = GDEXTENSION_VARIANT_TYPE_FLOAT, PF = GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY,
		PI32 = GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY, PV = GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR3_ARRAY, PC = GDEXTENSION_VARIANT_TYPE_PACKED_COLOR_ARRAY;
static GDExtensionPtrBuiltInMethod f_resize[64], f_size[64];
static GDExtensionInterfacePackedFloat32ArrayOperatorIndexConst i_f;
static GDExtensionInterfacePackedInt32ArrayOperatorIndexConst i_i;
static GDExtensionInterfacePackedVector3ArrayOperatorIndexConst i_v;
static GDExtensionInterfacePackedColorArrayOperatorIndexConst i_c;
static int64_t conta(GDExtensionVariantType t, const void *arr) { int64_t n = 0; f_size[t](const_cast<void *>(arr), nullptr, &n, 0); return n; }
template <class E> static const E *dados(GDExtensionVariantType t, const void *arr) {
	if (!conta(t, arr)) return nullptr;
	return static_cast<const E *>(t == PF ? (const void *)i_f(arr, 0) : t == PI32 ? (const void *)i_i(arr, 0) : t == PV ? i_v(arr, 0) : i_c(arr, 0));
}
template <class E> static void devolve(GDExtensionVariantType t, void *ret, const std::vector<E> &v) {
	int64_t n = int64_t(v.size()), r;
	const void *arg[1] = {&n};
	f_resize[t](ret, arg, &r, 1);
	if (n) std::memcpy(const_cast<E *>(dados<E>(t, ret)), v.data(), n * sizeof(E)); // recém-criado, sem outro dono
}

typedef const void *const *Args;
static int64_t inteiro(const void *p) { return *static_cast<const int64_t *>(p); }

// malha(forma, semente, medidas) -> número de vértices; o resultado sai por pontos/normais/cores/indices
static void m_malha(Args a, void *ret) {
	int forma = int(inteiro(a[0]));
	uint32_t s = uint32_t(inteiro(a[1])) % 9973; // pequena: ela desloca o ruído, e longe da origem o float perde precisão
	float m[5] = {0, 0, 0, 0, 0};
	const float *f = dados<float>(PF, a[2]);
	for (int k = 0; k < std::min<int64_t>(5, conta(PF, a[2])); k++) m[k] = f[k];
	M = Malha();
	sorte.seed(s);
	if (forma == 0) talhado(s, {m[0], m[1], m[2]}, m[3], m[4]);
	else if (forma == 1) tronco(s, m[0], m[1]);
	else if (forma == 2) rocha(s, int(lim(m[0], 4, 120)));
	else planta(forma);
	if (forma == 0 || forma == 2) M.soldar();
	M.normais();
	*static_cast<int64_t *>(ret) = int64_t(M.p.size());
}
static void m_pontos(Args, void *ret) { devolve(PV, ret, M.p); }
static void m_normais(Args, void *ret) { devolve(PV, ret, M.n); }
static void m_cores(Args, void *ret) { devolve(PC, ret, M.c); }
static void m_indices(Args, void *ret) { devolve(PI32, ret, M.i); }

// LOD conservador para o plano opaco y=0. Não altera normais, contornos ou o BVH.
// Recebe posições mundiais (locais para o pedrisco, que só gira em Y e escala).
static void m_lod_solo(Args a, void *ret) {
	const int64_t np = conta(PV, a[0]), ni = conta(PI32, a[1]);
	const V *p = dados<V>(PV, a[0]);
	const int32_t *idx = dados<int32_t>(PI32, a[1]);
	std::vector<int32_t> lod;
	lod.reserve(ni);
	for (int64_t k = 0; k + 2 < ni; k += 3) {
		const int32_t *t = idx + k;
		if (std::min({t[0], t[1], t[2]}) < 0 || std::max({t[0], t[1], t[2]}) >= np) {
			lod.clear();
			break;
		}
		if (std::max({p[t[0]].y, p[t[1]].y, p[t[2]].y}) >= -0.001f)
			lod.insert(lod.end(), t, t + 3);
	}
	if (lod.size() == size_t(ni)) lod.clear();
	devolve(PI32, ret, lod);
}

// juntar(pontos, indices): soma um obstáculo à cena; vazio limpa tudo
static void m_juntar(Args a, void *ret) {
	int64_t np = conta(PV, a[0]), ni = conta(PI32, a[1]);
	B.clear();
	if (!np) { std::vector<Tri>().swap(T); std::vector<No>().swap(B); } // clear() não devolve a memória
	const V *p = dados<V>(PV, a[0]);
	const int32_t *i = dados<int32_t>(PI32, a[1]);
	for (int64_t k = 0; k + 2 < ni; k += 3)
		if (i[k] >= 0 && i[k + 1] >= 0 && i[k + 2] >= 0 && i[k] < np && i[k + 1] < np && i[k + 2] < np)
			T.push_back({p[i[k]], p[i[k + 1]] - p[i[k]], p[i[k + 2]] - p[i[k]]});
	*static_cast<int64_t *>(ret) = int64_t(T.size());
}
// oclusao(pontos, normais, alcance) -> abertura de cada ponto, de 0 a 1
static void m_oclusao(Args a, void *ret) {
	int64_t n = std::min(conta(PV, a[0]), conta(PV, a[1]));
	const V *p = dados<V>(PV, a[0]), *nn = dados<V>(PV, a[1]);
	float alcance = std::max(0.01f, float(*static_cast<const double *>(a[2])));
	if (B.empty() && !T.empty()) montar(0, int(T.size()));
	std::vector<float> r(n);
	std::atomic<int64_t> prox{0};
	auto roda = [&] {
		for (int64_t i; (i = prox.fetch_add(512)) < n;)
			for (int64_t k = i; k < std::min(n, i + 512); k++) r[k] = aberto(p[k], nn[k], alcance, uint32_t(k));
	};
	std::vector<std::thread> fios;
	for (unsigned k = 1; k < std::max(1u, std::thread::hardware_concurrency()); k++) fios.emplace_back(roda);
	roda();
	for (auto &t : fios) t.join();
	devolve(PF, ret, r);
}
// escurecer(cores, abertura, minimo) -> cores multiplicadas
static void m_escurecer(Args a, void *ret) {
	int64_t n = std::min(conta(PC, a[0]), conta(PF, a[1]));
	const Cor *c = dados<Cor>(PC, a[0]);
	const float *o = dados<float>(PF, a[1]);
	float piso = float(*static_cast<const double *>(a[2]));
	std::vector<Cor> r(n);
	for (int64_t k = 0; k < n; k++) {
		float m = mix(piso, 1, suave(0.1f, 0.95f, o[k]));
		r[k] = {c[k].r * m, c[k].g * m, c[k].b * m, c[k].a};
	}
	devolve(PC, ret, r);
}

// ---------- elementos: ver elementos.h ----------
static int numero(const void *a) { return int(std::min<int64_t>(std::max<int64_t>(*static_cast<const int64_t *>(a), -1), 1 << 20)); }
static void e_inicia(Args a, void *ret) { *static_cast<int64_t *>(ret) = elementos::inicia(numero(a[0]), numero(a[1]), dados<float>(PF, a[2]), conta(PF, a[2])); }
static void e_funde(Args a, void *ret) { *static_cast<int64_t *>(ret) = elementos::funde(numero(a[0]), numero(a[1])); }
// lanca(elemento, [x, y, raio]) em células
static void e_lanca(Args a, void *ret) {
	const float *p = dados<float>(PF, a[1]);
	*static_cast<int64_t *>(ret) = conta(PF, a[1]) < 3 ? 0 : elementos::lanca(numero(a[0]), p[0], p[1], p[2]);
}
static void e_atinge(Args a, void *ret) { *static_cast<int64_t *>(ret) = elementos::atinge(numero(a[0]), numero(a[1]), float(*static_cast<const double *>(a[2]))); }
static void e_limpa(Args a, void *ret) { elementos::limpa(numero(a[0])); *static_cast<int64_t *>(ret) = 0; }
// passo(dt, [x, y de cada corpo]) -> por corpo: dano inteiro, lentidão, trava, cega, estado, parte que resta, empurrão
static void e_passo(Args a, void *ret) {
	int64_t n = conta(PF, a[1]);
	elementos::passo(float(*static_cast<const double *>(a[0])), dados<float>(PF, a[1]), n);
	std::vector<float> r;
	for (int k = 0; k < elementos::CORPOS && k * 2 + 1 < n; k++) {
		elementos::Corpo &c = elementos::corpos[k];
		const elementos::Regra &g = elementos::REGRAS[c.id];
		float dano = c.entrega > 0 ? 0 : std::floor(c.dano + 1e-3f);
		if (dano > 0) c.entrega = elementos::ENTREGA;
		for (float v : {dano, g.lento, c.trava, c.cega, float(c.id), g.dura > 0 ? c.resta / g.dura : 0.f, c.empurra}) r.push_back(v);
		c.dano = std::max(0.f, c.dano - dano);
		c.empurra = 0;
	}
	devolve(PF, ret, r);
}
// chao() -> por célula: estado, parte que resta, quanto do mato queimou
static void e_chao(Args, void *ret) {
	std::vector<float> r;
	r.reserve(elementos::grade.size() * 3);
	for (auto &c : elementos::grade) {
		r.push_back(float(c.id));
		r.push_back(c.id ? lim(c.resta / elementos::REGRAS[c.id].chao, 0, 1) : 0);
		r.push_back(c.cheio > 0 ? 1 - c.mato / c.cheio : 0);
	}
	devolve(PF, ret, r);
}
static void e_regra(Args a, void *ret) {
	int id = numero(a[0]);
	std::vector<float> r;
	if (id >= 0 && id < elementos::TOTAL) {
		const elementos::Regra &g = elementos::REGRAS[id];
		r = {g.golpe, g.por_s, g.dura, g.lento, g.trava, g.cega, g.empurra, g.chao};
	}
	devolve(PF, ret, r);
}

struct Metodo { const char *nome; void (*f)(Args, void *); GDExtensionVariantType ret; int n; GDExtensionVariantType arg[3]; };
static std::vector<Metodo> METODOS = {
	{"malha", m_malha, INT, 3, {INT, INT, PF}}, {"pontos", m_pontos, PV, 0, {}}, {"normais", m_normais, PV, 0, {}},
	{"cores", m_cores, PC, 0, {}}, {"indices", m_indices, PI32, 0, {}}, {"juntar", m_juntar, INT, 2, {PV, PI32}},
	{"lod_solo", m_lod_solo, PI32, 2, {PV, PI32}},
	{"oclusao", m_oclusao, PF, 3, {PV, PV, REAL}}, {"escurecer", m_escurecer, PC, 3, {PC, PF, REAL}},
};
static std::vector<Metodo> METODOS_ELEMENTOS = {
	{"inicia", e_inicia, INT, 3, {INT, INT, PF}}, {"funde", e_funde, INT, 2, {INT, INT}}, {"lanca", e_lanca, INT, 2, {INT, PF}},
	{"atinge", e_atinge, INT, 3, {INT, INT, REAL}}, {"limpa", e_limpa, INT, 1, {INT}}, {"passo", e_passo, PF, 2, {REAL, PF}},
	{"chao", e_chao, PF, 0, {}}, {"regra", e_regra, PF, 1, {INT}},
};
static void por_ponteiro(void *u, GDExtensionClassInstancePtr, const GDExtensionConstTypePtr *a, GDExtensionTypePtr r) { static_cast<Metodo *>(u)->f(a, r); }
static void por_variant(void *u, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *a, GDExtensionInt n, GDExtensionVariantPtr r, GDExtensionCallError *e) {
	static auto para = pega<GDExtensionInterfaceGetVariantToTypeConstructor>("get_variant_to_type_constructor");
	static auto de = pega<GDExtensionInterfaceGetVariantFromTypeConstructor>("get_variant_from_type_constructor");
	static auto novo = pega<GDExtensionInterfaceVariantGetPtrConstructor>("variant_get_ptr_constructor");
	static auto fim = pega<GDExtensionInterfaceVariantGetPtrDestructor>("variant_get_ptr_destructor");
	static auto tipo = pega<GDExtensionInterfaceVariantGetType>("variant_get_type");
	Metodo *m = static_cast<Metodo *>(u);
	if (n != m->n) {
		e->error = n < m->n ? GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS : GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS;
		e->expected = m->n;
		return;
	}
	for (int k = 0; k < m->n; k++)
		if (tipo(a[k]) != m->arg[k]) {
			e->error = GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT; e->argument = k; e->expected = m->arg[k];
			return;
		}
	alignas(8) uint8_t valor[3][16], ret[16] = {};
	const void *args[3];
	for (int k = 0; k < m->n; k++) { para(m->arg[k])(valor[k], const_cast<void *>(a[k])); args[k] = valor[k]; }
	if (m->ret != INT) novo(m->ret, 0)(ret, nullptr);
	m->f(args, ret);
	de(m->ret)(r, ret);
	if (m->ret != INT) fim(m->ret)(ret);
	for (int k = 0; k < m->n; k++) if (m->arg[k] != INT && m->arg[k] != REAL) fim(m->arg[k])(valor[k]);
	e->error = GDEXTENSION_CALL_OK;
}

struct Nome { void *p = nullptr; Nome(const char *s) { pega<GDExtensionInterfaceStringNameNewWithLatin1Chars>("string_name_new_with_latin1_chars")(&p, s, 1); } }; // estático: vive até o fim
static void liga(void *, GDExtensionInitializationLevel nivel) {
	if (nivel != GDEXTENSION_INITIALIZATION_SCENE) return;
	static Nome base("BaseVisual"), elem("Elementos"), pai("RefCounted"), vazio(""), resize("resize"), size("size");
	static void *texto = nullptr;
	pega<GDExtensionInterfaceStringNewWithLatin1Chars>("string_new_with_latin1_chars")(&texto, "");
	auto metodo = pega<GDExtensionInterfaceVariantGetPtrBuiltinMethod>("variant_get_ptr_builtin_method");
	for (auto t : {PF, PI32, PV, PC}) { f_resize[t] = metodo(t, &resize.p, 848867239); f_size[t] = metodo(t, &size.p, 3173160232); }
	i_f = pega<GDExtensionInterfacePackedFloat32ArrayOperatorIndexConst>("packed_float32_array_operator_index_const");
	i_i = pega<GDExtensionInterfacePackedInt32ArrayOperatorIndexConst>("packed_int32_array_operator_index_const");
	i_v = pega<GDExtensionInterfacePackedVector3ArrayOperatorIndexConst>("packed_vector3_array_operator_index_const");
	i_c = pega<GDExtensionInterfacePackedColorArrayOperatorIndexConst>("packed_color_array_operator_index_const");
	GDExtensionClassCreationInfo6 info = {};
	info.is_abstract = 1; // só métodos estáticos
	info.is_exposed = 1;
	info.free_instance_func = [](void *, GDExtensionClassInstancePtr) {};
	for (auto &par : {std::make_pair(&base, &METODOS), std::make_pair(&elem, &METODOS_ELEMENTOS)}) {
		Nome &classe = *par.first;
		pega<GDExtensionInterfaceClassdbRegisterExtensionClass6>("classdb_register_extension_class6")(lib, &classe.p, &pai.p, &info);
		for (auto &m : *par.second) {
			Nome nome(m.nome);
			auto prop = [&](GDExtensionVariantType t) { return GDExtensionPropertyInfo{t, &vazio.p, &vazio.p, 0, &texto, 6}; };
			GDExtensionPropertyInfo ret = prop(m.ret), arg[3] = {prop(m.arg[0]), prop(m.arg[1]), prop(m.arg[2])};
			GDExtensionClassMethodArgumentMetadata meta[3] = {};
			GDExtensionClassMethodInfo mi = {};
			mi.name = &nome.p;
			mi.method_userdata = &m;
			mi.call_func = por_variant;
			mi.ptrcall_func = por_ponteiro;
			mi.method_flags = GDEXTENSION_METHOD_FLAG_NORMAL | GDEXTENSION_METHOD_FLAG_STATIC;
			mi.has_return_value = 1;
			mi.return_value_info = &ret;
			mi.argument_count = m.n;
			mi.arguments_info = arg;
			mi.arguments_metadata = meta;
			pega<GDExtensionInterfaceClassdbRegisterExtensionClassMethod>("classdb_register_extension_class_method")(lib, &classe.p, &mi);
		}
	}
}
static void desliga(void *, GDExtensionInitializationLevel nivel) {
	if (nivel != GDEXTENSION_INITIALIZATION_SCENE) return;
	for (const char *nome : {"Elementos", "BaseVisual"}) {
		Nome classe(nome);
		pega<GDExtensionInterfaceClassdbUnregisterExtensionClass>("classdb_unregister_extension_class")(lib, &classe.p);
	}
}
extern "C" __declspec(dllexport) GDExtensionBool base_visual_init(GDExtensionInterfaceGetProcAddress p, GDExtensionClassLibraryPtr l, GDExtensionInitialization *r) {
	proc = p;
	lib = l;
	r->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
	r->initialize = liga;
	r->deinitialize = desliga;
	return 1;
}
