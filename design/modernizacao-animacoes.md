# Modernização das animações esportivas

## Objetivo

Melhorar apoio, transferência de peso, continuidade e contato nos seis esportes, mantendo o atleta chibi do Recanto Sports e a resposta dos controles arcade. O tênis é o piloto. A referência inicial é a main em `c5bf1f52` e a [auditoria de animações do tênis](tenis-revisao-animacoes.md).

## Arquitetura aprovada

- O esporte controla posição, velocidade, regras e física. A animação recebe esses estados pelo mesmo caminho para jogadores e bots e adapta a pose ao movimento efetivo.
- O controlador compartilhado de apoio parte das passadas do basquete, que o vôlei já reutiliza. Mantém fase e apoio por pé e trata caminhada com duplo apoio, corrida, deslocamento lateral, recuo, arrancada, freada, pivô e aterrissagem. Cada esporte ajusta postura, cadência e amplitude.
- A pose de base e os gestos esportivos são compostos com controle de cabeça, tronco, braços e pernas. As poses de ação descrevem preparação, carga, contato, acompanhamento e recuperação. Cinemática inversa corrige apoios e alvos alcançáveis depois da composição. Os auxiliares de deformação são atualizados ao final.
- Cada impacto tem um evento da partida com atleta, ação, instante, ponto e direção. Pose, objeto, som, efeitos e replay usam a mesma referência. Em LAN, o host resolve o evento e o convidado o apresenta na linha do tempo dos estados recebidos. Qualquer mudança de alcance ou janela de ação que afete a jogabilidade exige decisão específica.
- Usar o rig carregado hoje como base. O GLB de origem tem 20 juntas com pesos. A cena processada deve ser inventariada no Godot. Ajustar neutros e avaliar a deformação da malha e das roupas antes de considerar novos ossos. Uma eventual extensão precisa oferecer um grau de liberdade comprovadamente necessário e preservar os clipes atuais.

## Etapas e validação

| Etapa | Entrega |
|---|---|
| 0. Referência | Inventário do rig carregado, capturas reproduzíveis e referências de apoio, tempo de contato e tempo de quadro. Usar as cenas existentes e registrar qual versão e configuração produziram as evidências. |
| 1. Tênis A03 e A02 | Aprovar a pegada estática em quatro vistas e a postura de espera. Depois validar um ciclo de caminhada com duplo apoio, bacia sobre a perna de sustentação e saída de calcanhar antes da ponta. Avançar então para corrida, lateral, recuo, arrancada, freada e reversão. |
| 2. Tênis A01, A04 e A05 | Sincronizar bola e cordas no mesmo quadro de impacto. Validar alcance próximo e limite, bolas baixas, médias e altas, de frente e de lado a 0,25×. Aprovar poses-chave de corpo inteiro e a cadeia completa do saque. Cobrir golpes em movimento, variantes de face da raquete, smash, defesa e especial. |
| 3. Basquete e vôlei | Migrar a composição por esporte. Validar dribles, arremessos, passes, defesa, rebotes, enterradas e contatos, inclusive em primeira pessoa no basquete. No vôlei, validar manchete, levantamento, saque, ataque, bloqueio, mergulho e aterrissagem, com a bola real em partida e replay. |
| 4. Futebol | Validar condução, passes, chutes, fintas, desarmes e deslocamentos usando o pé de apoio. Rever defesas do goleiro por altura e alcance e as transições de comemoração. |
| 5. Sinuca e golfe | Na sinuca, validar caminhada ao redor da mesa, mão de ponte, pegada, preparação, tacada, acompanhamento e giz. No golfe, validar postura, backswing, transferência de peso, downswing, impacto, acompanhamento, putt e recuperação em terrenos de inclinações diferentes. |

## Critérios de qualidade

- Executar gdUnit4 para regressões de apoio, continuidade, evento de impacto único, regras, controles e LAN onde aplicável. Comparar a mesma cena antes e depois para custo de CPU e tempo de quadro.
- Validar no Godot os ciclos completos a 1× e 0,25×, com câmera de partida e vistas frontal, lateral e traseira. Inspecionar pele, roupas, contato com piso e equipamentos com câmera fixa, luz difusa e rasante e diferentes proporções do avatar.
- No tênis, aplicar todos os critérios da auditoria. A pegada requer cabo entre palma e falanges, polegar em oposição e superfície sem colapso ou interpenetração. A caminhada requer apoio contínuo e duplo apoio legível. No impacto, a bola toca as cordas no quadro em que muda de direção. O saque deve ser legível em silhueta.
- Registrar por etapa arquivos alterados, problemas resolvidos, testes realmente executados, evidências visuais, limitações e próximos passos. Seguir o protocolo de aprovação de `CLAUDE.md` antes de editar cada conjunto de arquivos.

## Validação da versão integrada

Base: `52d6f4df` (`main`). Integração das seis modalidades: `aab1764b`.

- Godot 4.7.2 e gdUnit4 em modo headless. 448 casos em 53 suítes, sem falhas, em 48,377 s. O modo headless não reproduz entrada da interface.
- Basquete, enterrada preparada em treino, câmera em terceira pessoa. Soltura, cesta e pouso confirmados. Em 18 amostras do apoio, deslizamento horizontal de 0,55 mm e desvio vertical de 1,07 mm. Capturas conferidas na soltura e no pouso.
- Tênis, smash preparado dos dois lados da quadra. Os dez impactos ficaram dentro da área útil das cordas segundo o verificador. A maior distância normal entre o plano das cordas e o centro da bola foi de 121,3 mm para raio de 120 mm. Captura lateral de impacto conferida.
- As capturas validam poses em instantes específicos. Ainda faltam a inspeção das sequências em movimento e a comparação do tempo de quadro em partida com a base.

### Segunda rodada de capturas na integração

- Futebol: gol e comemoração de joelhos, com capturas de entrada, apoio e recuperação. O quadril passou de 0,554 m para 0,135 m e voltou a 0,584 m.
- Sinuca: 237 verificações, sem falhas. A mão de ponte variou 7,8 mm durante a tacada. A captura mostra a volta à postura de espera com o taco recolhido.
- Golfe: putt no green do Mirante. A cabeça e a haste ficaram acima do terreno nas amostras, com folgas mínimas de 31 e 88 mm. Captura conferida durante a recuperação.
- Vôlei: a retomada do rastreamento da bola depois do levantamento produziu um salto de 225 mm na palma. A transição adicional passou na repetição, com máximo de 180 mm em 14 amostras e captura em replay. A jogada preparada não cobre todas as situações de recepção.

### Tempo de quadro no golfe

Godot 4.7.2, D3D12 Forward+, RTX 3050, janela de 960 × 540, VSync desativado. Duas execuções de 12 s por versão, com jogo automático no Morro do Recanto e ordem base, integração, integração, base. Cenário de `tools/medir_golfe_quadros.gd`. A base dos scripts de animação foi `52d6f4df`; demais recursos e configurações vieram da mesma cópia integrada.

| Execução | Quadros | Média | p95 | p99 | Maior quadro | Média durante a tacada |
|---|---:|---:|---:|---:|---:|---:|
| Base A | 2841 | 4,2 ms | 7,2 ms | 7,8 ms | 13,2 ms | 4,5 ms |
| Integração A | 2814 | 4,3 ms | 7,2 ms | 7,9 ms | 12,2 ms | 4,5 ms |
| Integração B | 2089 | 5,7 ms | 10,9 ms | 12,1 ms | 15,6 ms | 5,8 ms |
| Base B | 2484 | 4,8 ms | 9,0 ms | 10,8 ms | 21,0 ms | 4,6 ms |

Nenhum quadro passou de 33 ms. A primeira comparação foi próxima; a segunda mostrou piora na integração, com variação também entre as execuções da base. O teste mede o quadro completo e não isola o custo de CPU da animação. Ainda faltam repetições controladas e medições nos demais esportes.

#### CPU da atualização de pose no golfe

O modo `--poses` de `tools/medir_golfe_quadros.gd` usa a mesma cena e os mesmos dois atletas em modo headless. Mede o tempo de parede da chamada síncrona de `_animate` com passo fixo de 1/120 s e 1200 amostras por clipe após 240 de aquecimento. A física da partida e a renderização ficam fora do trecho. A atualização de pose, apoio, taco, bola visual e objetos móveis permanece dentro da medida.

| Clipe | Média base, duas execuções | Média integração, duas execuções | p95 base | p95 integração |
|---|---:|---:|---:|---:|
| Swing | 3,742–3,790 ms | 3,690–3,853 ms | 5,307–5,366 ms | 5,417–5,426 ms |
| Putt | 3,458–3,671 ms | 3,702–3,727 ms | 5,200–5,316 ms | 5,252–5,284 ms |

