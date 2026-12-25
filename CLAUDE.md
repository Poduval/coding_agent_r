# coding_agent_r

A minimal coding agent in R: an LLM (Groq `openai/gpt-oss-120b`) driven through [ellmer](https://ellmer.tidyverse.org/) with six file/shell tools. Based on Hadley Wickham's "A coding agent is six functions in a trenchcoat". It is a learning/prototype project, **not an R package** (no DESCRIPTION, NAMESPACE, tests, or renv).

## Layout

| File | Role |
|---|---|
| `chat.R` | Entry point: `source("tools.R"); source("agent.R"); chat <- build_agent()`. Examples are commented out (sourcing does not call the API). |
| `agent.R` | `tool_specs()` (one spec per tool: description, `type_*` args, annotations), `make_tool()` (works on old and new ellmer `tool()` signatures), `build_system_prompt()` + `project_context()` (AGENTS.md/CLAUDE.md), `make_tool_guard()` (per-prompt call budget via `on_tool_request` + `tool_reject`), `build_agent()`, `agent_ask()`. |
| `tools.R` | Plain R tool functions plus helpers (`safe_path`, `resolve_path`, `walk_files`, `truncate_output`, `confirm_command`, `run_git`). No ellmer dependency. |
| `examples/` | Teaching ladder: `00_hello_tool.R`, `01_minimal_agent.R`, `02_six_tools.R`, `03_human_in_the_loop.R`, `helpers.R` (`define_tool()`, `demo_chat()`), `make_demo_project.R` (scratch project with a FAKE secret). Standalone and short on purpose; demo prompts are guarded by `if (interactive())`. |
| `tests/` | testthat suite; `Rscript tests/run.R`. Also covers the examples and the docs. |
| `docs/TUTORIAL.md` | Step-by-step tutorial for learners (levels 0 to 4). |
| `docs/WORKSHOP.md` | Facilitator guide: 90-minute plan, demos, exercises. |
| `docs/HANDBOOK.md` | Research handbook (landscape, security model, ellmer cheat sheet, roadmap, sources). Update it when design decisions change. |
| `docs/images/` | SVG diagrams used by the docs (hand-written; check them by rendering). |
| `docs/update_toc.R` | Regenerates the tables of contents and checks internal links. |
| `README.md` | Landing page and quick start. |
| `.Renviron` | Holds `GROQ_API_KEY`. Gitignored. **Never read, print, or commit it.** |
| `.claude/skills/` | Posit skills + project skills (see below). |

## Running

```r
source("chat.R")   # needs GROQ_API_KEY in .Renviron; restart R after editing it
chat$chat("...")   # interactive follow-ups
```

`source("chat.R")` only builds the agent; the example prompts are commented out. Use `agent_ask(chat, "...")` to run one (it calls the live API). Working directory must be the project root, since `tools.R` is sourced by relative path and `safe_path()` treats `.` as the sandbox root.

## Tool contract

Each tool is a function in `tools.R` returning a single character string; `stop()` becomes a tool error the model sees. To add a tool, follow the `add-agent-tool` skill: function in `tools.R` (paths through `safe_path()`, results through `truncate_output()`), spec in `tool_specs()`, tests, docs. `chat.R` needs no change.

## Safety model (details in docs/HANDBOOK.md §5)

- All file tools go through `safe_path()`: resolves symlinks, rejects paths outside the project (including `..` via missing dirs), blocks sensitive names case-insensitively (`.git`, `.Renviron`, `.env*`, `.Rproj.user`, `.Rhistory`, `.RData`). `search_files`/`glob_files` use `walk_files()`, which skips sensitive dirs and symlinks leaving the project. Git tools exclude secret files from diffs.
- `run_command` needs a `y` from `confirm_command()` every time (refuses non-interactively), but an approved command is **not sandboxed**.
- Per-prompt tool-call budget (`coding_agent.max_tool_calls`); output cap (`coding_agent.max_chars`); command timeout (`coding_agent.timeout`).
- Open gaps: no OS sandbox, no prompt-injection defence, approval fatigue, no scanner for secrets outside dotfiles, no CI. Roadmap in the handbook.
- Minor: `readLines`/`writeLines` normalise line endings and add a trailing newline.

## Output handling

- Every tool result goes through `truncate_output()`: over `getOption("coding_agent.max_chars", 20000)` characters it keeps the head (60%) and tail (40%) and notes how much was omitted.
- `run_command` runs the command in a subshell via `sh -c`, merges stderr into stdout, and appends `[exit status: N]` when non-zero. The shell prints its own exit marker because `system()`/`system2()` raise errors and discard output on status 127.
- Commands are stopped after `coding_agent.timeout` seconds (`system2(timeout=)`); the model gets partial output plus a note. Only the `sh` process is signalled, so grandchildren may linger.
- Git tools use `system2("git", shQuote(args))` with fixed arguments, never a shell string built from model text.

## Conventions

- Follow the tidyverse style guide (2-space indent, `snake_case`, `<-`, double quotes, `paste0`).
- `tools.R` stays dependency-free base R. ellmer is touched only in `agent.R` and `chat.R`.
- Keep the system prompt short; behaviour guidance in `default_system_prompt`, tool usage guidance in each spec's `description`.
- The installed ellmer is 0.2.1 (current is 0.5.x); `make_tool()` supports both `tool()` signatures. Don't use APIs newer than 0.2.1 without a fallback.
- Tests: `Rscript tests/run.R` from the project root (testthat 3e + withr). `helper-tools.R` provides `load_tools()`, `load_agent()` (fresh environments per test, so tests can override e.g. `confirm_command`) and `local_project()` (temp sandbox dir). Never call the live API in tests; build agents with a dummy `GROQ_API_KEY`. New tools need tests including sandbox escapes and secrets.
- Never put secrets in tracked files or in tool output sent to the model.
- Update `docs/HANDBOOK.md` when a design decision or the roadmap changes.
- This is a **teaching project** (trial/demo): favour clarity over cleverness, keep examples short enough for one screen, and keep the learning ladder consistent (each level adds exactly one idea).
- Docs style: user-facing docs (README, docs/*.md) use emoji headings, a generated table of contents (`<!-- toc -->` markers), mermaid or SVG diagrams, and relative links. After editing any heading run `Rscript docs/update_toc.R`; `tests/testthat/test-docs.R` fails on stale TOCs or broken links, anchors and images. GitHub anchors drop emoji, so `## 🔐 5. Security` is `#-5-security`.
- Examples must also work offline for tests: no top-level API calls (guard with `if (interactive())`), and resolve helpers via `getOption("coding_agent.home", ".")`.

## Skills (`.claude/skills/`)

Project-specific:
- `add-agent-tool`: the procedure for adding or changing a tool (function, spec, tests, docs).
- `agent-security-review`: checklist for changes touching tools, paths, shell, approvals, prompt injection.
- `ellmer-agent-patterns`: ellmer API facts across versions, approvals/hooks, cost tracking, related Posit packages.

From [posit-dev/skills](https://github.com/posit-dev/skills) (MIT):
- `r-testthat`: writing/organising testthat 3+ tests, fixtures, snapshots, mocking.
- `r-tidyverse-style`: behaviour-preserving style cleanup.
- `r-cli`: cli messaging, errors, progress; useful for nicer tool errors/logging.
- `critical-code-reviewer`: rigorous review; use on anything touching the sandbox or `run_command`.

Not installed but possibly relevant later: `r-package-development` (if this becomes a package), `r-mirai` (async/parallel), `r-cli-app` (Rapp CLI), `r-lifecycle`, and the `github` skills (`pr-create`, `pr-description`). Install from the repo's `r-lib/` and `github/` directories.
