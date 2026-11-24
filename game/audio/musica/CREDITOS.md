# Músicas — créditos e licença

## Trilha do jogo (original)

As faixas `eletrofunk_*.ogg` são **composições originais do projeto**, em estilo
eletrofunk (beat de funk com tamborzão, grave 808, palmas, atabaques, acordes,
melodia pentatônica e apito de baile). Foram geradas inteiramente em código por
`tools/musica/compor_eletrofunk.gd` — osciladores e ruído, **sem samples nem
material de terceiros** — e codificadas em OGG Vorbis (q6, 44,1 kHz) por
`tools/musica/compor_trilha.ps1`. Não há direito autoral de terceiros a liberar.

| Arquivo | Uso no jogo | BPM | Tom | Duração |
|---|---|---|---|---|
| eletrofunk_menu.ogg | Menu, perfil e abertura | 124 | Lá menor | 1:41 |
| eletrofunk_vestiario.ogg | Loja e inventário (funk melody chill: acordes com sétima, arpejos, bateria leve) | 100 | Ré menor | 2:05 |
| eletrofunk_basquete.ogg | Partida de basquete | 134 | Mi menor | 1:33 |
| eletrofunk_tenis.ogg | Partida de tênis | 128 | Dó maior | 1:38 |
| eletrofunk_volei.ogg | Partida de vôlei | 130 | Fá maior | 1:36 |
| eletrofunk_vitoria.ogg | Vinheta de vitória | 132 | Dó maior | 0:06 |
| eletrofunk_derrota.ogg | Vinheta de derrota | 92 | Lá menor | 0:05 |

Cada faixa em loop tem introdução, seções A/B/C, respiros com subida e viradas a
cada 8 compassos, e emenda o fim no começo sem corte. Todas saem por volta de
−16 LUFS com pico abaixo de −0,8 dBFS. Para mudar uma música, ajuste `SONGS` ou
`ARRANGEMENT` no compositor e rode o script de novo.

## Arquivo mantido para as ferramentas de cinema

| Arquivo | Uso | Original | Autor | Licença | Página |
|---|---|---|---|---|---|
| menu_house_groove.ogg | Só `tools/cinema/render_intro.ps1` (não toca no jogo) | beatloops01.wav | bretbernhoft | CC0 | https://opengameart.org/content/looping-beats |

As demais faixas CC0 de 2026-11-14 (vestiário, basquete, tênis, vitória) foram
substituídas pela trilha original e estão no histórico do git.
