# KV and token hyperparameters: efficient implementation

## Most efficient use of tokens in KV

1. **Right-size context** – Set `--ctx-size` to what you need (e.g. 8k–32k for short runs, 32k+ for long). Larger = more RAM and per-slot KV; smaller = less memory and often faster. With `--parallel N`, each slot gets `ctx_size / N` tokens.
2. **Match parallel to concurrency** – Use `--parallel` equal to how many agents run at once (e.g. 5). More slots = less context per slot for the same `--ctx-size`.
3. **Clear when done** – Use "Clear KV after each run" or "Clear KV cache" so slots don’t stay full; next run gets empty KV.
4. **Request-level n_keep** – When context is full, the server can discard middle tokens and keep the first `n_keep` (e.g. system prompt). Set `n_keep` in config so important prefix is kept and the rest is trimmed efficiently.
5. **Batch size (server)** – `--batch-size` and `--ubatch-size` affect throughput vs memory. Defaults are usually fine; on M3 you can try `--batch-size 2048 --ubatch-size 512` (defaults) or slightly higher for throughput.

---

## KV cache block / memory efficiency

llama.cpp does **not** expose a user-facing “contiguous vs non-contiguous” layout switch. Internally it uses 1D tensors per layer for KV; layout is fixed. You can still improve KV memory use and reuse with these flags:

| Parameter | Effect | Use case |
|-----------|--------|----------|
| `--cache-type-k` / `--cache-type-v` | KV cache data type for K and V. Options: `f16` (default), `f32`, `bf16`, `q8_0`, `q4_0`, `q4_1`, `q5_0`, `q5_1`. | Use `q8_0` or `q4_0` to cut KV memory (about half or quarter vs f16); slight quality loss. |
| `--kv-unified` | Unified KV cache layout. | Can improve locality and memory behavior on some setups; try if you see fragmentation. |
| `--cache-reuse N` | Min chunk size to reuse from cache via KV shifting (default 0). Needs prompt caching. | Set e.g. 256 when reusing similar prompts; avoids full recompute. |
| `--defrag-thold N` | *(Deprecated)* Old defrag threshold. | Ignore; kept for compatibility. |

**Example – smaller KV footprint:**

```yaml
command: >
  --models-dir /models
  --port 8080
  --cache-type-k q8_0
  --cache-type-v q8_0
  --kv-unified
  --parallel 5
  --ctx-size 16384
  ...
```

**Contiguous vs non-contiguous:** PagedAttention-style layouts (non-contiguous physical, paged blocks) are used in vLLM and similar backends. llama.cpp uses a simpler contiguous-style allocation. There is no flag to switch between those modes; use cache type and sizing to manage memory.

---

## What you can adjust

### A. Server-side (startup: docker-compose or command line)

Set in `docker-compose.yml` under `inference-engine` → `command`:

| Parameter | Effect | Efficient default / note |
|-----------|--------|--------------------------|
| `--ctx-size N` | Total context tokens; split across slots. | 16384–32768 for M3; larger if you need long prompts. |
| `--parallel N` | Number of slots (KV buffers). | 5 to match 5 agents; more = less ctx per slot. |
| `--cache-type-k` / `--cache-type-v` | KV cache dtype. | `f16` default; `q8_0` or `q4_0` for less memory. |
| `--kv-unified` | Unified KV cache layout. | Try if you see memory fragmentation. |
| `--batch-size N` | Max batch for prompt processing. | 2048 (default); higher = more throughput, more RAM. |
| `--ubatch-size N` | Physical micro-batch size. | 512 (default). |
| `--threads N` | CPU threads. | 8 or cores; match your M3. |
| `--cont-batching` | Continuous batching. | Keep enabled for multi-slot. |

Example for “efficiency” (smaller memory, still responsive):

```yaml
command: >
  --models-dir /models
  --port 8080
  --host 0.0.0.0
  --parallel 5
  --ctx-size 16384
  --batch-size 1024
  --ubatch-size 256
  --cont-batching
  --threads 8
  --mlock
  --models-max 2
```

Example for “throughput” (more tokens/sec, more RAM):

```yaml
  --ctx-size 32768
  --batch-size 2048
  --ubatch-size 512
```

You cannot change these at runtime; restart the container after editing.

### B. Request-level (config + API: per request)

These live under agent `model_settings` and are sent with every completion:

| Parameter | Effect | Efficient use |
|-----------|--------|----------------|
| `max_tokens` | Max tokens to generate (`n_predict`). | -1 = no limit; or e.g. 2048 to cap response length and free KV sooner. |
| `n_keep` | Tokens to keep from the prompt when context is full. | 0 = discard all when trimming; 256–512 = keep system/prefix. |
| `temperature` | Sampling randomness. | 0.7 default; lower = more deterministic. |
| `top_p` | Nucleus sampling. | 0.9 default. |
| `repeat_penalty` | Reduces repetition. | 1.0–1.2; higher = less repetition, can be noisier. |
| `stop` | Stop sequences. | End turn early to save tokens. |

Adding or changing these in `model_settings` and passing them through the completion body (see below) gives you adjustable hyperparameters without touching the server binary.

---

## What we expose in this repo

- **Agent model settings** – `temperature`, `top_p`, `max_tokens`, `stop`, and optionally `n_keep`, `repeat_penalty`. All are sent to the backend on each request.
- **docker-compose.yml** – Server args: `--ctx-size`, `--parallel`, and optionally `--batch-size`, `--ubatch-size`. Comments in the file describe KV tuning.
- **Docs** – This file (KV/token efficiency and hyperparameters); [KV-MANAGEMENT.md](KV-MANAGEMENT.md) for buffers and clearing.

The server does **not** support changing `--ctx-size` or `--batch-size` at runtime (POST /props has no options yet). So for “tokens in KV”, the most efficient implementation is: set server args once for your hardware, then use request-level `max_tokens` and `n_keep` plus “Clear KV after each run” to control how much stays in KV and when it’s freed.
