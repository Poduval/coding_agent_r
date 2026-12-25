# LEVEL 3: Keep a human in the loop ====
# A shell tool is a "get out of jail free" card for the model, and for
# mistakes. Two cheap, powerful controls using ellmer's own hooks:
#
#   1. APPROVAL: chat$on_tool_request() runs before every tool call. Calling
#      tool_reject() there blocks the call and tells the model why.
#   2. BUDGET: the same hook can count calls and stop a runaway loop.
#
# Hadley Wickham warns that approval prompts can become "security theatre"
# when people click yes without reading. So we only prompt for the dangerous
# tools and let harmless ones through. Real protection also needs a sandbox;
# see docs/HANDBOOK.md, chapter Security.
#
# Run:  source("examples/03_human_in_the_loop.R")

# (coding_agent.home lets you run this from another directory; see make_demo_project.R)
source(file.path(getOption("coding_agent.home", "."), "examples", "helpers.R"))

read_file <- function(path) paste(readLines(path), collapse = "\n")
run_command <- function(command) paste(system(command, intern = TRUE), collapse = "\n")

chat <- demo_chat("You are a coding assistant. Use the tools to answer. Be concise.")
chat$register_tool(define_tool(
  read_file, "read_file", "Read a text file.",
  list(path = type_string("Path to the file."))
))
chat$register_tool(define_tool(
  run_command, "run_command", "Run a shell command and return its output.",
  list(command = type_string("The shell command."))
))

needs_approval <- c("run_command")  # reads are fine; shells are not
max_calls <- 10
calls <- 0

chat$on_tool_request(function(request) {
  calls <<- calls + 1
  if (calls > max_calls) {
    tool_reject("Tool call limit reached. Stop and summarise your progress.")
  }

  if (request@name %in% needs_approval) {
    cat("\nThe agent wants to run:", request@name, "\n")
    print(request@arguments)
    answer <- readline("Allow? [y/N] ")
    if (!tolower(trimws(answer)) %in% c("y", "yes")) {
      tool_reject("The user declined this tool call.")
    }
  }
})

if (interactive()) {
  chat$chat("How many lines of R code are in the examples/ directory?")
}
