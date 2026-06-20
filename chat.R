
# Initialization ====
# usethis::edit_r_environ(scope = "project")
library(ellmer)

# Agent LLM ( The Brain) ====
chat <- chat_groq(
  model = "openai/gpt-oss-120b",
  system_prompt = "
    You are a coding assistant working in the user's current directory.
    Use the tools to explore and modify their project. Before editing a
    file, read it first. After making changes, run any relevant tests or
    checks to confirm your work. Keep going until the task is done.
  "
)

source("tools.R")

# Agent tools ====
chat$register_tool(tool(
  read_file,
  .description = "Read the entire contents of a text file.",
  path = type_string("Path to the file, relative to the working directory.")
))

chat$register_tool(tool(
  write_file,
  .description = "Write content to a file, overwriting it if it already exists.
    Always read the file first if you only want to change part of it.",
  path = type_string("Path to the file, relative to the working directory."),
  content = type_string("The full new contents of the file.")
))

chat$register_tool(tool(
  run_command,
  .description = "Run a shell command and return its output. Use this to list
    files (ls), search code (grep), run tests, or use git.",
  command = type_string("The shell command to run.")
))

chat$register_tool(tool(
  list_files,
  .description = "List the files and directories at a given path.",
  path = type_string("Directory to list. Defaults to the working directory.")
))

chat$register_tool(tool(
  search_files,
  .description = "Search the contents of all files for a regular expression,
    returning matching lines as 'path:line: text'.",
  pattern = type_string("A regular expression to search for."),
  path = type_string("Directory to search. Defaults to the working directory.")
))

chat$register_tool(tool(
  edit_file,
  .description = "Replace an exact span of text in a file with new text. The
    'old' text must appear exactly once in the file. Prefer this over
    write_file for changing part of an existing file.",
  path = type_string("Path to the file to edit."),
  old = type_string("The exact existing text to replace."),
  new = type_string("The text to replace it with.")
))


# Examples ====
chat$chat("Find the function that parses dates and add a unit test for it.")
chat$chat("List all the files in this project and give me a one-line summary of 
          what each one does.")

