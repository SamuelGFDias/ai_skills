# Custo de energia em R$ e tarifa brasileira

Levantado em 2026-12-18 no Home Assistant 2026.12.2 (Container), com conferência adversarial das afirmações. Versões e issues mudam: reconfira na fonte antes de decidir.

## Custo de energia de um aparelho só com ajudantes nativos (HA 2026.12)

- **Painel de Energia não tem custo por aparelho**: `device_consumption` aceita só `stat_consumption`, `stat_rate`, `name`, `included_in_stat`. Sensor de custo (`<sensor>_cost`, monetary/total, oculto, unidade = moeda do HA, zera a cada reinício) só nasce para fontes `grid`, `gas`, `water` com `entity_energy_price` ou `number_energy_price`. Cadastrar um aparelho como `grid` faz o painel tratá-lo como a casa inteira.
- **Receita**: `input_number` (tarifa) -> `utility_meter` por período sobre o kWh acumulado -> sensor template `kWh × tarifa`.
- **input_number** (WebSocket `input_number/create`): `name`, `min`, `max` obrigatórios; `step` (padrão 1), `mode` (`box`|`slider`), `unit_of_measurement`, `icon`, `device_class`, `initial`. Sem `initial` nasce em `min` e restaura o último valor. `update`/`delete` usam `input_number_id`; o update exige `name`, `min`, `max` de novo.
- **utility_meter** (fluxo de um passo só; enviar já cria): `name`, `source`, `cycle` (`none`, `quarter-hourly`, `hourly`, `daily`, `weekly`, `monthly`, `bimonthly`, `quarterly`, `yearly`), `offset` (0 a 27 dias), `tariffs` ([]), `net_consumption`, `delta_values`, `periodically_resetting`, `always_available`.
  - Contador `total_increasing` que nunca zera: `net_consumption=false`, `delta_values=false`, `periodically_resetting=false` (recupera o consumo de quando a origem ficou indisponível), `always_available=true`.
  - `weekly`: `offset` 0 = segunda 00:00, 6 = domingo 00:00. `monthly`: zera no dia `offset+1`.
  - Fica `unknown` até a primeira mudança da origem. Semear o período: `utility_meter.calibrate` (alvo: o sensor; `value`). O serviço só existe depois do primeiro medidor criado. "Período anterior" = atributo `last_period`.
- **template sensor** (fluxo: menu -> `next_step_id=sensor`): `name`, `state`, `device_class`, `state_class`, `unit_of_measurement`, `device_id`, `additional_options.availability`. Sem `last_reset` nem gatilho no fluxo.
  - `monetary`: unidade livre no backend, mas usar o código ISO (`BRL`) para o frontend formatar como moeda. State class válido: só `total`; para custo de período que zera, não definir state_class.
  - Para ficar `unavailable`, usar o template de disponibilidade; devolver texto num sensor numérico vira `unknown` com erro no log.
- **entity_id**: ajudante ligado a um aparelho recebe o nome do aparelho (e da área, se houver) como prefixo. Conferir o id criado antes de referenciá-lo em templates.
- **Moeda**: `GET /api/config` -> `currency`; alterar com WebSocket `config/core/update` `{"currency":"<ISO 4217>"}`.
- **Cartões**: campo de digitar = cartão `entities` com `input_number` em `mode: box`. Feature de tile `numeric-input` (`style: buttons|slider`) não permite digitar.
- **Shell**: payload com Jinja tem aspas simples; gravar em arquivo e passar com `--data "$(cat arquivo.json)"`.

## Tarifa de energia (Brasil) no Home Assistant

