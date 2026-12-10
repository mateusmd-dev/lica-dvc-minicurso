#!/bin/sh
set -eu

ALIAS=minicurso
: "${MINIO_URL:=http://minio:9000}"

echo ">> Conectando em $MINIO_URL ..."
tentativas=0
until mc alias set "$ALIAS" "$MINIO_URL" "$MINIO_ROOT_USER" "$MINIO_ROOT_PASSWORD" >/dev/null 2>&1; do
  tentativas=$((tentativas + 1))
  if [ "$tentativas" -ge 30 ]; then
    echo "ERRO: o MinIO não respondeu em $MINIO_URL" >&2
    exit 1
  fi
  sleep 2
done

echo ">> Bucket da turma: $BUCKET"
mc mb --ignore-existing "$ALIAS/$BUCKET"

echo ">> Dataset original (download público em $BUCKET/original/)"
DATASET=""
for arquivo in /dados/*.csv; do
  if [ -f "$arquivo" ]; then DATASET="$arquivo"; break; fi
done
if [ -n "$DATASET" ]; then
  mc cp "$DATASET" "$ALIAS/$BUCKET/original/titanic.csv"
  mc anonymous set download "$ALIAS/$BUCKET/original"
else
  echo "AVISO: nenhum CSV em instrutor/dados/. Os alunos não conseguirão baixar o dataset."
fi

echo ">> Política e usuário dos alunos ($ALUNO_USER)"
# Lê o bucket todo, grava só em dvcstore/ e NÃO pode apagar nada.
cat > /tmp/politica-aluno.json <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    { "Sid": "VerBuckets", "Effect": "Allow",
      "Action": ["s3:ListAllMyBuckets"],
      "Resource": ["arn:aws:s3:::*"] },
    { "Sid": "ListarBucketDaTurma", "Effect": "Allow",
      "Action": ["s3:GetBucketLocation", "s3:ListBucket", "s3:ListBucketMultipartUploads"],
      "Resource": ["arn:aws:s3:::${BUCKET}"] },
    { "Sid": "LerTudo", "Effect": "Allow",
      "Action": ["s3:GetObject"],
      "Resource": ["arn:aws:s3:::${BUCKET}/*"] },
    { "Sid": "GravarSoNoRemoteDVC", "Effect": "Allow",
      "Action": ["s3:PutObject", "s3:AbortMultipartUpload", "s3:ListMultipartUploadParts"],
      "Resource": ["arn:aws:s3:::${BUCKET}/dvcstore/*"] }
  ]
}
EOF
mc admin policy create "$ALIAS" aluno-dvc /tmp/politica-aluno.json
mc admin user add "$ALIAS" "$ALUNO_USER" "$ALUNO_PASSWORD"
mc admin policy attach "$ALIAS" aluno-dvc --user "$ALUNO_USER" >/dev/null 2>&1 \
  || echo "   (política já estava associada ao usuário)"

echo ">> Pronto!"
