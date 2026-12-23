# Painéis, cartões de terceiros, ajudantes e Energia

## Painéis (dashboards)

| Pedido | Comando |
|---|---|
| Listar ou criar | `hactl --json dashboard list`, `hactl dashboard create <url-com-hifen> "Título" --icon mdi:x` |
| Editar | `hactl --json dashboard show <url> > p.json`, editar, `hactl dashboard save <url> p.json --yes` |
| Apagar | `hactl dashboard delete <url> --yes` |

Versione o JSON do painel fora do HA. A ordem das seções se muda arrastando no modo de edição.

## Cartões de terceiros (recursos `custom:`)

| Pedido | Comando |
|---|---|
| Listar | `hactl --json resource list` |
| Registrar | `hactl resource add <url> [--type module\|css] [--no-version]` |
| Revalidar depois de trocar o arquivo | `hactl --json resource refresh` (todos) ou `resource refresh <id\|url>` |
| Remover | `hactl resource remove <id\|url> --yes` |

- **"Erro de configuração" num cartão `custom:` logo depois de instalar ou trocar** quase sempre é página antiga em cache naquele aparelho. O HA avisa os navegadores quando um painel muda, mas não quando um recurso é registrado ou trocado.
- Por isso o `resource add` grava a versão no endereço (`?v=<hash do arquivo>`), e depois de trocar o arquivo roda-se `resource refresh`. `--no-version` desliga isso. Registrar de novo um recurso que já existe só atualiza o endereço.
- O hash só é calculado para arquivo servido pelo próprio HA (`/local/...`). Endereço de fora, ou com parâmetro de outra ferramenta (o `hacstag` do HACS), fica como está.
- Aba que já estava aberta antes do registro precisa de um recarregamento; no aplicativo do celular, fechar e abrir.
- Cartão recolhível não é nativo: use o `custom:expander-card` (fork mantido do MelleD), com `expanded` para o estado inicial e `storage-id` para lembrar o último estado em cada aparelho. Os filhos ficam colados por padrão: use `child-margin-top: "12px"` com `expanded-gap: "0"`.

## Layout e armadilhas de painel

- No celular a coluna tem cerca de 400 px. KPIs em `grid` de 2 colunas (com 3, nome e valor são cortados). Cartões `entity` e `statistic` lado a lado ficam com o mesmo visual. Luz em uma linha por lâmpada, com `features_position: inline`.
- Botão para várias luzes: crie um ajudante de grupo (veja Ajudantes) e use um `tile` dele, em vez de um cartão `button` com serviço.
- O cartão `statistic` e o `recorder/statistic_during_period` devolvem um valor mesmo para período anterior ao primeiro registro do sensor (por exemplo "ontem" no dia da instalação). KPI por período só fica certo depois do primeiro período inteiro.
- Para conferir um painel num navegador sem digitar senha: gere um código de login de uso único (`/auth/login_flow` com `client_id` igual à URL do HA mais `/`, sem trocar pelo token), faça a página abrir `/?auth_callback=1&code=<código>&state=<base64 de {"hassUrl","clientId"}>` e, no fim, revogue a sessão com `hactl auth revoke`.

## Ajudantes

| Pedido | Comando |
|---|---|
| Listar | `hactl --json helper list` |
| Criar | `hactl --json helper create <dominio> [campo=valor...] [--data '<json>'] [--menu <opção>]` |
| Apagar | `hactl helper delete <entity_id\|entry_id> --yes` |

- Ajudantes simples são criados direto: `input_boolean`, `input_number`, `input_text`, `input_select`, `input_datetime`, `input_button`, `counter`, `timer`, `schedule`.
- Os demais (`group`, `history_stats`, `template`...) passam pelo fluxo de configuração. Se faltar campo obrigatório, o erro lista os campos do passo e nenhum fluxo fica aberto. `--menu` responde aos menus, por exemplo:
  `hactl helper create group --menu light name="Todas" 'entities=["<luz_a>","<luz_b>"]' hide_members=false`.

## Painel de Energia

| Pedido | Comando |
|---|---|
| Ver | `hactl --json energy show`, `hactl --json energy validate` |
| Aparelho no painel | `hactl --json energy add-device <sensor_kwh> --power <sensor_w> --name "X"` |
| Remover | `hactl --json energy remove-device <sensor_kwh>` |

O sensor de energia precisa ter `device_class: energy` e `state_class: total` ou `total_increasing`.
