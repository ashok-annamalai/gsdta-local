\
SHELL := /bin/bash
DC := docker compose
ENV_FILE := .env

include $(ENV_FILE)
export $(shell sed 's/=.*//' $(ENV_FILE))

AWS_ENVS := AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test AWS_DEFAULT_REGION=$(AWS_DEFAULT_REGION)
LS := --endpoint-url=http://localhost:4566

.PHONY: help tls-local up down logs site-init site-sync site-ls site-clean bucket-rm curl-upstream curl-proxy open

help:
	@echo "Targets:"
	@echo "  make tls-local     - generate local TLS certs for gsdta.local (mkcert)"
	@echo "  make up            - build and start localstack + nginx"
	@echo "  make down          - stop stack"
	@echo "  make logs          - tail nginx logs"
	@echo "  make site-init     - create bucket, website config, and public policy"
	@echo "  make site-sync     - upload ./bootstrap/site with proper metadata"
	@echo "  make site-ls       - list objects in s3://$(S3_BUCKET)/"
	@echo "  make site-clean    - delete all objects (keeps bucket)"
	@echo "  make bucket-rm     - remove bucket (force)"
	@echo "  make curl-upstream - curl LocalStack website endpoint (debug)"
	@echo "  make curl-proxy    - curl https://$(PUBLIC_HOST)/ (proxy)"
	@echo "  make open          - open https://$(PUBLIC_HOST)/ in browser"

tls-local:
	@command -v mkcert >/dev/null || (echo "Install mkcert: brew install mkcert nss"; exit 1)
	mkdir -p certs
	mkcert -install
	mkcert -key-file certs/$(PUBLIC_HOST)-key.pem -cert-file certs/$(PUBLIC_HOST).pem $(PUBLIC_HOST)
	@echo "Certs written to ./certs"

up:
	$(DC) up -d --build

down:
	$(DC) down

logs:
	@$(DC) logs -f gsdta-local

site-init:
	@echo "==> Create bucket (if not exists): s3://$(S3_BUCKET)"
	@$(AWS_ENVS) aws $(LS) s3api create-bucket --bucket $(S3_BUCKET) >/dev/null 2>&1 || true
	@echo "==> Set website configuration"
	@$(AWS_ENVS) aws $(LS) s3api put-bucket-website --bucket $(S3_BUCKET) --website-configuration '{"IndexDocument":{"Suffix":"index.html"},"ErrorDocument":{"Key":"index.html"}}'
	@echo "==> Apply public read policy (website endpoint)"
	@tmp=$$(mktemp); \
	printf '%s\n' '{ "Version":"2012-10-17", "Statement":[ { "Sid":"PublicReadGetObject","Effect":"Allow","Principal":"*","Action":"s3:GetObject","Resource":"arn:aws:s3:::'"$(S3_BUCKET)"'/*" } ] }' > $$tmp; \
	$(AWS_ENVS) aws $(LS) s3api put-bucket-policy --bucket $(S3_BUCKET) --policy file://$$tmp; \
	rm -f $$tmp
	@echo "==> Done."

site-sync:
	@echo "==> Upload ./bootstrap/site (with proper metadata)"
	# HTML
	@$(AWS_ENVS) aws $(LS) s3 sync ./bootstrap/site/ s3://$(S3_BUCKET)/ \
		--exclude "*" --include "*.html" \
		--content-type "text/html; charset=utf-8" \
		--cache-control "no-cache, no-store, must-revalidate" \
		--metadata-directive REPLACE
	# CSS
	@$(AWS_ENVS) aws $(LS) s3 sync ./bootstrap/site/ s3://$(S3_BUCKET)/ \
		--exclude "*" --include "*.css" \
		--content-type "text/css" \
		--cache-control "public, max-age=86400" \
		--metadata-directive REPLACE
	# JS
	@$(AWS_ENVS) aws $(LS) s3 sync ./bootstrap/site/ s3://$(S3_BUCKET)/ \
		--exclude "*" --include "*.js" \
		--content-type "application/javascript" \
		--cache-control "public, max-age=86400" \
		--metadata-directive REPLACE
	# Images
	@$(AWS_ENVS) aws $(LS) s3 sync ./bootstrap/site/ s3://$(S3_BUCKET)/ \
		--exclude "*" --include "*.png" --include "*.jpg" --include "*.jpeg" --include "*.svg" --include "*.webp" --include "*.gif" \
		--cache-control "public, max-age=604800" \
		--metadata-directive REPLACE
	# Everything else (passthrough)
	@$(AWS_ENVS) aws $(LS) s3 sync ./bootstrap/site/ s3://$(S3_BUCKET)/ \
		--exclude "*.html" --exclude "*.css" --exclude "*.js" --exclude "*.png" --exclude "*.jpg" --exclude "*.jpeg" --exclude "*.svg" --exclude "*.webp" --exclude "*.gif"
	@echo "==> Synced."

site-ls:
	@$(AWS_ENVS) aws $(LS) s3 ls s3://$(S3_BUCKET)/

site-clean:
	@echo "==> Removing all objects from s3://$(S3_BUCKET)/"
	@$(AWS_ENVS) aws $(LS) s3 rm s3://$(S3_BUCKET)/ --recursive || true

bucket-rm:
	@echo "==> Deleting bucket s3://$(S3_BUCKET) (force)"
	@$(AWS_ENVS) aws $(LS) s3 rb s3://$(S3_BUCKET) --force || true

curl-upstream:
	@echo "==> Curl LocalStack website endpoint"
	@curl -v "http://localhost:4566/" -H "Host: $(S3_BUCKET).s3-website.localhost.localstack.cloud"

curl-proxy:
	@echo "==> Curl proxy https://$(PUBLIC_HOST)/"
	@curl -k -v "https://$(PUBLIC_HOST)/"

open:
	@python3 - <<'PY'\
import webbrowser; webbrowser.open("https://$(PUBLIC_HOST)/")\
PY
