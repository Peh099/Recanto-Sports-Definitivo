# GAMATECH — Manual de Identidade Visual

![Logotipo GAMATECH](gamatech.svg)

**Versão:** 1.0 · Proposta de identidade visual

## 1. Conceito da marca

A GAMATECH adota uma identidade minimalista, geométrica e tecnológica, com foco em clareza, inovação e precisão. O contraste entre branco, verde e preto estabelece uma linguagem visual reconhecível.

- **GAMA:** branco, associado à clareza e simplicidade.
- **TECH:** verde vibrante, associado à inovação e evolução.
- **Símbolo:** letra G geométrica com detalhe verde diagonal, sugerindo movimento.
- **Separador:** linha vertical verde entre símbolo e nome.

### Personalidade

Moderna, objetiva, profissional, dinâmica e minimalista.

## 2. Logotipo

| Versão | Arquivo | Aplicação |
| --- | --- | --- |
| Principal | [SVG com fundo escuro](gamatech.svg) | Apresentações, banners e comunicação institucional |
| Transparente | [SVG transparente](gamatech-transparente.svg) | Interfaces e materiais com fundo escuro |

### Regras de utilização

- Preservar proporções, geometria e cores originais.
- Manter uma área livre ao redor da marca equivalente a pelo menos metade da altura das letras.
- Preferir fundos escuros e uniformes.
- Como referência inicial, utilizar largura mínima de 200 px para a assinatura completa e validar a legibilidade em cada aplicação.
- Para favicons e avatares pequenos, utilizar apenas o símbolo G após preparar uma versão isolada.
- Não esticar, girar, aplicar sombras, contornos, gradientes ou alterar a ordem das cores.
- Não utilizar a versão branca sobre fundo branco ou claro. Uma versão específica para fundos claros deverá ser desenvolvida.

## 3. Paleta de cores

As três cores principais correspondem aos valores utilizados no SVG. As cores auxiliares são propostas para aplicações digitais.

| Cor | HEX | RGB | Uso |
| --- | --- | --- | --- |
| Verde GAMATECH | `#16ED00` | 22, 237, 0 | TECH, destaques e ações principais |
| Branco | `#FFFFFF` | 255, 255, 255 | GAMA, títulos e textos principais |
| Preto carvão | `#09090B` | 9, 9, 11 | Fundo institucional |
| Grafite | `#18181B` | 24, 24, 27 | Cards e superfícies |
| Cinza estrutural | `#27272A` | 39, 39, 42 | Bordas e divisores |
| Cinza secundário | `#A1A1AA` | 161, 161, 170 | Textos secundários em fundo escuro |
| Verde hover | `#12D600` | 18, 214, 0 | Interação de botões principais |

### Distribuição sugerida

- 70%: fundos escuros e superfícies neutras.
- 20%: branco e cinzas.
- 10%: verde de destaque.

O verde deve funcionar como ponto de atenção, não como preenchimento dominante. Em botões verdes, utilizar texto escuro para garantir contraste. Não depender apenas da cor para comunicar estados ou erros.

## 4. Tipografia

A tipografia do logotipo é geométrica e personalizada em caminhos vetoriais. As famílias abaixo são sugestões complementares, não uma identificação da fonte original.

| Finalidade | Família | Peso |
| --- | --- | --- |
| Títulos institucionais | Space Grotesk | 600–700 |
| Interfaces e textos | Inter | 400–600 |
| Código e dados técnicos | JetBrains Mono | 400–500 |

### Hierarquia digital

| Elemento | Tamanho de referência | Peso |
| --- | --- | --- |
| H1 | 40 px | 700 |
| H2 | 28 px | 600 |
| H3 | 20 px | 600 |
| Corpo | 16 px | 400 |
| Texto auxiliar | 14 px | 400 |

## 5. Linguagem gráfica

- Formas geométricas simples e cortes diagonais inspirados no símbolo.
- Ícones lineares, consistentes e com poucos detalhes.
- Espaçamento generoso, alinhamento preciso e hierarquia clara.
- Superfícies planas, sem excesso de efeitos neon, brilho ou elementos decorativos.
- Fotografias e ilustrações com tratamento sóbrio e contraste controlado.

## 6. Design system — aplicações digitais

### Tokens CSS

```css
:root {
  color-scheme: dark;
  --gt-brand: #16ED00;
  --gt-brand-hover: #12D600;
  --gt-background: #09090B;
  --gt-surface: #18181B;
  --gt-border: #27272A;
  --gt-text: #FFFFFF;
  --gt-text-muted: #A1A1AA;
  --gt-on-brand: #09090B;

  --gt-font-heading: 'Space Grotesk', sans-serif;
  --gt-font-body: 'Inter', sans-serif;
  --gt-font-code: 'JetBrains Mono', monospace;

  --gt-radius-sm: 4px;
  --gt-radius-md: 8px;
  --gt-radius-lg: 12px;
  --gt-space-unit: 4px;
}

.gt-button-primary {
  background: var(--gt-brand);
  color: var(--gt-on-brand);
  border: 1px solid transparent;
  border-radius: var(--gt-radius-md);
  padding: 12px 20px;
  font-family: var(--gt-font-body);
  font-weight: 600;
  cursor: pointer;
}

.gt-button-primary:hover {
  background: var(--gt-brand-hover);
}

.gt-button-primary:focus-visible {
  outline: 2px solid var(--gt-brand);
  outline-offset: 4px;
}
```

### Componentes

| Componente | Diretriz |
| --- | --- |
| Botão primário | Verde com texto preto |
| Botão secundário | Fundo neutro, borda visível e texto branco |
| Cards | Grafite, borda discreta e raio de 8–12 px |
| Navegação | Fundo escuro, item ativo com destaque verde e indicador adicional |
| Inputs | Fundo grafite, rótulo visível e foco destacado |
| Animações | Transições discretas de 150–250 ms; respeitar `prefers-reduced-motion` |

## 7. Tom de voz

Comunicação direta, clara, confiante e profissional. Priorizar benefícios concretos, evitar jargões desnecessários e promessas exageradas.

**Sugestão de slogan (não oficial):** Tecnologia que impulsiona a evolução.

## 8. Aplicações da marca

- Sites institucionais e landing pages.
- Sistemas web, aplicativos e dashboards.
- Redes sociais e avatares.
- Apresentações comerciais e documentos.
- Assinaturas de e-mail e materiais institucionais.

## 9. Checklist de consistência

- [ ] GAMA em branco e TECH em verde na versão principal.
- [ ] Proporções do logotipo preservadas.
- [ ] Contraste e legibilidade adequados.
- [ ] Tipografia e espaçamento consistentes.
- [ ] Verde utilizado com moderação.
- [ ] Interface responsiva e acessível.

## 10. Arquivos da identidade

```text
GAMATECH/
├── GAMATECH-identidade-visual.md
├── gamatech.svg
└── gamatech-transparente.svg
```

> Este manual é uma proposta inicial. Tipografia complementar, slogan, dimensões mínimas e regras de aplicação devem ser validados antes de sua adoção definitiva. Os SVGs são reconstruções vetoriais da imagem original e podem apresentar diferenças de desenho.
