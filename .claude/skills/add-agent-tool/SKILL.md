---
name: add-agent-tool
description: Add a new tool to the coding agent in this repo (a function in tools.R plus a spec in agent.R, tests and docs). Use when the user asks for a new agent capability, tool, or "function the agent can call", or to change an existing tool's arguments or description.
---

# Add (or change) an agent tool

A tool is two things: an R function in `tools.R` and a spec entry in `tool_specs()` in `agent.R`. `chat.R` needs no change; `build_agent()` registers every spec.

## Steps

1. **Decide whether it should be a tool at all.** `run_command` already covers anything, but it needs approval on every call and its output is noisy. A dedicated tool is worth it when the operation is common, can be made safe by narrow arguments, or benefits from structured output (git status, glob). Prefer a few good tools over many (models handle many tools poorly).
2. **Write the function in `tools.R`.**
   - Returns exactly one character string (the model reads it). Errors: `stop("clear message")`; ellmer reports them to the model.
   - Any path argument goes through `safe_path()` first. Never open a user-supplied path directly.
   - Wrap the result in `truncate_output()`.
   - Never run user-supplied text through a shell. Use `system2(cmd, shQuote(args))` with fixed arguments (see `run_git()`), or require `confirm_command()`.
   - Optional arguments default to `NULL`/a literal; the model may omit them or send `NA`.
   - Keep it base R. No new package dependencies without asking.
3. **Add a spec to `tool_specs()`** in `agent.R`: `fn` (function name, also the tool name), `description` (tell the model *when* to use it and what the arguments mean), `args` (`ellmer::type_*()`, `required = FALSE` for optional ones), `annotations` (`read_only_hint`, `destructive_hint`, `idempotent_hint`, `open_world_hint`). A test checks that `args` match the function's formals.
4. **Write tests** in `tests/testthat/` using `local_project()` (temp sandbox) and `load_tools()`/`load_agent()`. Always include: normal use, empty/NULL arguments, a path outside the project, a sensitive file (`.Renviron`), and oversized output. Run `Rscript tests/run.R`.
5. **If the tool is not read-only**, add its name to the `writers` vector in `tests/testthat/test-agent.R` and make sure it needs approval or is confined to the project.
6. **Update docs**: the tool table in `README.md`, the catalogue in `docs/HANDBOOK.md`, the tool counts in the README/tutorial ("11 tools") and the list in `CLAUDE.md`. Run `Rscript docs/update_toc.R` if headings changed. Run the `agent-security-review` skill if the tool writes, deletes, runs code or touches the network.

## Description-writing tips

State when to use it vs. alternatives ("prefer edit_file over write_file"), argument semantics (1-based, inclusive), and limits. The model has only the description to go on.
