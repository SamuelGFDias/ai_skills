<!-- desc: Regras gerais de uso das skills (quando carregar, não copiar, sem segredo em claro) -->
## Uso das skills

- As skills instaladas nesta máquina ficam no diretório de skills do CLI (ex.: `~/.claude/skills/<nome>`). Cada skill tem um `SKILL.md`; o campo `description` do frontmatter diz quando ela deve ser carregada.
- Antes de agir numa tarefa, confira se alguma skill cobre o pedido pelo `description`, e carregue-a (pela ferramenta de skills do CLI ou lendo o `SKILL.md`) antes de improvisar um procedimento.
- Carregue só o que a tarefa pede. Quando o `SKILL.md` for um roteador, leia apenas o módulo indicado na tabela, não a pasta inteira.
- Skills são a fonte do procedimento: não copie o conteúdo delas para outros arquivos. Se uma skill estiver errada ou incompleta, corrija-a no repositório de origem (`readlink -f` na pasta da skill mostra qual é) e rode o instalador dele para sincronizar.
- O repositório `~/.config/ai/skills` é **público** no GitHub: só conhecimento geral e ferramenta pública usada de forma genérica. Skill de ferramenta própria ou do ambiente do dono vai para o repositório privado de skills, se houver. Não entra no público valor de uma máquina (hosts, nomes de usuário, tokens, caminhos pessoais), nome de pessoa, empresa, cliente ou projeto interno, nem trecho de sessão. Use marcadores `<...>` ou arquivos de configuração locais.
- Segredos nunca aparecem em texto claro no chat, em arquivo versionado ou em argumento de processo. Use o cofre indicado pela skill `vault-factory`.
