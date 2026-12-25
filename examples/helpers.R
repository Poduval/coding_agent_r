# Shared helpers for the learning examples. Source this first:
#   source("examples/helpers.R")
#
# Two small things hide ellmer's version differences so the examples stay
# readable: define_tool() and demo_chat().

library(ellmer)

# Define a tool the model can call.
#   fun         the R function to run
#   name        the tool's name (what the model sees)
#   description when/how to use it: the model reads ONLY this
#   args        named list of type_*() describing each argument
#
# ellmer >= 0.3 calls tool(fun, description, arguments = ..., name = ...);
# ellmer <= 0.2 calls tool(fun, description, arg = type_*(), .name = ...).
define_tool <- function(fun, name, description, args = list()) {
  if ("arguments" %in% names(formals(ellmer::tool))) {
    ellmer::tool(fun, description = description, arguments = args, name = name)
  } else {
    do.call(ellmer::tool, c(list(fun, description), args, list(.name = name)))
  }
}

# A chat client. Swap this one line to use another provider, e.g.
# ellmer::chat_anthropic(system_prompt = system_prompt).
# Needs GROQ_API_KEY in your environment (see the README).
demo_chat <- function(system_prompt = NULL) {
  ellmer::chat_groq(
    model = "openai/gpt-oss-120b",
    system_prompt = system_prompt
  )
}