A diferença entre as médias combinadas das duas execuções foi de cerca de +0,006 ms no swing e +0,150 ms no putt. Esse ensaio ainda não separa o custo de cada etapa interna da pose e não caracteriza desempenho em outras modalidades ou campos.

### CPU da atualização de pose no futebol

Godot 4.7.2 headless, Arena Recanto, oito atletas. O verificador de bola aceita --poses e cronometra a chamada síncrona de atualização visual da formação. Um atleta executa a ação indicada enquanto os demais mantêm a pose do cenário. A física da partida, a IA e a renderização ficam fora do trecho medido. Foram duas execuções por versão, com 480 amostras de cada ação após 120 de aquecimento, em ordem base, integração, integração, base.

| Ação | Média base | Média integração | p95 base | p95 integração |
|---|---:|---:|---:|---:|
| Condução | 1,648–1,933 ms | 1,699–1,785 ms | 2,584–2,762 ms | 2,390–2,734 ms |
| Passe | 1,527–2,131 ms | 1,689–1,758 ms | 2,356–3,095 ms | 2,543–2,954 ms |
| Chute | 1,680–2,161 ms | 1,628–1,823 ms | 2,404–3,004 ms | 2,554–2,603 ms |
| Carrinho | 1,494–2,044 ms | 1,581–1,623 ms | 2,234–3,053 ms | 2,332–2,337 ms |

Os intervalos se sobrepõem. A primeira rodada favoreceu a integração; a segunda favoreceu a base em três das quatro médias. Os dados não sustentam uma conclusão de ganho ou regressão de desempenho em partida.

### CPU da atualização visual na sinuca

Godot 4.7.2 headless, saída preparada pelo verificador da sinuca com --cpu e passo fixo de 1/60 s. Duas execuções por versão, na ordem base, integração, integração, base. A medida cobre a atualização visual da cena, incluindo personagens, tacos, bolas, câmera e HUD. Física e renderização ficam fora do trecho.

| Etapa | Amostras por execução | Média base | Média integração |
|---|---:|---:|---:|
| Posicionamento | 32 | 7,745–8,124 ms | 6,137–8,735 ms |
| Tacada | 14 | 6,949–8,721 ms | 5,747–7,833 ms |
| Acompanhamento | 37 | 7,330–8,533 ms | 7,984–8,234 ms |
| Recuperação | 31 | 6,261–7,374 ms | 5,483–5,587 ms |

As quatro execuções passaram nas 237 verificações. Na recuperação, as médias diminuíram nas duas repetições. As outras etapas variaram entre rodadas. O ensaio cobre uma saída e não mede o tempo de quadro completo em partida.

### CPU da recuperação do levantamento no vôlei

Godot 4.7.2 headless, Jardim Murado, 3×3. O modo --cpu-passe do medidor de contatos repete a atualização visual dos seis atletas com o relógio do contato preparado, sem simular o rali ou desenhar a cena. Cada execução contém 24 ciclos medidos e seis de aquecimento. Duas execuções por variante.

| Fase | Média base | Integração antes da otimização | Integração otimizada |
|---|---:|---:|---:|
| Contato | 8,666–9,526 ms | 10,033–10,289 ms | 9,871–10,839 ms |
| Recuperação | 4,955–5,792 ms | 6,516–6,613 ms | 5,349–5,969 ms |
| Retomada do rastreamento | 5,615–6,307 ms | 6,208–6,819 ms | 6,326–6,903 ms |

A recuperação reutiliza agora a pose de espera já calculada. A média das duas execuções caiu de 6,565 para 5,659 ms nessa fase. O custo do contato ainda ficou acima da base nos ensaios. A regressão renderizada do levantamento passou com 25 amostras, deslocamento máximo de 179 mm e captura em replay conferida. Os números são de um cenário preparado.

### CPU da enterrada no basquete

Godot 4.7.2 headless, treino da quadra urbana, enterrada assistida do verificador com --cpu e passo de 1/120 s. Duas execuções por versão em ordem base, integração, integração, base. A subida mede apenas a pose do atleta e a atualização das mãos. O apoio mede o passo físico inteiro, que também inclui a animação e a simulação.

| Trecho | Amostras por execução | Média base | Média integração |
|---|---:|---:|---:|
| Pose e mãos durante a subida | 46 | 0,391–0,457 ms | 0,454–0,650 ms |
| Passo físico no apoio após a cesta | 18 | 0,622–0,638 ms | 1,295–1,597 ms |

As duas execuções integradas passaram. Ambas as versões soltaram a bola, marcaram a cesta e pousaram. A base falhou nos limites de contato e apoio, com 155,7 mm de folga média entre palma e bola e desvio vertical de 136,5 mm no tornozelo. A integração mediu 13,1 mm e 1,1 mm, respectivamente. O custo adicional no apoio foi de aproximadamente 0,7–1,0 ms nas repetições. O ensaio não atribui esse custo a uma função específica nem caracteriza partida completa.

### CPU do smash no tênis

Godot 4.7.2 headless, casos do verificador com --smash-only --cpu, passo de 1/120 s. São cinco posições de bola para cada lado da quadra. A medida cobre a atualização da pose e da raquete de um atleta, sem física da bola, renderização ou LAN. Duas execuções por versão.

| Fase | Amostras por execução | Média base | Média integração |
|---|---:|---:|---:|
| Preparação | 240 | 0,909–1,026 ms | 1,053–1,182 ms |
| Carga | 120 | 0,936–0,973 ms | 0,989–1,136 ms |
| Impacto | 10 | 0,860–1,436 ms | 2,250–2,333 ms |

A versão integrada passou nos dois ensaios e manteve os dez contatos dentro da área útil das cordas. Na base, apenas três de dez contatos ficaram nessa área, e os dois ensaios falharam na regressão. O custo medido subiu principalmente no impacto. Com dez amostras por execução nessa fase, o p95 equivale ao máximo e é sensível a picos isolados.

O ajuste do smash encerra a série de iterações assim que a raquete passa na verificação de folga com a cabeça e o erro em relação ao raio da bola fica em até 2 mm. Com a mudança, as duas médias de impacto foram 2,143 e 2,266 ms. Todas as três execuções do verificador, duas headless e uma renderizada, mantiveram dez impactos dentro das cordas. A diferença de tempo é pequena diante da variação das amostras. A captura lateral do smash próximo foi conferida.

### Sequência de forehand no tênis

Versão integrada 759c10e2, Godot 4.7.2 com renderização. O verificador completo em modo --capture-sequence passou com 41.939 verificações, quatro jogadores e 13 poses. A sequência preparada foi amostrada a 30 quadros por segundo, por 0,6 s de simulação, em vistas frontal e lateral. O impacto programado acontece aos 0,2 s, com mudança de direção da bola e verificação de contato na área útil das cordas. As duas vistas foram exportadas lado a lado em 1× e 0,25×.

A inspeção dos quadros laterais confirmou a aproximação, o contato e a mudança de posição da raquete no acompanhamento. O atleta começa parado e mantém a base nesse ensaio. As transições com deslocamento, reversão e recuperação para a próxima devolução ainda exigem sequências próprias.

O cenário --forehand-moving percorre 0,35 m de lado na preparação, freia para o contato e volta à posição de partida durante o acompanhamento. Mantém o controlador real de pose e o contato físico da bola, com o deslocamento do atleta programado pelo verificador. Em renderização, passou nas 60 verificações. A sola de apoio ficou a 1 mm do piso nas duas vistas, e a bola mudou de direção no quadro previsto. A inspeção cobriu os quadros frontal e lateral. A trajetória programada não exercita a leitura de entrada da partida.

### Locomoção do basquete acionada pelos controles

Versão integrada ed0d0317, Godot 4.7.2 com renderização, treino na quadra urbana. O medidor de locomoção acionou as teclas de movimento, corrida e defesa e fotografou trechos das sequências em terceira pessoa.

| Cenário | Deslizamento mediano no apoio | Maior deslizamento observado | Quadros sem tornozelo à altura de apoio |
|---|---:|---:|---:|
| Corrida, defesa e corrida | 2 mm | 85 mm | 60% |
| Arranque e parada | 1 mm | 12 mm | 46% |
| Recuo com bola | abaixo de 1 mm | 38 mm | 71% |

A transição para defesa teve 11 de 24 quadros sem apoio pelo critério de altura do tornozelo. A pose de recuo merece verificação pela sola e pela ponta do tênis: o medidor usa a altura neutra do tornozelo e um calcanhar levantado pode ser contado como pé no ar. O ensaio mantém a posse por script e pode reposicionar o atleta no limite da quadra. Os vídeos são montagens de quadros amostrados; a captura descartou alguns quadros na execução de recuo.

