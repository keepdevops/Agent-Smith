# KV management for multiple agents and roles

## Current implementation (what we have)

- **Buffers:** The llama.cpp server has one KV buffer per **slot** (`--parallel N`). All agents and roles share the same pool of slots; the server assigns a free slot to each request. There is no per-role or per-model slot pool in the client—only the server’s global slots.
- **Clearing:** We call `POST /slots/{id}?action=erase` (and in router mode `?model=...`) to clear that slot’s prompt cache. The dashboard has:
  - **Clear KV cache** – erases all slots for the **current** default model.
  - **Clear KV after each run** – after every run, erases all slots for the default model so the next run gets fresh context.

So: one shared slot pool, optional clear of that pool (scoped by model in router mode) after run or on demand.

## Is this the best approach?

**For your setup (multiple agents, multiple roles, optional multiple GGUF models), this is a solid and standard approach.** Here’s how it compares to alternatives.

### What works well

1. **Shared slots** – Matches how llama.cpp works. The server decides which slot gets which request; we don’t need to track “which role used which slot.”
2. **Clear on demand + clear after run** – Covers both “I want a clean slate now” (button) and “every run should start with empty KV” (checkbox). No magic; you choose.
3. **Model-scoped clear in router mode** – When you pass `model`, we clear only that model’s slots, which is correct when different models are loaded.

### Limitations and alternatives

| Approach | Pros | Cons |
|----------|------|------|
| **Current: clear default model’s slots** | Simple, predictable. | In router mode with **multiple loaded models**, only the default model’s slots are cleared. Other models’ slots can still hold old context until overwritten. |
| **Clear all loaded models’ slots** | After a run (or on “Clear KV”), every model gets fresh slots. Best when roles use different models. | One extra round of API calls (GET /v1/models, then erase per model). |
| **Per-slot clear when request ends** | Only the slot that was used gets cleared. | Server doesn’t tell us which slot served which request, so we can’t do this without server changes. |
| **Dedicated slot per role** | Could clear “Lead Architect’s slot” only. | llama.cpp doesn’t let the client pick a slot; assignment is server-side. So we can’t implement this. |
| **Never clear (reuse context)** | Could do multi-turn in the same slot. | We don’t support multi-turn per slot today; each run is independent. So clearing is the right default. |

### Recommended improvement for multi-model router mode

When you use **router mode** and **multiple models** (e.g. different models per role), clearing only the default model’s slots can leave other models’ slots full. A better option is:

- **“Clear KV cache”** (and “Clear KV after each run”) should clear slots for **all loaded models**, not just the default.

That way, every model’s KV is reset and the next run is fully fresh across all roles/models. The codebase can support this by:

1. Calling `GET /v1/models` and, for each model id (or each “loaded” one if the API reports status), calling `clearAllSlotsKV({ model: id })`.
2. Exposing a single “Clear KV cache” that does “all models” in router mode, and “current model” in single-model mode (or always “all” if we only have one model).

## Summary

- **Current design is good:** shared slots, clear on demand and after run, model-scoped in router mode.
- **Best upgrade for multi-agent + multi-model:** clear **all loaded models’** slots when you clear KV (or after each run), not only the default model’s. That’s the main improvement to aim for if you use several GGUF models with different roles.
