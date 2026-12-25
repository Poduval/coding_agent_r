# The learning examples must at least build offline: no API call happens
# because their demo prompts are guarded by `if (interactive())`.
suppressWarnings(skip_if_not_installed("ellmer"))

project_root_dir <- normalizePath(test_path("../.."), mustWork = TRUE)

run_example <- function(file) {
  withr::local_envvar(GROQ_API_KEY = "dummy-key-for-tests", .local_envir = parent.frame())
  withr::local_dir(project_root_dir, .local_envir = parent.frame())
  env <- new.env(parent = globalenv())
  suppressWarnings(sys.source(file.path("examples", file), envir = env))
  env
}

describe("examples/", {
  it("00_hello_tool.R registers one tool", {
    env <- run_example("00_hello_tool.R")
    expect_equal(names(env$chat$get_tools()), "multiply")
    expect_equal(env$multiply(6, 7), "42")
  })

  it("01_minimal_agent.R registers the three essential tools", {
    env <- run_example("01_minimal_agent.R")
    expect_setequal(names(env$chat$get_tools()), c("read_file", "write_file", "run_command"))
  })

  it("02_six_tools.R registers six tools and its fence works", {
    env <- run_example("02_six_tools.R")
    expect_length(env$chat$get_tools(), 6)
    expect_error(env$safe_path("../x"), "outside the project")
    expect_equal(env$safe_path("a.R"), "a.R")
    expect_equal(env$safe_path("new/dir/a.R"), "new/dir/a.R")
    expect_error(env$safe_path("missing/../../x"), "outside the project")
    expect_error(env$safe_path("/etc/hosts"), "outside the project")
  })

  it("02_six_tools.R edit_file enforces exactly-once matches", {
    env <- run_example("02_six_tools.R")
    dir <- withr::local_tempdir()
    withr::local_dir(dir)
    writeLines("a b a", "t.txt")
    expect_error(env$edit_file("t.txt", "a", "z"), "appears 2 times")
    expect_error(env$edit_file("t.txt", "q", "z"), "Could not find")
    expect_equal(env$edit_file("t.txt", "b", "z"), "Edited t.txt.")
    expect_equal(readLines("t.txt"), "a z a")
  })

  it("03_human_in_the_loop.R registers two tools", {
    env <- run_example("03_human_in_the_loop.R")
    expect_setequal(names(env$chat$get_tools()), c("read_file", "run_command"))
  })

  it("every example has a header comment and a guarded demo prompt", {
    files <- list.files(file.path(project_root_dir, "examples"), pattern = "^0.*\\.R$", full.names = TRUE)
    expect_gte(length(files), 4)
    for (f in files) {
      text <- paste(readLines(f), collapse = "\n")
      expect_match(text, "^# LEVEL", info = basename(f))
      expect_match(text, "if \\(interactive\\(\\)\\)", info = basename(f))
    }
  })
})

describe("make_demo_project()", {
  it("creates a scratch project with a fake secret and sets coding_agent.home", {
    withr::local_options(coding_agent.home = NULL)
    withr::local_dir(project_root_dir)
    env <- new.env()
    sys.source(file.path("examples", "make_demo_project.R"), envir = env)
    dir <- withr::local_tempdir()
    out <- env$make_demo_project(file.path(dir, "demo"))
    expect_true(all(file.exists(file.path(out, c("dates.R", "utils.R", "AGENTS.md", ".Renviron")))))
    expect_match(readLines(file.path(out, ".Renviron")), "fake", ignore.case = TRUE)
    expect_equal(getOption("coding_agent.home"), normalizePath(project_root_dir))
    expect_true(file.exists(file.path(getOption("coding_agent.home"), "examples", "helpers.R")))
  })

  it("lets an example run from the demo directory via coding_agent.home", {
    withr::local_envvar(GROQ_API_KEY = "dummy-key-for-tests")
    withr::local_options(coding_agent.home = normalizePath(project_root_dir))
    withr::local_dir(withr::local_tempdir())
    env <- new.env(parent = globalenv())
    suppressWarnings(sys.source(
      file.path(project_root_dir, "examples", "01_minimal_agent.R"), envir = env
    ))
    expect_length(env$chat$get_tools(), 3)
  })

  it("runs the full agent (chat.R) from the demo directory with its AGENTS.md", {
    withr::local_envvar(GROQ_API_KEY = "dummy-key-for-tests")
    withr::local_options(coding_agent.home = normalizePath(project_root_dir))
    env <- new.env(parent = globalenv())
    sys.source(file.path(project_root_dir, "examples", "make_demo_project.R"), envir = env)
    demo <- env$make_demo_project(file.path(withr::local_tempdir(), "demo"))
    withr::local_dir(demo)
    run <- new.env(parent = globalenv())
    suppressWarnings(sys.source(file.path(project_root_dir, "chat.R"), envir = run))
    expect_length(run$chat$get_tools(), 11)
    expect_match(run$chat$get_system_prompt(), "Prefer base R.", fixed = TRUE)
  })
})