O medidor agora também projeta os quatro cantos da sola do avatar, usando a geometria medida no tênis e a pose neutra de cada pé como referência. Com tolerância de 12 mm, o recuo teve 41/141 quadros sem apoio da sola (29%), contra 71% pela altura do tornozelo. A corrida, defesa e corrida teve 74/141 (52%) e o arranque e parada, 64/181 (35%). A menor altura relativa no recuo variou de -15 a +15 mm. Trata-se de uma aproximação da malha dos tênis, sensível ao calçado e à calibração neutra.

Testar aumento da fase de apoio do recuo de 45% para 53% elevou o resultado para 48/141 quadros sem apoio e a maior folga a 40 mm. A configuração anterior foi preservada.

Reduzir a elevação do pé livre no recuo de 35 para 23 mm eliminou os 41 quadros em que ambas as solas estavam mais de 12 mm acima da referência. O novo diagnóstico mede a ponta durante a fase de apoio marcada pelo controlador. Em 128 amostras por versão, a deriva máxima foi de 40 mm nas duas configurações. O indicador antigo pelo tornozelo confundia a fase de balanço mais baixa com apoio contínuo. A velocidade medida permaneceu em 2,60 m/s. A captura lateral do passo baixo foi conferida, e as 12 verificações de integração do basquete passaram.

### Basquete LAN na integração

Versão 439330ff, Godot 4.7.2 com dois processos locais a 60 FPS e renderização no convidado. Passaram os cenários de enterrada, rebote e passe, com confirmações de anfitrião e convidado. Na enterrada, o convidado recebeu a subida, a cesta de dois pontos e o apoio dos pés no chão. No rebote e no passe, recebeu a ação de alcance e a mudança de posse. A câmera de evidência da enterrada passou a usar o enquadramento imediatamente após reposicionar. Assim foi possível conferir o atleta inteiro nas capturas de subida e pouso. Os testes usam jogadas preparadas em sessão LAN e não simulam latência de rede.

### Impacto do smash no convidado da integração

O teste LAN do smash registrou a bola desenhada 316 mm adiante no primeiro quadro em que o convidado reconheceu o impacto. A pose já usava o ponto correto. A bola agora fica nesse ponto durante todos os passos físicos do mesmo quadro de processamento, com a interpolação visual reiniciada no contato. Em loopback a 60 e 30 FPS no convidado, a diferença foi 0 mm no quadro capturado, e a bola depois avançou na direção de saída. Anfitrião e convidado passaram nos dois ensaios. A captura do convidado a 30 FPS foi conferida. A medida ainda não inclui latência ou perda real de pacote.

### Smash no tênis com atraso de rede simulado

Versão ba507e6e, Godot 4.7.2 headless, dois processos locais e intermediário UDP com atraso fixo de 60 ms em cada sentido (aproximadamente 120 ms adicionais de ida e volta). O anfitrião e o convidado passaram no `tools/verificar_tenis_smash_lan.gd`: distância da superfície das cordas ao centro da bola de 127,2 mm no anfitrião e 113,0 mm no convidado, para raio de 120 mm. No primeiro quadro reconhecido pelo convidado, a bola estava no ponto de impacto (erro de 0 mm); depois avançou 2,65 m nos oito passos observados, com maior passo de 474 mm. O avanço é uma medida dos passos físicos, não uma avaliação visual de suavidade.

O intermediário reproduzível `tools/udp_delay_proxy.js` recebe porta de escuta, porta do anfitrião e atraso por sentido em milissegundos. Neste ensaio usou-se `node tools/udp_delay_proxy.js 17928 17927 60`; o anfitrião usou `--lan-host --lan-test --lan-port 17927` e o convidado `--lan-join 127.0.0.1 --lan-test --lan-port 17928`, ambos executando o verificador acima. Os processos compartilharam dados de usuário e houve um aviso de gravação concorrente de `character_slots.json`, além do erro de material nulo do renderizador headless. Os dois verificadores retornaram código zero; esses avisos não demonstram uma execução visual limpa. Ainda faltam captura renderizada com atraso, variação de atraso e perda de pacotes.

Com o mesmo atraso fixo e convidado renderizado em 1280×720 (GL Compatibility), o teste retornou zero nos dois processos. O enquadramento do verificador foi ampliado para incluir a bola; as imagens estão em `production/qa/evidence/modernizacao-smash-lan-atraso/`. Na captura normal, o rastro lilás sobrepõe parte do contato. A segunda imagem oculta o rastro apenas no diagnóstico: nela, a bola fica junto à área das cordas. A distância medida foi 130,7 mm para raio de 120 mm e o deslocamento da bola em relação ao ponto do evento foi zero. O backend informou que MSAA 2D não é suportado em GLES3.

A captura congela a simulação do convidado enquanto aguarda a renderização e grava duas imagens. Nessa execução, a medição posterior registrou um salto de 4,53 m, portanto não pode ser usada como evidência de continuidade durante a partida. O ensaio headless anterior não teve essa pausa. Falta verificar uma sequência renderizada sem congelar a simulação, além de atraso variável e perda de pacotes.

Foi também feita uma sequência de 12 quadros renderizados sem suspender a física, usando o mesmo atraso fixo. Os processos retornaram zero, o erro de posição no impacto foi 0 mm e a bola progrediu na direção de saída em todas as amostras, de z=12,285 m a z=7,630 m. A leitura de cada imagem ocorreu durante a execução, com intervalos observados de 9 a 13 ms na segunda tentativa; esse custo pode alterar os tempos e não é uma medição de desempenho normal. A câmera de diagnóstico disputou o controle com a câmera da partida, alternando entre vistas inadequadas: a sequência não serve para aprovar visualmente a continuidade do atleta ou das cordas. O protótipo de captura não foi integrado; é preciso uma captura contínua que mantenha a câmera estável sem pausar o cliente.

A câmera de diagnóstico agora é selecionada imediatamente antes de cada desenho, após a atualização da câmera de jogo. O modo `--capture-live-sequence <diretório>` guarda 12 imagens em memória sem suspender a física e salva os arquivos ao final; também rejeita deslocamento para trás e informa o maior passo entre imagens. Na execução renderizada com 60 ms por sentido, os dois processos retornaram zero, a distância ao ponto do contato foi zero e o maior deslocamento entre imagens foi 1,242 m em 34 ms. As amostras avançaram na direção de saída. A captura teve intervalos de 21–34 ms e aviso de escrita concorrente do perfil, portanto não mede uma partida livre de interferência; a primeira execução com outro enquadramento teve 1,55 m em 15 ms. A sequência em `production/qa/evidence/modernizacao-smash-lan-atraso/sequencia/` foi inspecionada e mantém o enquadramento, mas o rastro parcialmente cobre a bola. O passo inicial grande merece comparação com a velocidade física e medições sem leitura de imagem antes de classificá-lo como defeito de interpolação.

O ensaio headless com atraso de 60 ms por sentido também reproduziu o avanço acelerado após o contato. O anfitrião mediu 28,80 m/s na saída. O convidado registrou erro zero no impacto e deslocou a bola 0,867 m em 9,301 ms no primeiro passo com movimento, cerca de três vezes os 0,266 m esperados à velocidade de 28,61 m/s naquele intervalo. Outro passo chegou a 0,991 m em 10,689 ms. Esses intervalos são de relógio real entre amostras do verificador. O resultado confirma que a leitura das imagens não é necessária para reproduzir o salto. O próximo ajuste deve tratar a retomada da trajetória após fixar a bola no ponto de impacto, mantendo a sincronia com as cordas.

A retomada após o smash LAN agora limita a correção de posição a 125% da velocidade da bola por passo durante os primeiros 250 ms. Com 60 ms de atraso por sentido, o teste headless passou nos dois processos e manteve erro zero no impacto. O maior deslocamento das oito amostras caiu de 0,991 m para 0,300 m entre as execuções. Ainda falta conferir visualmente a trajetória corrigida, inclusive ao final da janela.

Ao ampliar o teste headless para 40 passos, o primeiro passo sem o limite de 250 ms avançou 0,606 m. A suavização agora acompanha o evento do smash reconhecido pelo convidado enquanto o rali continua. Na repetição com 60 ms por sentido, os dois processos passaram, o erro de posição no impacto permaneceu zero e o maior passo foi 0,300 m, incluindo os quadros que antes cruzavam o limite de tempo. A sequência visual desta revisão ainda precisa ser capturada.

Três tentativas de repetir a captura renderizada após 46313bf5 terminaram antes da jogada. Na tentativa com diagnóstico ampliado, o convidado atingiu o tempo limite de conexão, sem pares. O verificador agora informa o estado da sala quando a conexão falha e inicia um prazo separado para o ensaio após a sala abrir. Essas tentativas não produziram quadros da trajetória corrigida.

