# Agent Smith

A multi-agent LLM dashboard that fans one prompt to selectable specialist roles in parallel, streams each reply from local [llama.cpp](https://github.com/ggml-org/llama.cpp) `llama-server` instances, then runs a Synthesis agent that merges worker output into one plan. The UI is a React dashboard.

This public repository holds the **website** and **installation material** only. Application source is not published here.

**Product page / demo:** [https://keepdevops.github.io/Agent-Smith/](https://keepdevops.github.io/Agent-Smith/)  
**Owner:** Bret Kuhne, Coficube LLC  
**License:** [Apache-2.0](LICENSE)

## Install

```bash
curl -fsSL https://keepdevops.github.io/Agent-Smith/install.sh | bash
```

One command installs Docker if needed, downloads the offline image bundle for your CPU arch, loads the dashboard + llama.cpp images, starts Compose, and prints **http://localhost:3001**.

Useful flags:

```bash
curl -fsSL https://keepdevops.github.io/Agent-Smith/install.sh | bash -s -- --yes
curl -fsSL https://keepdevops.github.io/Agent-Smith/install.sh | bash -s -- --no-models
curl -fsSL https://keepdevops.github.io/Agent-Smith/install.sh | bash -s -- --uninstall
curl -fsSL https://keepdevops.github.io/Agent-Smith/install.sh | bash -s -- --version
```

See **[INSTALL.md](INSTALL.md)** for system requirements, ports, model setup, and idempotent re-runs.

## What you get when running

- Sixteen specialist roles (Lead Architect, four slot specialists, optional roles such as Programmer and Foreman, plus Synthesis)
- Parallel token streaming into per-role panels
- Docker UI on **http://localhost:3001**, llama-server on **http://localhost:8080**
- Default install downloads a small GGUF into `~/.agent-smith/models/` (skip with `--no-models`)

## License

Copyright 2026 Bret Kuhne, Coficube LLC. Licensed under the Apache License, Version 2.0. See [LICENSE](LICENSE).
