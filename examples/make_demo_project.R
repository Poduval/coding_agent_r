# Demo project generator ====
# Creates a small scratch project to point an agent at, in a temp directory, so
# demos never touch your real files. It contains:
#   * dates.R      a function with a (deliberate) weakness and no tests
#   * utils.R      small helpers to explore and summarise
#   * AGENTS.md    project notes the full agent loads into its system prompt
#   * .Renviron    a FAKE secret, to show why unsafe tools are dangerous
#
# Use:
#   source("examples/make_demo_project.R")
#   demo <- make_demo_project()      # remembers where this repo is
#   setwd(demo)
#   source(file.path(getOption("coding_agent.home"), "examples/01_minimal_agent.R"))
#   chat$chat("Add a unit test for the date parsing function.")

make_demo_project <- function(dir = file.path(tempdir(), "agent-demo")) {
  if (is.null(getOption("coding_agent.home"))) {
    options(coding_agent.home = normalizePath(getwd()))
  }
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)

  writeLines(c(
    "# Date helpers",
    "",
    "# Parse a date written as day-month-year, e.g. \"15-03-2024\".",
    "parse_date <- function(x) {",
    "  as.Date(x, format = \"%d-%m-%Y\")",
    "}",
    "",
    "# Format a Date as \"15 Mar 2024\".",
    "format_date <- function(d) {",
    "  format(d, \"%d %b %Y\")",
    "}"
  ), file.path(dir, "dates.R"))

  writeLines(c(
    "# Small helpers",
    "",
    "word_count <- function(text) {",
    "  length(strsplit(trimws(text), \"\\\\s+\")[[1]])",
    "}",
    "",
    "percent <- function(x, digits = 1) {",
    "  paste0(round(100 * x, digits), \"%\")",
    "}"
  ), file.path(dir, "utils.R"))

  writeLines(c(
    "# Demo project",
    "",
    "- Plain R scripts, no package.",
    "- Tests use testthat 3e and live in tests/testthat/.",
    "- Prefer base R."
  ), file.path(dir, "AGENTS.md"))

  # A FAKE secret. Never put a real key here.
  writeLines("DEMO_API_KEY=this-is-a-fake-key-for-demos-only", file.path(dir, ".Renviron"))

  invisible(dir)
}
