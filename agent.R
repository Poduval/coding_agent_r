# Agent assembly: tool specs, system prompt, guards. Kept separate from
# chat.R so it can be tested without calling an LLM.

default_system_prompt <- "
You are a coding assistant working in the user's current directory.
Use the tools to explore and modify their project.

- Explore before acting: use glob_files, search_files and read_file (with a
  line range for big files) rather than guessing. Check git_status first.
- Before editing a file, read it. Prefer edit_file for partial changes and
  write_file only for new files or full rewrites.
- After making changes, run the relevant tests or checks and confirm they
  pass. Use git_diff to review your own changes.
- Use run_command only when no other tool fits. Every command needs the
  user's approval, so keep commands small and explain what they do.
- If the request is ambiguous or you need a decision, use ask_user.
- Never try to read or print secrets (.Renviron, .env, API keys).
- Keep going until the task is done, then summarise what you changed.
"

# Project memory: the first of these files found in the working directory is
# appended to the system prompt (same idea as btw.md / AGENTS.md).
context_files <- c("AGENTS.md", "CLAUDE.md")

project_context <- function(path = ".", max_chars = 8000) {
  for (name in context_files) {
    file <- file.path(path, name)
    if (file.exists(file)) {
      text <- paste(readLines(file, warn = FALSE), collapse = "\n")
      if (nchar(text) > max_chars) {
        text <- paste0(substr(text, 1, max_chars), "\n[... truncated ...]")
      }
      return(list(file = name, text = text))
    }
  }
  NULL
}

build_system_prompt <- function(base = default_system_prompt, path = ".") {
  env <- paste0(
    "\n# Environment\n",
    "- Working directory: ", basename(normalizePath(path)), "\n",
    "- Platform: ", R.version$platform, "\n",
    "- Date: ", format(Sys.Date()), "\n",
    "- Git repository: ", if (dir.exists(file.path(path, ".git"))) "yes" else "no", "\n"
  )
  ctx <- project_context(path)
  ctx_text <- if (is.null(ctx)) "" else {
    paste0("\n# Project context (from ", ctx$file, ")\n", ctx$text, "\n")
  }
  paste0(trimws(base), "\n", env, ctx_text)
}

# One entry per tool. `fn` is the name of a function in tools.R; its formals
# must match `args` (a test enforces this). Annotations are hints for UIs and
# reviewers, not enforcement (MCP convention).
tool_specs <- function() {
  path_arg <- "Path relative to the working directory."
  list(
    list(
      fn = "read_file",
      description = "Read a text file. Optionally pass start_line and end_line
        (1-based, inclusive) to read just part of a large file.",
      args = list(
        path = ellmer::type_string(path_arg),
        start_line = ellmer::type_integer("First line to read.", required = FALSE),
        end_line = ellmer::type_integer("Last line to read.", required = FALSE)
      ),
      annotations = list(read_only_hint = TRUE, open_world_hint = FALSE)
    ),
    list(
      fn = "write_file",
      description = "Create a file or overwrite it completely. Parent directories
        are created. Read the file first if you only want to change part of it;
        prefer edit_file for that.",
      args = list(
        path = ellmer::type_string(path_arg),
        content = ellmer::type_string("The full new contents of the file.")
      ),
      annotations = list(read_only_hint = FALSE, destructive_hint = TRUE,
                         idempotent_hint = TRUE, open_world_hint = FALSE)
    ),
    list(
      fn = "edit_file",
      description = "Replace an exact span of text in a file with new text. The
        'old' text must appear exactly once; include surrounding lines to make
        it unique. Prefer this over write_file for changing part of a file.",
      args = list(
        path = ellmer::type_string("Path to the file to edit."),
        old = ellmer::type_string("The exact existing text to replace."),
        new = ellmer::type_string("The text to replace it with.")
      ),
      annotations = list(read_only_hint = FALSE, destructive_hint = TRUE,
                         open_world_hint = FALSE)
    ),
    list(
      fn = "list_files",
      description = "List the files and directories at a given path.",
      args = list(
        path = ellmer::type_string("Directory to list. Defaults to the working directory.", required = FALSE)
      ),
      annotations = list(read_only_hint = TRUE, open_world_hint = FALSE)
    ),
    list(
      fn = "glob_files",
      description = "Find files by name pattern, recursively. A pattern without
        '/' matches file names anywhere ('*.R'); with '/' it matches the path
        ('tests/*.R').",
      args = list(
        pattern = ellmer::type_string("A glob pattern such as '*.R' or 'src/*.csv'."),
        path = ellmer::type_string("Directory to search. Defaults to the working directory.", required = FALSE)
      ),
      annotations = list(read_only_hint = TRUE, open_world_hint = FALSE)
    ),
    list(
      fn = "search_files",
      description = "Search the contents of all files for a regular expression,
        returning matching lines as 'path:line: text'.",
      args = list(
        pattern = ellmer::type_string("A regular expression to search for."),
        path = ellmer::type_string("Directory to search. Defaults to the working directory.", required = FALSE)
      ),
      annotations = list(read_only_hint = TRUE, open_world_hint = FALSE)
    ),
    list(
      fn = "git_status",
      description = "Show the git branch and which files are modified, staged or
        untracked.",
      args = list(),
      annotations = list(read_only_hint = TRUE, open_world_hint = FALSE)
    ),
    list(
      fn = "git_diff",
      description = "Show uncommitted changes (a unified diff), optionally for one
        path or only the staged changes.",
      args = list(
        path = ellmer::type_string("Limit the diff to this path.", required = FALSE),
        staged = ellmer::type_boolean("Show staged instead of unstaged changes.", required = FALSE)
      ),
      annotations = list(read_only_hint = TRUE, open_world_hint = FALSE)
    ),
    list(
      fn = "git_log",
      description = "Show recent commits (hash, date, author, subject).",
      args = list(
        n = ellmer::type_integer("How many commits to show (1-100). Default 10.", required = FALSE)
      ),
      annotations = list(read_only_hint = TRUE, open_world_hint = FALSE)
    ),
    list(
      fn = "run_command",
      description = "Run a shell command and return its output (stdout and
        stderr) plus the exit status if non-zero. The user must approve each
        command. Use it for tests, builds and anything the other tools cannot
        do; prefer the dedicated tools otherwise.",
      args = list(
        command = ellmer::type_string("The shell command to run.")
      ),
      annotations = list(read_only_hint = FALSE, destructive_hint = TRUE,
                         open_world_hint = TRUE)
    ),
    list(
      fn = "ask_user",
      description = "Ask the user a clarifying question and wait for the answer.
        Use when the request is ambiguous or a decision is theirs to make.",
      args = list(
        question = ellmer::type_string("The question to ask.")
      ),
      annotations = list(read_only_hint = TRUE, open_world_hint = FALSE)
    )
  )
}

