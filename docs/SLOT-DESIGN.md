# Slot design: agent roles

This document defines the **slots** (roles) and recommended models for Agent Smith. When using API or multi-model backends, assign the suggested model per slot for best results. For a single local GGUF, all slots share the same model but keep distinct system prompts.

| Slot | Role | Best model (reference) | Primary duty |
|------|------|------------------------|--------------|
| **1** | Lead Architect (UML & system design) | DeepSeek-V3.2 (Reasoning) or GLM-4.6/4.7-Air | Convert source code into UML (Mermaid/PlantUML). Long-chain reasoning: classes, inheritance, dependency injection. |
| **2** | Systems Specialist (C++ & Go) | Qwen3-Coder-80B (Instruct) | Memory management (C++), concurrency (Go: goroutines/channels). Strict syntax; multi-lingual coding benchmarks. |
| **3** | Scripting & Frontend Lead (Python & JS) | Mistral Devstral-24B | Idiomatic Python (PEP-8), modern JS/TS (React/Next.js/Node). Clean, non-bloated code; asyncio, ES2026. |
| **4** | Context Scout (large repositories) | Llama 4 Scout (109B MoE) | Scan folders, find relevant functions, scaffold projects. Very large context (1M+ tokens); “search engine” over codebase. |
| **5** | QA / Security Auditor | DeepSeek-Coder-V2 (Speciale) | Unit tests, security (SQLi, XSS, buffer overflows). Attack code from Slots 2 and 3 before commit. |
| **6** | Foreman (Task Orchestrator) | Any strong reasoning model | Decompose the request, assign sub-tasks to the right roles, flag dependencies and acceptance criteria before work begins. |

---

## Slot 1: Lead Architect (UML & system design)

- **Best model:** DeepSeek-V3.2 (Reasoning) or GLM-4.6/4.7-Air  
- **Why:** Strong long-chain reasoning; understands relationships, classes, inheritance, dependency injection.  
- **Workflow:** Paste files → “Analyze these files and generate a Mermaid Class Diagram showing the relationships and public interfaces.”

---

## Slot 2: Systems Specialist (C++ & Go)

- **Best model:** Qwen3-Coder-80B (Instruct)  
- **Why:** Top multi-lingual coding benchmarks; strict with syntax. Critical for systems languages (pointers, channels).  
- **Primary duty:** Memory management in C++, concurrency patterns in Go (goroutines/channels).

---

## Slot 3: Scripting & Frontend Lead (Python & JS)

- **Best model:** Mistral Devstral-24B  
- **Why:** Trained for “clean” high-level code; modern syntax (asyncio, ES2026), less bloat.  
- **Primary duty:** Idiomatic Python (PEP-8), modern JS/TS (React/Next.js/Node).

---

## Slot 4: Context Scout (large repositories)

- **Best model:** Llama 4 Scout (109B MoE)  
- **Why:** Very large context (1M+ tokens).  
- **Primary duty:** Scan folders, find relevant functions, scaffold new projects; find duplicated logic across many files.

---

## Slot 5: QA / Security Auditor

- **Best model:** DeepSeek-Coder-V2 (Speciale)  
- **Why:** Tuned for edge cases; use to “attack” code from Slots 2 and 3.  
- **Primary duty:** Unit tests, security review (SQLi, XSS, buffer overflows).

---

---

## Slot 6: Foreman (Task Orchestrator)

- **Best model:** Any strong reasoning model (e.g. DeepSeek-V3.2, Llama 3.1 8B)
- **Why:** Needs broad domain awareness to correctly delegate across all other roles.
- **Primary duty:** Decompose the user's request into an ordered work breakdown. Identify which specialist roles are needed, define their sub-tasks, flag dependencies, and specify acceptance criteria. Does not implement — delegates. Call out ambiguities before other agents start work.

---

## Optional roles

The following roles are selectable in the UI and share the same model as the primary slots when using a single local GGUF:

`programmer`, `devops`, `tech_writer`, `database`, `ux`, `performance`, `reviewer`, `compliance`, `i18n`, `synthesis`

---

## Mapping to this repo

- **Config:** agent role config maps Slot 1 = `lead`, Slots 2–5 = `ghost_1` … `ghost_4`, Slot 6 = `foreman`, plus `synthesis` for the final merge.
- **Local GGUF:** One model serves all slots; roles are differentiated by system prompts. For model-specific behavior, use a router/API that assigns the recommended model per slot.
