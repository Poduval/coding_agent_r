# LEVEL 4: The full agent ====
# Needs GROQ_API_KEY (usethis::edit_r_environ(scope = "project")), then:
#   source("chat.R")
#   agent_ask(chat, "Find the function that parses dates and add a unit test.")
#
# To point the agent at ANOTHER project (e.g. the demo project), keep this
# repo's location in an option and change directory:
#   source("examples/make_demo_project.R"); setwd(make_demo_project())
#   source(file.path(getOption("coding_agent.home"), "chat.R"))
library(ellmer)

home <- getOption("coding_agent.home", ".")
source(file.path(home, "tools.R"))
source(file.path(home, "agent.R"))

# Agent: LLM + system prompt + tools + guards ====
chat <- build_agent()

# Examples (run these manually; sourcing this file does not call the API) ====
# agent_ask(chat, "Find the function that parses dates and add a unit test for it.")
# agent_ask(chat, "List all the files in this project and give me a one-line
#           summary of what each one does.")
