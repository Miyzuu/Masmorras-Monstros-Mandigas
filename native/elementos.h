// Sistema elemental: regras, fusões, efeitos nos corpos e no chão. Não conhece o Godot; a ligação está em base_visual.cpp.
// Um corpo ou uma célula guarda um estado por vez. O elemento que chega se funde com o que já estava lá.
#pragma once
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <random>
#include <vector>

namespace elementos {

enum Id { NADA, FOGO, AGUA, RAIO, VENENO, VENTO, TERRA, // básicos
	NEVOA, LAVA, LABAREDA, EXPLOSAO, FUMACA, GELO, TEMPESTADE, LAMA, PECONHA, TROVAO, VIDRO, PARALISIA, MIASMA, PRAGA, POEIRA, TOTAL };

struct Regra {
	float golpe; // dano na hora
	float por_s; // dano por segundo
	float dura; // s que o estado fica no corpo
	float lento; // parte da velocidade perdida, de 0 a 1
	float trava; // s sem agir
	float cega; // s sem enxergar o adversário
	float empurra; // m
	float chao; // s que fica no chão; 0 = não fica
};

static const Regra REGRAS[TOTAL] = {
	{0, 0, 0, 0, 0, 0, 0, 0},
	{4, 4, 4, 0, 0, 0, 0, 1.2f}, // fogo: no chão, dura enquanto houver o que queimar
	{0, 0, 6, .25f, 0, 0, 0, 8}, // água
	{10, 0, 3, 0, .3f, 0, 0, 0}, // raio: fica 3 s para dar tempo de fundir com a magia seguinte
	{0, 2.5f, 10, 0, 0, 0, 0, 5}, // veneno
	{3, 0, 3, 0, 0, 0, 1.2f, 0}, // vento
	{6, 0, 2, .4f, 0, 0, 0, 5}, // terra: solta no chão, só espera outro elemento
	{0, 0, 4, 0, 0, 4, 0, 6}, // névoa: fogo + água
	{8, 8, 5, .3f, 0, 0, 0, 7}, // lava: fogo + terra
	{8, 6, 4, 0, 0, 0, .6f, 2}, // labareda: fogo + vento
	{22, 0, .5f, 0, .4f, 0, .8f, 0}, // explosão: fogo + raio
	{0, 5, 6, 0, 0, 1.5f, 0, 5}, // fumaça tóxica: fogo + veneno
	{4, 0, 5, .6f, 2, 0, 0, 7}, // gelo: água + vento
	{20, 0, 1, 0, .8f, 0, 0, .8f}, // tempestade: água + raio
	{2, 0, 6, .65f, 0, 0, 0, 10}, // lama: água + terra
	{0, 5, 8, .15f, 0, 0, 0, 7}, // peçonha: água + veneno
	{14, 0, .6f, 0, .5f, 0, 1.6f, 0}, // trovão: raio + vento
	{16, 3, 5, .2f, 0, 0, 0, 0}, // vidro: raio + terra (o raio funde a areia)
	{4, 2, 4, 0, 1.5f, 0, 0, 0}, // paralisia: raio + veneno
	{0, 3, 8, 0, 0, 0, 0, 7}, // miasma: veneno + vento
	{0, 4, 10, .2f, 0, 0, 0, 7}, // praga: veneno + terra
	{2, 0, 4, .2f, 0, 4, .4f, 5}, // poeira: vento + terra
};

static inline bool queima(int id) { return id == FOGO || id == LABAREDA || id == LAVA; }
static inline bool no_ar(int id) { return id == NEVOA || id == FUMACA || id == MIASMA || id == POEIRA; }

// Resultado de `chega` sobre `tem`.
static int funde(int tem, int chega) {
	static const int8_t T[7][7] = {
		{0, 0, 0, 0, 0, 0, 0},
		{0, FOGO, NEVOA, EXPLOSAO, FUMACA, LABAREDA, LAVA},
		{0, NEVOA, AGUA, TEMPESTADE, PECONHA, GELO, LAMA},
		{0, EXPLOSAO, TEMPESTADE, RAIO, PARALISIA, TROVAO, VIDRO},
		{0, FUMACA, PECONHA, PARALISIA, VENENO, MIASMA, PRAGA},
		{0, LABAREDA, GELO, TROVAO, MIASMA, VENTO, POEIRA},
		{0, LAVA, LAMA, VIDRO, PRAGA, POEIRA, TERRA},
	};
	if (chega <= NADA || chega >= TOTAL) return tem;
	if (tem <= NADA || tem >= TOTAL || chega > TERRA) return chega;
	if (tem <= TERRA) return T[tem][chega];
	// sobre uma fusão
	if (chega == AGUA && queima(tem)) return NEVOA;
	if (chega == VENTO && no_ar(tem)) return VENTO; // dispersa
	if (chega == FOGO && tem == GELO) return AGUA; // derrete
	if (chega == RAIO && (tem == LAMA || tem == GELO)) return TEMPESTADE; // também conduzem
	for (int a = FOGO; a <= TERRA; a++)
		if (T[a][chega] == tem) return tem; // já faz parte dela: só renova
	return chega;
}

struct Celula {
	int id = NADA;
	float resta = 0;
	float mato = 0, cheio = 0; // o que há para queimar, e quanto havia
	int folego = 0; // quantas células o fogo ainda pode avançar a partir daqui
	bool poca = false;
};
struct Corpo {
	int id = NADA;
	float resta = 0, trava = 0, cega = 0;
	float dano = 0; // acumulado, entregue em inteiros
	float empurra = 0;
	float contato = 0; // s até o chão agir de novo
	float entrega = 0; // s até entregar o dano contínuo: de 1 em 1, armadura e grau arredondariam errado
	float solto = 0, atento = 0; // s em que não pode ser travado nem cegado de novo
	bool curta = false; // a última trava foi de um elemento só: a fusão ainda pode dar a dela
};

static const int CORPOS = 8;
static const float PASSO = 0.1f; // s
static const int FOLEGO = 4;
static const float QUEIMA = 0.22f; // mato gasto por segundo
static const float REBROTA = 1 / 90.f; // por segundo
static const float FOLGA = 3; // s livre depois de travado ou cegado: golpes seguidos não prendem ninguém para sempre
static const float ENTREGA = 1; // s
static const float NO_CHAO = 0.4f; // parte do golpe quando vem de pisar

static int larg = 0, alt = 0;
static std::vector<Celula> grade;
static Corpo corpos[CORPOS];
static float sobra = 0;
static std::mt19937 dado;

// pelos bits: com /fp:fast o compilador pode supor que NAN não existe
static bool finito(float f) { uint32_t b; std::memcpy(&b, &f, 4); return (b & 0x7F800000u) != 0x7F800000u; }
static float acaso01() { return dado() / 4294967296.f; }
static bool dentro(int x, int y) { return x >= 0 && y >= 0 && x < larg && y < alt; }

// mato: de 0 a 1 por célula; negativo marca a poça
static int inicia(int l, int a, const float *mato, int64_t n) {
	if (l <= 0 || a <= 0 || l > 512 || a > 512 || n != int64_t(l) * a) return 0;
	larg = l; alt = a;
	grade.assign(size_t(n), Celula());
	for (int64_t i = 0; i < n; i++) {
		grade[i].poca = mato[i] < 0;
		grade[i].mato = grade[i].cheio = std::min(1.f, std::max(0.f, mato[i]));
	}
	for (auto &c : corpos) c = Corpo();
	sobra = 0;
	dado.seed(1938);
	return int(n);
}

static void poe(Celula &c, int id, int folego) {
	if (REGRAS[id].chao <= 0) {
		if (id == VENTO || id == EXPLOSAO || id == TROVAO) { c.id = NADA; c.resta = 0; } // varre o que havia
		return;
	}
	c.id = id;
	c.resta = REGRAS[id].chao;
	c.folego = queima(id) ? std::max(folego, id == LABAREDA ? FOLEGO + 2 : 0) : 0;
}

// A água leva o raio para todas as células molhadas ligadas a esta.
static void conduz(int x, int y) {
	auto molhada = [](const Celula &c) { return c.poca ? c.id != TEMPESTADE : (c.id == AGUA || c.id == LAMA || c.id == GELO); };
	std::vector<int> fila;
	auto visita = [&](int i, int j) {
		if (!dentro(i, j)) return;
		Celula &c = grade[size_t(j) * larg + i];
		if (!molhada(c)) return;
		c.id = TEMPESTADE;
		c.resta = REGRAS[TEMPESTADE].chao;
		fila.push_back(j * larg + i);
	};
	if (!dentro(x, y)) return;
	fila.push_back(y * larg + x); // a atingida conduz mesmo que já fosse tempestade
	for (size_t k = 0; k < fila.size(); k++) {
		int i = fila[k] % larg, j = fila[k] / larg;
		visita(i + 1, j); visita(i - 1, j); visita(i, j + 1); visita(i, j - 1);
	}
}

// Joga um elemento no chão; devolve o que ficou no centro.
static int lanca(int id, float x, float y, float raio) {
	if (id <= NADA || id >= TOTAL || grade.empty() || !finito(x) || !finito(y)) return NADA;
	raio = std::min(std::max(raio, 0.f), 8.f);
	int centro = NADA, cx = int(std::floor(x)), cy = int(std::floor(y));
	std::vector<int> choque;
	for (int j = int(std::floor(y - raio)); j <= int(std::floor(y + raio)); j++)
		for (int i = int(std::floor(x - raio)); i <= int(std::floor(x + raio)); i++) {
			bool meio = i == cx && j == cy;
			float dx = i + .5f - x, dy = j + .5f - y;
			if (!dentro(i, j) || (!meio && dx * dx + dy * dy > raio * raio)) continue;
			Celula &c = grade[size_t(j) * larg + i];
			// debaixo de névoa ou veneno a poça continua sendo água
			int novo = c.poca && id == RAIO ? int(TEMPESTADE) : funde(c.id == NADA && c.poca ? int(AGUA) : c.id, id);
			if (meio) centro = novo;
			if (novo == TEMPESTADE) choque.push_back(j * larg + i);
			else if (c.poca && (queima(novo) || novo == AGUA)) { c.id = NADA; c.resta = 0; } // a poça apaga o fogo
			else poe(c, novo, FOLEGO);
		}
	for (int k : choque) {
		conduz(k % larg, k / larg);
		poe(grade[k], TEMPESTADE, 0);
	}
	return centro;
}

static int atinge(int corpo, int id, float forca) {
	if (corpo < 0 || corpo >= CORPOS || id <= NADA || id >= TOTAL) return NADA;
	Corpo &c = corpos[corpo];
	int novo = funde(c.id, id);
	const Regra &r = REGRAS[novo];
	bool renova = novo == c.id && novo > TERRA;
	c.id = novo;
	c.resta = r.dura;
	if (renova) return novo; // o golpe da fusão é só quando ela nasce
	c.entrega = 0;
	c.dano += r.golpe * std::min(std::max(forca, 0.f), 4.f);
	if (r.trava > 0 && ((c.trava <= 0 && c.solto <= 0) || (novo > TERRA && c.curta))) {
		c.trava = std::max(c.trava, r.trava);
		c.curta = novo <= TERRA;
	}
	if (c.cega <= 0 && c.atento <= 0) c.cega = r.cega;
	c.empurra += r.empurra;
	return novo;
}

static void limpa(int corpo) { if (corpo >= 0 && corpo < CORPOS) corpos[corpo] = Corpo(); }

static void passo_do_chao(float dt) {
	static const int DX[4] = {1, -1, 0, 0}, DY[4] = {0, 0, 1, -1};
	static const float VENTO_X[4] = {1.8f, .5f, 1, 1}; // o vento sopra em +X
	std::vector<std::pair<int, int>> novas; // célula, fôlego
	for (int k = 0; k < int(grade.size()); k++) {
		Celula &c = grade[k];
		if (!queima(c.id)) c.mato = std::min(c.cheio, c.mato + REBROTA * dt * c.cheio);
		if (c.id == NADA) continue;
		c.resta -= dt;
		if (queima(c.id)) {
			if (c.mato > 0) {
				c.mato = std::max(0.f, c.mato - QUEIMA * dt);
				if (c.id != LAVA && c.mato > 0) c.resta = std::max(c.resta, .3f);
			}
			if (c.folego > 0)
				for (int d = 0; d < 4; d++) {
					int i = k % larg + DX[d], j = k / larg + DY[d];
					if (!dentro(i, j)) continue;
					const Celula &v = grade[size_t(j) * larg + i];
					if (v.id != NADA || v.poca || v.mato < .15f) continue;
					if (acaso01() < (c.id == LABAREDA ? .9f : .35f) * v.mato * VENTO_X[d] * dt) novas.push_back({j * larg + i, c.folego - 1});
				}
		}
		if (c.resta <= 0) {
			if (c.id == GELO && !c.poca) { c.id = AGUA; c.resta = REGRAS[AGUA].chao * .5f; } // derrete
			else c.id = NADA;
		}
	}
	for (auto &n : novas)
		if (grade[n.first].id == NADA) poe(grade[n.first], FOGO, n.second);
}

// posicoes: x e y de cada corpo, em células; NAN tira o corpo da conta
static void passo(float dt, const float *posicoes, int64_t n) {
	dt = std::min(std::max(dt, 0.f), .5f);
	sobra += dt;
	while (sobra >= PASSO) {
		sobra -= PASSO;
		passo_do_chao(PASSO);
	}
	for (int k = 0; k < CORPOS && k * 2 + 1 < n; k++) {
		Corpo &c = corpos[k];
		float x = posicoes[k * 2], y = posicoes[k * 2 + 1];
		if (!finito(x) || !finito(y)) { c = Corpo(); continue; }
		auto gasta = [dt](float &efeito, float &folga) {
			folga = std::max(0.f, folga - dt);
			if (efeito > 0 && (efeito -= dt) <= 0) { efeito = 0; folga = FOLGA; }
		};
		gasta(c.trava, c.solto);
		gasta(c.cega, c.atento);
		c.entrega = std::max(0.f, c.entrega - dt);
		c.contato = std::max(0.f, c.contato - dt);
		if (c.id != NADA) {
			c.dano += REGRAS[c.id].por_s * std::min(dt, c.resta);
			c.resta -= dt;
			if (c.resta <= 0) { c.id = NADA; c.resta = 0; c.entrega = 0; }
		}
		int i = int(std::floor(x)), j = int(std::floor(y));
		if (c.contato > 0 || !dentro(i, j)) continue;
		const Celula &g = grade[size_t(j) * larg + i];
		int chao = g.id == NADA && g.poca ? int(AGUA) : g.id;
		if (chao == NADA || chao == TERRA) continue;
		c.contato = .5f;
		if (chao == c.id) { c.resta = REGRAS[chao].dura; continue; } // continua pisando: só renova
		if (funde(c.id, chao) == c.id) continue; // o chão já faz parte da fusão: ela acaba no tempo dela
		atinge(k, chao, NO_CHAO);
	}
}

} // namespace elementos
