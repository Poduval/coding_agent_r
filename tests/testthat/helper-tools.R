# tools.R is a plain script, not a package. Source it into a fresh environment
# so tests can override functions (e.g. confirm_command) without touching
# global state. Functions resolve their helpers through this environment.
tools_path <- normalizePath(test_path("../../tools.R"), mustWork = TRUE)

load_tools <- function() {
  env <- new.env(parent = globalenv())
  sys.source(tools_path, envir = env)
  env
}

# Run code inside a throwaway project directory that acts as the sandbox root.
# Returns the tools environment; the directory is removed when the test ends.
local_project <- function(files = list(), .env = parent.frame()) {
  dir <- withr::local_tempdir(.local_envir = .env)
  withr::local_dir(dir, .local_envir = .env)
  for (name in names(files)) {
    dir.create(dirname(name), recursive = TRUE, showWarnings = FALSE)
    writeLines(files[[name]], name)
  }
  load_tools()
}

# Tools plus agent assembly, in one fresh environment.
load_agent <- function() {
  env <- new.env(parent = globalenv())
  sys.source(tools_path, envir = env)
  sys.source(file.path(dirname(tools_path), "agent.R"), envir = env)
  env
}
