# Harness² installation report

**Date:** 2026-12-08 (UTC) · **Upstream:** <https://github.com/google-research/harness2> · **Pinned commit:** `6868817518876de8fd170c6a8354daca273b6191` (`fix(jobbench): note in the trajectory when a rollout exits non-zero (#122)`)

Every result below was produced by a real command in this session. The full output is in [`logs/`](logs/). No model or API calls were made: harness2 recorded **$0.00** across all 60 refinement stages ([`logs/07_security.log`](logs/07_security.log)).

## Summary

| # | Requirement | Result | Evidence |
|---|---|---|---|
| 1 | Isolated Linux env, Python 3.12, uv | ✅ uv 0.11.32, CPython **3.12.3** venv at `~/harness2/.venv` | `logs/01_install.log` |
| 2 | Install dependencies | ✅ `harness2 0.1.0` (editable) + `[render]` extras + pytest | `logs/01_install.log` |
| 3 | `harness2-demo --output runs/demo --k 2` | ✅ 2/2 tasks ok, 0 failed, exit 0, 1.57 s | `logs/02_demo.log` |
| 4 | Regression tests | ✅ **70 passed, 73 subtests passed**, 0 failed (34.9 s) | `logs/03_tests.log` |
| 5 | Parallel and sequential recursion | ✅ Both modes ran on their own; refined answer is correct | `logs/04_recursion_modes.log`, `evidence/` |
| 6 | Inspect all eight components | ✅ c1–c8 confirmed on the OpenCode and Codex surfaces | `logs/05_components.log` |
| 7 | Isolated runtime for Vision X | ✅ Generic sandbox prepared (see note: Vision X is not specified) | `runtime/vision-x/`, `logs/06_runtime_memory.log` |
| 8 | Version control, rollback, persistent memory | ✅ Snapshot → corrupt → rollback gave a byte-identical restore; the bundle restore kept the full history | `logs/06_runtime_memory.log`, `logs/08_fresh_store.log` |
| 9 | Preserve security safeguards | ✅ Upstream source unmodified; secret scrubbing and path guards verified | `logs/07_security.log` |
| 10 | Report backed by logs | ✅ This document | `logs/`, `evidence/` |

## Architecture as installed

```mermaid
flowchart LR
  subgraph C["Ephemeral cloud container (Linux 6.18, x86_64)"]
    subgraph H["~/harness2  (git, pinned 6868817)"]
      V[".venv  Python 3.12.3<br/>harness2 0.1.0 + render extras"]
      R["runs/demo, runs/demo-parallel,<br/>runs/demo-sequential"]
    end
    subgraph M["MiniShop/harness2-setup  (committed)"]
      S["scripts/<br/>setup.sh · memory.sh<br/>inspect_components.py<br/>test_runtime_memory.sh"]
      VX["runtime/vision-x/<br/>activate.sh · env.example<br/>memory.bundle (tracked)<br/>memory/ · runs/ (ignored)"]
      L["logs/ · evidence/<br/>INSTALL_REPORT.md"]
    end
    V -- "activate.sh sources" --> VX
  end
  VX -- "git push" --> GH[("GitHub: persists<br/>across containers")]
```

## 1–2. Environment and install

```text
uv 0.11.32 (x86_64-unknown-linux-gnu)
uv venv --python 3.12 .venv     -> Using CPython 3.12.3 interpreter at: /usr/bin/python3.12
uv pip install -e '.[render]'   -> harness2==0.1.0, openpyxl 3.1.5, python-pptx 1.0.2, lxml 6.2.1, pillow 13.0.0, ...
uv pip install pytest           -> pytest 9.2.0
```

The harness2 core has **no runtime dependencies** (`dependencies = []`). `[render]` is the extra the README installs. "Isolated" here means a dedicated uv virtualenv inside this session's sandboxed, single-use container. Docker was not used.

**Not installed, on purpose.** These are needed only for model-backed benchmark runs, which cost money:

- `[bridge]` extra (litellm, fastapi, google-auth)
- Node.js / OpenCode / Codex executors
- Google Cloud CLI
- `harness2-setup jb|lab|wb` benchmark downloads, Pandoc / Poppler, Docker

## 3. Demo run

```text
$ harness2-demo --output runs/demo --k 2
  [accounting] 1/2 ok           ledger-1
  [accounting] 2/2 ok           ledger-2
Local demo: 2 tasks completed; 0 failed.   exit=0 elapsed=1.57s
demo.json: done=2 failed=0 execution_count=28 editor_calls=32
```

Before running it, I read `harness2/demo.py`. The demo uses a scripted `DemoProposer` (*"no model service or benchmark judge is used"*) and runs real Python subprocesses with a scrubbed environment.

## 4. Regression tests

`python -m pytest tests -v` → **70 passed, 73 subtests passed in 34.94s**. The suite has 15 files covering:

