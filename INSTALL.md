# Agent Smith install

This repository is the public install and website tree. It does **not** contain application source.

## One-command install

```bash
curl -fsSL https://keepdevops.github.io/Agent-Smith/install.sh | bash
```

What it does:

1. Detects OS/arch (Linux or macOS, amd64 or arm64).
2. Ensures Docker Engine + Compose are available:
   - **Linux:** installs via [get.docker.com](https://get.docker.com) when missing (asks once before sudo; `--yes` skips the prompt).
   - **macOS:** uses an existing Docker Desktop app, or installs **Colima + Docker CLI** via Homebrew when Desktop is absent.
3. Downloads the matching offline release bundle (`agent-smith-vX.Y.Z-linux-<arch>.tar.gz`) and verifies `SHA256SUMS`.
4. Runs `docker load`, writes Compose + config under `~/.agent-smith`, creates `models/`.
5. Downloads one small default GGUF unless `--no-models`.
6. Runs `docker compose --profile backend up -d`.
7. Waits for the UI on **:3001** and llama-server on **:8080**, then prints the dashboard URL.

Flags: `--yes`, `--no-models`, `--uninstall`, `--version`, `--help`.

Re-running the installer is safe (idempotent). Data lives in `~/.agent-smith`.

## System requirements

| Mode | Requirements |
|------|-------------|
| Default (Docker) | Linux or macOS, amd64 or arm64, network to download the release bundle and (unless `--no-models`) the default GGUF |
| After install | Docker Engine + Compose v2 (installed by the script when needed) |

Disk and RAM depend on the GGUF sizes you load. The Docker UI listens on host port **3001**. llama-server defaults to **8080**.

## Ports

| Service | Host port |
|---------|-----------|
| Dashboard UI | 3001 |
| llama-server (router) | 8080 |

## Models

Default GGUF (unless `--no-models`):

- `SmolLM2-135M-Instruct.Q4_K_M.gguf` into `~/.agent-smith/models/`

Add more `.gguf` files to that directory and restart the backend container to pick them up (router mode uses `--models-dir /models`).

## Uninstall

```bash
curl -fsSL https://keepdevops.github.io/Agent-Smith/install.sh | bash -s -- --uninstall
```

Stops Compose, removes `agent-smith` containers/images used by the install, and deletes `~/.agent-smith`. Docker Engine itself is left installed.

## Offline bundle contents

Each GitHub Release asset includes:

- `images.tar` (`agent-smith:ui`, `agent-smith:backend`)
- `docker-compose.yml`
- `VERSION`, `PLATFORM`

**linux/amd64:** UI and backend images built from the application Dockerfiles in this environment.  
**linux/arm64:** UI image built for arm64; backend is the public `ghcr.io/ggml-org/llama.cpp:server` image retagged as `agent-smith:backend` (qemu cross-compile of llama.cpp was not available in the build VM).

## Bare metal (optional)

Docker is the supported default. Bare-metal Node + host `llama-server` is possible only if you already have the private application source tree. This public repo does not ship that source.

## License

Apache-2.0. See [LICENSE](LICENSE).
