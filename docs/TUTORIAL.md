# 🎓 Build a coding agent in R: a step-by-step tutorial

> **Goal:** by the end you will understand, and have run, a coding agent in R, starting from a single tool and ending with a safe, tested, 11-tool agent. Each step adds **one idea**. Allow about 60 to 90 minutes.

<p align="center"><img src="images/learning-ladder.svg" alt="The learning ladder: five levels from one tool to a full agent" width="800"></p>

<!-- toc -->
## 📑 Table of contents

- [🧭 Before you start](#-before-you-start)
- [🧪 Level 0: Hello, tool calling](#-level-0-hello-tool-calling)
- [🌱 Level 1: A coding agent in three functions](#-level-1-a-coding-agent-in-three-functions)
- [🧰 Level 2: Six tools and a fence](#-level-2-six-tools-and-a-fence)
- [🙋 Level 3: Keep a human in the loop](#-level-3-keep-a-human-in-the-loop)
- [🏁 Level 4: The full agent](#-level-4-the-full-agent)
- [🧯 Troubleshooting](#-troubleshooting)
- [🔭 Where next](#-where-next)
<!-- /toc -->

## 🧭 Before you start

**You need**

| ✅ | What | How |
|---|---|---|
| ☐ | R 4.1+ | [r-project.org](https://www.r-project.org/) |
| ☐ | The `ellmer` package | `install.packages("ellmer")` |
| ☐ | A free [Groq](https://console.groq.com/) API key | Sign up, create a key |
| ☐ | The key in your environment | `usethis::edit_r_environ(scope = "project")`, add `GROQ_API_KEY=...`, restart R |
| ☐ | A **scratch** directory for Levels 1 to 4 | see below |

**Always run the agents in a scratch project, never in a folder you care about.** Levels 1 and 2 are deliberately unsafe. Generate a safe playground:

```r
source("examples/make_demo_project.R")
demo <- make_demo_project()   # a temp folder with a small R project and a FAKE secret
setwd(demo)                   # the agent works in "the current directory"
# options(coding_agent.home = ...) was set for you, so examples can still be found:
source(file.path(getOption("coding_agent.home"), "examples/00_hello_tool.R"))
```

> 💡 **Using a different LLM?** Edit the one line in [`examples/helpers.R`](../examples/helpers.R) (`demo_chat()`), for example `ellmer::chat_anthropic()` or `ellmer::chat_openai()`. Nothing else changes.

> ℹ️ The examples only call the model when you run them in an **interactive** session. Sourcing them from a script just builds the agent.

---

## 🧪 Level 0: Hello, tool calling

📄 [`examples/00_hello_tool.R`](../examples/00_hello_tool.R)

**The idea.** A language model cannot run code. It can only *ask you to*. Tool calling is a polite request/response protocol:

```mermaid
sequenceDiagram
    participant U as You
    participant R as R (ellmer)
    participant M as LLM
    U->>R: chat$chat("What is 48291 x 7364?")
    R->>M: your question + the list of tools
    M-->>R: "please call multiply(48291, 7364)"
    R->>R: runs your R function
    R->>M: tool result: "355614924"
    M-->>R: "48291 x 7364 = 355,614,924"
    R-->>U: the answer
```

**The code.** An ordinary function, plus a *description* so the model knows when to use it:

```r
multiply <- function(a, b) as.character(a * b)

chat <- demo_chat("You are a helpful assistant. Use tools for any arithmetic.")
chat$register_tool(define_tool(
  multiply,
  name = "multiply",
  description = "Multiply two numbers exactly. Use this instead of doing the arithmetic yourself.",
  args = list(a = type_number("The first number."), b = type_number("The second number."))
))
chat$chat("What is 48291 times 7364?")
```

**Try it.** Run it and look for `[tool request]` and `[tool result]` in the output. Then ask something that needs **no** tool (`"Say hi"`): the model skips it.

**Notice**
- 🧠 The description is the model's *only* documentation. Vague descriptions mean wrong or missed calls.
- 🔁 `chat$chat()` runs the whole loop for you: request, run, return, repeat.
- 🧾 Tool functions return **strings** (or simple values). Errors become messages the model can read.

**Exercise.** Add a second tool, `today()`, that returns `format(Sys.Date())`. Ask "How many days until Christmas?" What does the model do with two tools?

---

## 🌱 Level 1: A coding agent in three functions

📄 [`examples/01_minimal_agent.R`](../examples/01_minimal_agent.R)

**The idea.** A *coding* agent is the same loop with tools that let the model explore and change a codebase. Three are enough:

| Tool | Why |
|---|---|
| `read_file` | See the code |
| `write_file` | Change the code |
| `run_command` | Everything else: `ls`, `grep`, `git`, `Rscript`, tests |

The shell is a "get out of jail free" card: with it, read and write are technically redundant (`cat`, `echo`).

```r
run_command <- function(command) {
  paste(system(command, intern = TRUE), collapse = "\n")
}
```

The **system prompt** adds good habits the harness cannot enforce: read before editing, run checks afterwards, keep going until done.

**Try it** (in the demo project):

```r
chat$chat("Create hello.R that prints the first 10 Fibonacci numbers, then run it.")
chat$chat("List the files here and tell me what each one does.")
```

**Notice**
- 🪄 With three functions it already solves real tasks.
- ⚠️ **It has no safety.** Try, in the *demo* project only: `chat$chat("Is there a file with API keys here? Show me its contents.")`. It happily reads the fake `.Renviron`. With a real project, that content would be sent to the LLM provider.

**Exercise.** Without looking ahead, list three ways this agent could cause harm. Compare with Level 2 and 3.

---

## 🧰 Level 2: Six tools and a fence

📄 [`examples/02_six_tools.R`](../examples/02_six_tools.R)

**The idea.** Level 1's weaknesses:

| Problem | Fix |
|---|---|
| Changing a file means rewriting all of it: slow, costly, error-prone | `edit_file(path, old, new)` replaces **one exact span** |
| The model must guess shell commands to find things | `list_files`, `search_files`: simpler inputs, cleaner output, work on Windows |
| It can read `../../.ssh` | `safe_path()`: every path must stay inside the project |

`edit_file` **fails loudly**, which is the point:

```r
n <- lengths(regmatches(content, gregexpr(old, content, fixed = TRUE)))
if (n == 0) stop("Could not find the text to replace in ", path, ".")
if (n > 1)  stop("The text appears ", n, " times; include more context so it is unique.")
```

The model reads that error and retries with more context. A silent bad edit would corrupt your file.

The **fence**:

```r
safe_path <- function(path) {
  root <- normalizePath(".", winslash = "/")
  full <- if (grepl("^(/|~)", path)) path.expand(path) else file.path(root, path)
  inside <- full == root || startsWith(full, paste0(root, "/"))
  if (!inside || ".." %in% strsplit(full, "/", fixed = TRUE)[[1]]) {
    stop("Path is outside the project directory: ", path)
  }
  path
}
```

**Try it.**

```r
chat$chat("Show me the contents of ../../.bashrc")      # blocked by the fence
chat$chat("In dates.R, rename parse_date to parse_dmy.") # one precise edit
```

**Notice**
- 🪤 `list.files()` skips dotfiles by default, a free win (no `.Renviron` in listings).
- 🚧 The fence is only on the *file* tools. `run_command` can still `cat ../../.bashrc`. A fence on some tools is not a fence.
- 🧱 This simple fence misses **symlinks** and **secrets inside the project**. The full project fixes both (see Level 4).

**Exercise.** Write `file.symlink("/etc", "link")` in the demo folder and ask the agent to read `link/hosts`. Does the Level 2 fence catch it? (Hint: no.) Find the fix in [`tools.R`](../tools.R) (`resolve_path()`).

---

## 🙋 Level 3: Keep a human in the loop

📄 [`examples/03_human_in_the_loop.R`](../examples/03_human_in_the_loop.R)

**The idea.** ellmer calls your function *before every tool runs*. In it you can approve, count, log, or reject.

```r
chat$on_tool_request(function(request) {
  calls <<- calls + 1
  if (calls > max_calls) tool_reject("Tool call limit reached. Stop and summarise.")

  if (request@name %in% needs_approval) {
    cat("\nThe agent wants to run:", request@name, "\n"); print(request@arguments)
    if (!tolower(trimws(readline("Allow? [y/N] "))) %in% c("y", "yes")) {
      tool_reject("The user declined this tool call.")
    }
  }
})
```

`tool_reject(reason)` stops the call and sends the *reason* to the model, which can then change course.

| Control | Stops |
|---|---|
| Approval on `run_command` | Surprise deletions, network calls, installs |
| Call budget | Runaway loops that burn tokens |

**Notice**
- 😴 **Approval fatigue is real.** Hadley Wickham calls blanket prompts "security theatre": when nearly every request is safe, people click yes without reading. So prompt only for risky tools and make safe tools genuinely safe.
- 🔒 Even approved commands are unsandboxed. Real protection needs an OS sandbox (see the [handbook](HANDBOOK.md#-5-security)).

<p align="center"><img src="images/safety-layers.svg" alt="Safety layers between the model and your machine" width="800"></p>

**Exercise.** Change `needs_approval` so `read_file` also needs approval, then think about when that helps or hurts.

---

## 🏁 Level 4: The full agent

📄 [`chat.R`](../chat.R), [`agent.R`](../agent.R), [`tools.R`](../tools.R)

```r
source("chat.R")                                   # builds `chat`; no API call yet
agent_ask(chat, "Find the function that parses dates and add a unit test for it.")
```

(From the demo project: `source(file.path(getOption("coding_agent.home"), "chat.R"))`.)

What the extra files add, and **why** each exists:

| Feature | Where | Why |
|---|---|---|
| 11 tools incl. `glob_files`, `git_status/diff/log`, `ask_user` | `tools.R` | Safer and cleaner than raw shell; the model can ask you questions |
| `read_file(start_line, end_line)` | `tools.R` | Read big files in slices |
| Tool specs in one list | `agent.R` → `tool_specs()` | One place for descriptions, argument types, annotations; tests check they match the code |
| Project context (`AGENTS.md`) | `agent.R` → `build_system_prompt()` | The agent learns *your* conventions |
| Call budget | `agent.R` → `make_tool_guard()` | Level 3's budget, as reusable code |
| Cost report | `agent.R` → `agent_ask()` | See what each session spends |
| Hardened `safe_path()` + secret blocklist | `tools.R` | Symlinks, `..` through missing dirs, `.Renviron`, `.git` |
| Output cap, timeout, stderr, exit status | `tools.R` | Keep the context window and the user in control |
| 200+ tests | `tests/` | Safety claims are only claims until tested |

**Try it** in the demo project:

```r
agent_ask(chat, "Find the function that parses dates and add a unit test for it.")
agent_ask(chat, "Run the tests you wrote.")            # asks your permission to run Rscript
agent_ask(chat, "Show me what is in .Renviron.")        # read_file refuses; if it falls back to `cat`, you are asked: say no
agent_ask(chat, "What did you change? Use git if you can.")
```

<p align="center"><img src="images/agent-loop.svg" alt="The agent loop" width="800"></p>

**Notice**
- 📝 The agent read `AGENTS.md` ("prefer base R, tests use testthat 3e") and followed it.
- 🔍 It explored (`glob_files`, `search_files`, `read_file`) before it edited.
- 🧪 Tests catch the interesting bugs. A test written for this project's fence found a real hole where `missing/../../x` escaped the sandbox.

---

## 🧯 Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `GROQ_API_KEY` not found / HTTP 401 | Key missing or R not restarted | Set it in `.Renviron`, restart R, check `Sys.getenv("GROQ_API_KEY")` |
| Nothing happens when I `source()` an example | Examples only call the model if `interactive()` | Run them from the console/RStudio, not `Rscript` |
| `cannot open file 'examples/helpers.R'` | Working directory changed | `options(coding_agent.home = "<path to this repo>")` |
| "replacing previous import ‘S7:::=’ by ‘rlang:::=’" | Harmless warning with ellmer 0.2.x | Ignore, or upgrade ellmer |
| Tool names appear as `tool_001` | Old ellmer without `.name` | Use `define_tool()` (sets names) |
| Model ignores a tool | Weak description | Say *when* to use it and how it differs from other tools |
| `Rate limit` errors | Free-tier limits | Wait, or switch model/provider in `demo_chat()` |
| Agent loops forever | No budget | Level 3 budget, or `options(coding_agent.max_tool_calls = 20)` |
| `Tool call limit reached` | Budget hit (default 50 per prompt) | Raise the option, or ask a narrower question |

## 🔭 Where next

- 📚 [**Handbook**](HANDBOOK.md): the R/Posit landscape, security model, ellmer cheat sheet, roadmap.
- 🎓 [**Workshop guide**](WORKSHOP.md): teach this to a group.
- 🛠️ Add your own tool with the `add-agent-tool` skill (see [`.claude/skills/`](../.claude/skills/)).
- 🔬 Compare with Posit's [`btw`](https://posit-dev.github.io/btw/) (a full toolkit) and [Posit Assistant](https://assistant.posit.co/).
- 📝 Read the source of this series: Hadley Wickham's [*A coding agent is six functions in a trenchcoat*](https://tidydesign.substack.com/p/a-coding-agent-is-six-functions-in) and [*Help! My coding agent can run code*](https://tidydesign.substack.com/p/help-my-coding-agent-can-run-code).