- the workflow
- proposer failures and outages
- stage retry
- resume and seed handling
- input fingerprinting
- subprocess env scrubbing
- LAB and JobBench judge patches
- rollout isolation

Lint (`ruff check .` with upstream config) also ran: **All checks passed**.

## 5. Parallel vs. sequential recursion

```mermaid
flowchart TB
  subgraph P["Parallel (agg), k=2"]
    B1[base1, base2] --> I1[inv1] & I2[inv2] & D1[dom1] & D2[dom2]
    I1 & I2 & D1 & D2 --> A1[agg1] & A2[agg2]
  end
  subgraph S["Sequential (seq), k=2"]
    s0[base] --> si1[inv1] & sd1[dom1] --> c1[c1] --> si2[inv2] & sd2[dom2] --> c2[c2]
  end
```

| Mode | Command | done / failed | executions | editor calls | probe set (per task) |
|---|---|---|---|---|---|
| parallel | `--k 2 --mode parallel` | 2 / 0 | 16 | 16 | base1 base2 inv1 inv2 dom1 dom2 **agg1 agg2** |
| sequential | `--k 2 --mode sequential` | 2 / 0 | 16 | 16 | inv1 dom1 **c1** inv2 dom2 **c2** (+ shared base) |
| both | `--k 2` (default) | 2 / 0 | 28 | 32 | union |

**The refinement does real work.** Task `ledger-1` is `100.25, -20.10, 5.00`. The base harness script filters `if amount > 0`, so:

| Harness | Answer | Correct? |
|---|---|---|
| base1, base2 | `Total: 105.25` | ❌ credit dropped |
| every inv/dom probe, agg1–2, c1–2 | `Total: 85.15` | ✅ 100.25 − 20.10 + 5.00 |

The adopted edit ([`evidence/harness_diff_base_vs_agg1.patch`](evidence/harness_diff_base_vs_agg1.patch)):

```diff
-total = sum((amount for amount in amounts if amount > 0), Decimal(0))
+total = sum((amount for amount in amounts), Decimal(0))
```

**Harnessing-level recursion also works.** `ledger-2` started with `library_entries_before: {agg: 1, seq: 1}`, so it inherited the lesson learned on `ledger-1` ([`evidence/EXPERIENCE_seq_ledger-1.md`](evidence/EXPERIENCE_seq_ledger-1.md)).

## 6. The eight harness components

| ID | Component | OpenCode surface | Codex surface | Runtime role |
|---|---|---|---|---|
| c1 | System prompt | `systemprompt.md` | `AGENTS.md` | context |
| c2 | Guardrails | `guardrails.md` (also skill auto-trigger file) | `AGENTS.md` | context |
| c3 | Memory | `LongTermMEMORY.md` | `AGENTS.md` | context |
| c4 | Tool guidance | `tool_descriptions/tool_guidance.md` | `AGENTS.md` | tool interface |
| c5 | Subagents | `sub_agents/<name>/AGENT.md` | `sub_agents/<name>/AGENT.md` | orchestration |
| c6 | Skills | `skills/<name>/SKILL.md` | `.agents/skills/<name>/SKILL.md` | context (on demand) |
| c7 | Scripts | `scripts/<name>.py` | `scripts/<name>.py` | tool interface |
| c8 | Plugins | `plugin/<name>.ts` | `.codex/hooks.json` | middleware (inside the tool loop) |

Always-on budget: OpenCode allows 24,000 chars; Codex allows 8,000 chars, because Codex truncates `AGENTS.md` at 32 KB. `scripts/inspect_components.py` checks each component's sample path with `is_allowed`. It also passes a full 8-component harness through `validate()`, which returned `{n_files: 8, skills: 1, sub_agents: 1, scripts: 1, plugins: 1}`.

## 7. Isolated runtime for Vision X

The request gives no details about what Vision X is or what interface it has, so I did **not** guess at an integration. Instead, `runtime/vision-x/` is a ready, credential-free sandbox:

- `activate.sh` does four things:
  - activates the harness2 venv, and **refuses to continue if the venv is missing** (tested)
  - points `HARNESS2_RUNS_DIR` at `runtime/vision-x/runs`, so the runtime has its own state
  - **unsets model and API keys** from the outer shell, so no spend can happen by accident
  - records the memory store location
- `env.example` holds empty model settings plus a slot for Vision X settings. Copy it to `.env`, which git ignores.
- `memory.bundle` is the versioned memory store, starting clean at `snap-0`.

Smoke test inside the runtime: `harness2-demo --k 1` gave 2/2 ok with 14 executions. **Repeating the same command resumed**: both tasks were `skipped`, with 0 executions and 0 editor calls.

## 8. Version control, rollback, persistent memory

