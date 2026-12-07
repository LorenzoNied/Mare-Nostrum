# Mare Nostrum

Jogo de estratégia e economia do Mediterrâneo ao Japão (Godot 4.7 + GDScript).

**Etapa atual: 3 — Cidade viva.** O mapa vai do Atlântico ao Himalaia e do sul do Saara ao meio da Escandinávia: **55.385 × 27.924 células** (~180 m cada), os "quadradinhos" que aparecem na tela. Os Alpes e outras montanhas têm vales e 51 passagens reais. O clima é o real (WorldClim), com 16 biomas (incluindo tundra, taiga, estepe, savana e selva). O norte da Rússia, a Ásia Central, o Tibete e o sul do Saara ficam **fora do mapa**: cobertos por nuvens grossas, como a borda do mapa do Crusader Kings 3. As quatro bordas do mapa também somem numa faixa ondulada de nuvens (~70 km), para o mapa não acabar num corte reto. Ali não se funda, não se expande e não passa rota, e o jogo nem carrega esses pedaços. Bem de longe, o mapa vira aos poucos um **mapa antigo de papel** (a "cartolina"): papel envelhecido, mar em tinta azul desbotada, costa e rios a tinta, as fronteiras e a cor dos reinos, o nome de cada reino em letras antigas, e o fora do mapa vira papel em branco com a borda queimada.

## Como instalar e rodar

