# LEVEL 1: A coding agent in three functions ====
# Read a file, write a file, run a command. That is already a coding agent:
# with a shell the model can do almost anything else (ls, grep, git, Rscript).
#
# WARNING: this agent has NO safety at all. It can read your secrets, overwrite
# any file and run any command. Only run it in a throwaway directory. Level 3
# and the full project show how to make this safer.
#
# Run (from an empty scratch directory is best):
#   source("examples/01_minimal_agent.R")

# (coding_agent.home lets you run this from another directory; see make_demo_project.R)
source(file.path(getOption("coding_agent.home", "."), "examples", "helpers.R"))

# The tools: plain R functions that return strings ----------------------------
read_file <- function(path) {
  paste(readLines(path), collapse = "\n")
}

write_file <- function(path, content) {
  writeLines(content, path)
  paste0("Wrote ", path, ".")
}

run_command <- function(command) {
  paste(system(command, intern = TRUE), collapse = "\n")
}

# The agent: a chat + a system prompt + the tools -----------------------------
chat <- demo_chat("
  You are a coding assistant working in the user's current directory.
  Use the tools to explore and modify their project. Before editing a file,
  read it first. After making changes, run any relevant checks to confirm your
  work. Keep going until the task is done.
")

chat$register_tool(define_tool(
  read_file, "read_file", "Read the entire contents of a text file.",
  list(path = type_string("Path to the file."))
))
chat$register_tool(define_tool(
  write_file, "write_file",
  "Write content to a file, overwriting it. Read the file first if you only want to change part of it.",
  list(
    path = type_string("Path to the file."),
    content = type_string("The full new contents of the file.")
  )
))
chat$register_tool(define_tool(
  run_command, "run_command",
  "Run a shell command and return its output. Use it to list files, search code, run tests or use git.",
  list(command = type_string("The shell command to run."))
))

if (interactive()) {
  chat$chat("Create hello.R that prints the first 10 Fibonacci numbers, then run it.")
}