# Build an ellmer tool from a spec, whichever tool() signature is installed:
# ellmer >= 0.3 takes (fun, description, arguments, name, annotations);
# older versions take (.fun, .description, ..., .name, .annotations).
make_tool <- function(spec) {
  fun <- match.fun(spec$fn)
  description <- gsub("\\s+", " ", trimws(spec$description))
  annotations <- do.call(ellmer::tool_annotations, spec$annotations)

  if ("arguments" %in% names(formals(ellmer::tool))) {
    ellmer::tool(
      fun, description = description, arguments = spec$args,
      name = spec$fn, annotations = annotations
    )
  } else {
    do.call(ellmer::tool, c(
      list(fun, description), spec$args,
      list(.name = spec$fn, .annotations = annotations)
    ))
  }
}

# Callback for chat$on_tool_request(): count tool calls per prompt and reject
# further calls past the limit, so a confused model cannot loop forever.
make_tool_guard <- function(state, max_calls) {
  force(state)
  force(max_calls)
  function(request) {
    state$calls <- state$calls + 1L
    if (state$calls > max_calls) {
      ellmer::tool_reject(paste0(
        "Tool call limit reached (", max_calls, " per request). ",
        "Stop calling tools and summarise your progress for the user."
      ))
    }
    invisible()
  }
}

# Create the agent: an ellmer chat with the system prompt, all tools and the
# call-limit guard. Pass `chat` to use another provider/model.
build_agent <- function(chat = NULL,
                        max_tool_calls = getOption("coding_agent.max_tool_calls", 50),
                        system_prompt = build_system_prompt()) {
  if (is.null(chat)) {
    chat <- ellmer::chat_groq(
      model = "openai/gpt-oss-120b",
      system_prompt = system_prompt
    )
  } else {
    chat$set_system_prompt(system_prompt)
  }

  for (spec in tool_specs()) chat$register_tool(make_tool(spec))

  state <- new.env()
  state$calls <- 0L
  chat$on_tool_request(make_tool_guard(state, max_tool_calls))
  attr(chat, "agent_state") <- state
  chat
}

# Send a prompt, resetting the per-request tool-call budget, and report the
# running cost afterwards.
agent_ask <- function(agent, prompt) {
  state <- attr(agent, "agent_state")
  if (!is.null(state)) state$calls <- 0L
  result <- agent$chat(prompt)
  cost <- tryCatch(format(agent$get_cost()), error = function(e) NA_character_)
  if (!is.na(cost)) message("[session cost so far: ", cost, "]")
  invisible(result)
}