O código está no git, mas o mapa (~1 GB) fica num pacote à parte, nas
[Releases do GitHub](https://github.com/LorenzoNied/Mare-Nostrum/releases).

1. **Godot 4.7.2**: baixe a versão "Standard" (não a .NET) em
   [godotengine.org](https://godotengine.org/download/archive/4.7.2-stable/) e
   descompacte numa pasta (não precisa instalar).
2. **O jogo**: baixe este repositório (`git clone https://github.com/LorenzoNied/Mare-Nostrum.git`
   ou, no GitHub, **Code → Download ZIP** e descompacte).
3. **O mapa**: na [Release mais nova](https://github.com/LorenzoNied/Mare-Nostrum/releases/latest),
   baixe o `mapa_mare_nostrum.zip` e descompacte **dentro da pasta do jogo** (a pasta que tem o
   `project.godot`). Ele já traz o caminho `assets/mapa/...`; no fim, deve existir
   `assets/mapa/blocos/` com ~1.600 arquivos. No PowerShell, de dentro da pasta do jogo:
   `Expand-Archive mapa_mare_nostrum.zip -DestinationPath .`
   O mapa tem que ser da mesma época do código: se o `assets/mapa/mapa_info.json` mudar num
   commit novo, baixe a Release nova junto.
4. Abra o Godot, clique em **Importar**, escolha o `project.godot` da pasta do jogo e depois
   **Importar e editar**. Na primeira vez ele demora um pouco preparando os arquivos.
5. Aperte **F5** para jogar.

**Gerar o mapa do zero** (só para quem for mudar o mapa; não precisa para jogar): instale o
[Node.js](https://nodejs.org) 22 ou mais novo e rode `node tools/baixar_relevo.mjs` (baixa ~17 GB de
relevo, ~40 min). Baixe o clima do WorldClim 2.1 de 10 minutos (`wc2.1_10m_bio.zip` e
`wc2.1_10m_elev.zip`, só as camadas bio_1, bio_10, bio_11, bio_12, bio_17 e elev) em
`tools/dados_brutos/worldclim/`. Depois rode `node --max-old-space-size=8192 tools/gerar_mapa.mjs`
(~15 min com o relevo pronto; precisa de ~8 GB de memória livre). Para testar o gerador depressa:
`RECORTE=mediterraneo node tools/gerar_mapa.mjs`. Para publicar um mapa novo, empacote
`assets/mapa/blocos/` e os `assets/mapa/*.bin.gz` (com o caminho `assets/mapa/`) num
`mapa_mare_nostrum.zip` e crie uma Release nova com ele.

**Controles** (no estilo do Crownage)
- Roda do mouse: zoom · Arrastar o mapa (ou WASD/setas): mover
- Início: escolha nome, capital e cor → passe o mouse no mapa: o **território que vai nascer ali** aparece em quadradinhos, na cor do reino. Ele tem tamanho fixo e se molda como um slime: perto de rio, mar ou montanha, escorre para os lados. Onde não dá para fundar, fica só o mouse.
- **Clique em terra livre perto da fronteira** (até 6 células): o reino conquista um **pedaço de ~45 células** ali, crescendo a partir da fronteira. Cada clique custa ouro. O reino cresce em leque (a base alarga conforme avança), sem tripas, e nunca fecha um anel com terra livre dentro: enche antes. Rio de 1 célula se atravessa; rio mais largo só de barco (no futuro).
- **O reino só cresce até onde suas cidades alcançam** (~240 células, uns 43 km, pelo terreno; floresta e colinas encurtam). Uma cidade nova fica com ~10 células rumo às cidades vizinhas e com tudo do lado de fora, até a fronteira. Para testes, a linha azul tracejada mostra o alcance, e a linha azul fina, a divisa entre cidades.
- **Cidades**: a capital começa com 500 habitantes e estoque próprio (100 batatas, madeira e pedra). A comida conta em pontos (batata 1, trigo 1, pão 9); 1 ponto alimenta 50 habitantes por dia. O povo cresce conforme os dias de comida guardada; sem comida, diminui.
- **Painel da cidade** (clique no nome dela; abre no canto de baixo à direita): faixa na cor do reino com a categoria em algarismo romano, o **alfinete** e o X. Arraste pela faixa; ao abrir de novo, volta para o canto. **Fixado**, não fecha ao abrir outro menu, e clicar em outra cidade abre um segundo painel. Medalhões de felicidade, atratividade, desenvolvimento e rotas comerciais (lealdade e importância aparecem apagadas, para o futuro); barras de comida, população e armazém, a água e o que a cidade produz por dia. Embaixo, o resumo (com **Trabalhadores X de Y**) e as abas. **Construir** e **Construções** mostram só ícones lado a lado, em 11 categorias (Matéria-prima, Fazendas, Alimentos, Indústria, Luxo, Entretenimento, Religião, Água e saúde, Administração, Monumentos, Armazéns), também só com o ícone (o nome aparece ao passar o mouse). Embaixo delas, a linha do **espaço urbano** (ocupado de total, com barra); passar o mouse explica como ganhar mais espaço e quantos habitantes faltam para a próxima categoria. Passar o mouse mostra a ficha perto do mouse: o que produz, o que consome, o custo, onde cabe e o que falta. Em Construir, clicar constrói (ícone apagado = falta algo). Em Construções, cada ícone tem o nível (selo com algarismo romano) e um ponto de estado (verde funcionando, amarelo em obra ou com equipe incompleta, vermelho parado, cinza desligado); clicar abre a ficha ao lado com evoluir, desligar e **destruir** (com confirmação; volta metade do custo, ou tudo se a obra não terminou). Ainda há **Armazém** e **Rotas**. O painel e as janelas têm a faixa do título cobrindo a borda de cima. Com o painel aberto, as mudanças de um mesmo quadro viram uma atualização só (`adiado.gd`), só a aba visível se refaz, e a grade de ícones só é remontada quando o que ela mostra mudou. O botão **Estatísticas de consumo** abre ao lado (na altura do botão) uma janela solta (com alfinete e arrastável, sem travar o resto): trabalho, comida, bens necessários e desejados (os que faltam, com quem produz cada um, e os atendidos), manutenção e o que a próxima categoria vai pedir. O visual vem de peças desenhadas pelo Codex (`assets/interface/`).
- **Trabalhadores**: cada edifício (em obra ou ativo) pede uma equipe, e cada pessoa trabalha num lugar só. Se a população cai abaixo do total de vagas, o povo é dividido entre os edifícios em proporção, em pessoas inteiras, e cada um rende (parte da equipe)²: com metade da equipe rende 25%. Vale para produção, obras, evoluções e efeitos das construções da cidade.
- **Comércio por carroça**: na aba Rotas (ou na plaquinha), **Exportar** traz carga de outra cidade do reino. Cada par de cidades forma uma **rota**, que pode ter vários **comboios** independentes (cada um com suas carroças, sua carga e suas entregas). A aba Rotas lista as rotas; clicar numa abre ao lado a **janela da rota**: resumo, minimapa com o caminho e cada comboio onde está agora (ao vivo), editar o caminho, quantas carroças tem cada comboio, **Encerrar** (o comboio dá meia-volta na hora e leva a carga de volta) e **Adicionar mais carroças** (um comboio novo na rota). Comboio que termina, é encerrado ou morre sai da rota sozinho; a rota sem comboios some da cidade. Você escolhe a cidade que manda, de 1 a 5 carroças (somam um espaço de carga de 100 cada), a carga e o número de entregas (ou sem fim). O minimapa mostra o caminho por terra, colorido pela comida a bordo, a previsão de dias e comida, as paradas para reabastecer e um X onde o comboio morreria. Dá para editar o caminho passando por uma cidade ou evitando outra. O comboio leva provisões da origem já contando a volta (até 3 pontos por carroça; cada carroça come 0,1 por dia), pega comida nas cidades do caminho (no máximo 25% da comida delas) e volta junto depois de cada entrega. Sem comida anda a 30% e morre em 3 dias com a carga. O caminho nunca passa por mar, lago ou rio médio/grande (nem numa célula); rio fino atravessa a vau (`rio_fino_passa=0` proíbe). Cada passagem marca o terreno: o trecho vira **estrada** (trilha, terra batida e calçada; níveis 1 a 4), mais rápida e com menos gasto de comida, e o caminho prefere as estradas. No Debug dá para ligar o tracejado do que falta andar a cada comboio. O que chega numa plaquinha vai para o povoado ao fundar e paga primeiro a comida, a madeira e a pedra da fundação; o painel da plaquinha mostra o que é preciso para fundar.
- **Armazém**: cada cidade guarda até 300 de cada item. Celeiro (comida, lavoura, pecuária), depósito (madeira, pedra, barro, minério, metal) e armazém de mercadorias (têxteis, oficinas, luxo) somam espaço para a sua família e evoluem até o nível V. Item cheio = a produção dele para, e o cartão avisa.
- **Produção** (estilo Anno): cada edifício **evolui** até o nível III (produz +50% por nível, lote 20% mais rápido, +50% de pessoas; cada nível mais caro: tábuas e tijolos, depois telhas, ferramentas e mármore; continua produzindo durante a obra). São 52 edifícios em 11 grupos, com linhas de produção romanas: vinho (uva + barril da tanoaria, ou ânfora), azeite e garum em ânforas, argila → tijolos, telhas, ânforas e cerâmica, lã → fio → pano → capa, linho → túnica, mel e cera → velas, minério + carvão → metais → ferramentas, joias, baixela, múrex → púrpura → tapeçaria, mármore → estátuas. Cada edifício cabe num lugar: 1 área de terreno (50 células), 1 vaga de água (beira de rio ou costa: pesca, salina, barreiro, areal), 1 **vaga de mina** nas terras da cidade que têm o minério (150 células de terra de minério por mina) ou só espaço urbano (oficinas, em lotes). Cada minério aparece em **zonas** mais ricas e mais pobres, mais onde ele costuma estar (ferro, cobre, chumbo e prata em montanhas e colinas; estanho e ouro também em margens de rio; carvão em colinas e florestas; gemas raras em montanha). Como montanha não se conquista, o minério dela **transborda para o sopé**: a terra em volta (até ~4,5 km) herda a riqueza da montanha ao lado, mais forte colada nela, e é ali que se abre a mina. As **jazidas reais** (Láurio, Carrara, Rio Tinto, Elba…; o jogador não vê onde ficam) são o centro mais rico da região. A mina rende pela riqueza média das terras de minério da cidade: de ×0,3 (pobre) a ×2 (rica), e muda quando a cidade ganha ou perde terra. O jogador não vê as zonas, só quanto a mina rende na ficha. Vinhedo, olival, amoreiral e salina pedem clima certo. Obras básicas custam madeira e pedra; médias, tábuas e tijolos; avançadas, telhas e ferramentas. Na virada do dia: entrega a produção, o povo come, consome os bens da sua categoria e **paga impostos** — e as oficinas começam lotes novos.
- **Bens do povo e impostos** (estilo Anno; listas em `producao.cfg` [necessidades] e [desejos], números em `balanco.cfg` [necessarios] e [impostos]): os **necessários** (túnica; a partir de Vila, cerâmica e vinho; depois azeite e capa; velas e móveis) fazem a população crescer de ×0,5 (nada) a ×1,5 (tudo). Os **desejados** (sal e mel; azeite, capa e botas; velas, móveis e garum; perfume, joias, vidro e baixela; seda, púrpura, tapeçaria e estátuas) não são obrigatórios, mas aumentam o imposto (até +100%) e a felicidade. Cada habitante paga 0,02 de ouro por dia; a **atratividade** (templos, monumentos, jardins) soma até +50%, e felicidade abaixo de 50% corta o imposto (até a metade). O ouro entra na virada do dia; a barra do topo mostra quanto entra por dia, e o resumo da cidade mostra Necessários, Desejados e Impostos, com a conta ao passar o mouse.
- **A cidade viva**: as estatísticas ficam nos medalhões do painel (passe o mouse para ver a conta). **Felicidade** (base + bens desejados + lazer + religião, menos fome; lazer e religião são pedidos por habitante) faz o crescimento ir de 0,5× a 1,5× e, baixa, corta o imposto. **Água** não se guarda: poço, fonte, cisterna e aqueduto abastecem pessoas e o crescimento ganha até +50% com todos abastecidos. **Desenvolvimento** (mercado, praça, escola, biblioteca, basílica, fórum + categoria da cidade) vai do nível I ao V e dá +5% de produção por nível. **Atratividade** (templos, monumentos, jardins, fontes) aumenta o imposto. São 22 construções romanas, que custam pedra, tijolos, telhas e mármore e evoluem até III (+50% de efeito por nível). Algumas pedem manutenção por dia (termas: madeira; templo e panteão: velas; taverna: vinho; anfiteatro: armas) e sem ela o efeito desliga. Circo, anfiteatro, panteão, arco do triunfo e fórum são únicos por cidade.
- **Fundar povoado** (barra do topo): ponha uma plaquinha dentro do reino, a pelo menos 50 células de outro povoado. Depois clique nela e escolha de qual cidade saem os 100 moradores, a comida, a madeira e o ouro.
- **Tempo**: II pausa; 1x, 2x e 4x aceleram. **Debug** (só rodando pelo Godot): dá ouro, recursos e moradores, liga o crescimento rápido e mostra o que o jogador não vê: divisas, o caminho que falta aos comboios, a **riqueza de um minério** pintada no mapa (amarelo = pobre, vermelho = rica) e as **regiões e estados** (como no Crusader Kings 3: 67 regiões com nomes de ~100 a.C., como Gália Bélgica e Pérsis, divididas em 457 estados; divisas que seguem rios e montanhas; de longe os nomes das regiões, de perto os dos estados).
- **Só terra firme tem dono**: mar, lagos e rios nunca. Por enquanto, rios são barreiras: atravessá-los virá em outra etapa.
- **Reiniciar** (barra do topo): apaga o reino e começa outra partida (pede confirmação).
- **Inabitável**: encostas e picos (bem acima do vale mais próximo) e deserto profundo. Vales, planaltos e passagens são livres.
- **Rios**: como os de verdade, nascem finos nas montanhas e engrossam a cada afluente, conforme a água que juntam; os mais importantes chegam a ser os mais largos. Além deles há **riachos** de 1 célula (`vazao_riacho` em [rios]): dão beira de rio (barreiro, argila) a mais lugares, sem cobrir tudo. De longe, todos viram uma linha fina, e os pequenos vão sumindo.

## Como ajustar

- **Números do jogo** (zoom, território, alcance das cidades, população, povoados, preços, cores): edite `config/balanco.cfg`, salve e aperte F5.
- **Produção** (itens, edifícios, receitas, onde cabe, jazidas, o que o povo consome): edite `config/producao.cfg`, salve e aperte F5.
- **Biomas, montanhas e rios** (seções `[biomas]` e `[rios]`): depois de mudar, rode `node tools/gerar_mapa.mjs` (~20 min) e então F5.
- **Regiões e estados** (seção `[regioes]` e as listas `tools/gerador/regioes_ocidente.mjs` e `regioes_oriente.mjs`, com nome e centro de cada estado): depois de mudar, rode `node tools/gerar_regioes.mjs` (~5 s; usa o mapa já gerado) e então F5.
- **Abrir outra passagem nas montanhas**: acrescente uma linha em `tools/gerador/passos_montanha.mjs` e rode o gerador.

## O que cada arquivo faz

Cada pasta cuida de um assunto, e cada arquivo de uma tarefa. As regras de organização estão no `CLAUDE.md`.

| Onde | Em palavras simples |
|---|---|
| `config/balanco.cfg` | **Os números de ajuste**, com comentários. |
| `config/producao.cfg` | **O catálogo da produção**: itens, edifícios, receitas, jazidas e necessidades. |
| `assets/icones/` · `assets/fontes/` | Ícones dos itens e recursos (gerados pelo Codex) · fontes Cinzel e EB Garamond (licença OFL). |
| `cenas/partida.tscn` | A tela do jogo: mapa, prévia, câmera, fases e painéis. |
| **`scripts/nucleo/`** | **Ferramentas usadas por todos** |
| `config.gd` · `formato.gd` | Lê o `balanco.cfg` (guarda cada número e cor já lidos) · escreve números no formato brasileiro (12.345). |
| `tempo.gd` | O relógio: dias, pausa e velocidade. |
| **`scripts/mundo/`** | **O mapa** |
| `dados_mapa.gd` | A "memória": responde o que existe em cada célula. |
| `blocos_mapa.gd` | Lê do disco só os pedaços necessários, sem travar (os que ficam inteiros fora do mapa nem existem no disco). |
| `biomas.gd` · `clima.gd` | A lista de biomas · temperatura e chuva de cada lugar. |
| `mapa.gd` · `camera_mapa.gd` | Mostra o mapa no detalhe certo para o zoom (só o que está na tela e uma margem em volta, já pronta para quando arrastar) · zoom e arrastar (a tela nunca sai de cima do mapa: o mais longe enche a tela com o mapa; o centro não entra nas nuvens). |
| `nuvens.gd` | As nuvens que cobrem as regiões fora do mapa (no mapa antigo, papel com a borda queimada). |
| `regioes_mapa.gd` | As regiões e os estados (de quem é cada pedaço de terra e onde vai cada nome). |
| **`scripts/territorio/`** | **As regras de território** |
| `territorio.gd` | A porta de entrada: reinos, preços, fundar, conquistar e repartir as terras entre as cidades. |
| `reino.gd` · `donos.gd` | A ficha de um reino · de qual reino e cidade é cada célula. |
| `fundacao.gd` · `crescimento.gd` | Calcula o território inicial · faz um clique conquistar terra. |
| `alcance.gd` · `zonas.gd` | Até onde uma cidade alcança · de qual cidade é cada terra. |
| `espalhamento.gd` · `janela.gd` · `fila_prioridade.gd` | O "espalhar pelo caminho mais fácil", a cópia de um pedaço do mapa e a fila que deixam essas contas rápidas. |
| **`scripts/cidades/`** | **As regras das cidades** |
| `cidades.gd` | A porta de entrada: capital, povoados, plaquinhas e o passar dos dias. |
| `cidade.gd` · `populacao.gd` · `plaquinha.gd` | A ficha de uma cidade e sua categoria · a conta de um dia · um povoado planejado. |
| `necessidades.gd` · `impostos.gd` · `trabalho.gd` | Os bens necessários e desejados que cada categoria pede e quanto foi atendido · o imposto do dia de cada cidade · quem trabalha onde (divisão do povo entre as equipes). |
| `estatisticas.gd` · `civicos.gd` | Felicidade, água, desenvolvimento e atratividade de uma cidade · a manutenção das construções da cidade. |
| `terras.gd` · `rios_finos.gd` | Quantas células de cada bioma (e à beira de rio e mar) cada cidade tem · rio fino no meio do reino sem borda nas margens. |
| **`scripts/producao/`** | **A produção das cidades** |
| `catalogo.gd` · `itens.gd` · `receitas.gd` | Lê o `producao.cfg` · nomes, pontos de comida e ordem de comer · textos das receitas. |
| `inventario.gd` · `edificio.gd` | O estoque de uma cidade · um edifício (obra, ativo, desligado). |
| `producao.gd` · `obras.gd` | O relógio da produção e a virada do dia · construir, ligar, desligar, destruir e trocar a receita. |
| `armazem.gd` | Quanto cabe de cada item na cidade (base + celeiros, depósitos e armazéns). |
| `lugares.gd` · `riqueza.gd` · `jazidas.gd` | Onde cada edifício cabe (terreno, água, terras de minério, clima) · as zonas de riqueza de cada minério, as vagas de mina e o rendimento · as jazidas reais no mapa. |
| `evolucao.gd` | Evoluir um edifício de nível (custo, dias e o que falta). |
| **`scripts/rotas/`** | **O comércio por carroça** |
| `rotas.gd` · `rota.gd` | A porta de entrada: as rotas e as estradas, o andar a cada tique · uma rota (caminho, passar/evitar e seus comboios). |
| `comboio.gd` · `viagem.gd` | Um comboio (carga, provisões, ida e volta, entregas, fome) · as contas de dias e comida, as paradas e a previsão. |
| `malha.gd` · `caminhos.gd` · `estradas.gd` | A grade grossa por onde as carroças andam e o custo do terreno · o caminho (A*) com paradas e cidades a evitar · as marcas que viram estrada. |
| **`scripts/partida/`** | **As fases do jogo** |
| `partida.gd` | O "maestro": início → escolher onde nascer → jogar, e liga os painéis às regras. |
| `fase_nascer.gd` · `fase_jogando.gd` · `fase_povoado.gd` | Controles de cada fase (pôr plaquinha é uma fase curta). |
| `previa_slime.gd` | A prévia que se molda embaixo do mouse. |
| **`scripts/interface/`** | **Painéis**: tela de início, barra do topo, informações da célula, ícones das cidades, o painel da cidade (`painel_cidade.gd` com `topo_cidade.gd`, `medalhao.gd`, `resumo_cidade.gd`, `consumo_cidade.gd` e as abas `aba_construir.gd`, `aba_construcoes.gd`, `aba_armazem.gd`, `aba_rotas.gd`; `aba_por_categoria.gd` faz a fileira de categorias e a grade de ícones `botao_edificio.gd`; `ficha_edificio.gd` e `ficha_construcao.gd` são as fichas; `paineis_cidade.gd` cuida dos painéis fixados; `janela_solta.gd` é a janela arrastável com alfinete e `arrasto.gd` o arrastar; `janela_flutuante.gd` e `confirmacao.gd` perguntam antes de destruir; `janela_exportar.gd`, `caminho_exportar.gd` e `minimapa_rota.gd` montam a rota de carroças; `janela_rota.gd` mostra uma rota e seus comboios; `rotas_no_mapa.gd` desenha estradas e comboios, no estilo de `tracado_estrada.gd`; `ficha_ao_lado.gd` é a ficha ao passar o mouse; `linha_espaco.gd` é a linha do espaço urbano; `adiado.gd` junta vários pedidos de atualização num só por quadro; `riqueza_no_mapa.gd` pinta a riqueza no Debug; `regioes_no_mapa.gd` desenha as regiões e estados no Debug; `nomes_reinos.gd` escreve o nome dos reinos no mapa antigo), os painéis da fundação e de debug, a linha do alcance e o visual: `kit.gd` (peças desenhadas de `assets/interface/`), `estilo.gd`, `pecas.gd`, `icones.gd`. |
| `shaders/` | `mapa` pinta cada célula na placa de vídeo (o território fica em `territorio.gdshaderinc` e o mapa antigo de papel em `cartolina.gdshaderinc`); `slime` pinta a prévia; `limite` faz a linha tracejada do alcance; `nuvens` pinta as nuvens de fora do mapa; `regioes` desenha as divisas das regiões e dos estados. |
| `assets/mapa/` | Mapa pronto, criado pelo gerador. Fora do git. |
| `assets/texturas/` | Texturas dos biomas, **geradas pelo Codex**. |
| `assets/icones/` · `assets/interface/` | Ícones de itens e construções · peças da interface (moldura, faixa, botões, nichos...), **geradas pelo Codex**. `assets/conceitos/` guarda os conceitos de tela (não entram no jogo nem no git). |
| `tools/gerar_mapa.mjs` | O gerador do mapa. O mundo não cabe inteiro na memória: o relevo fica num arquivo em disco (`relevo.mjs`) e o mapa é montado em faixas de 2048 linhas (`faixas.mjs`). Mar e terra do mapa inteiro ficam em bits (`bits.mjs`, `agua.mjs`); rios e passagens são calculados numa grade reduzida (`grade_reduzida.mjs`, `derivados.mjs`, `escoamento.mjs`, `rios.mjs`, `caminho.mjs`, `passagens.mjs`) e guardados como traços (`tracos.mjs`) que cada faixa pinta. Depois vêm o clima do WorldClim (`clima.mjs`, `tiff.mjs`), os biomas (`biomas.mjs`), as regiões fora do mapa (`fora_do_mapa.mjs`, com a máscara das nuvens em `nuvens.mjs`) a gravação em níveis de zoom (`gravar.mjs`, que monta tudo em `blocos_novos/` e só troca pelo mapa antigo no fim, para o jogo continuar abrindo durante a geração) e, por último, as regiões e estados (`regioes.mjs`, também sozinho em `tools/gerar_regioes.mjs`: cada estado cresce do seu centro pelo terreno, ao mesmo tempo que os vizinhos, e rio grande, montanha e mar custam caro; o ruído de `ruido.mjs` deixa as divisas tortas). |
| `tools/baixar_relevo.mjs` · `tools/preparar_texturas.gd` | Baixa o relevo real · junta as texturas do Codex em uma folha. |
| `testes/` | `sessao_longa.gd`: um robô joga sozinho em 4x por 150 dias e falha se algum quadro travar. `teste_expansao.gd`: um corredor estreito de terra livre não pode travar a expansão. `teste_impostos.gd`: base, desejados, corte da felicidade e o ouro na virada. `teste_mapa.gd`: o recorte do mapa, as regiões fora do mapa (VAZIO, sem bloco no disco), as nuvens e quando aparece o mapa antigo. `teste_regioes.gd`: quantas regiões e estados, Roma no Lácio, Atenas na Hélade, o mar sem dono, cada estado dono do próprio centro e a caixa do Debug. Testes do território, das cidades, da produção, das cadeias (catálogo, vinho, lugares, evolução, bens necessários e desejados), da cidade viva (água, lazer, desenvolvimento, manutenção, únicos), do armazém (capacidade, produção parada, destruir), dos trabalhadores (divisão e ritmo), da riqueza dos minérios (zonas, jazida real, minério no sopé das montanhas, vagas e rendimento da mina), das rotas (caminho, previsão, entregas, estrada, fome, volta da plaquinha, vários comboios numa rota), das passagens e do desempenho, e as fotos automáticas (`-- regioes` fotografa só as regiões; `-- cartolina`, só o mapa antigo). O comando está no topo de cada arquivo. |

## De onde vêm os dados

- Relevo e mar: AWS Terrain Tiles (formato terrarium, zoom 10; dados SRTM, ETOPO e outros), uso livre.
- Rios, lagos e ilhas pequenas: Natural Earth 1:10m + suplemento europeu (domínio público).
- Clima: WorldClim 2.1 (Fick & Hijmans, 2017; médias de 1970 a 2000, grade de 10 minutos), uso livre para pesquisa e fins não comerciais.

## Etapas

1. ✅ Mapa · 2. ✅ Território · 3. Cidade viva (em teste) · 4. Menu da cidade · 5. Construções · 6. Rotas · 7. Bots · 8. Economia completa · 9. Polimento e .exe

Para a Etapa 9: incluir `*.cfg, *.gz, *.json` no filtro de exportação ("arquivos não-recurso").
