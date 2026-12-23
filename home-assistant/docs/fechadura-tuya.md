# Fechadura Tuya Wi-Fi no Home Assistant

Levantado em 2026-12-18 no Home Assistant 2026.12.2 (Container), com conferência adversarial das afirmações. Versões e issues mudam: reconfira na fonte antes de decidir.

## Caminho que funcionou: leitura pela OpenAPI, sem integração de terceiros

- Fechadura Wi-Fi a bateria dorme: não aceita conexão local (LocalTuya, Tuya Local). O estado online da nuvem não diz se ela está acordada: conforme o cadastro do produto na Tuya, ela aparece quase sempre offline ou sempre online.
- Com o projeto da Tuya IoT Platform que já serve para baixar as chaves locais, `GET /v1.0/devices/{id}/logs?type=7` (serviço IoT Core) devolve bateria e cada abertura com horário, método (`unlock_fingerprint`, `unlock_card`, `unlock_password`...) e o número da credencial. Uma chamada a cada 5 minutos fica em ~8,6 mil por mês, dentro da franquia de teste (planejar por 26 mil, somada entre os projetos da conta).
- No HA: um script de biblioteca padrão dentro de `/config`, lido por um sensor `command_line` (YAML) com `json_attributes`, e sensores `template` para bateria, última abertura (`device_class: timestamp`) e quem abriu. Credenciais num arquivo 600 em `/config`, nunca em argumento.
- O status do aparelho guarda o ÚLTIMO valor de cada código para sempre (um `alarm_lock: low_battery` pode ter anos). Use os logs ou o campo `time` de `shadow/properties`, nunca o status cru, para saber quando algo aconteceu.
- `door-lock/open-logs`, `alarm-logs` e `temp-passwords` respondem `28841101 No permissions. This API is not subscribed` sem o serviço "Smart Lock Open Service".
- Abrir a porta pelo HA exige esse serviço (que também libera criar senha temporária e ligar abertura remota) e, em `jtmspro` Wi-Fi, costuma só funcionar na janela de pedido de abertura. Trate como decisão de segurança do usuário, com ele na porta para testar.

## Fechadura Tuya Wi-Fi (categorias jtmspro, jtmsbh, ms, mk, videolock) no Home Assistant

**Diagnóstico rápido (conferir na versão instalada, muda a cada release)**
- Core `tuya`: ver se a categoria tem chave nos dicionários `SENSORS`, `BINARY_SENSORS` e `EVENTS` de `homeassistant/components/tuya/*.py`. Categoria só em `const.py` = aparelho detectado, zero entidades. O core não tem plataforma `lock` (`PLATFORMS` em `const.py`).
- O pacote `tuya-device-handlers` pode já ter os wrappers (ex.: `IntegerUserIdEventWrapper`) sem o core usá-los; olhar os dois.
- Quirks próprios em `/config/tuya_quirks` (DeviceQuirk: `applies_to(product_id=...)`, `add_dpid_*`, `override_category`) redefinem DPs, mas não criam entidade para categoria fora dos dicionários.
- Entidades do core seguem `device.online`: enquanto a nuvem mostra a fechadura offline, elas ficam `unavailable`.

**Login**
- Core `tuya` e Xtend Tuya usam o mesmo fluxo: `user_code` (app Smart Life: Configurações > Conta e Segurança > Código do Usuário) + QR code escaneado no app. Sempre exige a pessoa no celular; o QR expira em minutos.
- Xtend Tuya tem um terceiro passo opcional `configure_api`: `no_openapi`, `country_code`, `endpoint`, `access_id`, `access_secret`, `username` (conta do app), `password` (senha do app). Só credencial da IoT Platform não basta.

**Xtend Tuya (azerty9971/xtend_tuya)**
- Funciona sem a integração oficial (traz todos os aparelhos da conta, o que duplica o que já estiver em integração local) ou ao lado dela.
- Cria `lock` quando o aparelho tem algum DP `unlock_*`, `lock_motor_state`, `closed_opened` etc.; bateria por `residual_electricity`; eventos por `alarm_lock` e `unlock_<método>`.
- Abrir e trancar só funciona com OpenAPI configurada (no modo só Sharing o comando retorna False). Exige "Smart Lock Open Service" no projeto IoT (Cloud > Cloud Services > Free Trial). Endpoints: `GET /v1.0/devices/{id}/door-lock/remote-unlocks`, `POST .../door-lock/password-ticket`, `POST /v1.0/smart-lock/devices/{id}/password-free/door-operate`, `POST /v1.0/devices/{id}/door-lock/password-free/open-door`.
- Sem OpenAPI = modo só leitura: bom primeiro passo para porta de casa.
- Acoplado aos internals do core tuya: fixar a versão e conferir o release antes de atualizar o HA.
- Ao avaliar para porta de casa: expõe o serviço `xtend_tuya.call_api` (proxy da OpenAPI), guarda a senha do app na config entry e altera `socket.getaddrinfo` do processo.

**Limites típicos**
- Fechadura Wi-Fi que dorme não aceita conexão local (tuya-local e localtuya não servem) e costuma só aceitar abertura remota durante um pedido iniciado no teclado ou campainha (DP `unlock_request`).
- A Tuya documenta que abrir sem senha exige o DP `remote_no_dp_key` ou `remote_no_pd_setkey`. A página da API de abertura escreve o segundo com as letras trocadas (`dp_setkey`); vale o nome da tabela de DPs, que é o que o aparelho informa.
- Serviços Free Trial da IoT Platform expiram e precisam de renovação.