```mermaid
sequenceDiagram
  participant Lib as runs/.../library
  participant Mem as memory store (git)
  participant B as memory.bundle (in MiniShop)
  Lib->>Mem: snapshot "good"  → snap-1 (26 files)
  Note over Lib: inject BAD LESSON,<br/>delete EXPERIENCE.md
  Lib->>Mem: snapshot "corrupted" → snap-2
  Mem->>Lib: rollback snap-1
  Note over Lib: diff -r vs snap-1 = identical ✅
  Mem->>B: bundle (all refs + tags)
  B->>Mem: restore into a fresh dir → same commit hashes ✅
```

- **Upstream version control:** `~/harness2` is a git checkout. `scripts/setup.sh` pins and restores commit `6868817`, so the code itself can be rolled back with `git checkout`.
- **Persistent memory:** Harness²'s cross-task memory is its *improvement library* (adopted harnesses + `EXPERIENCE.md` lessons). `scripts/memory.sh` versions it:

  | Command | What it does |
  |---|---|
  | `init` | creates the store |
  | `snapshot` | records the library as a tagged `snap-N` |
  | `list` | shows the history |
  | `rollback <rev>` | restores the library to a snapshot |
  | `bundle` / `restore` | packs the history into one file and rebuilds it |

  The bundle is committed to this repo, which is what makes the memory outlast this container. Results from `logs/06_runtime_memory.log`:

  ```text
  before rollback: bad-lesson lines=1, deleted file present=no
  after rollback:  bad-lesson lines=0, deleted file present=yes
  ROLLBACK VERIFIED: library byte-identical to snap-1
  unknown revision: snap-99 -> ok: refused
  BUNDLE VERIFIED: identical commit history; tags: snap-0 snap-1 snap-2
  ```

  The test runs against a temporary store; its bundle from the first passing run is kept as `evidence/memory_test.bundle`. The live `runtime/vision-x/memory.bundle` is a fresh, empty store (`logs/08_fresh_store.log`).

## 9. Security safeguards preserved

| Safeguard | Check | Result |
|---|---|---|
| Upstream code unchanged | `git status --porcelain`, `git diff` at `6868817` | empty |
| No credential files created | search for `.env` | none; `.env` is git-ignored in both repos |
| Secret scrubbing for child processes | `test_subprocess_env.py` (4 tests) + live check | passed. Note: this container's shell already had `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` and `ANTHROPIC_BASE_URL` set by the environment. `scrub_env()` removes all three (`AWS_CA_BUNDLE`, only a certificate path, passes through) |
| Harness edits stay on the editable surface | `is_allowed` on `../etc/passwd`, `/etc/passwd`, `.env`, `scripts/../../x.py`, `random/notes.md` | all rejected on both surfaces |
| No API spend | sum of `usd` over all 8 `summary.json` files (60 stages) | `0.0` |
| Leak protection | demo spec `leak_globs=("reference_answer.txt",)` | unchanged |

**Upstream warnings left as they are, and still relevant for model-backed runs.** In the README's words, *"Executor network access is unrestricted, and Codex runs with its sandbox disabled."* Before any real benchmark run, apply the network restrictions in `docs/EXPERIMENTS.md#web-access`.

## Issues found during setup (and fixed)

1. On the first runtime test, `activate.sh` defaulted to `$HOME/harness2`, but `$HOME` here is `/root`. The venv activation failed and the script kept going anyway. **Fix:** it now refuses to continue, and the test asserts that.
2. `rsync` is not installed in this container, so `memory.sh` snapshots failed. **Fix:** replaced it with a `find` + `cp -a` mirror that has no extra dependency.

Both failures are visible in the session history. The logs in `logs/` are from the final, passing runs.

## Limits and next steps

- **The container is ephemeral.** `~/harness2` and its venv disappear when the session ends. Recreate them with `H2_DIR=~/harness2 harness2-setup/scripts/setup.sh`, which takes about 10 s. The memory bundle, scripts, logs and this report are committed.
- **Model-backed benchmarks (JobBench / LAB / WorkBuddy) were not run.** They need Vertex AI credentials and cost money. Start with `harness2 --bench lab ... --dry-run`, which makes no model calls, and then a `--max-tasks 1` run once spend is approved.
- **Vision X:** share its interface (an API, a CLI, or a model provider), and it can be wired in as an executor substrate or as a model channel inside `runtime/vision-x`.

## Reproduce

```bash
H2_DIR=~/harness2 harness2-setup/scripts/setup.sh            # clone @6868817, venv, install
cd ~/harness2 && source .venv/bin/activate
harness2-demo --output runs/demo --k 2                      # step 3
python -m pytest tests -v                                   # step 4
harness2-demo --output runs/demo-parallel   --k 2 --mode parallel     # step 5
harness2-demo --output runs/demo-sequential --k 2 --mode sequential
python -I /path/to/harness2-setup/scripts/inspect_components.py       # step 6
H2_DIR=~/harness2 /path/to/harness2-setup/scripts/test_runtime_memory.sh   # steps 7-8 (uses a temp store)
```
