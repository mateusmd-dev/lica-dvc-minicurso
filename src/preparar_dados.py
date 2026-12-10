#!/usr/bin/env python3
"""Gera data/processed/titanic_tratado.csv a partir de data/raw/titanic.csv.

v1 (padrão) ......... seleciona colunas, codifica Sex (female=1), preenche
                      valores faltantes e embaralha as linhas com a sua semente.
v2 (--com-features) . tudo da v1 + colunas FamilySize e IsAlone.

Mesma entrada + mesma semente + mesma versão => arquivo idêntico => mesmo hash.
Usa só a biblioteca padrão do Python.
"""

from __future__ import annotations

import argparse
import csv
import random
import statistics
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
ENTRADA = RAIZ / "data" / "raw" / "titanic.csv"
SAIDA = RAIZ / "data" / "processed" / "titanic_tratado.csv"

COLUNAS_V1 = [
    "PassengerId",
    "Survived",
    "Pclass",
    "Sex",
    "Age",
    "SibSp",
    "Parch",
    "Fare",
    "Embarked",
]
COLUNAS_V2 = COLUNAS_V1 + ["FamilySize", "IsAlone"]
NECESSARIAS = {
    "PassengerId",
    "Survived",
    "Pclass",
    "Sex",
    "Age",
    "SibSp",
    "Parch",
    "Fare",
    "Embarked",
}


def para_float(texto: str | None) -> float | None:
    try:
        return float(texto)  # type: ignore[arg-type]
    except (TypeError, ValueError):
        return None


def formatar(valor: float) -> str:
    """Formato estável entre sistemas: 22.0 -> '22', 7.25 -> '7.25'."""
    return f"{valor:.4f}".rstrip("0").rstrip(".")


def ler_csv(caminho: Path) -> list[dict[str, str]]:
    if not caminho.exists():
        sys.exit(
            "[ERRO] data/raw/titanic.csv não existe. "
            "Rode antes: python scripts/baixar_dados.py --host <IP>"
        )
    with caminho.open(newline="", encoding="utf-8-sig") as f:
        linhas = list(csv.DictReader(f))
    if not linhas:
        sys.exit("[ERRO] data/raw/titanic.csv está vazio.")
    faltando = NECESSARIAS - set(linhas[0])
    if faltando:
        sys.exit(f"[ERRO] Colunas faltando no CSV: {', '.join(sorted(faltando))}")
    return linhas


def tratar(linhas: list[dict[str, str]], com_features: bool) -> list[dict[str, str]]:
    idades = [v for v in (para_float(l["Age"]) for l in linhas) if v is not None]
    tarifas = [v for v in (para_float(l["Fare"]) for l in linhas) if v is not None]
    mediana_idade = statistics.median(idades)
    mediana_tarifa = statistics.median(tarifas)
    portos = [l["Embarked"].strip() for l in linhas if l["Embarked"].strip()]
    porto_mais_comum = max(sorted(set(portos)), key=portos.count)

    resultado = []
    for l in linhas:
        idade = para_float(l["Age"])
        tarifa = para_float(l["Fare"])
        sibsp, parch = int(l["SibSp"]), int(l["Parch"])
        registro = {
            "PassengerId": l["PassengerId"],
            "Survived": l["Survived"],
            "Pclass": l["Pclass"],
            "Sex": "1" if l["Sex"].strip().lower() == "female" else "0",
            "Age": formatar(mediana_idade if idade is None else idade),
            "SibSp": str(sibsp),
            "Parch": str(parch),
            "Fare": formatar(mediana_tarifa if tarifa is None else tarifa),
            "Embarked": l["Embarked"].strip() or porto_mais_comum,
        }
        if com_features:
            familia = sibsp + parch + 1
            registro["FamilySize"] = str(familia)
            registro["IsAlone"] = "1" if familia == 1 else "0"
        resultado.append(registro)
    return resultado


def main() -> None:
    p = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    p.add_argument(
        "--semente",
        type=int,
        required=True,
        help="número inteiro escolhido por você (ex.: 4821). Use sempre o mesmo.",
    )
    p.add_argument(
        "--com-features",
        action="store_true",
        help="gera a versão 2, com FamilySize e IsAlone",
    )
    args = p.parse_args()

    tratadas = tratar(ler_csv(ENTRADA), args.com_features)
    random.Random(args.semente).shuffle(tratadas)

    colunas = COLUNAS_V2 if args.com_features else COLUNAS_V1
    SAIDA.parent.mkdir(parents=True, exist_ok=True)
    with SAIDA.open("w", newline="", encoding="utf-8") as f:
        escritor = csv.DictWriter(f, fieldnames=colunas, lineterminator="\n")
        escritor.writeheader()
        escritor.writerows(tratadas)

    versao = "v2 (com features)" if args.com_features else "v1"
    print(
        f"[OK] {SAIDA.relative_to(RAIZ).as_posix()} gerado: {versao}, "
        f"{len(tratadas)} linhas, semente {args.semente}"
    )
    print(f"     colunas: {', '.join(colunas)}")


if __name__ == "__main__":
    main()
