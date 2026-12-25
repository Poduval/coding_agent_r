# LEVEL 0: Hello, tool calling ====
# The smallest possible "agent": an LLM plus ONE tool.
#
# Idea: language models are bad at exact arithmetic, but they can *ask you* to
# run a function. You run it, hand back the result, and the model continues.
# That request/result exchange is the whole trick behind every coding agent.
#
# Run:  source("examples/00_hello_tool.R")

# (coding_agent.home lets you run this from another directory; see make_demo_project.R)
source(file.path(getOption("coding_agent.home", "."), "examples", "helpers.R"))

# 1. An ordinary R function. It must return a string (or something simple).
multiply <- function(a, b) {
  as.character(a * b)
}

# 2. A chat with the model.
chat <- demo_chat("You are a helpful assistant. Use tools for any arithmetic.")

# 3. Tell the model the function exists, and when to use it.
chat$register_tool(define_tool(
  multiply,
  name = "multiply",
  description = "Multiply two numbers exactly. Use this instead of doing the arithmetic yourself.",
  args = list(
    a = type_number("The first number."),
    b = type_number("The second number.")
  )
))

# 4. Ask something that needs the tool. Watch for [tool request] / [tool result].
if (interactive()) {
  chat$chat("What is 48291 times 7364?")
}
