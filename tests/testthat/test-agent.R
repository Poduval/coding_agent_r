suppressWarnings(skip_if_not_installed("ellmer"))

describe("tool_specs()", {
  it("has one spec per tool function with matching arguments", {
    env <- load_agent()
    specs <- env$tool_specs()
    for (spec in specs) {
      expect_true(is.function(env[[spec$fn]]), info = spec$fn)
      expect_setequal(as.character(names(spec$args)), as.character(names(formals(env[[spec$fn]]))))
      expect_true(nzchar(spec$description), info = spec$fn)
    }
  })

  it("has unique tool names", {
    env <- load_agent()
    names <- vapply(env$tool_specs(), function(s) s$fn, character(1))
    expect_equal(anyDuplicated(names), 0L)
  })

  it("marks every tool that can change things as non-read-only", {
    env <- load_agent()
    writers <- c("write_file", "edit_file", "run_command")
    for (spec in env$tool_specs()) {
      expect_equal(isTRUE(spec$annotations$read_only_hint), !(spec$fn %in% writers),
                   info = spec$fn)
    }
  })

  it("covers every user-facing function in tools.R", {
    env <- load_agent()
    exposed <- vapply(env$tool_specs(), function(s) s$fn, character(1))
    expect_true(all(c("read_file", "write_file", "edit_file", "list_files",
                      "glob_files", "search_files", "git_status", "git_diff",
                      "git_log", "run_command", "ask_user") %in% exposed))
  })
})

describe("build_system_prompt() and project_context()", {
  it("includes environment details", {
    env <- load_agent()
    local_project()
    prompt <- env$build_system_prompt()
    expect_match(prompt, "coding assistant", fixed = TRUE)
    expect_match(prompt, "Working directory:", fixed = TRUE)
    expect_match(prompt, "Git repository: no", fixed = TRUE)
  })

  it("appends AGENTS.md, preferring it over CLAUDE.md", {
    env <- load_agent()
    local_project(list("AGENTS.md" = "Use tabs.", "CLAUDE.md" = "Use spaces."))
    prompt <- env$build_system_prompt()
    expect_match(prompt, "Use tabs.", fixed = TRUE)
    expect_no_match(prompt, "Use spaces.")
    expect_match(prompt, "from AGENTS.md", fixed = TRUE)
  })

  it("falls back to CLAUDE.md and truncates huge files", {
    env <- load_agent()
    local_project(list("CLAUDE.md" = strrep("x", 20000)))
    ctx <- env$project_context(max_chars = 100)
    expect_equal(ctx$file, "CLAUDE.md")
    expect_match(ctx$text, "truncated", fixed = TRUE)
  })

  it("returns NULL when there is no context file", {
    env <- load_agent()
    local_project()
    expect_null(env$project_context())
  })
})

describe("make_tool() and build_agent()", {
  it("registers every tool on the chat without calling the API", {
    withr::local_envvar(GROQ_API_KEY = "dummy-key-for-tests")
    env <- load_agent()
    local_project()
    chat <- suppressWarnings(env$build_agent())
    registered <- names(chat$get_tools())
    expect_setequal(registered, vapply(env$tool_specs(), function(s) s$fn, character(1)))
  })

  it("puts project context into the chat's system prompt", {
    withr::local_envvar(GROQ_API_KEY = "dummy-key-for-tests")
    env <- load_agent()
    local_project(list("AGENTS.md" = "Prefer base R."))
    chat <- suppressWarnings(env$build_agent())
    expect_match(chat$get_system_prompt(), "Prefer base R.", fixed = TRUE)
  })
})

describe("make_tool_guard()", {
  it("allows calls up to the limit and rejects after", {
    env <- load_agent()
    state <- new.env()
    state$calls <- 0L
    guard <- env$make_tool_guard(state, max_calls = 2)
    expect_no_error(guard(NULL))
    expect_no_error(guard(NULL))
    expect_error(guard(NULL), "limit reached")
    expect_equal(state$calls, 3L)
  })

  it("lets the budget reset between prompts", {
    env <- load_agent()
    state <- new.env()
    state$calls <- 0L
    guard <- env$make_tool_guard(state, max_calls = 1)
    guard(NULL)
    expect_error(guard(NULL), "limit reached")
    state$calls <- 0L
    expect_no_error(guard(NULL))
  })
})
