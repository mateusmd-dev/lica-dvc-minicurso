# Minicurso de DVC — Guia do Aluno

Nesta prática você vai versionar o dataset do **Titanic** com o [DVC](https://dvc.org) e guardar os dados num "S3": um MinIO que roda no computador do instrutor.

**A ideia em uma frase:** o Git guarda um arquivo pequeno (`.dvc`) com o *hash* dos dados; o conteúdo de verdade fica no cache do DVC e no armazenamento remoto.

```
 Git (ponteiro)               cache local (.dvc/cache)        MinIO do instrutor
 titanic.csv.dvc   ──────►    files/md5/1a/2b3c…    ─push─►   dvcstore/files/md5/1a/2b3c…
 (md5 + tamanho)              (cópia do conteúdo)   ◄─pull─   (remote da turma)
```

## Antes de começar

Você precisa de **Python 3.9+**, **Git** e estar na **mesma rede** do instrutor. Anote do slide:

| Item | Exemplo |
|---|---|
| IP do instrutor | *(no slide)* |
| Usuário | `aluno` |
| Senha | *(no slide)* |

**Como ler este guia.** Quando um comando é igual em todos os sistemas, ele aparece num bloco só. Quando muda, há um bloco **bash** (Linux, macOS, Git Bash) e um **PowerShell** (Windows).

Use **o mesmo terminal** do começo ao fim. Se abrir outro, repita os passos 0.3 e 0.4.

---

## Parte 0 — Preparação

**0.1 Clone o repositório**
```
git clone URL_DO_REPOSITORIO minicurso-dvc
cd minicurso-dvc
```

**0.2 Prepare o ambiente.** O script cria a `.venv` e instala o DVC; leva alguns minutos.

bash:
```bash
python3 -m venv .venv
```

PowerShell:
```powershell
python3 -m venv .venv
```

**0.3 Ative a `.venv`**

bash:
```bash
source .venv/bin/activate          # no Git Bash: source .venv/Scripts/activate
```
PowerShell:
```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
.\.venv\Scripts\Activate.ps1
```
Confira com `dvc --version`: deve mostrar 3.x.

**0.4 Guarde seus dados em variáveis** (troque pelos valores do slide)

bash:
```bash
IP=ip-do-instrutor
USUARIO=aluno
SENHA=senha-do-slide
SEMENTE=4821        # invente um número de 4 dígitos e anote
```
PowerShell:
```powershell
$IP = "ip-do-instrutor"
$USUARIO = "aluno"
$SENHA = "senha-do-slide"
$SEMENTE = 4821     # invente um número de 4 dígitos e anote
```
A partir daqui, os comandos são iguais no bash e no PowerShell.

**0.5 Teste a conexão com o MinIO**
```
python scripts/testar_conexao.py --host $IP
```
Precisa mostrar dois `[OK]`. Se aparecer `[FALHA]`, chame o instrutor antes de seguir.

---

## Parte 1 — `dvc init`: transformar o repositório num projeto DVC

```
dvc init
git status
```
O DVC criou:
- `.dvc/config`: configuração do projeto, que vai para o Git;
- `.dvc/.gitignore`: impede que o cache e os arquivos locais entrem no Git;
- `.dvcignore`: como um `.gitignore`, mas para o DVC.

O `dvc init` já deixou esses arquivos prontos para commit (veja em *Changes to be committed*). Faça o commit:
```
git commit -m "Inicializa o DVC"
```
> O DVC precisa de um repositório Git: ele usa o histórico do Git para saber qual versão dos dados pertence a cada commit.

---

## Parte 2 — `dvc remote add`: apontar para o MinIO

**2.1 Cadastre o remote e torne-o o padrão (`-d`):**
```
dvc remote add -d minio s3://dvc-minicurso/dvcstore
dvc remote modify minio endpointurl "http://${IP}:9000"
```
- `minio` é o apelido do remote. `s3://dvc-minicurso/dvcstore` é o bucket mais a pasta.
- `endpointurl` diz ao DVC que esse "S3" não é a AWS, e sim o MinIO do instrutor.
- Escreva `${IP}` com chaves mesmo: assim funciona no bash e no PowerShell.

**2.2 Cadastre as credenciais com `--local`:**
```
dvc remote modify --local minio access_key_id $USUARIO
dvc remote modify --local minio secret_access_key $SENHA
```

**2.3 Compare os dois arquivos de configuração:**
```
cat .dvc/config
cat .dvc/config.local
git status
```
- `.dvc/config` tem o remote e o endereço. Ele vai para o Git e serve para a equipe toda.
- `.dvc/config.local` tem a senha e **não aparece no `git status`**, porque está no `.dvc/.gitignore`. Segredo nunca vai para o Git.

**2.4 Commit:**
```
git add .dvc/config
git commit -m "Configura o remote MinIO"
```

---

## Parte 3 — `dvc add`: versionar o dataset

**3.1 Baixe o CSV do Titanic.** Ele vem do MinIO do instrutor, sem senha:
```
python scripts/baixar_dados.py --host $IP
```

**3.2 Coloque o arquivo sob controle do DVC:**
```
dvc add data/raw/titanic.csv
```

**3.3 Veja o que aconteceu:**
```
cat data/raw/titanic.csv.dvc
cat data/raw/.gitignore
git status
```
- `titanic.csv.dvc` é o **ponteiro**: `md5`, tamanho e caminho. É ele que vai para o Git.
- `data/raw/.gitignore` impede que o CSV em si entre no Git.
- Uma cópia do conteúdo foi para o cache, numa pasta com o início do hash:

bash:
```bash
ls -R .dvc/cache/files/md5 | head
md5sum data/raw/titanic.csv          # no macOS: md5 data/raw/titanic.csv
```
PowerShell:
```powershell
Get-ChildItem -Recurse .dvc\cache\files\md5
Get-FileHash -Algorithm MD5 data\raw\titanic.csv
```
O hash calculado é o mesmo que está no `.dvc` (o PowerShell mostra em maiúsculas). As **2 primeiras letras** viram o nome da pasta no cache. Isso é o *endereçamento por conteúdo*.

**3.4 Commit, só do ponteiro e do `.gitignore`:**
```
git add data/raw/titanic.csv.dvc data/raw/.gitignore
git commit -m "Versiona o dataset bruto"
```
> Não use `git add .` com dados na pasta: o CSV poderia acabar no Git. Adicione os arquivos pelo nome.

---

## Parte 4 — `dvc push`: enviar os dados para o MinIO

```
dvc status --cloud
dvc push
dvc status --cloud
```
- `dvc status --cloud` compara o seu cache com o remote.
- Se você foi o **primeiro** da turma, o push envia 1 arquivo.
- Se um colega já tinha enviado, o push diz que está tudo atualizado. Nesse caso, o `status --cloud` já mostrava tudo sincronizado antes mesmo do push.

**Por quê?** Todo mundo baixou exatamente o mesmo CSV. Hash igual significa objeto igual no remote. Por isso um bucket compartilhado não gera conflito: arquivos iguais são guardados uma vez só. O instrutor vai mostrar o bucket no projetor.

Opcional: abra `http://IP_DO_INSTRUTOR:9001` no navegador, entre com o usuário e a senha do slide e navegue até `dvc-minicurso/dvcstore/files/md5/`.

> **Regra de ouro:** `git commit` e `dvc push` andam juntos. Um commit com `.dvc` sem o push correspondente deixa os colegas com um ponteiro para dados que não existem no remote.

---

## Parte 5 — `dvc status` e `dvc diff`: acompanhar mudanças

**5.1 Gere os dados tratados (v1)** com a sua semente:
```
python src/preparar_dados.py --semente $SEMENTE
dvc status
```
O `dvc status` diz que está tudo em dia. O arquivo novo ainda não é rastreado, e o DVC só vigia o que você adicionou.

Agora versione, compare com o commit anterior e envie:
```
dvc add data/processed/titanic_tratado.csv
git add data/processed/titanic_tratado.csv.dvc data/processed/.gitignore
git commit -m "Adiciona dados tratados (v1)"
dvc diff HEAD~1
dvc push
```
- `dvc diff HEAD~1` lista `titanic_tratado.csv` como **adicionado**.
- Desta vez o push envia de verdade: sua semente embaralhou as linhas de um jeito só seu, então o hash é único.

**5.2 Crie uma nova versão (v2)** com as colunas extras `FamilySize` e `IsAlone`, usando a **mesma** semente:
```
python src/preparar_dados.py --semente $SEMENTE --com-features
dvc status
dvc diff
git status
```
- `dvc status`: o arquivo está **modificado** em relação ao que o `.dvc` registra.
- `dvc diff`: mostra **Modified** entre o último commit e o seu workspace.
- `git status`: **nada mudou!** O Git só percebe a nova versão quando o ponteiro for atualizado.

**5.3 Atualize o ponteiro, veja a diferença no Git, faça commit e push:**
```
dvc add data/processed/titanic_tratado.csv
git diff
git add data/processed/titanic_tratado.csv.dvc
git commit -m "Dados tratados v2: FamilySize e IsAlone"
dvc status --cloud
dvc push
```
- O `git diff` mostra a troca do `md5` e do `size` dentro do `.dvc`. É assim que a mudança nos dados aparece no histórico.
- O `status --cloud` mostra a v2 como nova até você fazer o push.

Experimente: rode de novo o comando da v2 e depois `dvc status`. Mesma entrada e mesma semente geram o mesmo arquivo e o mesmo hash, então não há nada a fazer.

---

## Parte 6 — `dvc pull`: o colega recebe os dados

Num projeto real você faria `git push`, e o colega faria `git clone` do GitHub. Aqui vamos simular o colega clonando o seu repositório local numa pasta ao lado:
```
git log --oneline
git clone . ../titanic-colega
cd ../titanic-colega
ls data/raw
ls data/processed
dvc status
```
O colega recebeu os ponteiros (`.dvc`), mas **nenhum CSV**: o Git não transporta dados.

**6.1 Tente baixar os dados:**
```
dvc pull
```
Vai falhar com erro de credenciais. Por quê? O `.dvc/config.local`, que tem a senha, não foi clonado, e isso é de propósito. Cada pessoa configura as próprias credenciais:
```
dvc remote modify --local minio access_key_id $USUARIO
dvc remote modify --local minio secret_access_key $SENHA
dvc pull
```

**6.2 Confira:**
```
ls data/raw
ls data/processed
dvc status
git diff --no-index --stat ../minicurso-dvc/data/processed/titanic_tratado.csv data/processed/titanic_tratado.csv
```
O último comando não imprime nada quando os dois arquivos são idênticos.

---

## Bônus — viagem no tempo dos dados

Ainda na pasta do colega:
```
git checkout HEAD~1
dvc status
dvc pull
```
- O Git voltou o ponteiro para a v1, mas o arquivo no disco ainda era a v2. Por isso o `dvc status` reclama.
- O colega nunca tinha baixado a v1, então é o `dvc pull` que a traz do MinIO.

Confira o cabeçalho, que agora não tem `FamilySize` nem `IsAlone`:

bash:
```bash
head -n 1 data/processed/titanic_tratado.csv
```
PowerShell:
```powershell
Get-Content data\processed\titanic_tratado.csv -TotalCount 1
```

Volte para a versão atual. Como a v2 já está no cache, basta um `dvc checkout`:
```
git checkout -
dvc checkout
```

---

## Cola dos comandos

| Comando | O que faz |
|---|---|
| `dvc init` | Transforma o repositório Git num projeto DVC |
| `dvc remote add -d NOME URL` | Cadastra o armazenamento remoto e o torna padrão |
| `dvc remote modify [--local] NOME chave valor` | Ajusta o remote; `--local` grava fora do Git |
| `dvc add ARQUIVO` | Calcula o hash, copia para o cache e cria ou atualiza o `.dvc` |
| `dvc push` | Envia do cache para o remote |
| `dvc pull` | Baixa do remote e coloca os arquivos no workspace |
| `dvc checkout` | Restaura o workspace a partir do cache, conforme os `.dvc` |
| `dvc status` | Compara o workspace com os ponteiros `.dvc` |
| `dvc status --cloud` | Compara o cache local com o remote |
| `dvc diff [REV]` | Mostra quais dados mudaram entre commits, ou entre um commit e o workspace |

## Problemas comuns

| Sintoma | Solução |
|---|---|
| `dvc` não é reconhecido / *command not found* | Ative a `.venv` (passo 0.3) |
| PowerShell diz que a execução de scripts está desabilitada | `Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass` |
| `git commit` pede *Please tell me who you are* | `git config --global user.name "Seu Nome"` e `git config --global user.email "voce@exemplo.com"` |
| Push ou pull trava, ou dá timeout | Confira o IP (`cat .dvc/config`) e a rede, e rode `python scripts/testar_conexao.py --host $IP`. Com proxy, defina `NO_PROXY`: bash `export NO_PROXY=$IP` / PowerShell `$env:NO_PROXY = $IP` |
| Erro de credenciais (*Unable to locate credentials*) | Faltou cadastrar as credenciais com `--local` (comum no clone do colega) |
| `AccessDenied` / 403 | Senha errada, ou a URL do remote não termina em `/dvcstore`. Confira com `cat .dvc/config` |
| Erro dizendo que falta a dependência `s3` | Com a `.venv` ativa: `pip install "dvc[s3]"` |
| `dvc pull` diz que um arquivo não está no remote | Quem fez o commit esqueceu o `dvc push` |
| `$IP` está vazio | Você abriu outro terminal: repita o passo 0.4 |
| Quero recomeçar do zero | Apague as pastas `minicurso-dvc` e `titanic-colega` e volte ao passo 0.1 |

> **Não rode `dvc gc --cloud`.** O remote é da turma toda, e o usuário `aluno` nem tem permissão para apagar.
