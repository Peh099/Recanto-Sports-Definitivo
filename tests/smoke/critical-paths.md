# Smoke Test: Critical Paths

**Purpose**: Run these checks in under 15 minutes before any QA hand-off.
**Run via**: `/smoke-check` (which reads this file)
**Update**: Add new entries when new core systems are implemented.

## Core Stability (always run)

1. Game launches through the intro to the main menu without crash
2. Jogar → Basquete and Jogar → Tênis each start a local match against bots
3. Perfil, Inventário and Loja open from the top bar and Esc/Voltar returns to the menu

## Core Mechanic

4. Basquete: move, dribble, pass, shoot with charge and score; the score and the 24 s clock update
5. Basquete: Selva — the vine can be grabbed and released; Quadra urbana — no houses cut or floating
6. Tênis: serve, rally and a point is awarded (0-15-30-40)

## Data Integrity

7. Finishing a match grants XP and credits; the values persist after restarting the game
8. A shop purchase and an athlete customization persist after restarting the game

## Network

9. LAN: one machine hosts basketball, another joins, and both see the same score

## Performance

10. No visible frame rate drops during a 3×3 basketball match (60fps target)
11. No memory growth over 5 minutes of play
