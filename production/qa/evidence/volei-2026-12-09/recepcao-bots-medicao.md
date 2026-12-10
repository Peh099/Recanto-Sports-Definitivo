# Vôlei — recepção dos bots, antes e depois (2026-12-09)

Ferramenta: `tools/medir_volei_recepcao.gd` (headless, dificuldade normal, 3 sementes × 1200 s cada).
"Recebida" = o time tocou na bola que cruzou a rede e ia cair dentro.

- **jogo bots**: partida só de bots, mira dos próprios bots.
- **livre humano**: um jogador humano PARADO no time 0 (pior caso); cada ataque/saque é
  redirecionado para um ponto sorteado da quadra com força sorteada (como um jogador);
  conta só o time 0 e só bolas que caem a mais de 1,5 m do jogador.

```
cenario                             antes           depois
2x2 jogo bots ataque         384/511  75%     486/572  85%
2x2 jogo bots outra            57/59  97%       70/70 100%
2x2 jogo bots saque          247/247 100%     217/217 100%
2x2 jogo bots total          688/817  84%     773/859  90%
2x2 livre humano ataque        31/66  47%       47/72  65%
2x2 livre humano outra           1/6  17%         4/4 100%
2x2 livre humano saque        67/158  42%     107/162  66%
2x2 livre humano total        99/230  43%     158/238  66%
3x3 jogo bots ataque         545/644  85%     623/673  93%
3x3 jogo bots outra            53/53 100%       67/67 100%
3x3 jogo bots saque          202/202 100%     176/176 100%
3x3 jogo bots total          800/899  89%     866/916  95%
3x3 livre humano ataque        23/37  62%       54/70  77%
3x3 livre humano outra           1/1 100%         3/6  50%
3x3 livre humano saque       109/157  69%     132/161  82%
3x3 livre humano total       133/195  68%     189/237  80%
```

Mudanças: receptor escolhido por tempo de chegada (bot no ar conta o tempo até pousar);
a bola só é "do jogador" se ele está perto (1,6 m) ou correndo para ela, senão vale +1 m para ele;
o bot que já vai na bola fica com ela (0,6 m); cada ataque rival tem leitura sorteada
(fácil 0,2–0,5 s, normal 0,08–0,34 s, difícil 0,02–0,2 s) antes de reagir.