A conexão direta pela porta 18207, após confirmar a abertura da porta UDP do anfitrião, permitiu capturar 12 imagens em GL Compatibility sem pausa. O impacto teve erro de posição zero e distância às cordas de 117,5 mm para raio de 120 mm. A bola avançou em todas as amostras e o enquadramento permaneceu estável. O maior trecho entre imagens foi 1,489 m, com intervalos de captura entre 30 e 46 ms. A sequência em `production/qa/evidence/modernizacao-smash-lan-atraso/conexao-direta/` documenta a saída corrigida em conexão direta. O rastro ainda encobre parte do contato e a validação renderizada através do intermediário de atraso segue em aberto.

A captura da versão corrigida com 60 ms de atraso por sentido passou nos dois processos após aguardar as portas UDP do anfitrião e do intermediário. O convidado registrou erro de posição zero no impacto e distância às cordas de 103,4 mm para raio de 120 mm. Nas 12 imagens, a bola avançou sempre na direção de saída e o atleta baixou a raquete após o golpe. O maior deslocamento foi 1,195 m entre imagens, com intervalos de 24 a 33 ms. Esses intervalos incluem o custo da captura e abrangem múltiplos passos físicos. Os quadros em production/qa/evidence/modernizacao-smash-lan-atraso/suavizacao-60ms/ mostram que o rastro ainda cobre parte da bola no impacto. Variação de atraso e perda de pacotes seguem sem ensaio.

O intermediário UDP aceita variação periódica de atraso e descarte de um datagrama a cada N em cada direção. A tentativa headless com atraso de 40 a 80 ms e descarte de um em dez (argumentos 60 20 10) registrou três descartes do anfitrião e um do convidado. A conexão caiu antes de iniciar a partida. O resultado cobre a abertura da sala nessas condições e deixa em aberto o comportamento do smash com perdas durante o rali.

O argumento opcional activation-file deixa a abertura da sala sem atraso extra e ativa as condições simuladas quando o arquivo aparece. Após a confirmação de início no convidado, o ensaio headless ativou atraso de 40 a 80 ms e descarte de um em dez. Houve quatro descartes do anfitrião e 25 do convidado. O evento chegou, mas a regressão falhou na distância às cordas do convidado: 91,1 mm para raio de 120 mm, erro de 28,9 mm acima da tolerância de 25 mm. O anfitrião mediu 128,7 mm. O verificador encerrou antes de medir a trajetória após o contato. A falha fica aberta para investigar o ajuste da pose com estados de rede espaçados.

Durante o quadro de impacto LAN, a raquete agora é reajustada quando outro passo físico atualiza a pose antes do próximo desenho. O novo ensaio headless com atraso de 40 a 80 ms e um descarte a cada dez datagramas após a abertura registrou 16 descartes. Ambos os processos passaram. O convidado mediu 130,3 mm entre cordas e centro da bola para raio de 120 mm, com erro zero na posição da bola. Nos 40 passos de saída, o maior avanço foi 0,300 m. O Godot registrou material nulo no modo headless. A repetição renderizada sob perda segue em aberto.

A sequência renderizada com atraso de 40 a 80 ms e descarte de um em dez datagramas passou nos dois processos após sincronizar o início do convidado com o aviso de porta aberta. Foram registrados 40 descartes. No impacto, a distância às cordas foi de 110,1 mm para raio de 120 mm, e o erro de posição da bola foi zero. Os 12 quadros em production/qa/evidence/modernizacao-smash-lan-atraso/perda-10pct/ mostram contato e recuperação. Houve posições repetidas durante a saída e o maior intervalo espacial amostrado foi 2,384 m em 66 ms. A captura inclui leitura de imagens e não permite atribuir essas pausas à rede ou medir a fluidez a 60 FPS.

A leitura das amostras headless do ensaio com 16 descartes encontrou quatro passos com deslocamento zero após o quadro de contato, três consecutivos nos passos 24 a 26 (27,2 ms pelos intervalos registrados). Foram 39 passos após o contato, com máximo de 0,300 m. A pausa também ocorreu sem leitura de imagens. O cliente limita a projeção ao intervalo nominal de um estado de rede (33,3 ms), o que pode esgotar a trajetória projetada antes do próximo pacote. Uma tentativa com projeção de até 100 ms não chegou ao golpe: o convidado perdeu a conexão na abertura antes de o simulador descartar pacotes. A alteração experimental foi retirada até ser possível testar também o risco de recuo ou de antecipar um quique.

A projeção do smash em voo cobre até 100 ms. Se um pacote atualizado estiver atrás da posição exibida, a correção remove a componente horizontal de recuo ao longo da direção da bola. A cena de tênis abriu em modo headless e encerrou com código zero. A checagem isolada do script não carregava o autoload GameConfig. O ensaio em conexão direta terminou na abertura da sala, com o anfitrião ativo e sem pares. A nova projeção ainda precisa ser medida em partida, inclusive na aproximação do quique.

Na revisão ef08174a, a regressão integrada com Godot 4.7.2 e gdUnit4, em modo headless, executou 448 de 448 casos em 53 suítes, em 2 min 17,224 s. O relatório registrou zero erros, falhas, casos instáveis, ignorados ou objetos órfãos. A execução usou res://tests como raiz e não cobre a repetição da trajetória do smash com dois processos sob perda simulada.

O verificador de sinuca ganhou a opção --capture-walk junto de --capture. Em 583336e1, Godot 4.7.2 e GL Compatibility, as 237 verificações passaram. No percurso preparado em torno da mesa, os dois atletas medidos tiveram 41 e 40 amostras de apoio duplo, com deriva máxima do tornozelo de 4 e 34 mm durante apoio plano. Os dez quadros em production/qa/evidence/modernizacao-sinuca-caminhada/ registram a caminhada e a parada do primeiro atleta. A posição final preparada põe o atleta muito perto de outro personagem e oclui parte da pose. A captura não valida desvio de outros atletas em partida. O backend também avisou que não oferece MSAA 2D.

O verificador de sinuca também mede a separação horizontal entre os centros dos avatares durante o posicionamento iniciado pelo comando normal de tacada. Na revisão 505986dd, o cenário headless de saída em duplas teve separação mínima de 2,159 m e passou nas 237 verificações. A oclusão da sequência preparada de caminhada não foi reproduzida nessa saída. O teste cobre a tacada inicial e ainda não mede a separação em outras posições da branca ou em trocas de turno.

A opção --positioning-matrix do verificador de sinuca exercita 32 trajetos em duplas, com quatro atletas, duas posições preparadas da branca e quatro direções. A matriz usa a atualização de posicionamento da partida, prepara o estado diretamente e carrega a posição final dos atletas de um trajeto ao seguinte. Os 32 percursos chegaram à postura de tacada e as 269 verificações passaram. A distância horizontal entre os centros dos atletas ficou abaixo de 5 cm em 15 trajetos e chegou a zero. Essa métrica é diagnóstica e não faz parte dos critérios de aprovação do ensaio atual. O resultado confirma que a lógica de posicionamento permite cruzamentos no cenário preparado, embora a saída normal medida antes tenha mantido 2,159 m.

A sinuca passou a posicionar os atletas em espera 0,65 m para fora do percurso de tacada. O atirador transita entre as faixas e só assume a postura da tacada depois de chegar à faixa interna. Na repetição headless dos 32 trajetos, a menor separação foi 0,617 m e as 269 verificações passaram. A deriva da mão de ponte foi 4,35 mm. O diagnóstico de caminhada que começa diretamente na faixa de espera passou a medir também a transição lateral, com deriva de tornozelo de 83 e 111 mm. Ainda falta uma captura após a mudança para inspecionar os pés nessa transição e a folga dos tacos.

O avanço ao longo da mesa e a troca de faixa passaram a compartilhar o limite nominal de caminhada. No ensaio renderizado, a deriva dos tornozelos passou de 83 e 111 mm para 86 e 56 mm. O primeiro atleta ficou praticamente estável na métrica, e o pior valor diminuiu. Os 237 testes da saída passaram, com deriva da ponte de 2,2 mm. A matriz headless confirmou separação mínima de 0,617 m em 32 trajetos e 269 verificações sem falhas. A captura em production/qa/evidence/modernizacao-sinuca-faixas/ mostra a transição com o taco na mão. A folga entre tacos em todos os trajetos não foi medida.

Em 54e188a4, a matriz de posicionamento também calculou a menor distância entre os segmentos de 1,30 m que representam os eixos dos tacos. O ensaio headless passou nas 269 verificações. A distância mínima entre eixos foi 26,2 mm, e dois dos 32 trajetos ficaram abaixo de 29 mm, a soma dos raios máximos dos tacos. Esse limiar é conservador porque os tacos afunilam. Os dois casos ainda precisam de inspeção no quadro de menor distância ou comparação com os raios locais antes de concluir que houve interpenetração.

