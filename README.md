# coding_agent_r

A minimal R-based coding agent built with [`ellmer`](https://ellmer.tidyverse.org/) and the Groq API. The agent can read, write, search, and edit files in your project directory autonomously, using an LLM as its reasoning engine.

## How it works

`chat.R` initialises a `chat_groq()` session and registers a set of file-system tools. When you send a message, the LLM decides which tools to call, executes them locally, and keeps iterating until the task is complete.

```
User prompt
    │
    ▼
chat_groq() ── (tool calls) ──► read_file / write_file / edit_file / ...
    │                                       │
    └───────────── result ◄─────────────────┘
```

## Setup

1. **Install the dependency:**
   ```r
   install.packages("ellmer")
   ```

2. **Add your Groq API key** to a project-level `.Renviron`:
   ```r
   usethis::edit_r_environ(scope = "project")
   ```
   Add the line:
   ```
   GROQ_API_KEY=your_key_here
   ```
   Then restart R.

3. **Source the agent:**
   ```r
   source("chat.R")
   ```

## Usage

```r
chat$chat("Find the function that parses dates and add a unit test for it.")
```

The agent will use its tools to explore the project, locate the relevant code, and make the changes — reading before editing and verifying its work as it goes.

## Tools

Defined in `tools.R` and registered in `chat.R`:

| Tool | Description |
|---|---|
| `read_file` | Read the full contents of a file |
| `write_file` | Overwrite a file with new content |
| `edit_file` | Replace an exact span of text within a file |
| `list_files` | List files in a directory |
| `search_files` | Grep for a regex pattern across all files |
| `run_command` | Run a shell command (after your approval); returns stdout + stderr, plus `[exit status: N]` on failure |

The file tools are confined to the project directory via `safe_path()` (symlinks are resolved, and secrets such as `.Renviron` and `.git` are blocked and hidden from `list_files`/`search_files`). **`run_command` is not sandboxed**, so every command is shown to you and runs only if you type `y`. In a non-interactive session (e.g. `Rscript`) commands are refused.

## Model

Currently using `openai/gpt-oss-120b` via Groq. To change the model, update the `model` argument in `chat.R`:

```r
chat <- chat_groq(
  model = "openai/gpt-oss-120b",
  ...
)
```

See [Groq's model page](https://console.groq.com/docs/models) for available models.

## Reference

This project was inspired by Hadley Wickham's post **[A coding agent is six functions in a trenchcoat](https://substack.com/home/post/p-202740029)** (*Tidy design principles*, June 19, 2026), which walks through building a minimal coding agent in R using `ellmer` — starting with just three tools (read, write, run command) and layering on list, search, and targeted edit to arrive at the same six-tool design used here.

Tool output is capped at 20,000 characters (head and tail kept); change it with `options(coding_agent.max_chars = 50000)`. Commands are stopped after 120 seconds (`options(coding_agent.timeout = 300)` to change).

## Tests

```sh
Rscript tests/run.R
```

Requires `testthat` and `withr`. Tests run against throwaway temp directories and never call the API.
