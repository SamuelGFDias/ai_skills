# Controle: luzes, ar, serviços, estados, histórico

Regras gerais estão no `SKILL.md`. Sempre `hactl --json <subcomando>`.

## Tarefas comuns

| Pedido | Comando |
|---|---|
| O que está ligado? | `hactl --json states -d light -s on` |
| Ligar a luz a 40%, luz quente | `hactl --json light on <entidade> -b 40 -k 2700` |
| Apagar tudo | `hactl --json light off` (sem nomes = todas as luzes) |
| Estado do ar | `hactl --json climate` |
| Ar no frio a 23 °C | `hactl --json climate -m cool -t 23` (os modos aceitos vêm em `modes`) |
| Desligar o ar | `hactl --json climate -m off` |
| Qualquer serviço | `hactl --json service describe <dominio.servico>`, depois `service call <dominio.servico> -e <entidade> campo=valor` |
| Estado completo e mudanças | `hactl --json state <entidade>`, `hactl --json history <entidade>`, `hactl --json logbook` |
| Renomear entidade | `hactl --json entity set <entity_id> --name "Novo"` (`--name ""` volta ao original) |
| Trocar o entity_id | `hactl --json entity set <entity_id> --new-id <novo_entity_id>` |
| Pôr numa área | `hactl --json entity set <entity_id> --area <area>` ou `device set <aparelho> --area <area>` |
| Favorito na Visão geral | `hactl --json fav add <entidade>` |

## Ar-condicionado e aparelhos de clima

- Aparelhos de clima **ignoram ajustes conforme o modo**: o HA manda certo e o aparelho devolve o valor antigo. O campo `ignored` de `hactl climate` mostra o que foi recusado.
- Registre a matriz do aparelho (o que cada modo aceita de temperatura, ventilação, preset e oscilação) no README do projeto da casa, não nesta skill.
- Para a interface mostrar só o que funciona, use cartões `conditional` pelo estado do `climate`, um por modo, com as features filtradas pela matriz do aparelho.
- Vários ajustes juntos (ex.: modo + temperatura) se perdem se forem mandados sem esperar: o `hactl climate` aplica um passo por vez. Quem chamar `service call` direto deve esperar o estado mudar entre um serviço e outro.
- Botões só de ícone nas features de clima (`style: icons`) não mostram o nome no celular; prefira `style: dropdown`.

## Teste em aparelho físico

Salve o estado antes e restaure a partir dele; **nunca restaure com valores fixos**.

```bash
hactl --json climate [<entidade>] --save <arquivo>      # antes do teste
# ... testes ...
hactl --json climate [<entidade>] --restore <arquivo>   # depois
```

O `--restore` só envia o que estiver diferente do estado atual. Guarde o arquivo fora de repositório.
