#!/usr/bin/env python3
"""Confere se o MinIO do instrutor está acessível a partir do seu computador.

Uso: python scripts/testar_conexao.py --host 192.168.0.10
"""

from __future__ import annotations

import argparse
import sys
import urllib.error
import urllib.request

_SEM_PROXY = urllib.request.build_opener(urllib.request.ProxyHandler({}))


def status_http(url: str) -> int | str:
    pedido = urllib.request.Request(url, method="HEAD")
    try:
        with _SEM_PROXY.open(pedido, timeout=5) as resp:
            return resp.status
    except urllib.error.HTTPError as e:
        return e.code
    except (urllib.error.URLError, OSError) as e:
        return f"sem resposta ({getattr(e, 'reason', e)})"


def main() -> None:
    p = argparse.ArgumentParser(description="Testa a conexão com o MinIO do instrutor.")
    p.add_argument("--host", required=True, help="IP da máquina do instrutor")
    p.add_argument("--porta", type=int, default=9000)
    p.add_argument("--bucket", default="dvc-minicurso")
    args = p.parse_args()

    base = f"http://{args.host}:{args.porta}"
    tudo_ok = True

    st = status_http(f"{base}/minio/health/live")
    if st == 200:
        print(f"[OK]    MinIO respondendo em {base}")
    else:
        tudo_ok = False
        print(f"[FALHA] MinIO não respondeu em {base}: {st}")
        print(
            "        Confira o IP, se você está na mesma rede do instrutor e avise-o."
        )

    if tudo_ok:
        st = status_http(f"{base}/{args.bucket}/original/titanic.csv")
        if st == 200:
            print("[OK]    Dataset disponível para download")
        else:
            tudo_ok = False
            print(
                f"[FALHA] Dataset não encontrado no bucket {args.bucket} (HTTP {st}). Avise o instrutor."
            )

    proxies = urllib.request.getproxies()
    if proxies:
        print(
            f"[AVISO] Há proxy configurado no sistema ({', '.join(sorted(proxies))})."
        )
        print(
            f"        Se o dvc push/pull falhar, defina NO_PROXY={args.host} no terminal."
        )

    sys.exit(0 if tudo_ok else 1)


if __name__ == "__main__":
    main()