A matriz de sinuca agora usa segmentos com o raio máximo local, incluindo a faixa mais grossa do cabo, quando a distância entre os eixos se aproxima do limiar anterior. O cálculo dá um limite inferior de folga por passo, pois as cápsulas envolvem o perfil do taco. Nos 32 trajetos da revisão 3b56554e com esse verificador, a menor folga conservadora foi positiva em 0,46 mm e as 269 verificações passaram. Isso descarta interpenetração entre os tacos nos passos amostrados, incluindo os dois casos sinalizados pelo limite global. A medição não cobre outras rotas nem o intervalo entre passos.

O verificador de golfe ganhou a opção --sequencia para gravar uma imagem a cada 0,10 s de simulação. Em 739f1591, o driver em fairway inclinado do Mirante passou em GL Compatibility. O quadril foi de -45 a +60 mm, a menor folga da cabeça do taco foi 28 mm, a da haste foi 90 mm e o maior giro por passo na recuperação foi 5,38 graus. Foram gravados 18 quadros e um detalhe do impacto em production/qa/evidence/modernizacao-golfe-swing-inclinado/. A inspeção de amostras mostrou preparação, saída da bola e recuperação. O HUD encobre parte do fundo e o ensaio usa passos manuais, com avisos de interpolação e de recursos do renderizador.

Na revisão 32cf98ac, o verificador renderizado passou com wedge no bunker e putter no green do Mirante. A folga mínima da cabeça e da haste foi de 28 e 93 mm no bunker e de 31 e 88 mm no green. O maior giro do taco por passo na recuperação foi de 5,87 graus no bunker e 0,86 grau no green. Os 36 quadros em production/qa/evidence/modernizacao-golfe-bunker-e-green/ incluem detalhes dos impactos. No bunker, as partículas de areia encobrem parte do contato. No green, bola e taco são visíveis no detalhe. O ensaio usa posições preparadas e passos manuais, com avisos do renderizador e de interpolação.

Na revisão 7d11b13e, a opção --sequencia combinada com --conducao gravou quadros a cada 50 ms de simulação no trote e na corrida. O verificador renderizado registrou quatro toques a 5 m/s e seis a 8 m/s. A maior distância entre a superfície da bola e o eixo do pé mais próximo no quadro de toque foi 126 e 171 mm, respectivamente. A checagem confirma que houve toques e que a medida é finita. Os quadros em production/qa/evidence/modernizacao-futebol-conducao/ mostram a bola acompanhando o atleta, com sobreposição aparente da bola e da perna em uma vista lateral da corrida. A simulação prescreve velocidade e direção e a métrica usa ossos, portanto o contato da malha do calçado e as mudanças de direção continuam em aberto.

Na condução preparada, o verificador também mediu a distância da superfície da bola ao segmento entre joelho e tornozelo de cada perna, a cada passo de 1/60 s. O eixo entrou no volume da bola até 62,8 mm a 5 m/s (quadro 33) e 112,0 mm a 8 m/s (quadro 42). A vista oblíqua do quadro 27 complementa a vista lateral anterior. A medição confirma a interseção entre o eixo e a esfera, sem estimar a profundidade exata na malha. A quantidade de toques continuou passando, mas o ajuste do contato na corrida permanece aberto.

A condução agora compensa 55% da distância percorrida pelo atleta enquanto a bola converge para o alvo. No mesmo ensaio renderizado, a folga mínima entre esfera e eixo da canela passou de -62,8 para +35,1 mm a 5 m/s e de -112,0 para +21,8 mm a 8 m/s. O número de toques permaneceu em quatro e seis. A compensação integral afastava a bola do eixo do pé em até 460 mm na corrida e foi descartada. Com a compensação parcial, a maior folga no quadro nominal do toque foi 233 mm no trote e 305 mm na corrida. A saída da bola da região da canela foi verificada no modelo de eixo; o contato do calçado ainda requer ajuste. A captura oblíqua compensada foi arquivada ao lado da anterior.

A fase visual da passada com bola foi deslocada em um quarto de ciclo em eba823c6. No teste headless, a maior distância entre o eixo do pé e a superfície da bola no quadro nominal de toque caiu de 233 para 182 mm a 5 m/s e de 305 para 246 mm a 8 m/s, com quatro e seis toques. A separação mínima entre a esfera e o eixo da canela ficou em 39,9 e 7,1 mm, respectivamente. A margem na corrida ficou menor que a anterior, e a captura do terceiro toque ainda mostra o calçado afastado da bola. O resultado melhora a fase nominal, mas deixa pendente o contato com a malha e a folga real da canela.

O modo --malha combinado com --conducao mede os vértices das malhas visíveis com skin após renderizar quadros selecionados. Com ceef7b04, foram amostrados mais de 22 mil vértices abaixo do topo da bola em cada quadro. No trote (quadro 11), o vértice mais próximo ficou 49,9 mm fora da esfera. Na corrida (quadro 2), um vértice ficou 53,5 mm dentro da esfera, confirmando interpenetração no cenário. A medição inclui roupa e calçado visíveis sem separar a peça e não garante folga entre faces quando todos os vértices estão fora. O ensaio manteve quatro e seis toques.

O verificador identificou a calça jogger como a peça mais próxima da bola nos dois quadros amostrados. No início da corrida, o vértice crítico estava a 0,259 m de altura no espaço do atleta. Um avanço adicional que diminui ao longo da primeira passada mudou a medida no quadro 2 de -53,5 para +66,4 mm, mantendo seis toques na corrida e quatro no trote. A maior distância no quadro nominal do toque aumentou de 229 para 349 mm na corrida. O ajuste resolve a interseção de vértices no quadro diagnosticado, mas a folga em outras fases e o contato com o calçado continuam pendentes.

O avanço extra da primeira passada de corrida agora termina na fase nominal do primeiro toque. Na repetição renderizada do cenário com a calça jogger, o vértice crítico do quadro 2 ficou 18,4 mm fora da esfera. A maior distância do eixo do pé à bola no quadro nominal do toque caiu de 349 para 281 mm. Houve seis toques na corrida e quatro no trote. O menor afastamento do eixo da canela na corrida continuou em 8,6 mm no quadro 38, que ainda precisa de medição da malha.

A opção --malha-sequencia mede vértices em todos os 110 passos de cada velocidade. Em 14c8ffcf, encontrou vértices dentro da esfera em 31 passos de trote e 20 de corrida. As maiores interseções amostradas foram 22,1 mm no passo 11 a 5 m/s e 48,7 mm no passo 38 a 8 m/s. O resultado do passo 11 diverge da captura isolada, portanto a cadência de renderização ou a pose usada pelo bake também deve ser investigada antes de comparar o mesmo índice entre modos. A sequência passou nas checagens de disponibilidade da malha e de contagem de toques. Ela confirma que ajustar apenas a primeira passada não basta.

Para comparar a captura isolada e a varredura, o verificador desligou a interpolação da bola e do avatar e atualizou os ossos antes de desenhar. Ambos os modos concluíram com sucesso. No passo 2 da corrida, os dois mediram +18,4 mm. No passo 11 do trote, a captura isolada mediu +49,8 mm e a varredura -22,1 mm. A peça mais próxima foi a calça jogger em ambos, mas os vértices medidos ficaram em lados diferentes do avatar. A interpolação desligada não eliminou a divergência. A comparação ainda requer sincronizar a atualização do skin com a amostra ou aplicar a deformação diretamente aos vértices de referência.

A amostra isolada e a varredura agora deixam o renderizador atualizar a pose a cada passo manual, mesmo quando o verificador mede apenas dois quadros. Em 991cb2b8 com essa alteração, ambos os modos passaram e concordaram a 0,1 mm nos quadros comparados: -22,1 mm no quadro 11 do trote e +18,4 mm no quadro 2 da corrida. Isso reproduz a interseção do trote em ambas as cadências de medição. O resultado é uma referência para corrigir o contato ao longo do ciclo, sem alterar a animação neste ensaio.

Na condução em trote, a bola passou a seguir até 0,16 m de lado, com transição contínua na aceleração e retirada do desvio antes do sprint. A varredura renderizada a 5 m/s reduziu de 31 para 19 os 110 passos com vértices dentro da esfera e de 22,1 para 15,5 mm a maior interseção. A maior distância no toque caiu de 168 para 140 mm. A 8 m/s, os resultados repetiram a referência (20 passos com interseção, máximo de 48,7 mm). Aplicar o desvio também no sprint piorou a interseção máxima para 55,1 mm e foi descartado. Acelerar a resposta da pose perto do toque também foi descartado, com 42 e 41 passos de interseção. Ainda é preciso tratar os cruzamentos restantes e validar mudanças de direção.

