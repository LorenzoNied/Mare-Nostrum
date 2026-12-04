// =====================================================================
// gerar_mapa.mjs — cria o mapa do jogo (assets/mapa/) a partir dos dados
// reais. Cada passo mora em um arquivo de tools/gerador/.
// Rode de novo sempre que mudar [biomas] ou [rios] no balanco.cfg.
// Uso:  node tools/gerar_mapa.mjs
// =====================================================================
import { ALTURA, KM_CELULA, LARGURA, etapa } from "./gerador/grade.mjs";
import { lerRelevo } from "./gerador/relevo.mjs";
import { separarAgua } from "./gerador/agua.mjs";
import { calcularClima } from "./gerador/clima.mjs";
import { reduzirAltitude } from "./gerador/meia_grade.mjs";
import { criarBuscador } from "./gerador/caminho.mjs";
import { riosPequenos, riosPrincipais } from "./gerador/rios.mjs";
import { calcularBiomas } from "./gerador/biomas.mjs";
import { abrirPassagens } from "./gerador/passagens.mjs";
import { gravarMapa } from "./gerador/gravar.mjs";

etapa(`Mapa de ${LARGURA} x ${ALTURA} células (~${(KM_CELULA * 1000).toFixed(0)} m cada)`);
etapa("1/7 Relevo");
const alt = lerRelevo();
etapa("2/7 Mar, lagos e ilhas");
const marcas = separarAgua(alt);
etapa("3/7 Clima");
const clima = calcularClima();
etapa("4/7 Rios");
const altM = reduzirAltitude(alt), caminho = criarBuscador();
riosPrincipais(marcas, altM, caminho);
riosPequenos(marcas, altM, clima.chuvaEm);
etapa("5/7 Biomas");
const bioma = calcularBiomas(alt, marcas, clima.chuvaEm);
etapa("6/7 Passagens nas montanhas");
abrirPassagens(bioma, altM, caminho);
etapa("7/7 Gravando");
await gravarMapa(alt, marcas, bioma, clima);
