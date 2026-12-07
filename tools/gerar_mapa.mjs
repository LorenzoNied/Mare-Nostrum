// =====================================================================
// gerar_mapa.mjs — cria o mapa do jogo (assets/mapa/) a partir dos dados
// reais. Cada passo mora em um arquivo de tools/gerador/.
// Rode de novo sempre que mudar [biomas] ou [rios] no balanco.cfg.
// Uso:  node tools/gerar_mapa.mjs                       (o mapa do jogo; ~20 min)
//       RECORTE=mundo node tools/gerar_mapa.mjs         (de Cabo Verde ao Japão; ~1 hora)
//       RECORTE=mediterraneo node tools/gerar_mapa.mjs  (só o Mediterrâneo)
// O mapa do mundo precisa de ~12 GB de memória livre e ~20 GB de disco.
// =====================================================================
import { ALTURA, KM_CELULA, LARGURA, NOME_RECORTE, etapa } from "./gerador/grade.mjs";
import { garantirRelevo } from "./gerador/relevo.mjs";
import { lerDerivados } from "./gerador/derivados.mjs";
import { lerLagos, separarMar } from "./gerador/agua.mjs";
import { calcularClima } from "./gerador/clima.mjs";
import { FATOR, reduzirTipo } from "./gerador/grade_reduzida.mjs";
import { criarBuscador } from "./gerador/caminho.mjs";
import { riosPequenos, riosPrincipais } from "./gerador/rios.mjs";
import { acharPassagens } from "./gerador/passagens.mjs";
import { criarBiomas } from "./gerador/biomas.mjs";
import { Tracos } from "./gerador/tracos.mjs";
import { Gravador } from "./gerador/gravar.mjs";
import { gerarFaixas } from "./gerador/faixas.mjs";
import { gravarNuvens } from "./gerador/nuvens.mjs";
import { gerarRegioes } from "./gerador/regioes.mjs";

etapa(`Mapa "${NOME_RECORTE}": ${LARGURA} x ${ALTURA} células (~${(KM_CELULA * 1000).toFixed(0)} m cada); rios na grade ${FATOR}x menor`);
etapa("1/6 Relevo");
garantirRelevo();
etapa("2/6 Mar, lagos e ilhas");
const derivados = lerDerivados(), { altR, vale } = derivados;
const mar = separarMar(derivados.agua), lagos = lerLagos();
derivados.agua = null;   // já virou o mar: solta ~750 MB no mapa do mundo
etapa("3/6 Clima");
const clima = calcularClima();
etapa("4/6 Rios e passagens nas montanhas");
const { rios, passagens } = calcularTracos();
etapa("5/6 Biomas e blocos, faixa por faixa");
const biomas = criarBiomas(clima, vale), gravador = new Gravador();
await gerarFaixas({ mar, lagos, rios, passagens, biomas, gravador });
biomas.resumo();
etapa("6/6 Níveis de zoom e clima");
await gravador.terminar(clima, gravarNuvens());
gerarRegioes();

// Rios e passagens na grade reduzida; o que só serve aqui é solto no fim.
function calcularTracos() {
  const tipo = reduzirTipo(mar, lagos), caminho = criarBuscador(), rios = new Tracos();
  riosPrincipais(rios, tipo, altR, caminho, clima.chuvaEm);
  riosPequenos(rios, tipo, altR, clima.chuvaEm);
  return { rios, passagens: acharPassagens(altR, caminho) };
}
