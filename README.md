# gsdta-local (clean setup)

Local HTTPS site at **https://gsdta.local** backed by **LocalStack S3 Website** bucket **gsdta-local-site**.

## Prereqs
- Docker + Docker Compose V2 (`docker compose`)
- mkcert (for local TLS): `brew install mkcert nss` (macOS)
- Add to `/etc/hosts`:
  ```
  127.0.0.1 gsdta.local
  ```

## Quick start

```bash
make tls-local          # generate ./certs for gs dta.local
make up                 # start localstack + nginx
make site-init          # create bucket, website config, policy
make site-sync          # upload ./bootstrap/site/index.html with correct headers
make open               # opens https://gsdta.local
```

## Useful commands

```bash
make site-ls            # list s3://gsdta-local-site/
make curl-upstream      # hit LocalStack website endpoint directly
make curl-proxy         # curl the HTTPS proxy
make logs               # tail nginx logs
make site-clean         # delete objects (keeps bucket)
make bucket-rm          # delete bucket
make down               # stop stack
```

## Structure

```
.
├── .env
├── Makefile
├── bootstrap/
│   └── site/
│       └── index.html
├── certs/              # created by make tls-local
├── docker-compose.yml
└── nginx/
    ├── Dockerfile.web
    ├── nginx.conf.tmpl
    └── start.sh
```

**Notes**
- The NGINX proxy preserves the S3-website `Host` so SPA-style index routing works.
- LocalStack requires dummy credentials (`AWS_ACCESS_KEY_ID/SECRET_ACCESS_KEY=test`). The Makefile provides these for all AWS CLI calls.
- If you add CSS/JS/images under `bootstrap/site/`, `make site-sync` will set proper `Content-Type` and caching.
