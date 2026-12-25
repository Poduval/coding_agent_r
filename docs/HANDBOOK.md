# 📚 Coding agents in R: a handbook

Everything known about building coding agents in R, gathered while developing this project. Research date: **25 December 2026**. The field moves quickly (most sources below are from the last six months), so each claim lists where it came from and anything unverified is flagged.

> 🗺️ **At a glance**
>
> | If you want to... | Go to |
> |---|---|
> | understand the idea | [§1](#-1-what-a-coding-agent-is) |
> | know what exists in R today (and whether Hadley is still researching this) | [§2](#-2-the-rposit-landscape) |
> | design good tools | [§4](#-4-tool-design) |
> | understand the risks | [§5](#-5-security) |
> | look up ellmer's API | [§6](#-6-ellmer-api-cheat-sheet) |
> | see what to build next | [§10](#-10-roadmap) |
>
> 🎓 Learning rather than researching? Start with the [tutorial](TUTORIAL.md).

<!-- toc -->
## 📑 Table of contents

- [🧠 1. What a coding agent is](#-1-what-a-coding-agent-is)
- [🗺️ 2. The R/Posit landscape](#-2-the-rposit-landscape)
  - [📰 Hadley Wickham's series (the origin of this project)](#-hadley-wickhams-series-the-origin-of-this-project)
  - [📦 Posit's products and packages](#-posits-products-and-packages)
  - [🔬 2.1 btw in detail](#-21-btw-in-detail)
- [🧩 3. Anatomy of an agent](#-3-anatomy-of-an-agent)
- [🔧 4. Tool design](#-4-tool-design)
- [🔐 5. Security](#-5-security)
  - [☠️ 5.1 Threat model (Hadley, 2 Jul 2026)](#-51-threat-model-hadley-2-jul-2026)
  - [🛡️ 5.2 Three protections](#-52-three-protections)
  - [✅ 5.3 What this project does](#-53-what-this-project-does)
  - [⚠️ 5.4 Known gaps (be honest about these)](#-54-known-gaps-be-honest-about-these)
- [📖 6. ellmer API cheat sheet](#-6-ellmer-api-cheat-sheet)
- [🏗️ 7. This project's design](#-7-this-projects-design)
- [🧬 8. Context, memory, skills and sub-agents](#-8-context-memory-skills-and-sub-agents)
- [🧪 9. Testing and evaluating agents](#-9-testing-and-evaluating-agents)
- [🛣️ 10. Roadmap](#-10-roadmap)
- [📎 11. Sources](#-11-sources)
<!-- /toc -->

---

## 🧠 1. What a coding agent is

Simon Willison's definition, which Posit's own write-ups adopt: an agent is **an LLM running tools in a loop**. Thorsten Ball (Amp) puts it as "an LLM, a loop, and enough tokens". A *coding* agent is one whose tools let the model explore and edit a codebase the way a person would: read, write, edit, list, search, run commands.

The loop:

1. Send the conversation (system prompt + history + tool definitions) to the model. The API is stateless, so the client resends everything each turn.
2. If the reply contains **tool requests**, run them locally and append the **tool results** to the history.
3. Go to 1 until the model replies without requesting tools.

The model never executes anything itself; your code does. That is why every safety property of an agent lives in the harness, not the model.

<p align="center"><img src="images/agent-loop.svg" alt="The agent loop" width="860"></p>

Real products (Claude Code, Cursor, Codex, Posit Assistant) add large system prompts, context management, permission systems, UI, sub-agents and more, but the core is the loop above. Hadley's summary: it's "no Claude Code, but in the same galaxy". Community-extracted production system prompts are collected at [Piebald-AI/claude-code-system-prompts](https://github.com/Piebald-AI/claude-code-system-prompts).

## 🗺️ 2. The R/Posit landscape

### 📰 Hadley Wickham's series (the origin of this project)

Hadley writes the "AI for data science" Substack (`tidydesign.substack.com`, redirects to `substack.hadley.nz`). He **is continuing the research**, as a multi-week series on building and securing agents:

| Date | Post | Gist |
|---|---|---|
| 19 Jun 2026 | [A coding agent is six functions in a trenchcoat](https://tidydesign.substack.com/p/a-coding-agent-is-six-functions-in) | Build a coding agent with ellmer. Six tools: read, write, edit, list, search, run command. Only read/write/run are essential; the shell is the "get out of jail free" card. `safe_path()` sandboxing for file tools; dotfiles (API keys) skipped by default. |
| ~26 Jun 2026 | A post on tightly scoped tools (title not retrieved) | Referred to as "last week's post" in the next one. Rules: read/write only under the current directory; never touch dotfiles. |
| 2 Jul 2026 | [Help! My coding agent can run code](https://tidydesign.substack.com/p/help-my-coding-agent-can-run-code) | Why narrow tools do not scale; the three protections (permission, sandbox, LLM review); what counts as a dangerous operation. |
| announced for ~9 Jul 2026 | The "lethal trifecta" and prompt-injection tricks | Announced at the end of the 2 Jul post. **Not verified whether it was published or what it says.** |

Posit Assistant itself just gained the LLM-review feature Hadley describes (linked from his post to a Bluesky post by Simon Couch).

```mermaid
timeline
    title Posit's data-science agents and Hadley's series
    2024-12 : Databot conceived
    2025-02 : Claude Code released
    2025-08 : Databot launches
    2026-04 : Posit Assistant arrives in RStudio
    2026-06 : Posit Assistant arrives in Positron : Hadley's trenchcoat post
    2026-07 : Hadley on running code safely : mcptools 1.0.0
    2026-09 : ellmer 0.5.0 : commons 0.1.0 : btw 1.5.0
```

### 📦 Posit's products and packages

| Name | What it is | Notes |
|---|---|---|
| **ellmer** | R package for LLM chat, tool calling, structured output | Tidyverse team. CRAN. Docs show 0.5.2; 0.5.0 released Sep 2026. The foundation this project uses. Python sibling: **chatlas**. |
| **btw** | "A toolkit for connecting R and LLMs": 38 ready-made tools in 13 groups, a Shiny chat app, project context files, custom agents, skills | By Garrick Aden-Buie, Simon Couch, Joe Cheng. CRAN, MIT. Site showed 1.5.1; last dated release 1.5.0 on 2026-09-09. Closest thing to a "complete" R coding-agent toolkit. See [§2.1](#-21-btw-in-detail). |
| **mcptools** | Model Context Protocol servers and clients for R | R as MCP *server* (Claude Desktop/Code, Copilot, Positron Assistant can run code in your R session) and as MCP *client* (use third-party MCP servers as ellmer tools). 1.0.0 in Jul 2026. `btw::btw_mcp_server()` builds on it. |
| **Posit Assistant** | Posit's agent for data science in RStudio, Positron and the terminal | Connects to live R/Python sessions; AGENTS.md project memory; approval modes (reported as Normal / YOLO / Restricted) and per-tool permissions; extension points via MCP and skills. Built on the Databot codebase. Needs the Posit AI subscription in RStudio; Positron is reported as bring-your-own-key. Sources disagree on details; check current docs. |
| **Positron Assistant** | Earlier Positron-only agent (forked from GitHub Copilot) | Superseded by Posit Assistant. History post said it stays "until Q3 2026"; current status not verified. |
| **Databot** | Exploratory-data-analysis agent in Positron (launched 28 Aug 2025) | Superseded. Its lasting ideas: show the model its own results (tables, plots), pause every N tool calls to summarise, always suggest next steps. |
| **commons** | Framework for "trustworthy self-service data analysis agents" (R and Python); 0.1.0 on CRAN Sep 2026 | Agent first searches trusted, reviewed code; answers are labelled verified/untrusted *deterministically from the analysis path*, not by the model. Ships an agent skill. |
| **shinychat** | Chat UI for Shiny (R 0.5.0, Python 0.7.1, Sep 2026) | Conversation history, grouped tool-call rows, citations. Use to give an ellmer agent a GUI. |
| **posit-dev/skills** | Posit's collection of [Agent Skills](https://github.com/posit-dev/skills) | Groups: `r-lib` (r-testthat, r-tidyverse-style, r-cli, r-cli-app, r-mirai, r-lifecycle, r-package-development, r-cran-*), `posit-dev` (critical-code-reviewer, implement, new-work, review-testing, describe-design, working-on), `github` (pr-create, pr-description, pr-threads-*), `open-source`, `shiny`, `quarto`, `connect`, `brand-yml`, `ggsql`, `alt-text`. |

Other items from Posit's June 2026 newsletter: Shiny for R 1.15 ships an Agent Skill; a plotnine skill exists; eight packages (Shiny, plumber2, mirai, httr2, ellmer, knitr, testthat, DBI) gained OpenTelemetry instrumentation.

How the R packages relate (as documented; arrows mean "builds on" or "talks to"):

```mermaid
flowchart LR
    me["this project<br/>coding_agent_r"] --> ellmer
    ellmer["ellmer<br/>LLM chat + tool calling"] --> btw["btw<br/>38 tools, agents, skills"]
    ellmer --> mcptools["mcptools<br/>MCP server and client"]
    ellmer --> commons["commons<br/>trusted-analysis agents"]
    ellmer --> shinychat["shinychat<br/>chat UI for Shiny"]
    btw -. "btw_mcp_server()" .-> mcptools
    pa["Posit Assistant<br/>RStudio, Positron, terminal"] -. "extends via MCP and skills" .- mcptools
```

**Why so many?** Joe Cheng's [history post](https://opensource.posit.co/blog/2026-06-11_history-of-posit-data-science-agents/) (11 Jun 2026) explains: forking a host tool (Copilot) gave speed but poor control over what reaches the model; Claude Code's approach (general tools, trust the model to gather context) won; Databot's narrow scope hurt because EDA leads into scripts, apps and pipelines; naming confusion is a real cost.

### 🔬 2.1 btw in detail

Useful both as a tool and as a design reference. (From the btw site; per-tool pages not all read.)

- **Three workflows:** `btw()` copies context to your clipboard; `btw_app()` launches a Shiny chat with a tool sidebar; `btw_client()` / `btw_tools()` give a pre-configured ellmer chat or a tool list. `btw_mcp_server()` exposes tools over MCP. A `btw` CLI exists (built on Rapp).
- **Tool groups:** `agent` (sub-agent delegation), `cran`, `docs` (help pages, vignettes, NEWS), `env` (describe data frames/environment), `files` (list, read, write, search, **replace**, **edit with hashline references**, **patch**), `git` (status, diff, log, commit, branch create/checkout/list), `github`, `ide`, `pkg` (check, test, coverage, document, load_all), `run` (run R code; opt-in), `sessioninfo`, `skills`, `web` (read URL as Markdown).
- **Safety features:** `run` is opt-in (runs arbitrary R in your session); each tool toggles in the app; `files_replace` requires a unique match unless `replace_all`; `files_edit` anchors edits to line hashes so stale edits are rejected; `files_patch` is atomic. The docs describe no central permission/allowlist system.
- **Project context:** `btw.md` (YAML front matter: `client`, `tools`, `options`; Markdown body becomes system prompt). Lookup priority `btw.md` > `AGENTS.md` > `CLAUDE.md`; user-level `~/.btw/btw.md` merged underneath.
- **Custom agents:** Markdown files in `.btw/agents/` with `name`, `description`, `tools`, optional `client`; each becomes a `btw_tool_agent_<name>` the main chat can delegate to, in an isolated session.
- **Skills:** the Agent Skills format; discovered in `.btw/skills/`, `.agents/skills/`, user dir, and attached packages' `inst/skills/`; installable from GitHub.

## 🧩 3. Anatomy of an agent

| Part | Purpose | In this project |
|---|---|---|
| **Model / client** | The LLM and provider | `ellmer::chat_groq("openai/gpt-oss-120b")` in `build_agent()`; pass any ellmer chat via `build_agent(chat = )` |
| **System prompt** | Role, working style, rules | `default_system_prompt` + environment + project context (`build_system_prompt()`) |
| **Tools** | What it can do | `tools.R` + `tool_specs()` |
| **Loop** | Request, run tools, repeat | ellmer's `chat$chat()` |
| **Guards** | Limits and approvals | `make_tool_guard()` (call budget), `confirm_command()`, `safe_path()`, `truncate_output()` |
| **Context / memory** | Project knowledge across sessions | `AGENTS.md` / `CLAUDE.md` appended to the system prompt |
| **Observability** | Cost, traces | `agent_ask()` prints session cost; ellmer emits OpenTelemetry spans (>= 0.4.1) |

Good-practice lines in the system prompt (from Hadley's and Claude Code's prompts): read before you edit; run tests after changes; keep going until done. They matter more than they look, because the harness cannot enforce them.

## 🔧 4. Tool design

Distilled from Hadley's posts, Amp's guide and btw:

1. **Few tools, well described.** Models handle many tools poorly. The description is the only documentation the model sees: say *when* to use it and how it differs from neighbours ("prefer `edit_file` over `write_file`").
2. **The shell is the escape hatch, not the interface.** A dedicated `list_files`/`search_files` beats `ls`/`grep` because inputs are simpler, output is cleaner and it works on Windows.
3. **Return strings; return errors as strings.** A failed tool call should tell the model what went wrong so it can retry. Never crash the loop.
4. **Edit by exact replacement**, not rewrite. Cheaper, faster and a bad edit fails loudly. Production variants add: multiple-match guard (this project has it), whitespace tolerance, detection of concurrent human edits, and hash-anchored edits (btw) or atomic patches.
5. **Bound everything**: output size, runtime, number of tool calls, number of rounds.
6. **Tune by experiment.** Output formats (e.g. how directories are marked) change model behaviour; try variants.
7. **Show the model its own work** (Databot): diffs, test output, plots.
8. **Annotate** (`read_only_hint`, `destructive_hint`, ...) so UIs and reviewers can reason about tools. These are hints, not enforcement.

## 🔐 5. Security

### ☠️ 5.1 Threat model (Hadley, 2 Jul 2026)

A **dangerous operation** is expensive, time-consuming or impossible to undo. Roughly easiest to hardest to undo:

- modifying or deleting files git does not track;
- deleting a database table (backups lose recent changes);
- spending money (a token-burning loop, a credit card);
- sending an email;
- revealing secrets, PII or confidential data.

<p align="center"><img src="images/safety-layers.svg" alt="Safety layers between the model and your machine" width="860"></p>

Also in the threat model: **prompt injection** and the **"lethal trifecta"** (Simon Willison): an agent with access to private data, exposure to untrusted content, and a way to exfiltrate is exploitable. Everything a tool returns is both sent to a third-party LLM and read as potential instructions.

### 🛡️ 5.2 Three protections

| Protection | Strength | Weakness |
|---|---|---|
| **Ask permission** | Simple, transparent | "Security theatre": nearly every request is safe, so users click yes. Prefix allowlists fail because CLI subcommands mix safe and dangerous (`git push` vs `git push --force`, `gh issue list` vs `gh issue delete`). Chained commands are risky collectively. |
| **Sandbox** | OS enforces limits regardless of what the model does | Needs a writable temp dir, read access to R libraries, write access to install packages, and often network (with a host allowlist that becomes tedious). |
| **LLM review** | Current state of the art per Hadley: run in a sandbox; when a call fails, a second LLM judges the code and conversation | Judging is hard; some actions should be refused even if the user asks. Now in Posit Assistant. |

Practical guidance repeated across sources (secondary, unvetted: run agents in disposable containers/VMs with least-privilege filesystem, network and identity; avoid "skip all permissions" modes outside throwaway environments; the harness itself can be the weak point if some calls bypass the sandbox).

### ✅ 5.3 What this project does

| Control | Where | Protects against |
|---|---|---|
| `safe_path()` on all file tools | `tools.R` | Reading/writing outside the project; resolves symlinks; collapses `..` through missing directories |
| Sensitive-name blocklist (`.git`, `.Renviron`, `.env*`, `.Rproj.user`, `.Rhistory`, `.RData`; case-insensitive) | `is_sensitive()` | Leaking keys to the LLM provider via read/list/search/glob/git |
| `walk_files()` | `tools.R` | Search/glob entering sensitive dirs or following symlinks out |
| Git secret excludes | `git_diff()`, `git_status()` | Tracked secret files appearing in diffs |
| `confirm_command()` | `run_command` | Any shell command without a human `y`; refuses when non-interactive |
| Timeout, output cap | `run_command`, `truncate_output()` | Hangs, context flooding |
| Tool-call budget | `make_tool_guard()` | Runaway loops |
| Read-only git tools run without a shell | `run_git()` | Command injection; approval fatigue for common read operations |

### ⚠️ 5.4 Known gaps (be honest about these)

- **An approved command is unsandboxed.** It can read `.Renviron`, `cd ..`, or touch the network.
- **Approval fatigue.** Every shell command prompts; Hadley's critique applies.
- **`safe_path()` is a path check, not an OS sandbox.** TOCTOU races with symlinks are possible.
- **No prompt-injection defence** beyond not auto-running anything dangerous. File contents are fed to the model verbatim.
- **No network tools**, so exfiltration is limited to shell commands the user approves.
- **Secrets outside dotfiles** (e.g. in `config.R`) are not detected.

See the roadmap for next steps, and run the `agent-security-review` skill on any change.

## 📖 6. ellmer API cheat sheet

Version note: the local install is **0.2.1**; current docs show **0.5.2**. `agent.R` supports both `tool()` signatures.

```r
library(ellmer)
chat <- chat_groq(model = "openai/gpt-oss-120b", system_prompt = "...")  # needs GROQ_API_KEY
chat$chat("prompt")                    # runs the whole tool loop
chat$get_cost(); chat$get_tokens()     # usage
```

**Defining tools**

```r
# ellmer <= 0.2.x
tool(fn, "description", path = type_string("..."), .name = "read_file",
     .annotations = tool_annotations(read_only_hint = TRUE))
# ellmer >= 0.3.0
tool(fn, description = "...", arguments = list(path = type_string("...")),
     name = "read_file", annotations = tool_annotations(read_only_hint = TRUE))
chat$register_tool(t)    # or register_tools(list(...)); chat$get_tools()
```

Types: `type_string()`, `type_integer()`, `type_number()`, `type_boolean()`, `type_array()`, `type_enum()`, `type_object()`; `required = FALSE` for optional. `type_ignore()` (0.4.0+) for arguments the model must not supply.

**Return values**: string / atomic vector / JSON string / `Content` (images and PDFs via `content_image_file()` etc.). Returning data frames or lists is **deprecated in 0.5.0**.

**Approval and limits**

```r
chat$on_tool_request(function(request) {        # one argument: request
  if (!ok(request@name, request@arguments)) tool_reject("The user declined.")
})
chat$on_tool_result(function(result) ...)
```

`tool_reject(reason)` stops the call before the function runs; the model sees the reason. Also usable inside a tool (e.g. with `utils::askYesNo()`). ellmer has **no built-in max-rounds setting**; budget in a callback (see `make_tool_guard()`).

**Newer hooks**: `chat$on_request_start(function(turns))` / `on_request_end(function(turn))` around every model request including each tool-loop round (0.5.0); `chat$token_count()` (0.5.0, estimate before sending); `chat$get_rounds()`; `tool_context()` for a tool to read its own request and history (0.5.0); OpenTelemetry spans per tool call (0.4.1); `tool_mode = "sequential" | "concurrent"` for async chats; compact history with `chat$set_turns(...)`.

**Gotchas**: unnamed tools get names like `tool_001` on old versions (set `.name`); the docs' annotation example uses `annotations =` while old `tool()` takes `.annotations`; sourcing a script that calls `chat$chat()` calls the live API.

## 🏗️ 7. This project's design

<p align="center"><img src="images/learning-ladder.svg" alt="The learning ladder" width="800"></p>

```mermaid
flowchart LR
    chat["chat.R<br/>entry point"] --> agent["agent.R<br/>specs, prompt, guards"]
    agent --> tools["tools.R<br/>the tool functions"]
    agent --> ellmer["ellmer"]
    tests["tests/"] --> tools
    tests --> agent
    examples["examples/<br/>levels 0 to 3"] --> ellmer
```

```
chat.R      entry point: build_agent(), commented examples
agent.R     tool_specs(), make_tool(), prompt + project context, guard, agent_ask()
tools.R     the tool functions, safe_path(), truncate_output(), confirm_command()
examples/   learning ladder, levels 0 to 3, and a demo-project generator
tests/      testthat 3e suite (no API calls)
docs/       handbook, tutorial, workshop guide, images
.claude/skills/   Agent Skills for developing it (Posit's + project-specific)
```

Tools (11): `read_file` (with line ranges), `write_file`, `edit_file` (exact-once), `list_files`, `glob_files`, `search_files`, `git_status`, `git_diff`, `git_log`, `run_command` (approval, stderr, exit status, timeout), `ask_user`.

Compared with Hadley's six: adds line-range reads, glob, read-only git, a clarifying-question tool, project context, a call budget, cost reporting, and the full safety layer above. Compared with btw: far smaller (no R-session, docs, CRAN or package tools; no patch/hash-edit; no sub-agents or skills loader), but self-contained, base-R, and readable in an afternoon.

**Configuration (R options)**

| Option | Default | Effect |
|---|---|---|
| `coding_agent.max_chars` | 20000 | Cap on each tool result (head and tail kept) |
| `coding_agent.timeout` | 120 | Seconds before `run_command` is stopped |
| `coding_agent.max_tool_calls` | 50 | Tool calls allowed per `agent_ask()` |
| `coding_agent.home` | `"."` | Repo location when running from another directory |

## 🧬 8. Context, memory, skills and sub-agents

- **Project memory.** `AGENTS.md` is the cross-tool convention (Posit Assistant, btw, Codex and others read it); Claude Code reads `CLAUDE.md`. This agent loads `AGENTS.md`, else `CLAUDE.md`, into its system prompt (8,000-character cap). Keep it to what cannot be derived from the code: commands, conventions, gotchas.
- **Agent Skills** ([agentskills.io](https://agentskills.io) standard, as referenced by btw): a folder with `SKILL.md` (YAML `name` + `description`, Markdown body) plus optional `references/`, `scripts/`, `assets/`. The description decides when the model loads it; bodies load on demand ("progressive disclosure"). Works across Claude Code, Codex and Posit's tools. Locations: Claude Code `.claude/skills/`; btw `.btw/skills/` or `.agents/skills/`.
- **Skills in this repo**: Posit's `r-testthat`, `r-tidyverse-style`, `r-cli`, `critical-code-reviewer`, plus project-specific `add-agent-tool`, `agent-security-review`, `ellmer-agent-patterns`.
- **Sub-agents.** btw's `agent` group delegates to a specialised assistant with its own prompt, tools and isolated session; the final answer returns as a tool result. Not implemented here; see the roadmap.
- **Context-window management.** Long sessions overflow. Options: truncate tool output (done), compact history with `on_request_start()` + `set_turns()`, summarise old turns, use sub-agents for noisy work.

## 🧪 9. Testing and evaluating agents

- **Unit-test the tools, not the model.** All tools are plain functions; test them in a temp dir (`withr::local_tempdir()` + `local_dir()`). Include sandbox-escape tests (`..`, symlinks, absolute paths, secrets). This project: `Rscript tests/run.R`, which also builds every learning example offline and checks the docs (tables of contents, links, images).
- **Test wiring without the API.** `chat_groq()` only needs the key variable to exist; tests build the full agent with a dummy key and assert the registered tools, system prompt and guard behaviour.
- **Mock approval.** Override `confirm_command` in the test environment.
- **Evaluate behaviour separately.** Whether the agent solves tasks needs LLM evals. Posit has an R eval framework named **vitals** (from general knowledge; not verified in this research). Keep eval sets small, versioned and cheap to run.
- **Watch cost.** `agent_ask()` reports cumulative cost; `chat$token_count()` can pre-check size on ellmer >= 0.5.

## 🛣️ 10. Roadmap

Roughly by value:

1. **OS sandbox for `run_command`.** Run approved commands under a confinement profile (deny writes outside the project, deny network by default; allow R temp dir and library reads). Hadley names no specific mechanism; candidates are `sandbox-exec` on macOS (deprecated but functional), bubblewrap on Linux, or a Docker container. This is the single biggest security gain.
2. **Smarter approvals.** Per-command-class policy, session "always allow" for read-only commands, and ellmer's `on_tool_request` + `tool_reject()` for non-command tools.
3. **LLM review of failures** (Hadley's "state of the art"): when a sandboxed command fails, a second model decides whether to escalate.
4. **Prompt-injection hardening**: flag tool output that looks like instructions; keep untrusted-content tools (web) separate and approved; never combine private data + web + send in one session.
5. **Better editing**: line-hash anchoring or an atomic `apply_patch` (as in btw), whitespace-tolerant matching, concurrent-edit detection.
6. **Package-aware tools**: run testthat, `devtools::check()`, document, coverage; describe data frames; read help pages (btw has all of these).
7. **Sub-agents and skills loader**: delegate noisy exploration; load `.claude/skills/` on demand.
8. **MCP** via mcptools: use external tool servers, or expose these tools to other clients.
9. **Context management**: history compaction, token budgets.
10. **Front-ends**: shinychat app; non-Groq providers behind `build_agent(chat = )`.
11. **Observability**: OpenTelemetry spans; transcript logging to a file.
12. **Evals** with vitals.

## 📎 11. Sources

Primary (read in full):

- Hadley Wickham, [A coding agent is six functions in a trenchcoat](https://tidydesign.substack.com/p/a-coding-agent-is-six-functions-in), 19 Jun 2026.
- Hadley Wickham, [Help! My coding agent can run code](https://tidydesign.substack.com/p/help-my-coding-agent-can-run-code), 2 Jul 2026.
- Joe Cheng, [A brief and biased history of Posit data science agents](https://opensource.posit.co/blog/2026-06-11_history-of-posit-data-science-agents/), 11 Jun 2026.
- Posit, [AI Newsletter: ellmer, shinychat and commons](https://opensource.posit.co/blog/2026-09-18_ai-newsletter/), 18 Sep 2026.
- Thorsten Ball (Amp), [How to Build an Agent](https://ampcode.com/notes/how-to-build-an-agent), 15 Apr 2025 (Go, but the clearest general walk-through).
- [btw documentation](https://posit-dev.github.io/btw/) incl. [tools](https://posit-dev.github.io/btw/reference/btw_tools.html), [btw.md](https://posit-dev.github.io/btw/articles/btw-md.html), [custom agents](https://posit-dev.github.io/btw/articles/custom-agents.html).
- ellmer docs: [news](https://ellmer.tidyverse.org/news/index.html), [Chat](https://ellmer.tidyverse.org/reference/Chat.html), [tool_reject](https://ellmer.tidyverse.org/reference/tool_reject.html), [tool_annotations](https://ellmer.tidyverse.org/reference/tool_annotations.html), [tool calling](https://ellmer.tidyverse.org/articles/tool-calling.html). Part of the news page (older versions) was read via summary.
- [posit-dev/skills](https://github.com/posit-dev/skills) (repository listing and skill files).

From search results only (not read in full): [mcptools](https://cran.r-project.org/web/packages/mcptools/index.html) and its [1.0.0 post](https://opensource.posit.co/blog/2026-07-06_mcptools-1-0-0/); [Posit Assistant](https://assistant.posit.co/) and [Posit AI what's new](https://docs.posit.co/posit-ai/whats-new/index.html); [ellmer 0.5.0 post](https://opensource.posit.co/blog/2026-09-14_ellmer-0-5-0/); [Posit June 2026 newsletter](https://posit.co/blog/2026-06-glimpse).

Background reading:

- Simon Willison, [Tools in a loop](https://simonwillison.net/2025/May/22/tools-in-a-loop/) and [The lethal trifecta](https://simonwillison.net/2025/Jun/16/the-lethal-trifecta/).
- [Piebald-AI/claude-code-system-prompts](https://github.com/Piebald-AI/claude-code-system-prompts).
- Agent sandboxing articles surfaced in search (secondary, unvetted): Fora Soft, "AI Agent Security: Sandboxing Coding Agents, Tested"; bbv, "Sandbox All the Things".

**Not found / unverified:** whether Hadley's lethal-trifecta post and any later posts exist; Posit Assistant's current approval-mode details; whether Positron Assistant has been retired; Hadley's own title for the ~26 Jun scoped-tools post.
