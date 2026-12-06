# self-hosted stack (`om-ct`)

`om-ct` packages a personal containerized collaboration stack behind Nginx with Casdoor (`oauth2-proxy` + OIDC + SAML) as the default authentication layer, central SMTP seeding, and helper scripts for batch initialization.

| component | image / source | auth | notes |
| --- | --- | --- | --- |
| Casdoor + PostgreSQL | `casbin/casdoor:latest` | IdP | Default auth; `portal.$MURL` for non-`built-in` user self-service |
| OAuth2 Proxy | `quay.io/oauth2-proxy/oauth2-proxy:latest` | OIDC | Protects `rustpad` and `dev-ct` (`groups` claim enabled) |
| GitLab CE + Pages | `gitlab/gitlab-ce:18.9.0-ce.0` | OIDC | `pages_nginx` on `8091`, `namespace_in_path = true` |
| MediaWiki (FPM) | `ghcr.io/brucekomike/expand-mediawiki-fpm:main` | OIDC | `PluggableAuth` + `OpenIDConnect` via `bin/mediawiki-setup.sh` |
| Nextcloud (FPM) | `ghcr.io/brucekomike/expand-nextcloud-fpm:main` | OIDC | `user_oidc` + bundled app hooks |
| Overleaf CE+ | `yu-i-i/overleaf-cep` (`ext-ce`) | SAML | `enableSamlC14n10: true`, `OVERLEAF_SAML_EMAIL_FIELD=nameID` |
| TriliumNext | `triliumnext/trilium:latest` | OIDC | Single-user; restricted via Casdoor group + `Application` permission |
| Rustpad & `dev-ct` | `ekzhang/rustpad:latest`, `cct-ct-noble-plain-cd` | OAuth2 Proxy | Host ports bound to `127.0.0.1` |

## setup & bootstrap

1. Generate environment and Compose files from `compose/` (seeds `SMTP_*` and `GITLAB_HOME` into `compose/.env`):
   ```bash
   cd ~/om-ct/compose && ./gen-env.sh
   ```
2. Render Nginx configs (`conf/nginx-templates-ssl/` or `conf/nginx-templates-frp/`), keeping `00-buffers.conf` (`large_client_header_buffers 8 32k;`) enabled for OIDC/SAML cookies.
3. Start the stack and inspect active URLs:
   ```bash
   cd ~/om-ct/compose && docker compose up -d
   ~/om-ct/bin/status.sh
   ```
4. Batch-configure Casdoor (`om-users` org, self-service portal, OIDC/SAML clients, Overleaf SAML cert export, and optional single-user Trilium restriction):
   ```bash
   ~/om-ct/bin/casdoor-setup.sh --org om-users --portal-url https://portal.example.com \
     --gitlab-url https://gitlab.example.com --nextcloud-url https://cloud.example.com \
     --mediawiki-url https://wiki.example.com --overleaf-url https://overleaf.example.com \
     --trilium-url https://trilium.example.com -u <owner-username>
   ```
5. Initialize MediaWiki (`login-edit`, `anon-edit`, or `private` preset with `autocreateaccount = true`):
   ```bash
   ~/om-ct/bin/mediawiki-setup.sh --server https://wiki.example.com --preset login-edit \
     --oidc-issuer https://casdoor.example.com --oidc-client-id <id> --oidc-client-secret <secret>
   ```

## plain-http lan testing notes

- **GitLab OIDC**: Ruby's `OpenIDConnect::Discovery` forces TLS on `discovery: true`. For plain-HTTP LAN endpoints, set `discovery: false`, `scheme: "http"`, and full URLs including `jwks_uri`.
- **Internal Nginx buffers**: Both GitLab Omnibus (`nginx['custom_nginx_config']`) and Overleaf CE+ (`/etc/nginx/conf.d/00-buffers.conf`) need `large_client_header_buffers 8 32k;` in addition to the outer Nginx proxy.

## inspect versions and paths

```bash
~/om-ct/bin/status.sh
docker compose -f ~/om-ct/compose/compose.yaml ps --format "table {{.Name}}\t{{.Status}}"
```