No sprint, o alvo da bola agora se desloca até 0,16 m para o lado oposto ao usado no trote, com transição pela velocidade. Na varredura renderizada de 110 passos a 8 m/s, o número de passos com interseção caiu de 20 para 4 e a profundidade máxima caiu de 48,7 para 15,5 mm. Houve seis toques, e a maior distância no toque aumentou de 281 para 321 mm. A 5 m/s, a varredura repetiu os resultados anteriores. O ajuste reduz interseções, mas o contato com o pé no sprint ainda está distante e curvas não foram verificadas.

O modo --curva do verificador de condução prescreve uma mudança de direção de 90 graus em 0,4 s. Em e3c76a61, a varredura renderizada dentro do campo registrou 21 de 110 passos com interseção a 5 m/s, com máximo de 31,6 mm no passo 33, e quatro a 8 m/s, com máximo de 15,5 mm no passo 9, antes da curva. A contagem de quatro e seis toques passou. As imagens em production/qa/evidence/modernizacao-futebol-curva/ cobrem trechos da aproximação e da mudança de direção. O cenário usa deslocamento prescrito e não reproduz a entrada de controle nem o limite do atleta na lateral. A sobreposição no trote durante a curva permanece aberta.

O alvo da bola passou a antecipar parte da mudança de orientação durante a suavização e a abrir uma pequena folga longitudinal no trote em curva. Na repetição renderizada da curva de 90 graus, os passos de trote com vértices dentro da esfera caíram de 21 para 14 em 110, e a maior interseção de 31,6 para 15,4 mm. No sprint, foram quatro passos e 15,5 mm, como antes. A distância máxima no toque do trote aumentou de 140 para 176 mm, mantendo quatro toques. A imagem conducao-5-033-ajustada.png permite comparar o quadro 33. A interseção residual, o contato com o calçado e a repetição com controles reais seguem em aberto.

A opção --controles injeta direção e sprint na rotina de controle e usa a aceleração, a rotação e os limites de movimento normais da partida. A trajetória começa em repouso e muda a entrada em 90 graus no passo 36. Em 6f9c3a95, ambas as condições completaram a curva com posse, com picos de 5,72 e 8,01 m/s e quatro e seis toques. A varredura registrou 11 e 15 passos de 110 com vértices dentro da bola, com máximos de 22,8 e 28,7 mm. As capturas do terceiro toque estão em production/qa/evidence/modernizacao-futebol-curva/. A posse inicial é preparada e o ensaio não simula adversários disputando a bola. A interseção residual segue aberta.

Um avanço adicional de até 70 mm, graduado pela velocidade, eliminou vértices dentro da bola nos 440 passos renderizados de reta e curva acionada pelos controles. Os menores afastamentos na reta foram 30,5 e 49,5 mm, e na curva 33,4 e 5,7 mm. O verificador manteve quatro toques no trote e seis no sprint, com posse ao fim da curva. A distância de toque na curva passou de 152 para 216 mm no trote e de 229 para 286 mm no sprint. Em reta chegou a 365 mm no sprint. A medição é de vértices e não garante folga entre faces; o contato visual com o calçado ainda precisa de correção.

Foram comparadas fases de passada 0,40, 0,12 e 0,18 no sprint, mantendo 0,25 no trote. A fase escolhida, 0,18, reduziu a maior distância ao pé de 365 para 316 mm na reta e de 286 para 280 mm na curva controlada. Os 440 passos renderizados não tiveram vértices dentro da bola. No sprint, a folga mínima foi 73,1 mm na reta e 5,7 mm na curva. A fase 0,12 aproximou mais o pé na reta, porém ficou a 299 mm na curva. A fase 0,40 afastou o pé nos dois casos. A pose ainda não demonstra contato convincente com o calçado nos piores quadros.

### Revalidação renderizada do smash em LAN na revisão 1a94d9f0

Ensaio com dois processos locais, anfitrião headless e convidado renderizado em GL Compatibility a 960 × 540. A sala abriu em ambos os processos. O intermediário aplicou atraso de 40 a 80 ms por sentido e descartou 68 datagramas. O anfitrião lançou a bola a 28,90 m/s, mas ambos os processos falharam na verificação de contato. A medição retornou infinito, que neste verificador indica projeção do centro da bola fora da área válida das cordas. O ensaio encerrou antes de salvar a sequência. Como a falha também ocorreu no anfitrião, a próxima comparação deve começar pelo enquadramento do contato na pose local e repetir o ensaio direto antes de atribuir a falha às condições da rede.

O verificador local do smash reproduziu a falha sem LAN com os dados de usuário da máquina. As cinco amostras do atleta do slot 0 ficaram fora da área útil das cordas (razão elíptica entre 1,40 e 1,78) e três também falharam na preparação. As cinco amostras do slot 1 passaram. Com dados de usuário isolados em APPDATA temporário, as dez amostras passaram com distâncias entre 119,3 e 121,3 mm para raio de 120 mm. A validação precisa reproduzir a configuração que falha em um perfil controlado, preservando as opções de personalização. Os experimentos com alvo mais central nas cordas e com a face oposta da raquete não recuperaram os casos do slot 0 e foram retirados.

O verificador local aceita `--smash-only --smash-body <altura> <porte>` para aplicar proporções sintéticas a ambos os atletas. Com APPDATA temporário e altura -1, as dez amostras de contato ficaram fora da área útil tanto para porte -1 quanto para porte +1. O porte +1 reproduziu a assinatura da falha do perfil original, inclusive três falhas de preparação por lado. O ajuste experimental da altura de referência da pose não alterou o resultado e foi retirado. O verificador também registrou aviso de material nulo no modo headless.

Para altura e porte -1, o diagnóstico mediu de 0,971 a 0,995 m entre o ombro e a bola no impacto, com 0,269 m de braço e antebraço. Todas as amostras saíam antes do ajuste pelo limite de distância de 0,929 m. Ampliar o limite isoladamente permitiu executar o ajuste, mas nenhuma amostra atingiu as cordas. Elevar a pelve em até 0,12 m com rotação dos pés permitiu o contato próximo em ambos os lados para porte -1, porém perdeu apoio em oito amostras e não recuperou contato para porte +1. Ambos os experimentos foram retirados. O verificador passou a informar distância do ombro e comprimento do braço por amostra para orientar uma pose com apoio convincente.

### Smash LAN com perfis padrão isolados

Na revisão e1024eb0, anfitrião e convidado usaram dados temporários separados. Com GL Compatibility a 960 × 540 no convidado, atraso de 40 a 80 ms por sentido e 33 descartes após a abertura da sala, ambos retornaram código zero. A distância às cordas foi de 118,5 mm no anfitrião e 120,2 mm no convidado, para raio de 120 mm. A posição da bola coincidiu com a do evento no convidado. Entre 12 amostras de saída, o maior avanço foi 0,585 m e houve duas posições consecutivas idênticas separadas por 8 ms. Os quadros 00, 05 e 11 em production/qa/evidence/modernizacao-smash-lan-atraso/perda-perfis-padrao/ mostram a saída contínua em direção à quadra, mas a sobreposição do rastro impede confirmar visualmente o instante do contato. A configuração de avatares baixos continua aberta. Uma busca ampliada de inclinações da raquete combinada com pequena elevação da pose manteve o apoio medido, mas falhou nos dez contatos de cada porte extremo e foi retirada.

### Regressão integrada e medição do calçado

Na revisão 4752ffb5, o gdUnit4 em Godot 4.7.2, com dados de usuário temporários e modo headless, executou 448 de 448 casos em 53 suítes, em 31,999 s. O relatório registrou zero erros, falhas, casos instáveis, ignorados ou objetos órfãos. A regressão geral não substitui os verificadores renderizados.

Em uma curva de futebol acionada pela interface de controle, a nova leitura de vértices do calçado mediu folga de 0,123 a 0,138 m nos quatro toques do trote e de 0,162 a 0,204 m nos cinco toques do sprint. Os dois ensaios terminaram com a posse preservada. A medição cobre o vértice mais próximo da esfera e aponta que o ajuste restante precisa aproximar o calçado durante o toque.

No ensaio local do smash dos avatares baixos, aumentar a rotação do peito e ampliar a distância de busca permitiu examinar candidatos adicionais. Nenhum candidato das vinte amostras projetou a bola dentro da área útil das cordas antes do teste de folga da cabeça. A tentativa foi retirada.

