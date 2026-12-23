# Pacotes da comunidade: o que vale e o que evitar

Levantado em 2026-12-18 no Home Assistant 2026.12.2 (Container), com conferência adversarial das afirmações. Versões e issues mudam: reconfira na fonte antes de decidir.

## Como instalar

- O HACS virou o **Marketplace** nativo no HA 2026.11 (Configurações > Marketplace). O script clássico do HACS não vale mais. Recursos de painel ficam em `/local/community/`.
- Em Container também dá para copiar `custom_components/<dominio>` de um commit fixo para `config/custom_components` e reiniciar. Fixe por commit e confira o hash: tag é mutável.
- Tudo da comunidade roda com acesso total ao HA e não é auditado. Leia para onde o código faz requisição antes de instalar.

## Integrações

| Integração | Veredito | Motivo |
|---|---|---|
| Powercalc (bramstroker) | instalar | estima W/kWh de luz sem medidor; o modo `linear` (potência mínima e máxima) serve a qualquer luz dimerizável |
| LocalTuya, fork xZetsubou | trocar para ele | o de rospogrigio parou em 2026-01 com 1600 issues |
| Tuya Local (make-all) | alternativa | perfis YAML por aparelho, mais bem tipado; migrar dá trabalho |
| Xtend Tuya (azerty9971) | só com cuidado | nuvem; ver `fechadura-tuya.md` |
| midea_ac_lan (wuwentao) | não trocar | mesma biblioteca do core `midea`; não resolve preset que o aparelho não declara |
| midea_ac_lan (georgezhao2010) | evitar | abandonado desde 2023 |
| Tarifas Energia Brasil (vodikus) | não como fonte de preço | a v1.2.0 lê um intermediário pessoal de código fechado, não a ANEEL; ver `energia-custo.md` |
| TP-Link/Mercusys Router (AlexandrErohin) | testar | MR30G não está na lista de modelos; `nmap_tracker` do core é o reserva |
| Spook (frenck) | opcional | aponta referências quebradas; muda bastante o comportamento |
| Adaptive Lighting | opcional | só ajuda com lâmpada que aceita temperatura de cor |
| Scheduler component | dispensar | o ajudante `schedule` nativo cobre |

Preset do ar que nunca pega: confira as capacidades que o aparelho declara antes de culpar a integração. A integração Midea lista os presets sem consultar; economia pode estar em outra entidade (ex.: `select` de limite de potência).

## Cartões e frontend

| Cartão | Veredito | Motivo |
|---|---|---|
| tile, heading, sections (nativos) | usar primeiro | cobrem luz, clima, features, seções automáticas |
| expander-card (MelleD) | manter | recolhível não é nativo |
| Mushroom, button-card | só se o tile ficar curto | maduros, mas redundantes hoje |
| apexcharts-card | fixar na v3.0.0 | a v3.1.0 tem regressões no sections view |
| card-mod | cuidado | sem release há 10 meses, aviso na 2026.12 |
| auto-entities, layout-card, mini-graph-card, simple-thermostat, power-flow-card-plus, Bubble Card | evitar | sem manutenção, quebrados em 2026.x ou já cobertos pelo nativo |

Botão flutuante que expande para cima (speed dial) não existe pronto: um elemento próprio de ~200 linhas, sem dependências, resolve (`position: fixed`, `callService`, evento `hass-more-info` para segurar). O `footer` da view sections aceita um cartão e é um bom lugar para ele.

## Operação

- **Backup externo**: agentes nativos do `backup` (Google Drive, OneDrive, S3, R2, B2, WebDAV, Synology). Não há `smb`/`nfs` no core. Ative criptografia e guarde a chave fora do servidor; avise em automação quando `event.backup_automatic_backup` falhar.
- **Notificações**: app Companion (`notify.mobile_app_*`) como principal, `ntfy` nativo como reserva. O Companion também dá widgets no celular, o que um PWA não dá no iPhone.
- **Bluetooth**: sem adaptador BLE, só um proxy ESP32 com ESPHome.
- **Node-RED**: adiar; automações nativas ficam versionadas.
- **Usuário do agente**: crie um usuário próprio (grupo admin) para o CLI, para as mudanças do agente não aparecerem com o nome do dono no histórico.
