# Minicurso de DVC — Guia do Instrutor

Prática de versionamento de dados com [DVC](https://dvc.org) usando o dataset do Titanic. O "S3" é um MinIO que roda no notebook do instrutor. Os alunos executam `dvc init`, `dvc remote add`, `dvc add`, `dvc push`, `dvc status`, `dvc diff` e `dvc pull`.

## Como a prática funciona

```
 Notebook do instrutor                              Computadores dos alunos
┌─────────────────────────────────────┐            ┌───────────────────────────┐
│ Docker                              │  Wi-Fi /   │ repositório clonado       │
│  └─ MinIO  :9000 (API S3)           │◄─  LAN  ──►│ .venv com dvc[s3]         │
│            :9001 (console web)      │            │ remote: http://IP:9000    │
│     bucket dvc-minicurso            │            └───────────────────────────┘
│      ├─ original/titanic.csv  ← download público (sem senha)
│      └─ dvcstore/files/md5/…  ← remote DVC compartilhado da turma
└─────────────────────────────────────┘
```

- **Um bucket para a turma toda.** O DVC guarda cada arquivo pelo hash do conteúdo, então vários alunos enviando para o mesmo `dvcstore/` não geram conflito. Arquivos idênticos viram **um único objeto**, o que é ótimo para demonstrar.
- **`original/titanic.csv`** tem download público. Os alunos não precisam de conta no Kaggle.
- **Usuário `aluno`**: lê o bucket inteiro, grava só em `dvcstore/` e **não pode apagar nada**. Isso protege a turma contra um `dvc gc --cloud` acidental.
- O **administrador** (`MINIO_ROOT_USER`) fica só com você.

## Sobre a imagem `minio/minio`

As imagens oficiais `minio/minio` e `minio/mc` foram removidas do Docker Hub em setembro de 2026, e o MinIO Community Edition passou a ser distribuído apenas como código-fonte. Este repositório resolve isso de duas formas:

1. **Padrão:** o `instrutor/minio/Dockerfile` compila o servidor e o `mc` a partir do código-fonte oficial. A release vem da tag em `MINIO_IMAGE` no `.env`. A compilação acontece só na primeira vez que você roda o `subir_minio`. Leva de 5 a 15 minutos e precisa de internet.
2. **Alternativa pronta:** no `.env`, use `MINIO_IMAGE=pgsty/silo:RELEASE.2026-08-06T00-00-00Z`. É um fork compatível mantido pela comunidade; use a variante clássica, não a `-distroless`.

Se você já tem uma imagem `minio/minio:<tag>` no cache local do Docker, também pode colocá-la em `MINIO_IMAGE`. O script usa qualquer imagem que já exista localmente.

## Estrutura do repositório

| Caminho | Uso |
|---|---|
| `GUIA_DO_ALUNO.md` | Roteiro passo a passo dos alunos |
| `requirements.txt` | `dvc[s3]` |
| `scripts/` | Scripts dos alunos: preparar ambiente, testar conexão, baixar dados |
| `src/preparar_dados.py` | Gera as versões v1/v2 dos dados tratados (Parte 5) |
| `instrutor/` | Docker Compose do MinIO, `.env`, scripts do instrutor |
| `instrutor/dados/` | Onde você coloca o CSV do Kaggle (ignorado pelo Git) |
| `instrutor/minio/` | Dockerfile, script de configuração e de listagem do bucket |

> O repositório **não tem pasta `.dvc/`** de propósito: criá-la com `dvc init` é a Parte 1 dos alunos.

---

## Antes da aula

### 1. Pré-requisitos na sua máquina
- Docker Desktop (Windows/macOS) ou Docker Engine com o plugin Compose v2 (Linux)
- Git e Python 3.9+ (para o ensaio geral)
- Internet durante a preparação (build da imagem e `pip install`)

### 2. Baixe o dataset
Baixe o CSV em <https://www.kaggle.com/datasets/yasserh/titanic-dataset> e salve em `instrutor/dados/`. O nome do arquivo não importa, desde que termine em `.csv`. Pela CLI do Kaggle:
```bash
kaggle datasets download yasserh/titanic-dataset -p instrutor/dados --unzip
```

### 3. Ajuste o `.env`
```bash
cp instrutor/.env.example instrutor/.env     # o subir_minio faz isso sozinho se faltar
```
Troque `MINIO_ROOT_PASSWORD` e, se quiser, `ALUNO_PASSWORD`. Mantenha `BUCKET=dvc-minicurso`. O guia do aluno e os padrões dos scripts usam esse nome; se mudar, atualize o guia e passe `--bucket` nos scripts Python.

### 4. Suba o MinIO
```powershell
powershell -ExecutionPolicy Bypass -File .\instrutor\compose_up.ps1
```
O script:
1. confere o Docker;
2. cria o `.env` se faltar;
3. compila ou baixa a imagem;
4. sobe o MinIO e espera ficar saudável;
5. cria o bucket, publica `original/titanic.csv` e cria o usuário `aluno` com a política restrita;
6. imprime seus IPs e um bloco pronto para o slide.

O script é idempotente e pode ser rodado de novo sem problema. Seu console de administrador fica em <http://localhost:9001>.

### 5. Libere as portas 9000 e 9001 no firewall
```powershell
New-NetFirewallRule -DisplayName "Minicurso DVC (MinIO)" -Direction Inbound -Protocol TCP -LocalPort 9000,9001 -Action Allow
```

### 6. Faça o ensaio geral
O `testar_fluxo` executa o roteiro completo do aluno numa pasta temporária, contra o seu MinIO e com o usuário `aluno`: init, remote, add, push, status/diff, clone + pull e o bônus. Ele usa a `.venv` do repositório automaticamente. Precisa terminar com **ENSAIO OK**.
```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\prepare_data.ps1
powershell -ExecutionPolicy Bypass -File .\instrutor\testar_fluxo.ps1
```
O ensaio deixa o CSV bruto no remote. Se quiser começar a aula com o `dvcstore/` vazio, rode `derrubar_minio` com `--limpar` (`-Limpar`) e suba de novo.

### 7. Teste de outro aparelho na mesma rede
Do celular ou de outro notebook na rede da sala, abra `http://SEU_IP:9000/dvc-minicurso/original/titanic.csv`: o CSV deve baixar. Redes Wi-Fi de visitantes costumam **isolar os clientes** e bloquear isso. Nesse caso, leve um roteador próprio ou use o hotspot do celular.

### 8. Publique o repositório para os alunos
Faça push para GitHub ou GitLab. Antes, confira:
- não existe pasta `.dvc/`;
- o `git status` não mostra `instrutor/.env` nem CSV;
- `.venv/` está ignorada.

Os alunos só clonam; não precisam de permissão de push.

---

## Durante a aula

- Mostre o bloco **"Para o slide"** impresso pelo `compose_up`: IP, bucket, usuário e senha.
- Para demonstrar no projetor, siga o guia num **clone separado** (por exemplo `git clone URL ~/demo-dvc`), com `IP=localhost`. Não use a sua cópia de trabalho do template.

| Parte | Tempo | O que destacar |
|---|---|---|
| Abertura | 10 min | Por que dados grandes não cabem no Git. DVC = Git guarda ponteiros, storage guarda conteúdo |
| 0. Preparação | 15 min | Resolva problemas de rede e firewall **aqui**, com o `testar_conexao.py` |
| 1. `dvc init` | 5 min | `.dvc/config` vai para o Git; `cache/` e `tmp/` não |
| 2. `dvc remote add` | 10 min | `config` (Git, equipe) × `config.local` (segredos, só na máquina) |
| 3. `dvc add` | 15 min | O `.dvc` é um ponteiro (md5 + tamanho); o `.gitignore` gerado; cache endereçado por conteúdo |
| 4. `dvc push` | 10 min | **Rode `listar_bucket`**: 1 objeto para a turma inteira = deduplicação |
| 5. `status` / `diff` | 20 min | `status` = workspace × `.dvc`; `status --cloud` = cache × remote; `diff` = entre commits; o `git status` não vê dados mudando |
| 6. `dvc pull` | 15 min | O `config.local` não é clonado; o Git traz ponteiros, o DVC traz conteúdo |
| Bônus | 10 min | Voltar no tempo dos dados com `git checkout` + `dvc pull`/`checkout` |

**Momento-chave (Parte 4).** Rode antes e depois dos pushes da turma:
```bash
bash instrutor/listar_bucket.sh                                        # Linux/macOS
powershell -ExecutionPolicy Bypass -File .\instrutor\listar_bucket.ps1 # Windows
```
- Depois da Parte 4, `dvcstore/` tem **1 objeto**: todo mundo enviou o mesmo CSV.
- Depois da Parte 5, há cerca de **2 objetos por aluno**: cada semente gera arquivos únicos.

**Perguntas para provocar a turma**
- Se o CSV tivesse 50 GB, o que aconteceria com o `git clone` de cada um?
- Por que 30 pessoas enviando para o mesmo lugar não sobrescrevem umas às outras?
- O que acontece se alguém commitar o `.dvc` e esquecer o `dvc push`?
- Por que a senha não está no `.dvc/config`?

**Plano B sem rede.** Distribua o CSV por pen drive e use `python scripts/baixar_dados.py --arquivo CAMINHO`. Na Parte 2, cada aluno usa um remote local: `dvc remote add -d local ../remote-local`. Todos os conceitos continuam valendo, só sem o bucket compartilhado.

---

## Problemas comuns

| Sintoma | Causa provável | O que fazer |
|---|---|---|
| `pull access denied for minio/minio` | A imagem oficial não existe mais no Docker Hub | Use o `MINIO_IMAGE` padrão do `.env.example` ou o Silo |
| Build falha ao baixar código ou módulos Go | Sem internet ou proxy durante a preparação | Compile em outra rede ou use `MINIO_IMAGE=pgsty/silo:...` |
| `docker compose up --wait` termina com erro | MinIO não ficou saudável | `cd instrutor && docker compose logs minio`. Senha root com menos de 8 caracteres é causa comum |
| O `testar_conexao` dos alunos falha, o seu funciona | Firewall, ou Wi-Fi com isolamento de clientes | Libere 9000/9001; use roteador próprio ou hotspot |
| Dataset dá 403/404 para os alunos | O CSV não estava em `instrutor/dados/` quando o setup rodou | Coloque o CSV e rode o `subir_minio` de novo |
| Aluno com `AccessDenied` no push | URL do remote fora de `dvcstore/` ou senha errada | Confira `.dvc/config` e `.dvc/config.local` do aluno |
| Seu IP mudou no meio da aula | DHCP | Alunos: `dvc remote modify minio endpointurl "http://${IP}:9000"` com o IP novo, e commit |
| Alunos atrás de proxy corporativo | O tráfego para o IP local vai para o proxy | `NO_PROXY` com o seu IP (veja o guia do aluno) |
| `dvc add` reclama que o arquivo já é rastreado pelo Git | O aluno fez `git add .` e commitou o CSV | `git rm --cached data/raw/titanic.csv`, commit, e depois `dvc add` |

## Depois da aula

```bash
bash instrutor/compose_down.sh            # para o MinIO e mantém os dados
bash instrutor/compose_down.sh --limpar   # apaga o volume (bucket zerado)
```
```powershell
powershell -ExecutionPolicy Bypass -File .\instrutor\compose_down.ps1 [-Limpar]
```

## Referência dos scripts

| Script | Quem usa | Para quê |
|---|---|---|
| `instrutor/subir_minio.sh` / `.ps1` | Instrutor | Compila ou baixa a imagem, sobe o MinIO, cria bucket, dataset público e usuário `aluno` |
| `instrutor/listar_bucket.sh` / `.ps1` | Instrutor | Lista o bucket e conta os objetos do remote DVC |
| `instrutor/testar_fluxo.sh` / `.ps1` | Instrutor | Ensaio geral do roteiro do aluno, de ponta a ponta |
| `instrutor/derrubar_minio.sh` / `.ps1` | Instrutor | Para o MinIO; `--limpar` / `-Limpar` apaga o bucket |
| `scripts/preparar_ambiente.sh` / `.ps1` | Aluno | Cria a `.venv`, instala o DVC e confere o Git |
| `scripts/testar_conexao.py` | Aluno | Testa o acesso ao MinIO e ao dataset |
| `scripts/baixar_dados.py` | Aluno | Baixa o CSV para `data/raw/titanic.csv` (ou copia com `--arquivo`) |
| `src/preparar_dados.py` | Aluno | Gera `data/processed/titanic_tratado.csv` (v1; v2 com `--com-features`) |