**Dados abertos da ANEEL (CKAN, sem chave)**
- Endpoint: `https://dadosabertos.aneel.gov.br/api/3/action/datastore_search` com `resource_id`, `filters` (JSON), `sort`, `limit`, `fields`. O `datastore_search_sql` foi desligado em 2026 (HTTP 400 "Action name not known").
- Tarifas homologadas: recurso `fcf2906c-7c32-4b9b-a637-054e7a5234f4`. Campos: `SigAgente`, `DscSubGrupo`, `DscModalidadeTarifaria`, `DscBaseTarifaria`, `DscClasse`, `DscSubClasse`, `DscDetalhe`, `DatInicioVigencia`, `DatFimVigencia`, `VlrTUSD`, `VlrTE`, `DscREH`.
- Residencial comum: `DscSubGrupo=B1`, `DscModalidadeTarifaria=Convencional`, `DscBaseTarifaria=Tarifa de Aplicação`, `DscClasse=Residencial`, `DscSubClasse=Residencial`, `DscDetalhe=Não se aplica` (o detalhe `SCEE` é geração distribuída).
- Bandeira do mês: recurso `0591b8f6-fe54-437b-b72b-1aa2efd46e42` (`DatCompetencia`, `NomBandeiraAcionada`, `VlrAdicionalBandeira`).
- Valores em **R$/MWh, texto com vírgula decimal** (`731,72`, `,00`): trocar vírgula por ponto e dividir por 1000.
- Pegar o registro cuja vigência contém hoje, não o de início mais recente: a resolução sai dias antes de valer.

**Preço efetivo**
- A tarifa da ANEEL não inclui ICMS, PIS/COFINS, iluminação pública nem bandeira.
- Tributos "por dentro": `preço = (TE + TUSD + bandeira) ÷ (1 − ICMS − PIS − COFINS)`. Na prática a conta fica 28% a 41% acima do valor da ANEEL.
- Método robusto: `tarifa efetiva = soma das linhas de energia com tributos ÷ kWh faturados`, sem iluminação pública, multas, juros e parcelamentos. Guardar num `input_number` e usar um fator (efetiva ÷ ANEEL) para estimar entre contas.

**Home Assistant**
- Entidade de preço do painel de Energia: estado numérico e unidade terminada em `/kWh` (ex.: `BRL/kWh`). O custo só é calculado para fonte de rede.
- Sensor `rest` aceita `params`, `scan_interval`, `timeout`, `value_template`, `json_attributes_path`; fica indisponível quando a fonte falha.

**Avaliar integração da comunidade (somente leitura)**
1. `gh api repos/<dono>/<repo>` + `/releases`, `/tags`, `/issues?state=all`, `/compare/<tag>...<branch>`.
2. Baixar o tarball da tag para o rascunho, ler tudo, listar hosts (`grep -o 'https\?://'`) e procurar `eval|exec|subprocess|importlib|pickle|open(`.
3. Conferir se a fonte real é a que o README diz: a nota do release pode revelar um intermediário.
4. Fixar pelo **commit** da tag (`/archive/<sha>.tar.gz`), não pelo nome da tag.
5. Testar sem tocar na produção: `docker run --rm --user <uid> -v <rascunho>/config:/config --entrypoint python3 <mesma imagem> script.py`, com um script que cria `HomeAssistant`, chama `bootstrap.async_load_base_functionality`, sobe `network` e percorre `hass.config_entries.flow.async_init/async_configure`. Mostra campos do fluxo, entity_ids reais e avisos.
6. Marketplace nativo (2026.11+): repositório fora do catálogo exige GitHub conectado; comandos `marketplace/repositories/add {repository, category}` e `marketplace/repository/install {repository: <id>, version}`.

## Correções dos verificadores

- `hactl helper create` cria todos os ajudantes deste desenho (`input_number`, `utility_meter`, `template --menu sensor`) e devolve o `entity_id`; confira os ids dos medidores antes de escrever os templates.
- O dia de virada do medidor mensal (`offset`) só se define na criação: pergunte o dia de leitura da conta antes, ou o custo do mês não bate com a fatura.
- `utility_meter.calibrate` semeia o período corrente; a semente do dia só vale até a meia-noite.
- Se o contador total do aparelho algum dia reportar 0 e voltar, o medidor soma o total inteiro: confira o histórico depois de alguns dias.
- Passo `0.00001` no `input_number` permite digitar a tarifa com as casas da fatura.
- A tarifa da ANEEL vem sem impostos e fica cerca de 22% a 29% abaixo do que a conta cobra por kWh (alíquotas não conferidas em fonte primária). O valor que vale é o da conta: linhas de energia com tributos divididas pelos kWh, sem iluminação pública, multas e parcelamentos.