A condução no trote passou a usar a fase de passada 0,20 no toque. Na curva controlada, a faixa de folga do calçado caiu de 123–138 mm para 73–123 mm. No trote em reta com a mesma fase, a faixa foi de 90–101 mm. Em ambos os ensaios, nenhum dos 110 quadros de trote apresentou vértices dentro da esfera. Na curva, a configuração publicada também passou os 110 quadros de sprint sem vértices dentro da esfera e terminou com posse nos dois ritmos. Fases mais tardias pioraram a distância ao calçado nos dois ritmos. A fase 0,10 no sprint aproximou alguns toques em curva, mas aumentou a maior folga de 204 para 237 mm e foi retirada. A captura do terceiro toque no trote foi conferida e ainda mostra espaço entre a bola e o calçado.

A antecipação adicional até a fase 0,19 passou em reta e na curva controlada. Em 440 quadros com malha animada (110 por combinação de trajeto e ritmo), nenhum vértice amostrado ficou dentro da esfera. No trote, a folga medida no quadro nominal do toque foi de 59–121 mm em curva e de 82–99 mm em reta. A fase 0,18 produziu um vértice 0,6 mm dentro da esfera antes do primeiro toque da curva, e 0,15 produziu cinco quadros de interseção, com até 28,6 mm de profundidade. A fase publicada melhora principalmente a primeira aproximação, mas ainda deixa folga visível. A captura do terceiro toque em reta foi conferida.

A bola agora se aproxima brevemente do pé nos toques após a primeira passada. Em reta, os três toques seguintes no trote passaram de 93–99 mm para 37–43 mm de folga no calçado. Em curva, passaram de 107–121 mm para 52–66 mm. Na corrida, os quatro toques seguintes em curva ficaram entre 101 e 159 mm, e os cinco em reta entre 178 e 197 mm. Nenhum vértice amostrado entrou na esfera em 440 quadros. As capturas do terceiro toque em reta e em curva foram inspecionadas e a de reta foi arquivada. O gdUnit4 passou os 27 casos de futebol em três suítes com dados de usuário temporários. A primeira passada mantém a aproximação anterior e a condução em sprint ainda tem folga visual.

No sprint, a aproximação progressiva da bola ao calçado reduziu a folga após a primeira passada de 178–197 mm para 136–157 mm em reta e de 101–159 mm para 101–131 mm na curva controlada. Nos 440 quadros de reta e curva em ambos os ritmos, nenhum vértice amostrado entrou na esfera. A bola avançou em todos os passos medidos depois do primeiro toque, com avanço mínimo no sprint de 22 mm em curva e 26 mm em reta. A captura do terceiro toque em reta foi conferida e ainda mostra folga. A primeira passada em reta continua sendo o caso mais afastado, com 285 mm.

Uma aproximação curta no primeiro toque do sprint em reta reduziu a folga medida no calçado de 285 para 241 mm. A curva controlada manteve 113 mm no primeiro toque. Em reta e curva, os dois ritmos somaram 440 quadros inspecionados numericamente sem vértices dentro da esfera. O verificador agora salva a captura do primeiro toque quando amostra a sequência. O quadro em reta mostra que ambos os pés ainda estão atrás da bola no instante nominal, portanto aproximar a bola por si só não fecha o contato.

A animação agora antecipa progressivamente parte da primeira passada do sprint com posse e recupera a fase regular antes do segundo toque. A folga do calçado no primeiro toque em reta caiu de 241 para 225 mm. Na curva controlada, o primeiro toque ocorreu antes de atingir a velocidade de sprint e ficou em 113 mm. Nenhum vértice amostrado entrou na esfera nos 440 quadros em reta e curva. A captura em reta mostra a ponta do tênis mais próxima da bola, ainda sem contato aparente.

A revisão 54543bf3 passou no verificador de futebol LAN em dois processos locais com perfis isolados. O anfitrião registrou 4,2 m de avanço sob comando do convidado e confirmou que um bot assumiu o atleta após a desconexão. O convidado renderizado recebeu 176 estados, confirmou o passe do anfitrião e mediu avanço de 0,36 no ciclo de condução recebido pela rede. A captura confirma que o atleta do convidado é exibido com a bola durante a jogada. O ensaio começa com fase de condução preparada e não mede folga no primeiro toque, nem cobre latência ou descarte de pacotes. Antes do último ajuste da fase inicial, a revisão 5ba14270 também passou os 448 casos em 53 suítes do gdUnit4.

A revisão ff2834b3 passou no reteste renderizado do smash com perfis padrão e 33 descartes simulados sob atraso de 40 a 80 ms por sentido. O convidado mediu 120,0 mm entre o centro da bola e as cordas para raio de 120 mm, com desvio zero do ponto do evento. A captura de diagnóstico congela a física no impacto e salva o mesmo quadro com e sem rastro. Sem o rastro, é possível conferir visualmente a bola junto ao plano das cordas. Depois de retomar a simulação, o verificador mediu 11,25 m de avanço em 40 passos, com máximo de 0,291 m por passo e sem recuo acima da tolerância. As imagens documentam a pose de contato, enquanto a sequência anterior documenta a saída sem pausa.

Um experimento elevou o modelo em aproximadamente 22 cm no impacto para os avatares de altura mínima. As dez medições de contato do porte robusto ficaram entre 110,9 e 127,2 mm para raio de 120 mm, mas seis preparações continuaram fora da tolerância. A imagem do experimento mostra os dois pés no ar. A elevação começava no impacto sem uma impulsão preparatória, por isso a alteração foi retirada. O verificador agora mede a sola em relação à raiz do atleta na quadra, pois usar a raiz do modelo ocultava a elevação aplicada ao modelo inteiro. As dez amostras do perfil padrão passaram com a referência corrigida.

Na preparação com altura mínima e porte robusto, aumentar a correção da mão e acelerar a entrada manteve seis de dez casos fora da tolerância de 360 mm. Inclinar também o cabo em direção à bola recuperou um caso, mas as amostras próximas permaneceram em 404–408 mm e o contato continuou falhando em todas. O experimento foi retirado. O verificador identifica agora lado, posição e folga quando a preparação falha, para diferenciar a antecipação do ajuste no impacto.

A preparação do smash usa uma rotação mais compacta do tronco à medida que a altura do avatar diminui. O perfil de altura mínima e porte robusto passou nas dez amostras de preparação, com folga de 173–351 mm antes da carga, contra seis casos acima de 360 mm na configuração anterior. Os dois ensaios passaram nos dez apoios medidos em relação à quadra. O perfil padrão manteve dez contatos válidos e o perfil baixo robusto ainda falhou nos dez contatos. A imagem de preparação foi renderizada e conferida.

A preparação compacta do smash agora coordena extensão das pernas e elevação do ombro em avatares baixos. Com a elevação da pelve limitada a 95 mm, os três perfis ensaiados passaram nos dez apoios. O perfil baixo robusto acertou oito de dez contatos, o baixo esguio acertou quatro e o padrão manteve dez. O limite experimental mais alto recuperou os dois contatos altos do robusto, mas perdeu apoio, e foi descartado. A captura lateral do contato central do robusto mostra a bola junto às cordas. Falta recuperar as bolas altas em ambos os portes e as posições lateral e à frente no esguio, além de verificar o novo movimento em LAN.

A transferência de peso do smash dos avatares baixos agora acompanha a abertura lateral e o alcance à frente, com maior elevação do ombro. O porte esguio passou de quatro para oito dos dez contatos, recuperando as duas posições laterais e as duas à frente. O robusto manteve oito. Os dois portes passaram em todos os apoios com 7 mm de avanço adicional máximo da pelve. Um avanço maior prejudicou o apoio e foi descartado. A captura renderizada mostra a bola junto às cordas na posição lateral do esguio. A bola alta segue falhando dos dois lados nos dois portes.

Nas bolas mais altas, a inclinação do tronco e a elevação do ombro aumentam gradualmente com a demanda de alcance dos avatares baixos. O robusto passou nos dez contatos e nos dez apoios, incluindo os dois smashes altos que falhavam. Foi conferida a captura lateral de um dos impactos. O esguio passou em todos os apoios e manteve oito contatos, com as duas bolas altas ainda fora das cordas. As tentativas de elevar mais a pelve e os calcanhares foram retiradas por perder apoio no robusto.

A revisão 021c708c passou no teste LAN direto com o perfil baixo e robusto aplicado pelo verificador em ambos os processos após abrir a partida. No smash a 1,78 m, o centro da bola ficou a 120,9 mm das cordas no host e 125,8 mm no convidado, para raio de 120 mm. A bola exibida no convidado coincidiu com o ponto do impacto e avançou 11,23 m em 40 passos. A captura sem rastro foi inspecionada. O ensaio testa a pose e a trajetória em rede local, com perfil sintético aplicado dos dois lados, sem validar envio do perfil ou descarte de pacotes. No baixo esguio, reposicionar mais o ombro, visar a ponta das cordas e ampliar o conjunto de ângulos não recuperou as duas bolas altas. Os experimentos foram retirados.

