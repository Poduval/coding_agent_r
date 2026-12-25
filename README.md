<h1 align="center">🤖 coding_agent_r</h1>

<p align="center"><b>Learn how to build a coding agent in R, one small step at a time.</b><br>
A teaching project: runnable examples, a step-by-step tutorial, a workshop guide, and a complete, tested agent built on <a href="https://ellmer.tidyverse.org/">ellmer</a>.</p>

<p align="center"><img src="docs/images/agent-loop.svg" alt="An agent is an LLM running tools in a loop" width="860"></p>

> 🧪 **Trial and demo project.** Built for learning and for showing what is possible with R, not for production. Run it in a scratch folder (a generator is included), keep your work in git, and read the [safety notes](#-safety) before pointing it at anything you care about.

<!-- toc -->
## 📑 Table of contents

- [✨ What is this?](#-what-is-this)
- [🪜 The learning path](#-the-learning-path)
- [🚀 Quick start](#-quick-start)
- [🧰 The full agent's tools](#-the-full-agents-tools)
- [🧠 Project context](#-project-context)
- [⚙️ Configuration](#-configuration)
- [🛡️ Safety](#-safety)
- [🧪 Tests](#-tests)
- [🗂️ Repository map](#-repository-map)
- [🔗 Related work](#-related-work)
- [🙏 Credits](#-credits)
<!-- /toc -->

## ✨ What is this?

A **coding agent** is an LLM that can read, edit and run things in your project, deciding for itself which tool to use next. Tools like Claude Code, Cursor and Posit Assistant work this way. This repo shows that the core idea is *small*: about 30 lines of R gets you a working agent. The rest of the engineering is about making it **useful and safe**.

It grew from Hadley Wickham's post [*A coding agent is six functions in a trenchcoat*](https://tidydesign.substack.com/p/a-coding-agent-is-six-functions-in), extended with ideas from his security follow-up and Posit's [`btw`](https://posit-dev.github.io/btw/) package.

| 🎓 For learners | 🎤 For teachers | 🛠️ For builders |
|---|---|---|
| [Tutorial](docs/TUTORIAL.md): five levels, one idea each | [Workshop guide](docs/WORKSHOP.md): 90-minute plan, demos, exercises | [Full agent](chat.R) with 11 tools, tests, safety layers |
| [Examples](examples/): runnable and short | Demo-project generator with a **fake** secret | [Handbook](docs/HANDBOOK.md): landscape, security, ellmer cheat sheet, roadmap |

## 🪜 The learning path

<p align="center"><img src="docs/images/learning-ladder.svg" alt="Five levels from one tool to a full agent" width="860"></p>

| Level | File | You learn | Tools |
|---|---|---|---|
| 0 | [`00_hello_tool.R`](examples/00_hello_tool.R) | How tool calling works | 1 |
| 1 | [`01_minimal_agent.R`](examples/01_minimal_agent.R) | A coding agent in three functions (⚠️ unsafe on purpose) | 3 |
| 2 | [`02_six_tools.R`](examples/02_six_tools.R) | Precise edits, search, and a path fence | 6 |
| 3 | [`03_human_in_the_loop.R`](examples/03_human_in_the_loop.R) | Approval and call budgets with ellmer hooks | 2 |
| 4 | [`chat.R`](chat.R) | The complete, tested agent | 11 |

👉 **Start here:** [docs/TUTORIAL.md](docs/TUTORIAL.md)

## 🚀 Quick start

```r
# 1. Install
install.packages(c("ellmer", "usethis"))          # + testthat, withr to run the tests

# 2. Add a free Groq key (https://console.groq.com/) to a project-level .Renviron
usethis::edit_r_environ(scope = "project")         # add: GROQ_API_KEY=your_key_here
# ...then restart R

# 3. Make a safe playground and run the first example
source("examples/make_demo_project.R")
setwd(make_demo_project())                         # scratch folder with a FAKE secret
source(file.path(getOption("coding_agent.home"), "examples/00_hello_tool.R"))
```

Then try the full agent:

```r
source(file.path(getOption("coding_agent.home"), "chat.R"))   # builds `chat`, no API call yet
agent_ask(chat, "Find the function that parses dates and add a unit test for it.")
```

`agent_ask()` resets the tool-call budget, runs the prompt, and prints the session cost. Use another provider with `build_agent(chat = ellmer::chat_anthropic())`, or change the one line in [`examples/helpers.R`](examples/helpers.R).

## 🧰 The full agent's tools

| | Tool | Purpose | Approval |
|---|---|---|---|
| 📖 | `read_file` | Read a file or a line range | no |
| ✏️ | `write_file` | Create or overwrite a file | no |
| 🩹 | `edit_file` | Replace text that appears **exactly once** | no |
| 📂 | `list_files` | List a directory | no |
| 🔎 | `glob_files` | Find files by pattern (`*.R`) | no |
| 🕵️ | `search_files` | Regex search, `path:line: text` | no |
| 🌿 | `git_status` `git_diff` `git_log` | Read-only git (no shell, secrets excluded) | no |
| 💻 | `run_command` | Shell: stdout + stderr, exit status, timeout | **yes, every time** |
| 💬 | `ask_user` | The model asks *you* a question | n/a |

Every result is capped at 20,000 characters (head and tail kept). The functions live in [`tools.R`](tools.R); their descriptions and argument types in `tool_specs()` in [`agent.R`](agent.R).

## 🧠 Project context

If the working directory has an `AGENTS.md` (or else `CLAUDE.md`), the agent appends it to its system prompt, along with the date, platform and whether it is a git repo. This is the same convention as Posit Assistant and `btw`.

## ⚙️ Configuration

| Option | Default | Meaning |
|---|---|---|
| `coding_agent.max_chars` | `20000` | Max characters per tool result |
| `coding_agent.timeout` | `120` | Seconds before `run_command` is stopped |
| `coding_agent.max_tool_calls` | `50` | Tool calls allowed per `agent_ask()` |
| `coding_agent.home` | `"."` | Where this repo is, when you run from another directory |

```r
options(coding_agent.timeout = 300, coding_agent.max_tool_calls = 100)
```

## 🛡️ Safety

An agent's safety lives in its **harness**, not the model. Every tool call passes through layers:

<p align="center"><img src="docs/images/safety-layers.svg" alt="Safety layers between the model and your machine" width="820"></p>

- ✅ File tools are confined to the project: symlinks resolved, `..` escapes rejected, and `.git`, `.Renviron`, `.env*`, `.Rproj.user`, `.Rhistory`, `.RData` blocked (any case). Secrets never reach the LLM provider *through the tools*.
- ✅ Shell commands need your `y` every time, and time out. Git is read-only and shell-free.
- ✅ A tool-call budget stops runaway loops.
- ❌ **Not covered:** an approved command is not sandboxed; there is no prompt-injection defence; approval prompts invite click-through fatigue; secrets outside dotfiles are not detected.

Details, the threat model and the roadmap are in the [handbook's Security chapter](docs/HANDBOOK.md#-5-security).

## 🧪 Tests

```sh
Rscript tests/run.R
```

Needs `testthat`, `withr` and `ellmer`. The suite makes **no API calls**: tools run in throwaway temp directories, agents are built with a dummy key, and the learning examples are checked to build offline.

## 🗂️ Repository map

| Path | Contents |
|---|---|
| [`examples/`](examples/) | 🪜 Levels 0 to 3, shared helpers, demo-project generator |
| [`chat.R`](chat.R) | 🏁 Level 4 entry point: builds `chat` |
| [`agent.R`](agent.R) | Tool specs, system prompt, project context, guards, `agent_ask()` |
| [`tools.R`](tools.R) | Tool functions, `safe_path()`, `truncate_output()`, `confirm_command()` |
| [`tests/`](tests/) | testthat suite |
| [`docs/TUTORIAL.md`](docs/TUTORIAL.md) | 🎓 Step-by-step tutorial |
| [`docs/WORKSHOP.md`](docs/WORKSHOP.md) | 🎤 Facilitator's guide |
| [`docs/HANDBOOK.md`](docs/HANDBOOK.md) | 📚 Research handbook with sources |
| [`docs/images/`](docs/images/) | 🖼️ Diagrams (SVG) |
| [`.claude/skills/`](.claude/skills/) | 🧩 Agent Skills for AI assistants developing this repo |
| [`CLAUDE.md`](CLAUDE.md) | Orientation for AI assistants |

## 🔗 Related work

[`btw`](https://posit-dev.github.io/btw/) (a much fuller R toolkit) · [`mcptools`](https://cran.r-project.org/package=mcptools) · [Posit Assistant](https://assistant.posit.co/) · [`commons`](https://opensource.posit.co/blog/2026-09-15_commons-0-1-0) · Thorsten Ball's [How to Build an Agent](https://ampcode.com/notes/how-to-build-an-agent) · [more in the handbook](docs/HANDBOOK.md#-11-sources)

## 🙏 Credits

Inspired by Hadley Wickham's *A coding agent is six functions in a trenchcoat* (19 Jun 2026) and *Help! My coding agent can run code* (2 Jul 2026). Built with [ellmer](https://ellmer.tidyverse.org/). Skills from [posit-dev/skills](https://github.com/posit-dev/skills) (MIT).
