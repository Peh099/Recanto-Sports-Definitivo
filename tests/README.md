# Testes — Recanto Sports

**Test Framework**: GdUnit4 6.2.2 (em `addons/gdUnit4/`, versionado no repositório)
**Engine**: Godot 4.7.2

## Estrutura

```
tests/
  unit/          testes isolados de fórmulas, regras e lógica (uma pasta por sistema)
  integration/   testes entre sistemas e ida e volta de save/load
  smoke/         critical-paths.md — checagem manual de 15 minutos
production/qa/evidence/   capturas e registros de testes manuais
```

## Rodar

Rode o import antes, porque um clone novo não tem o cache `.godot/`:

```bash
godot --headless --path . --import
godot --headless -s -d --remote-debug tcp://127.0.0.1:0 res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests --ignoreHeadlessMode
```

Códigos de saída:
- **0**: tudo passou.
- **100**: algum teste falhou.
- **101**: tudo passou, mas algum nó vazou. É um aviso, não uma falha.
- **105**: um script de teste não compila.

`No test cases found` com exit 0 **não** é aprovação. As duas linhas `ERROR:` sobre a porta `127.0.0.1:0` são esperadas.

No editor, use o painel GdUnit4 (o plugin já está ativado em `project.godot`).

## Escrever um teste

- Arquivo `tests/unit/[sistema]/[sistema]_[recurso]_test.gd`, com `extends GdUnitTestSuite`.
- Funções `func test_[cenário]_[esperado]() -> void:`.
- Use `assert_that(...)`, `assert_bool(...)` etc. Para nós temporários, use `auto_free(...)`.
- Sem sementes aleatórias nem tempo real. Valores de ajuste fixos no teste, nunca lidos de `game/data/*.json`.

## Reinstalar o GdUnit4

1. Abra o Godot → Asset Store → procure "GdUnit4" → instale a versão 6.2.2.
2. Project → Project Settings → Plugins → GdUnit4 ✓
3. Reinicie o editor.
4. Confira que `res://addons/gdUnit4/bin/GdUnitCmdTool.gd` existe (U maiúsculo).

## CI

`.github/workflows/tests.yml` roda `tests/unit` e `tests/integration` a cada push e PR na `main`.
