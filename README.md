# Agent Smith

A multi-agent LLM dashboard that fans one prompt to selectable specialist roles in parallel, streams each reply from local [llama.cpp](https://github.com/ggml-org/llama.cpp) `llama-server` instances, then runs a Synthesis agent that merges worker output into one plan. The UI is a React dashboard.

This public repository holds the **website** and **installation material** only. Application source is not published here.

**Product page / demo:** [https://keepdevops.github.io/Agent-Smith/](https://keepdevops.github.io/Agent-Smith/)  
**Owner:** Bret Kuhne, Coficube LLC  
**License:** [Apache-2.0](LICENSE)

## Install

See **[INSTALL.md](INSTALL.md)** for system requirements, Docker Compose, llama.cpp / GGUF setup, and ports.

Quick path:

```bash
git clone https://github.com/keepdevops/Agent-Smith.git
cd Agent-Smith
./install.sh
```

### Prebuilt images status

Intended runtime images: `ghcr.io/keepdevops/agent-smith:ui` and `ghcr.io/keepdevops/agent-smith:backend`.

Those images are **not published yet** (GHCR push from this automation was denied: create package permission). Until they are available, install builds from the application source tree. `install.sh` and `INSTALL.md` document that interim path. Do not expect `docker pull ghcr.io/keepdevops/agent-smith:*` to work yet.

## What you get when running

- Sixteen specialist roles (Lead Architect, four slot specialists, optional roles such as Programmer and Foreman, plus Synthesis)
- Parallel token streaming into per-role panels
- Up to three model ports (defaults **8080 / 8081 / 8082**)
- Docker UI on **http://localhost:3001**, or bare-metal React on **http://localhost:3000**

## License

Copyright 2026 Bret Kuhne, Coficube LLC. Licensed under the Apache License, Version 2.0. See [LICENSE](LICENSE).
