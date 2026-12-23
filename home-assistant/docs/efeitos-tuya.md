# Efeitos de luz em lâmpadas Tuya (esmaecer, piscar, oscilação de cores)

Regras gerais estão no `SKILL.md`. Vale para lâmpadas Tuya RGB+branco no LocalTuya (categoria `dj`, DPs 20-25).
Os valores desta casa (lâmpadas, onde fica o pacote e o cartão) estão no README do projeto da casa, não aqui.

## Comportamento esperado (aprovado pelo usuário)

- **Igual ao app da Tuya/Positivo:** a lâmpada roda o efeito sozinha, liso, pela cena do firmware. O HA só manda a
  cena e depois só espera o pedido de parar. Nada de mandar degraus de brilho ou cor pelo HA: a lâmpada não aceita
  `transition` e qualquer passo a passo fica aos saltos.
- **Esmaecer:** a cor passa de uma para a outra em gradiente, brilho cheio, sem parada no fim de cada troca.
- **Piscar:** troca seca entre as cores, na mesma velocidade.
- **Várias lâmpadas (oscilação):** cada uma começa numa cor diferente (a lâmpada 1 na cor 1, a 2 na cor 2...),
  todas na mesma velocidade. Ex.: duas lâmpadas com verde e vermelho ficam sempre em cores opostas. Ordem das
  demais cores: a mesma sequência defasada, ou sorteada por lâmpada.
- Ao parar, a lâmpada sai da cena (volta ao modo cor).

## A cena do firmware (DP 25, `scene_data_v2`)

O modo de trabalho é o DP 21 (`white`, `colour`, `scene`, `music`). A cena vai no DP 25, em hexadecimal na rede
local (a nuvem mostra o mesmo conteúdo em JSON):

```
id da cena (1 byte), depois até 8 passos de 13 bytes:
velocidade (1) | velocidade (1) | modo (01 pular, 02 gradiente; 00 fixo)
| matiz (2, 0-360) | saturação (2, 0-1000) | brilho (2, 0-1000) | brilho branco (2) | temp. branco (2)
```

Exemplo, esmaecer verde → vermelho na velocidade 85: `28` + `555502007803e803e800000000` + `555502000003e803e800000000`.
Mandar `{"20": true, "21": "scene", "25": "<hex>"}` de uma vez pelo `localtuya.set_dp` (o `device_id` é o id Tuya,
o identificador `local_<id>` do aparelho no registro).

**Medido olhando as lâmpadas:**
- Os dois primeiros bytes de cada passo são **velocidade, não tempo: 1 é o mais lento, 100 o mais rápido**. O app
  põe o mesmo valor nos dois bytes de todos os passos, e é isso que dá o efeito liso.
- Pôr 1 num passo achando que é "instantâneo" cria uma parada longa naquele passo. Passo de salto no meio de uma
  cena de gradiente também trava. Use um modo só por cena.
- Descer o brilho até ~1% faz parecer que a lâmpada apagou e ficou parada no escuro: o olho quase não vê nada
  entre 1% e 5%.
- A Tuya não documenta quanto tempo cada velocidade dá. Para oferecer duração em ms, meça com o usuário olhando e
  guarde uma tabela de calibração (velocidade → ms por troca) num lugar só.

## Pelo CLI

```bash
hactl efeito esmaecer <luz1> <luz2> -c verde,vermelho --ms 1000      # a luz1 começa verde, a luz2 vermelha
hactl efeito piscar <luzes...> -c vermelho,azul,verde --aleatoria   # cada uma sorteia a ordem das demais
hactl efeito esmaecer <luz> -c "0,1000,1000;240,1000,1000" -v 85    # cores em h,s,v e velocidade direta
hactl efeito parar <luzes...>
```

Cores com nome: vermelho, laranja, amarelo, verde, ciano, azul, roxo, rosa, branco, apagado (mínimo aceso).
O `--ms` vira velocidade pela tabela `CALIBRACAO` em `hactl/core/tuya_cena.py`. Os DPs mudam com `--dp-cena`,
`--dp-modo` e `--dp-liga`.

## Armadilhas

- **"set to unsupported color mode brightness"** no log: a lâmpada está numa cena (posta pelo app ou por `set_dp`)
  e a entidade do LocalTuya não tem o DP de cena configurado. O HA passa a recusar o estado dela. Configure o DP 25
  como `scene` na entidade (com `scene_values` próprios, a lista de efeitos fica com nomes em português) e inclua
  um valor `scene` → "Outra cena" para cenas que vieram de fora.
- Mudar a configuração de entidades do LocalTuya editando `.storage/core.config_entries` só com o HA parado, e com
  cópia antes. O fluxo de opções da interface é o caminho sem parada.
- Em script do HA: os `default` dos `fields` só valem na interface. Chamado por serviço, o campo vem indefinido,
  então trate na variável.
- Em `variables` de script, listas escritas em YAML perdem os zeros (`[0, 100]` vira `[100]`). Ponha tabelas com
  zero dentro do template Jinja.
- Template que devolve lista precisa de `{%-`/`{{-` para não sobrar espaço; senão o HA lê como texto.
- O app da Tuya fala com a lâmpada pela rede local. Com o HA conectado, feche o app ou outros clientes locais.

## Modo música (DP 27 `music_data`, DP 28 `control_data`)

A lâmpada não escuta nada: no app, quem ouve é o microfone do celular, que analisa o som e manda cor e brilho em
tempo real pelo DP 28 (`control_data`, muda sem gravar) ou DP 27. Para imitar pelo HA seria preciso uma fonte de
áudio analisada (microfone num aparelho, ou um player que exponha o volume ou a batida) e mandar o DP 28 várias
vezes por segundo. Sem fonte de áudio na casa, não dá para fazer. O DP 28 também serve para mudar cor sem a
transição padrão da lâmpada, se um dia for preciso.

## Cor guardada ao sair de uma cena (medido em 2026-12-20)

- Uma cena (DP 25) sobrescreve o modo (DP 21) e a lâmpada volta a ligar na última cor dela. Para devolver a cor de
  antes, guarde modo, brilho, temperatura e cor (DPs 21-24, atributos `raw_*` da entidade, que existem também com
  a lâmpada apagada) e restaure com `localtuya.set_dp`.
- O DP 21 tem de ir **sozinho e por último**. Junto dos outros, o 22/23 (brilho e temperatura) forçam o modo `white` e a
  cor guardada se perde. O DP 20 vai na mensagem dos DPs 22-24. Funciona com a lâmpada apagada: ela segue apagada.
- `service call` com JSON aninhado: use `--data`, não `campo=valor` (o valor vira texto e o serviço falha em silêncio).
