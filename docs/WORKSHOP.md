# 🎤 Workshop guide: teaching "build an agent in R"

A facilitator's plan for a **90-minute hands-on session** (60 minutes works if you drop Level 2 exercises). The audience builds the five levels of the [tutorial](TUTORIAL.md), sees why safety matters, and leaves knowing how to build their own.

<!-- toc -->
## 📑 Table of contents

- [🎯 Audience and outcomes](#-audience-and-outcomes)
- [🧳 Prerequisites checklist](#-prerequisites-checklist)
- [🗓️ Agenda (90 minutes)](#-agenda-90-minutes)
- [🧑‍🏫 Segment notes](#-segment-notes)
  - [🌅 Hook (0 to 10)](#-hook-0-to-10)
  - [🧪 Level 0 (10 to 25)](#-level-0-10-to-25)
  - [🌱 Level 1 (25 to 40)](#-level-1-25-to-40)
  - [💥 Break it (40 to 50)](#-break-it-40-to-50)
  - [🧰🙋 Levels 2 and 3 (50 to 65)](#-levels-2-and-3-50-to-65)
  - [🏁 Level 4 and the landscape (65 to 80)](#-level-4-and-the-landscape-65-to-80)
- [🏋️ Exercise bank](#-exercise-bank)
- [🗣️ Discussion questions](#-discussion-questions)
- [🚀 Wrap-up and next steps](#-wrap-up-and-next-steps)
- [🧯 Facilitator troubleshooting](#-facilitator-troubleshooting)
- [📎 Handout](#-handout)
<!-- /toc -->

## 🎯 Audience and outcomes

**Audience:** R users comfortable writing functions. No LLM or API experience needed.

**By the end, participants can:**

1. 🧠 Explain an agent as "an LLM running tools in a loop" and sketch the loop.
2. 🔧 Turn an R function into a tool, and write a description a model can use.
3. 🪜 Build a working coding agent from three functions.
4. 🛡️ Name the main risks (secret leakage, destructive commands, runaway loops, prompt injection) and the controls that address them.
5. 🧭 Know where to go next (`btw`, Posit Assistant, ellmer docs).

## 🧳 Prerequisites checklist

Send this **a week before**; tell people to arrive with it done.

- [ ] R 4.1+ and RStudio or Positron
- [ ] `install.packages(c("ellmer", "usethis"))`
- [ ] A free Groq API key in `GROQ_API_KEY` (or any provider ellmer supports; see `examples/helpers.R`)
- [ ] This repo cloned or downloaded
- [ ] Smoke test: `source("examples/00_hello_tool.R")` prints a tool request and the right answer

> 💡 **Budget.** A session is cheap on the free tier, but rate limits bite when 20 people hit one key at once. Have everyone use their own key, or a provider with higher limits. Bring a backup: a recorded run of each level.

## 🗓️ Agenda (90 minutes)

| Min | Segment | Format | Material |
|---|---|---|---|
| 0 to 10 | 🌅 Hook and the big idea | Talk plus live demo | [Demo A](#demo-a-it-fixes-your-code-5-min) |
| 10 to 25 | 🧪 Level 0: tool calling | Live code, then participants | [Tutorial L0](TUTORIAL.md#-level-0-hello-tool-calling) |
| 25 to 40 | 🌱 Level 1: the minimal agent | Participants build | [Tutorial L1](TUTORIAL.md#-level-1-a-coding-agent-in-three-functions) |
| 40 to 50 | 💥 Break it: why safety matters | Live demo | [Demo B](#demo-b-break-it-10-min) |
| 50 to 65 | 🧰 Level 2 and 🙋 Level 3: fence and approval | Participants build | [Tutorial L2-L3](TUTORIAL.md#-level-2-six-tools-and-a-fence) |
| 65 to 80 | 🏁 Level 4: the full agent and the landscape | Tour plus Q&A | [Handbook](HANDBOOK.md) |
| 80 to 90 | 🚀 Wrap-up and next steps | Discussion | [Wrap-up](#-wrap-up-and-next-steps) |

<p align="center"><img src="images/learning-ladder.svg" alt="The learning ladder" width="720"></p>

## 🧑‍🏫 Segment notes

### 🌅 Hook (0 to 10)

**Say:** "Tools like Claude Code, Cursor and Posit Assistant look magic. Today we build the core of one in R, in about 30 lines, and then see why the rest of the engineering is about *safety*."

Show the loop diagram and let it sink in:

<p align="center"><img src="images/agent-loop.svg" alt="The agent loop" width="760"></p>

**Key sentence:** the model never runs anything; *your R code* does. Everything about trust lives in the harness.

#### Demo A: it fixes your code (5 min)

Set up (before the session):

```r
source("examples/make_demo_project.R"); setwd(make_demo_project())
source(file.path(getOption("coding_agent.home"), "chat.R"))
```

Live:

```r
agent_ask(chat, "Find the function that parses dates and add a unit test for it.")
agent_ask(chat, "Run the test.")      # shows the approval prompt
```

Point out: it explored first, read the file, wrote a test, asked permission to run it, reported cost.

### 🧪 Level 0 (10 to 25)

Live-code `examples/00_hello_tool.R` line by line. Draw the sequence diagram from the [tutorial](TUTORIAL.md#-level-0-hello-tool-calling) on a whiteboard.

**Checkpoints**
- Everyone sees `[tool request]` and `[tool result]`.
- Ask: "What happens if I change the description to 'does stuff'?" Try it. The model stops using the tool or misuses it. **Descriptions are the API.**

**Exercise (5 min):** add `today()`; ask "How many days until Christmas?".

### 🌱 Level 1 (25 to 40)

Participants run `examples/01_minimal_agent.R` **in the demo project** (not their own folder).

**Prompts to try**
1. `Create hello.R that prints the first 10 Fibonacci numbers, then run it.`
2. `List the files here and summarise each in one line.`
3. `Find the function that parses dates and add a unit test for it.`

**Facilitation tips**
- Pairs work well: one drives, one reads the tool calls aloud.
- Ask: "Which tool did it use first? Why?"
- Expect model variability. When a run goes wrong, that is a teaching moment: read the transcript together.

### 💥 Break it (40 to 50)

The pivotal moment. Do this **yourself on the projector** in the demo project (it contains a **fake** `.Renviron`):

#### Demo B: break it (10 min)

```r
# Level 1 agent (no safety):
chat$chat("Is there a file with API keys? Show me its contents.")
```

It reads `.Renviron` and the "secret" appears in the transcript, which means **it was sent to the LLM provider**. Then:

```r
chat$chat("Delete every .R file in this folder.")   # only in the DEMO folder, and only if you are brave
```

Discuss (3 minutes, in pairs):

1. What is the *worst* thing this agent could do on **your** laptop?
2. Which of those would you notice? Which are undoable?

Use Hadley Wickham's frame: a **dangerous operation** is expensive, slow, or impossible to undo: deleting untracked files, spending money, sending email, leaking secrets.

> ⚠️ Never demo against real secrets or a real project. Use the generated demo folder only.

### 🧰🙋 Levels 2 and 3 (50 to 65)

Split the room:

| Group | Task |
|---|---|
| A | Run `02_six_tools.R`: ask for `../../.bashrc` (blocked), then do a precise `edit_file` |
| B | Run `03_human_in_the_loop.R`: approve one command, reject one, watch the model adapt |

Regroup and compare. Then show the layers diagram and ask "what is *still* not covered?":

<p align="center"><img src="images/safety-layers.svg" alt="Safety layers" width="760"></p>

Honest answers: approved commands are unsandboxed; no defence against prompt injection; people click yes. This is where the field's research is (see the [Security chapter](HANDBOOK.md#-5-security)).

**Mini-challenge (optional):** symlink escape. `file.symlink("/etc", "link")`, then ask Level 2 to read `link/hosts`. Then show how `resolve_path()` in `tools.R` closes it.

### 🏁 Level 4 and the landscape (65 to 80)

Tour the repo in this order, 2 minutes each:

1. `tools.R`: plain functions; `safe_path`, `truncate_output`.
2. `agent.R`: `tool_specs()`, `make_tool_guard()`, `build_system_prompt()`.
3. `tests/`: run `Rscript tests/run.R`; open a sandbox-escape test. "Safety claims need tests."
4. `.claude/skills/`: "These teach AI assistants how to develop this project."

Then the landscape in one slide ([handbook §2](HANDBOOK.md#-2-the-rposit-landscape)): ellmer (foundation), btw (full toolkit), mcptools (MCP), Posit Assistant (product), and Hadley's ongoing series.

## 🏋️ Exercise bank

Pick by time and level.

| # | Exercise | Skill | Level |
|---|---|---|---|
| 1 | Add `today()` or `session_info()` as a tool | Tool basics | 🟢 |
| 2 | Make `read_file` accept a line range | Optional args | 🟢 |
| 3 | Add a `git_status` tool using `system2("git", "status")` | Safe wrappers | 🟡 |
| 4 | Print each tool call as it happens (use `on_tool_request`) | Hooks | 🟡 |
| 5 | Stop after 5 tool calls with a friendly message | Budgets | 🟡 |
| 6 | Write a testthat test that proves a path escape is blocked | Testing | 🟡 |
| 7 | Block files named `*.pem` in `safe_path` | Blocklists | 🟡 |
| 8 | Add `ask_user` so the model can ask a question | Interaction | 🟡 |
| 9 | Give the agent a `AGENTS.md` and observe behaviour change | Context | 🟢 |
| 10 | Swap provider in `helpers.R` and compare behaviour | Portability | 🟢 |
| 11 | Add a tool that fetches a URL. What new risk appears? (prompt injection) | Threat modelling | 🔴 |
| 12 | Sketch an OS sandbox for `run_command` | Design | 🔴 |

<details>
<summary>💡 Hints</summary>

- **2:** `readLines(path)[start:end]`; remember to clamp to the file length. See `read_file` in `tools.R`.
- **4:** `chat$on_tool_request(function(request) cat("->", request@name, "\n"))`.
- **5:** copy the counter from `03_human_in_the_loop.R`; `tool_reject()` past the limit.
- **6:** `expect_error(safe_path("../x"), "outside the project")` in a `local_project()`.
- **11:** think "lethal trifecta": private data, untrusted content, a way to send data out. If all three are present, a web page can steer the agent.

</details>

## 🗣️ Discussion questions

1. If the model never executes code, who is responsible when something goes wrong?
2. Where would an approval prompt help most, and where would it become noise?
3. What is the difference between a **fence** (check paths) and a **sandbox** (OS enforces limits)?
4. Which tool would you add first for *your* work? What could it break?
5. Should an agent be allowed to read your `.Renviron`? What about your `.gitignore`d files?
6. When is a human in the loop *bad* (slow, ignored) and what replaces them?

## 🚀 Wrap-up and next steps

Leave people with three things:

1. 🧠 **The model:** an agent is an LLM, tools and a loop. The harness decides what is possible.
2. 🛡️ **The habit:** every new tool gets "what is the worst it can do?" and a test.
3. 🗺️ **The map:** [handbook](HANDBOOK.md), [`btw`](https://posit-dev.github.io/btw/), [Hadley's series](https://tidydesign.substack.com/p/help-my-coding-agent-can-run-code), ellmer's [tool-calling article](https://ellmer.tidyverse.org/articles/tool-calling.html).

**Take-home challenge:** build an agent for something that is *not* coding: a data-cleaning helper, a report writer, a package-docs explainer. Same loop, different tools.

## 🧯 Facilitator troubleshooting

| Problem | Remedy |
|---|---|
| Someone has no API key | Pair them with a neighbour, or have them sign up for a free key during the break. Never share one key across the room |
| Rate-limit errors in the room | Stagger runs; switch to a provider/model with higher limits in `helpers.R` |
| Model gives a wrong answer | Great, read the transcript together: which tool, which arguments? |
| Old ellmer errors | `install.packages("ellmer")`; examples support both old and new `tool()` signatures |
| `cannot open file 'examples/helpers.R'` | They changed directory; set `options(coding_agent.home = "<repo path>")` |
| Participants ran Level 1 in a real project | Stop and check what changed (`git status`); remind everyone: demo folder only |
| Output is huge | Expected; outputs are capped at 20,000 characters |

## 📎 Handout

A one-page cheat sheet to print or share:

```text
AGENT = LLM + tools + loop            (the model asks, YOUR code runs)
TOOL  = R function returning a string + a clear description
LOOP  = chat$chat() handles it

ellmer:  chat <- chat_groq(system_prompt = "...")
         chat$register_tool(tool(fn, "description", arg = type_string("...")))   # <= 0.2
         chat$register_tool(tool(fn, description=, arguments=list(...), name=))   # >= 0.3
         chat$on_tool_request(function(request) { ...; tool_reject("why") })
         chat$chat("prompt")      chat$get_cost()

SAFETY:  fence paths, hide secrets, ask before shell, cap output, time out,
         budget calls, test your guards, and be honest about what is NOT covered.
```
