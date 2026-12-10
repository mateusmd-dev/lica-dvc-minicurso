FROM golang:1.25-bookworm AS build

# Tag de release do servidor (https://github.com/minio/minio/tags)
ARG MINIO_REF=RELEASE.2025-10-15T17-29-55Z

ENV CGO_ENABLED=0 GOTOOLCHAIN=auto
WORKDIR /src

RUN git clone --depth 1 --branch "${MINIO_REF}" https://github.com/minio/minio.git \
 && cd minio && go build -trimpath -ldflags "-s -w" -o /out/minio .

# Cliente mc (repositório arquivado: usa o último estado do branch padrão)
RUN git clone --depth 1 https://github.com/minio/mc.git \
 && cd mc && go build -trimpath -ldflags "-s -w" -o /out/mc .

FROM debian:bookworm-slim
COPY --from=build /out/minio /out/mc /usr/local/bin/
RUN mkdir -p /data
VOLUME ["/data"]
EXPOSE 9000 9001
ENTRYPOINT ["minio"]
CMD ["server", "/data", "--console-address", ":9001"]
