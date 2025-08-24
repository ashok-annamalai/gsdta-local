#!/usr/bin/env sh
set -e

BUCKET="${S3_BUCKET:-gsdta-local-site}"
: "${PUBLIC_HOST:=gsdta.local}"
: "${SSL_CERT:=/etc/nginx/certs/gsdta.local.pem}"
: "${SSL_KEY:=/etc/nginx/certs/gsdta.local-key.pem}"

# Always talk to LocalStack directly for this clean setup
export UPSTREAM_HOST="localstack"
export UPSTREAM_PORT="4566"
export WEBSITE_HOST="${BUCKET}.s3-website.localhost.localstack.cloud"

echo "[nginx] Using S3 website via LocalStack: ${UPSTREAM_HOST}:${UPSTREAM_PORT}"
echo "[nginx] Setting Host header: ${WEBSITE_HOST}"

envsubst '\$UPSTREAM_HOST \$UPSTREAM_PORT \$PUBLIC_HOST \$WEBSITE_HOST \$SSL_CERT \$SSL_KEY'   < /etc/nginx/templates/nginx.conf.tmpl   > /etc/nginx/nginx.conf

echo "[nginx] Final nginx.conf (first 120 lines):"
sed -n '1,120p' /etc/nginx/nginx.conf

exec nginx -g 'daemon off;'
