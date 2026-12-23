# Clonar projeto a partir do nome

O usuário informa **só o nome** ("clona o `<nome>`"). A skill descobre o caminho completo no GitLab, confirma com o usuário e só então clona.

## Antes de começar

- **O script precisa de** `glab` e `jq` instalados, `glab auth login` feito e `GITLAB_HOST=<host>` (o valor padrão dentro dele é só um marcador). O host sai do `glab auth status` ou do `canonicalKey` de um projeto já registrado. Sem `glab`, o script sai com código 3: vá para "Outros hosts" ou pergunte a URL.
- Busca por nome devolve vários candidatos (`<grupo>/<nome>`, `<nome>-charts`). Sem resultado, o script escreve `NENHUM: ...` e sai com código 1.
- **Pasta de destino:** a pasta-mãe dos projetos já registrados (`t3_project_list` → `workspaceRoot`). Cada máquina tem a sua. Sem projeto registrado, `~/dev/projects`, que é o padrão do script.
- **Em outra máquina:** `t3_project_list`, `t3_project_clone` e `t3_project_create` aceitam `environmentId` (use o mesmo nos três). O script de busca roda aqui; o clone roda lá, com as credenciais e os caminhos de lá.

## Passo a passo

1. **Localizar:** `GITLAB_HOST=<host> bash ~/.config/ai/skills/t3-code-orquestracao/scripts/localizar-repo.sh <nome> <pasta-de-destino>`. Saída TSV, match exato primeiro: `path_with_namespace`, `ssh_url`, `destino_proposto`, `destino_existe`, `arquivado`. Ignore candidatos `*-deletion_scheduled-*` a menos que o usuário peça.
2. **Já existe?** Compare com `t3_project_list`: o `repositoryIdentity.canonicalKey` dos projetos é `<host>/<path_with_namespace>`, sempre em minúsculas (compare sem diferenciar maiúsculas). Se já está registrado ou o destino existe no disco, diga onde está e pergunte se quer usar o existente.
3. **Confirmar com o usuário** (skill `decisoes-com-usuario`), numa rodada só:
   - Candidato correto? Quando houver mais de um, cada candidato é uma opção, com o match exato primeiro como recomendado.
   - Destino: `<pasta-de-destino>/<nome>` (Recommended) ou outro caminho.
   - Registrar como projeto T3 e abrir thread? (Recommended: registrar; thread só se houver tarefa.)
   Protocolo não se pergunta: ssh, que é como o `glab` costuma estar configurado; se o passo 4 falhar por ssh e passar por https, use https.
4. **Checar acesso** sem clonar: `git ls-remote <ssh_url> HEAD`.
5. **Clonar:** `t3_project_clone` com `destinationPath`, `provider: "gitlab"`, `repository: "<path_with_namespace>"`, `protocol: "ssh"` (ou `remoteUrl` direto; os dois funcionam). Destino não vazio → erro `Destination path already exists and is not empty`; a ferramenta não adota nem apaga o destino.
6. **Registrar:** `t3_project_create` com `title: <nome>` e `workspaceRoot: <cwd retornado>`. O `repositoryIdentity` vem `null` na resposta e é preenchido em seguida (`t3_project_read` mostra). Modelo padrão do projeto não entra aqui (a chamada falha): use `t3_project_update` depois.
7. **Thread (opcional):** `t3_thread_launch` com `projectId` novo e a tarefa em `message` ([threads.md](threads.md)).
8. **Relatar:** caminho, remote, `projectId` e link da thread, se criada.

## Outros hosts

- Outro GitLab: troque o `GITLAB_HOST` (exige `glab auth login` nesse host; se `glab auth status` não listar o host, avise e pergunte a URL).
- GitHub: `gh repo list <dono> --limit 200 --json nameWithOwner,sshUrl,isArchived --jq '.[] | select(.nameWithOwner | test("<nome>"; "i"))'` e o mesmo fluxo a partir do passo 2, com `provider: "github"` e `repository: "<nameWithOwner>"`. O `gh search repos` não serve aqui: ele não devolve o endereço ssh.
- URL completa dada pelo usuário: pule o passo 1 e siga do 2.