**Instalar integração da comunidade em HA Container com versão fixa**
- Baixar `https://github.com/<dono>/<repo>/archive/<commit>.tar.gz` (commit da tag, que não muda), copiar `custom_components/<domínio>` para `config/custom_components/`, conferir `manifest.json` e reiniciar.
- A partir do HA 2026.11 o Marketplace nativo tem WebSocket: `marketplace/repositories/list`, `marketplace/repository/install` (`repository` = id, `version` = tag), `marketplace/info`. Exigem admin e o aviso aceito.

**Checagem de compatibilidade sem instalar**
- Extrair os imports da integração por AST e testar `importlib.import_module` e `hasattr` dentro do contêiner com `python -B`. Pega renomeações de símbolos do core antes do primeiro boot.

## Tuya OpenAPI para fechaduras (categorias ms, jtmspro, jtmsbh, mk, videolock)

**Leitura so com IoT Core**
- `GET /v2.0/cloud/thing/{id}/shadow/properties?codes=a,b` devolve `code, value, dp_id, time` por DP. Usar `time`: os codigos de evento ficam grudados no status.
- `GET /v1.0/devices/{id}/status`, `/specifications`, `/functions`; `GET /v1.0/devices/{id}/logs?type=7&start_time&end_time&size<=100&query_type=1` (pagina por `next_row_key`).
- tinytuya: `Cloud.getstatus`, `getdps`, `getdevicelog`, e `cloudrequest(url, action, post, query)` para qualquer caminho. Sem corpo o padrao e GET: passar `action='POST'`.

**API Smart Lock Open (servico de catalogo "Smart Lock Open Service", Free Trial)**
- Registros: `GET /v1.1/devices/{id}/door-lock/open-logs` e `/alarm-logs` (v1.0 e legado).
- Abrir: `POST /v1.0/devices/{id}/door-lock/password-ticket` -> `ticket_id` (curta duracao) -> `POST /v1.0/smart-lock/devices/{id}/password-free/door-operate {ticket_id, open:true|false}`; alternativa `POST /v1.0/devices/{id}/door-lock/password-free/open-door {ticket_id}`; v1.1 exige `channel_id` (controle de acesso).
- Checar antes `GET /v1.0/devices/{id}/door-lock/remote-unlocks` (`remoteUnlockWithoutPwd`, `open`).

**Codigos de status**
- Evento, valor = id local da credencial (0-999): `unlock_fingerprint`, `unlock_password`, `unlock_card`, `unlock_face`, `unlock_key`; `unlock_temporary`/`unlock_dynamic` = id da senha; `unlock_app` = id do membro.
- Evento Raw: `unlock_offline_pd`, `unlock_offline_clear`, `initiative_message`.
- Evento Enum: `alarm_lock` (wrong_finger, wrong_password, wrong_card, wrong_face, tongue_bad, too_hot, tongue_not_out, pry, key_in, power_off, shock, unclosed_time, low_battery, defense).
- Transitorio: `unlock_request` = contador regressivo do pedido de abertura; 0 = sem pedido.
- Estado: `residual_electricity` (0-100 %), `battery_state`, `lock_motor_state`, `closed_opened`.
- Comando/config Raw: `remote_no_pd_setkey` (define chave de abertura remota), `remote_no_dp_key` (abre/tranca + retorno).

**Plano Trial do IoT Core**
- Cerca de 26 mil chamadas + 68 mil mensagens/mes, 50 aparelhos, 10 controlaveis. Cota estourada: suspenso ate o dia 1. Trial: 1 mes, depois "Extend Trial Period" (ate 6 meses por vez, manual).
- Erros: 28841002 plano expirado; 28841004 cota Trial; 28841101/28841106 API nao assinada; 28841105 projeto nao autorizado; 1106 permission deny; 1108 uri path invalid; 1010/1011 token.
- Apos renovar, esperar ate 2 h; se persistir, limpar e reselecionar o data center do projeto.

**Tempo real**
- Message Service (Pulsar `pulsar+ssl://mqe.tuya<regiao>.com:7285/`, assinatura `{AccessId}-sub`, topico `{accessId}/out/event`). Envelope `{protocol, pv, t, data, sign}`; `data` = base64 + AES-ECB/GCM com `secret[8:24]`. Protocolo 4 = relato de DP legado (sem bizCode); 1000 = `devicePropertyMessage`; 20/1001 = online/offline. Filtrar por device_id para nao gastar mensagens.

**Armadilhas**
- Fechadura Wi-Fi comum dorme com o rádio desligado: só relata ao acordar, e a abertura remota só funciona com ela acordada, mesmo que a nuvem a mostre online. Consultar a nuvem não a acorda; a cada 5 min é suficiente.
- Credencial do projeto com o servico de fechadura = chave da porta. Conta de app liga em no maximo 2 projetos.

## Correções dos verificadores

- Xtend Tuya em modo só "Sharing" (`no_openapi`) não abre a porta pelo `lock.unlock`, mas guarda o token da conta Smart Life inteira e expõe o serviço `xtend_tuya.call_api`, que repassa chamadas arbitrárias a essa conta. Não é "sem credencial".
- Não há prova de que o modo só Sharing entregue os eventos de uma fechadura que dorme: trate como experimento com critério de saída.
- No fluxo do Xtend Tuya, escolha o endpoint explicitamente (o padrão vazio pode travar o envio); a entidade `lock` criada sem OpenAPI mostra "trancado" sempre.
- Remover a integração não revoga o token: revogue a autorização no app.
- Não fixe a lista de `codes` em `shadow/properties` antes de ler a especificação do aparelho: modelos da mesma categoria diferem (`residual_electricity` ou `battery_state`).