O teste de transmissão do perfil baixo robusto foi executado com dois diretórios temporários. O perfil foi salvo no próprio processo do anfitrião antes de abrir a sala, pelo mesmo mecanismo de persistência do jogo. O convidado começou com perfil padrão. A nova opção do verificador confirmou as proporções do anfitrião nos dois modelos após iniciar a partida. Sob atraso de 40 a 80 ms por sentido e 48 descartes, o anfitrião passou com distância de 120,5 mm às cordas. No convidado, a bola ficou fora da área útil das cordas e o teste encerrou antes da captura. Esse caso confirma a transmissão e aplicação do perfil e reproduz uma falha de sincronização do contato sob perda de pacotes.

No reteste do perfil baixo robusto com 47 descartes, apresentar o quadro de contato completo no convidado mesmo quando o relógio da pose recebida já havia avançado não recuperou o contato. O anfitrião passou e o convidado projetou a bola fora das cordas. Com um ajuste adicional que reinicializava a pose de corpo no contato, o ensaio seguinte falhou antes no próprio anfitrião e não verificou a hipótese. Ambos os experimentos foram retirados. O verificador agora imprime a posição local do contato, os relógios da pose e a distância à borda das cordas nas falhas, para separar variação da jogada preparada de erro de apresentação no convidado.

No ensaio de referência, a posição local da bola no convidado coincidiu com a jogada preparada, mas o relógio do gesto já estava em 0,33 s e a distância às cordas subiu a 247,6 mm. A apresentação agora recompõe a pose de corpo no quadro de contato recebido e aplica o encaixe da raquete nessa mesma pose, inclusive quando há vários passos físicos por desenho. Depois, retoma o acompanhamento atualizado pela rede. Com o perfil baixo robusto transmitido na abertura, atraso de 40 a 80 ms por sentido e 42 descartes, o anfitrião mediu 120,4 mm e o convidado 121,9 mm para raio de 120 mm. A bola desenhada coincidiu com o impacto, avançou 12,08 m nos 40 passos seguintes e a captura sem rastro mostra o contato. Passaram também os cinco testes do gdUnit4 na pasta de tênis. Falta quantificar a continuidade ao redor do quadro recomposto em uma sequência renderizada sem pausa e recuperar o contato alto do perfil esguio.

O smash com perfil baixo robusto transmitido também passou na sequência renderizada sem pausa após e09624a8, com 55 descartes e atraso de 40 a 80 ms por sentido. O convidado mediu 121,9 mm das cordas para raio de 120 mm e desvio zero da posição de contato. A sequência registra a posição do cabo e sua direção. Nos 12 quadros, o maior deslocamento do cabo foi de 24,6 mm entre amostras e a maior rotação do eixo foi de 2,2°. A bola avançou sem recuar, com duas posições consecutivas repetidas e um avanço inicial de 0,939 m entre os quadros 0 e 1. Os quadros documentam o contato e os primeiros momentos do acompanhamento. A captura começa no contato e não mede a transição da preparação para o impacto.

O verificador guarda as últimas 12 amostras da raquete do anfitrião vistas pelo convidado antes de reconhecer o smash. Em nova execução com perda e atraso, o contato passou com 121,9 mm para raio de 120 mm e posição da bola coincidente. Foram descartados 47 datagramas. Entre a última amostra antes do evento e a do contato, separadas por 17 ms de relógio, o cabo mudou 163 mm de posição e cerca de 35° de orientação. As amostras são coletadas no cliente antes do desenho, enquanto as capturas anteriores começavam no impacto. O salto fica concentrado na entrada da pose de contato e ainda precisa de correção.

Uma pose experimental trouxe a mão para dentro e mudou a inclinação da raquete durante a preparação do smash alto. Passou no contato dos dois ensaios LAN, mas a transição variou entre 140 e 412 mm de deslocamento do cabo. Com carga completa na verificação local, a raquete afastou-se da bola de 186 para 396 mm. A pose foi retirada e agora o verificador aplica também após a carga a tolerância de 360 mm que já usava antes da carga. As dez amostras do perfil baixo robusto passaram na configuração restaurada.

Na preparação do smash em LAN, o convidado usa a posição projetada a partir do estado de rede mais recente, limitada a um intervalo de atualização. Em dois ensaios renderizados com o perfil baixo robusto transmitido, houve 52 e 44 descartes. O contato passou com 113,7 e 121,9 mm para raio de 120 mm, com desvio zero da posição de impacto. A transição para o impacto mediu 103 mm e 28,4° em 12 ms e 94 mm e 18,3° em 17 ms. Na referência anterior, um ensaio mediu 163 mm e 34,6° em 17 ms. A variação entre rodadas impede atribuir toda a diferença ao ajuste. Ainda há salto residual. Os cinco testes da pasta de tênis passaram no gdUnit4.

A extensão do smash agora adapta a pose ao comprimento do braço, além da altura. No porte mínimo, os perfis de altura 0 e -0,5 passaram nos dez contatos e dez apoios, contra dois e oito contatos válidos, respectivamente, na versão anterior. Reduzir a projeção da pelve nas bolas à frente preservou o apoio nos perfis que recebem a correção pelo comprimento do braço. O padrão passou nos dez contatos e foi conferida a captura lateral do smash alto no esguio de altura média. No esguio em altura -0,8 e -1, as duas bolas mais altas permanecem abertas. A inclinação adicional isolada para o perfil mínimo foi testada e retirada.

Uma elevação localizada da articulação do ombro, modulada pela altura da bola, extensão do gesto e comprimento do braço, recuperou os smashes altos restantes na quadra local. Com porte mínimo, as alturas -1 e -0,8 passaram em todos os dez contatos e apoios. No caso -1, o centro da bola alta ficou a 114,5 mm das cordas para raio de 120 mm. O baixo robusto também passou nos dez contatos e apoios. O esqueleto atual não tem clavícula separada. A adaptação move a origem do braço sem alongar o braço ou o antebraço, e retorna à origem de repouso fora do gesto. Foram conferidas capturas de frente e de lado; ainda falta a validação em sequência de jogo e LAN para o esguio.

O smash alto do perfil de altura e porte mínimos passou em LAN com a revisão d358dbff. O anfitrião salvou o perfil no próprio processo antes de abrir a sala. A nova opção do verificador confirmou a escala transmitida nos dois modelos. Após a abertura, o intermediário aplicou atraso de 40 a 80 ms por sentido e descartou 29 datagramas. As distâncias às cordas foram 114,3 mm no anfitrião e 121,3 mm no convidado, para raio de 120 mm. A posição exibida da bola coincidiu com a do impacto e a trajetória avançou 10,4 m nos 40 passos seguintes. A captura congelada sem rastro foi conferida. Esta execução cobre o quadro de contato, com a continuidade completa da entrada da pose ainda em aberto.

A sequência sem pausa do esguio em 2a333e77 passou com 47 descartes. O convidado manteve a bola no ponto de impacto, com 121,3 mm às cordas para raio de 120 mm. Entre a última amostra de preparação e o contato, o cabo deslocou 85,8 mm e mudou 24,1° em 21 ms. Na sequência de 12 quadros após o contato, o maior passo do cabo foi de 62,3 mm e o maior giro de 6,6°. A bola avançou em todos os quadros, com maior intervalo espacial de 0,814 m. Os quadros arquivados mostram a raquete descendo no acompanhamento. O salto na entrada ainda é maior que os passos da recuperação.

A regressão integrada da revisão 2a333e77 executou os 448 casos em 53 suítes do gdUnit4 com Godot 4.7.2 e perfil temporário. Terminou em 72,082 s com código zero, sem erros, falhas, casos instáveis, ignorados ou objetos órfãos. A suíte rodou em modo headless e complementa as capturas renderizadas.

A nova combinação de opções do verificador, --controles --reta, mede a arrancada com os mesmos comandos do jogador. A tentativa de avançar a fase inicial no ensaio de velocidade constante reduziu a folga de 225 para 211 mm, mas a captura ainda mostrou os pés atrás da bola com os joelhos dobrados e a fase foi retirada. Na corrida acionada pelo controle em reta, o primeiro toque teve 75,3 mm de folga e os cinco seguintes tiveram 116–120 mm. Foram amostrados 220 quadros entre trote e corrida sem vértices dentro da esfera. A captura do primeiro toque foi conferida. Num ensaio headless adicional, o primeiro toque ocorreu a 5,13 m/s enquanto o atleta ainda acelerava, mesmo com o sprint pressionado. A partir do segundo toque, o atleta estava a 7,97 m/s nesse perfil. Os números do ensaio com velocidade constante continuam úteis para a entrada em posse já correndo.
