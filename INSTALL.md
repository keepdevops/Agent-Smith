# Agent Smith install

This repository is the public install and website tree. It does **not** contain application source.

## System requirements

| Mode | Requirements |
|------|-------------|
| Docker dashboard only | Docker Engine + Docker Compose v2 |
| Docker dashboard + LLM | Above, plus one or more `.gguf` files under `models/` |
| Bare metal (from application source) | **Node.js 18+**, a `llama-server` binary (`LLAMA_SERVER` or under `models/`), GGUF(s) in `models/` or `MODELS_DIR`, and **`lsof`** for stack helpers (`up` / `down` / port waits). `diag` needs **Python 3** and **`requests`**. |

Disk and RAM depend on the GGUF sizes you load. The Docker UI listens on host port **3001**. llama-server defaults to **8080** (single / router). The multi-server path uses **8080 / 8081 / 8082**.

## Prebuilt container images

Planned names:

- `ghcr.io/keepdevops/agent-smith:ui`
- `ghcr.io/keepdevops/agent-smith:backend`

**Status:** not published yet. A UI image was built successfully in CI automation, but push to GHCR failed with `permission_denied: installation not allowed to Create organization package`. Until images are pushed and made pullable, use the interim build path below.

## Interim install: build from application source

While source remains available at [keepdevops/Agent-Smith-src](https://github.com/keepdevops/Agent-Smith-src) (default branch `main`), clone that tree and use its Docker Compose / scripts. That repo is expected to become private later; after that, wait for GHCR images or obtain source another way.

### Docker (dashboard only)

```bash
git clone https://github.com/keepdevops/Agent-Smith-src.git agent-smith-src
cd agent-smith-src
docker compose up -d
```

Open **http://localhost:3001**. Inference stays unavailable until a `llama-server` is reachable at the baked-in bridge URL (`http://localhost:8080/completion` by default).

### Docker (dashboard + LLM backend)

1. Place at least one `.gguf` in `models/` (create the directory if needed).
2. Build and start:

```bash
docker compose --profile backend up -d --build
```

3. Dashboard: **http://localhost:3001**  
   Default LLM bridge: **http://localhost:8080/completion**

Notes from the source compose/Dockerfiles:

- `dashboard-ui` builds the React app and serves it with nginx on container port 80 (host **3001**).
- `inference-engine` (profile `backend`) builds llama.cpp `llama-server` from `Dockerfile.llama`, mounts `${MODELS_HOST_PATH:-./models}` at `/models`, and runs router mode (`--models-dir /models`, `--port 8080`, `--parallel 5`, `--ctx-size 16384`, …).
- On Apple Silicon / arm64, `Dockerfile.llama` builds with `-DGGML_NATIVE=OFF` to avoid NEON mismatches in Docker.

Optional: copy `.env.example` to `.env` in the source tree and adjust `MODELS_DIR`, `MODELS_HOST_PATH`, `REACT_APP_*`, and `AGENT_MODEL_8080` / `8081` / `8082` before rebuilding the UI image (React `REACT_APP_*` values are bake-time).

### Bare metal (development)

From the application source tree:

```bash
cp .env.example .env   # edit MODELS_DIR / LLAMA_SERVER / REACT_APP_* as needed
npm ci
./scripts/agent-smith backend   # terminal 1, needs llama-server + models
npm start                       # terminal 2, http://localhost:3000
```

Prefer the three-port stack with matching default GGUF names:

```bash
./scripts/agent-smith up
```

Default GGUF filenames for `up` (override with `AGENT_MODEL_8080` / `8081` / `8082`):

| Port | Default GGUF |
|------|----------------|
| 8080 | `Meta-Llama-3.1-8B-Instruct-Q4_K_M.gguf` |
| 8081 | `gemma-2-2b-it-Q4_K_M.gguf` |
| 8082 | `phi-4-Q5_K_M.gguf` |

Legacy `cluster` uses different default filenames and does not start the React UI.

`./scripts/agent-smith install` does **not** load `.env` and does **not** search `PATH`. Export `LLAMA_SERVER` first (for example `export LLAMA_SERVER=$(command -v llama-server)`). Its model checks use the legacy `cluster` filenames.

Static production UI builds need the bridge set **before** build:

```bash
export REACT_APP_LLM_BRIDGE=http://localhost:8080/completion
export REACT_APP_LLM_HOST=http://localhost
./scripts/install-production.sh --skip-git-branch
npx --yes serve -s build
```

## Public helper: `./install.sh`

From this public repo, `./install.sh`:

1. Checks for `git` and Docker Compose.
2. Creates a local `models/` directory for GGUFs.
3. Tries `docker pull` for the planned GHCR tags.
4. If pulls fail (current state), clones `Agent-Smith-src` beside this repo (or reuses it) and prints the exact interim Compose commands.

It does not copy personal `.env` files or application secrets.

## Ports summary

| Service | Host port |
|---------|-----------|
| Docker dashboard UI | 3001 |
| Dev React UI | 3000 |
| llama-server (primary / router) | 8080 |
| Optional agents 2 and 3 | 8081, 8082 |
| Optional `ws_stream` (source tree) | 3001 (conflicts with Docker UI if both run on the host) |

## After GHCR images are published

When `ghcr.io/keepdevops/agent-smith:ui` and `:backend` are public, this repo can ship a pull-only `docker-compose.yml`. Until then, building from `Agent-Smith-src` (or another copy of that tree) is the supported install path.

## License

Apache-2.0. See [LICENSE](LICENSE).
