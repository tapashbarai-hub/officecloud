# ownCloud with Preinstalled ONLYOFFICE (Multi-Network Docker Stack)

A ready-to-publish Docker stack that packages **ownCloud Server (`10.16`)** with the **ONLYOFFICE Document Server** and **ONLYOFFICE connector app (`v10.0.0`)** preinstalled, auto-configured as the **default document editor**, and accessible from **any network, IP address, or domain**.

## Architecture

- **`owncloud` (`owncloud/Dockerfile`)** — Custom `owncloud/server:10.16` image with the `onlyoffice-owncloud` connector baked in and an automatic startup hook (`90-onlyoffice.sh`) that:
  - Enables the ONLYOFFICE app and sets `allow_local_address=true` + shared JWT authentication
  - Configures ONLYOFFICE as the default editor (`defFormats` & `editFormats`) for `.docx`, `.xlsx`, `.pptx`, `.odt`, `.ods`, `.odp`, `.doc`, `.xls`, `.ppt`, `.rtf`, `.csv`, `.txt`, `.pdf`, etc.
  - Dynamically trusts incoming forwarded `Host` headers when `OWNCLOUD_ALLOW_ANY_DOMAIN=true` so you never hit *"untrusted domain"* errors across LAN, WAN, VPN, or reverse proxies
- **`onlyoffice` (`onlyoffice/documentserver:latest`)** — Official ONLYOFFICE Document Server with JWT security enabled
- **`proxy` (`nginx/Dockerfile`)** — Unified Nginx reverse proxy routing `/` → ownCloud and `/ds-vpath/` → ONLYOFFICE on port `8080` (`0.0.0.0`) with WebSocket and forwarded-header support
- **`db` (`mariadb:10.11`) & `redis` (`redis:7-alpine`)** — Database and Redis caching/file-locking
- **`cloudflared` (optional `tunnel` profile)** — Optional Cloudflare Tunnel for NAT/home servers without open ports

---

## Files

- [`owncloud/Dockerfile`](owncloud/Dockerfile) — Custom ownCloud image with ONLYOFFICE connector pre-baked
- [`owncloud/90-onlyoffice.sh`](owncloud/90-onlyoffice.sh) — Startup hook configuring ONLYOFFICE as default editor + dynamic trusted domains
- [`nginx/Dockerfile`](nginx/Dockerfile) & [`nginx/nginx.conf`](nginx/nginx.conf) — Unified reverse proxy image
- [`docker-compose.yml`](docker-compose.yml) — Build + run Compose stack
- [`docker-compose.prod.yml`](docker-compose.prod.yml) — Pure pull-only Compose file (no local build context required)
- [`.github/workflows/docker-publish.yml`](.github/workflows/docker-publish.yml) — Auto-builds & pushes multi-arch (`amd64` + `arm64`) images to GHCR and Docker Hub
- [`publish.sh`](publish.sh) — CLI script to build & push images to Docker Hub or GHCR
- [`setup.sh`](setup.sh) — Interactive setup script generating `.env` with random secrets
- [`.env.example`](.env.example) — Environment template

---

## 1. Publish Images to GitHub (`ghcr.io`) or Docker Hub

### Option A: Automatic via GitHub Actions (Recommended)

1. Push this repository to GitHub (`main` or `master` branch).
2. GitHub Actions automatically builds and pushes multi-arch images (`linux/amd64`, `linux/arm64`) to **GitHub Container Registry**:
   - `ghcr.io/<your-github-username>/owncloud-onlyoffice:10.16` (and `:latest`)
   - `ghcr.io/<your-github-username>/owncloud-onlyoffice-proxy:10.16` (and `:latest`)
3. *(Optional)* To **also** publish to **Docker Hub**, add these two repository secrets in GitHub (**Settings → Secrets and variables → Actions**):
   - `DOCKERHUB_USERNAME`
   - `DOCKERHUB_TOKEN`
4. Make the GHCR packages **Public** under your GitHub **Packages** tab if you want to `docker pull` them on any server without logging in.

### Option B: Manual Push via `publish.sh`

```bash
chmod +x publish.sh

# Push to Docker Hub (after `docker login`)
./publish.sh <your-dockerhub-username> 10.16

# Or push to GitHub Container Registry (after `docker login ghcr.io`)
./publish.sh ghcr.io/<your-github-username> 10.16
```

---

## 2. Deploy on Any Docker Instance (Pull & Run)

On any server with Docker + Docker Compose v2:

1. Copy [`docker-compose.prod.yml`](docker-compose.prod.yml) and [`.env.example`](.env.example) (as `.env`) to the target machine.
2. Edit `.env`:
   - Set `OWNCLOUD_IMAGE` and `PROXY_IMAGE` to your published Docker Hub or `ghcr.io` images.
   - Replace `OWNCLOUD_ADMIN_PASSWORD`, `MARIADB_ROOT_PASSWORD`, `MARIADB_PASSWORD`, and `JWT_SECRET` with strong random values.
3. Pull and start:

```bash
docker compose -f docker-compose.prod.yml pull
docker compose -f docker-compose.prod.yml up -d
```

Or to build and run locally from source:

```bash
chmod +x setup.sh
./setup.sh
```

Wait ~60 seconds on first boot, then verify:

```bash
docker compose ps
docker compose exec owncloud occ onlyoffice:documentserver --check
```

---

## 3. Accessing from Any Network

- **LAN / VPS / Public IP**: Open `http://<server-ip>:8080` from any device/network (`BIND_IP=0.0.0.0`, `OWNCLOUD_ALLOW_ANY_DOMAIN=true`).
- **Reverse Proxy / HTTPS (Nginx Proxy Manager, Caddy, Traefik)**: Point your HTTPS domain to `http://<docker-host>:8080`. The proxy preserves `X-Forwarded-Proto` and `X-Forwarded-Host` automatically.
- **Behind Home Router / CGNAT (Cloudflare Tunnel)**: Set `CLOUDFLARE_TUNNEL_TOKEN` in `.env`, configure the tunnel's Public Hostname to `http://proxy:80`, and start with `--profile tunnel`:

  ```bash
  docker compose -f docker-compose.prod.yml --profile tunnel up -d
  ```

- **Strict Domain Lock-Down**: Once you have a fixed domain, you can optionally set `OWNCLOUD_ALLOW_ANY_DOMAIN=false` and list your exact hostnames in `PRIMARY_DOMAIN` / `EXTRA_TRUSTED_DOMAIN`.
