#!/usr/bin/env python3
"""Obtém o dataset Titanic e salva em data/raw/titanic.csv.

Por padrão baixa da pasta pública "original/" do bucket no MinIO do instrutor.
Alternativas: --url <endereço completo> ou --arquivo <CSV que você já tem>.

Exemplos:
    python scripts/baixar_dados.py --host 192.168.0.10
    python scripts/baixar_dados.py --arquivo ~/Downloads/Titanic-Dataset.csv
"""

from __future__ import annotations

import argparse
import csv
import hashlib
import shutil
import sys
import urllib.error
import urllib.request
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
DESTINO = RAIZ / "data" / "raw" / "titanic.csv"
COLUNAS = [
    "PassengerId",
    "Survived",
    "Pclass",
    "Name",
    "Sex",
    "Age",
    "SibSp",
    "Parch",
    "Ticket",
    "Fare",
    "Cabin",
    "Embarked",
]

# Rede local: ignora proxies configurados no sistema
_SEM_PROXY = urllib.request.build_opener(urllib.request.ProxyHandler({}))


def md5(caminho: Path) -> str:
    h = hashlib.md5()
    with caminho.open("rb") as f:
        for bloco in iter(lambda: f.read(1 << 20), b""):
            h.update(bloco)
    return h.hexdigest()


def baixar(url: str, destino: Path) -> None:
    print(f"Baixando {url} ...")
    try:
        with _SEM_PROXY.open(url, timeout=20) as resp, destino.open("wb") as f:
            shutil.copyfileobj(resp, f)
    except urllib.error.HTTPError as e:
        sys.exit(
            f"[ERRO] O servidor respondeu HTTP {e.code}. O instrutor já publicou o dataset?"
        )
    except (urllib.error.URLError, OSError) as e:
        sys.exit(
            f"[ERRO] Não consegui acessar {url}: {getattr(e, 'reason', e)}\n"
            "       Confira o IP e se você está na mesma rede do instrutor."
        )


def contar_linhas(caminho: Path) -> int:
    with caminho.open(newline="", encoding="utf-8-sig") as f:
        leitor = csv.reader(f)
        cabecalho = next(leitor, [])
        faltando = [c for c in COLUNAS if c not in cabecalho]
        if faltando:
            sys.exit(
                f"[ERRO] Não parece ser o dataset Titanic. Colunas faltando: {', '.join(faltando)}"
            )
        return sum(1 for _ in leitor)


def main() -> None:
    p = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    origem = p.add_mutually_exclusive_group(required=True)
    origem.add_argument("--host", help="IP da máquina do instrutor (ex.: 192.168.0.10)")
    origem.add_argument("--url", help="URL completa do CSV")
    origem.add_argument(
        "--arquivo", type=Path, help="caminho de um CSV do Titanic que você já tem"
    )
    p.add_argument(
        "--porta", type=int, default=9000, help="porta da API do MinIO (padrão: 9000)"
    )
    p.add_argument(
        "--bucket",
        default="dvc-minicurso",
        help="bucket da turma (padrão: dvc-minicurso)",
    )
    p.add_argument(
        "--forcar",
        action="store_true",
        help="sobrescreve data/raw/titanic.csv se já existir",
    )
    args = p.parse_args()

    relativo = DESTINO.relative_to(RAIZ).as_posix()
    if DESTINO.exists() and not args.forcar:
        print(
            f"[OK] {relativo} já existe (md5 {md5(DESTINO)}). Use --forcar para obter de novo."
        )
        return

    DESTINO.parent.mkdir(parents=True, exist_ok=True)
    temporario = DESTINO.with_name(DESTINO.name + ".part")
    try:
        if args.arquivo:
            origem_local = args.arquivo.expanduser()
            if not origem_local.is_file():
                sys.exit(f"[ERRO] Arquivo não encontrado: {origem_local}")
            shutil.copyfile(origem_local, temporario)
        else:
            url = (
                args.url
                or f"http://{args.host}:{args.porta}/{args.bucket}/original/titanic.csv"
            )
            baixar(url, temporario)
        linhas = contar_linhas(temporario)
        temporario.replace(DESTINO)
    finally:
        temporario.unlink(missing_ok=True)

    print(f"[OK] {relativo} salvo: {linhas} passageiros, md5 {md5(DESTINO)}")


if __name__ == "__main__":
    main()
