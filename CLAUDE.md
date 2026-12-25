# coding_agent_r

A minimal coding agent in R: an LLM (Groq `openai/gpt-oss-120b`) driven through [ellmer](https://ellmer.tidyverse.org/) with six file/shell tools. Based on Hadley Wickham's "A coding agent is six functions in a trenchcoat". It is a learning/prototype project, **not an R package** (no DESCRIPTION, NAMESPACE, tests, or renv).

## Layout

| File | Role |
|---|---|
| `chat.R` | Entry point. Creates `chat <- chat_groq(...)` with the system prompt, `source("tools.R")`, registers the six tools with `chat$register_tool(tool(...))`, then runs two example `chat$chat()` calls at the bottom. |
| `tools.R` | Plain R functions, one per tool, plus the `safe_path()` helper. No ellmer dependency. |
| `README.md` | User-facing setup/usage docs. |
| `.Renviron` | Holds `GROQ_API_KEY`. Gitignored. **Never read, print, or commit it.** |
| `.claude/skills/` | Posit agent skills (see below). |

## Running

```r
source("chat.R")   # needs GROQ_API_KEY in .Renviron; restart R after editing it
chat$chat("...")   # interactive follow-ups
```

Note `source("chat.R")` also executes the example prompts at the bottom of the file, which call the live API and the tools (including `write_file`/`run_command`). Comment them out or guard them when developing. Working directory must be the project root, since `tools.R` is sourced by relative path and `safe_path()` treats `.` as the sandbox root.

## Tool contract

Each tool is `function(...)` returning a single character string (ellmer sends it back to the model). Errors raised with `stop()` are reported to the model as tool failures. To add a tool:

1. Write the function in `tools.R`, returning a string.
2. Register it in `chat.R` with `tool(fn, .description = "...", arg = type_string("..."))`. Argument names in `tool()` must match the function's formals exactly.
3. Add it to the README tools table.

Current tools: `read_file`, `write_file`, `run_command`, `list_files`, `search_files`, `edit_file`.

## Sandbox and known gaps

These are real behaviours to be aware of before extending the agent. Fix them if asked, and update the README accordingly.

- **`run_command` is not sandboxed, but is gated by `confirm_command()`**: each command is shown and needs a `y`/`yes` at the prompt; anything else (or a non-interactive session) is refused and the model is told so. Once approved it can still reach anywhere, so read the command before saying yes.
- **File tools:** The file tools (`read_file`, `write_file`, `edit_file`, `list_files`, `search_files`) all go through `safe_path()`, which resolves symlinks, rejects paths outside the project, and blocks sensitive names (`.git`, `.Renviron`, `.env*`, `.Rproj.user`, `.Rhistory`, `.RData`). 
- **Line endings/newlines.** `readLines`/`writeLines` normalise to `\n` and add a trailing newline; `read_file` drops that trailing newline info.
- **No CI.** Tests run locally only.

## Output handling

- Every tool result goes through `truncate_output()`: over `getOption("coding_agent.max_chars", 20000)` characters it keeps the head (60%) and tail (40%) and inserts a note saying how much was omitted.
- `run_command` runs the command in a subshell via `sh -c`, merges stderr into stdout, and appends `[exit status: N]` when non-zero. The shell prints its own exit marker because `system()`/`system2()` raise errors and discard output on status 127.
- Commands are stopped after `getOption("coding_agent.timeout", 120)` seconds (via `system2(timeout=)`); the model gets the partial output plus a timeout note. Only the `sh` process is signalled, so grandchildren (e.g. a `sleep`) may linger as orphans.

## Conventions

- Follow the tidyverse style guide (2-space indent, `snake_case`, `<-`, double quotes, `paste0`). Existing code does; keep it.
- Tools stay small, dependency-free base R where possible; ellmer is only touched in `chat.R`.
- Keep the system prompt short; behaviour guidance belongs there, tool usage guidance in each tool's `.description`.
- Tests: `Rscript tests/run.R` from the project root (testthat 3e + withr). `tests/testthat/helper-tools.R` sources `tools.R` into a fresh environment per test (`local_project()` also makes a temp sandbox dir), so tests can override functions like `confirm_command`. Never call the live API in tests. When adding a tool, add tests for it, including sandbox escapes. Test `tools.R` functions in a temp dir (`withr::local_tempdir()` + `withr::local_dir()`), since they depend on the working directory.
- Never put secrets in tracked files or in tool output sent to the model.

## Skills (`.claude/skills/`, from [posit-dev/skills](https://github.com/posit-dev/skills), MIT)

- `r-testthat`: writing/organising testthat 3+ tests, fixtures, snapshots, mocking. Use when adding tests for `tools.R`.
- `r-tidyverse-style`: behaviour-preserving style cleanup of R code.
- `r-cli`: cli-based messaging, errors (`cli_abort`), progress. Useful for nicer tool errors/logging.
- `critical-code-reviewer`: rigorous review of changes. Worth running on anything touching the sandbox or `run_command`.

Other Posit skills not installed but possibly relevant later: `r-package-development` (if this becomes a package), `r-mirai` (async/parallel), `r-cli-app` (turn the agent into a CLI via Rapp), `r-lifecycle`. Install from `r-lib/` in the repo.
