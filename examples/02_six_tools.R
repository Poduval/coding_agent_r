# LEVEL 2: Six tools and a fence ====
# Level 1 works, but:
#   * the only way to change a file is to rewrite all of it (slow, error-prone)
#   * finding things means the model must guess shell commands
#   * nothing stops it reading ../../.ssh or your .Renviron
# So we add edit_file, list_files and search_files, and put every path through
# safe_path(), a "fence" that keeps the file tools inside the project.
#
# Run:  source("examples/02_six_tools.R")

# (coding_agent.home lets you run this from another directory; see make_demo_project.R)
source(file.path(getOption("coding_agent.home", "."), "examples", "helpers.R"))

# The fence ---------------------------------------------------------------------
# Make the path absolute, then require it to sit under the project root and
# contain no ".." parts. Simple and strict. Known gaps (fixed in the full
# project's tools.R): symlinks pointing outside, and secret files such as
# .Renviron inside the project.
safe_path <- function(path) {
  if (is.null(path) || path == "") path <- "."
  root <- normalizePath(".", winslash = "/")
  full <- if (grepl("^(/|~)", path)) path.expand(path) else file.path(root, path)
  inside <- full == root || startsWith(full, paste0(root, "/"))
  if (!inside || ".." %in% strsplit(full, "/", fixed = TRUE)[[1]]) {
    stop("Path is outside the project directory: ", path)
  }
  path
}

# Tools ---------------------------------------------------------------------------
read_file <- function(path) paste(readLines(safe_path(path)), collapse = "\n")

write_file <- function(path, content) {
  writeLines(content, safe_path(path))
  paste0("Wrote ", path, ".")
}

edit_file <- function(path, old, new) {
  path <- safe_path(path)
  content <- paste(readLines(path), collapse = "\n")
  # Fail loudly: a missing or ambiguous match must not silently corrupt a file.
  n <- lengths(regmatches(content, gregexpr(old, content, fixed = TRUE)))
  if (n == 0) stop("Could not find the text to replace in ", path, ".")
  if (n > 1) stop("The text appears ", n, " times; include more context so it is unique.")
  writeLines(sub(old, new, content, fixed = TRUE), path)
  paste0("Edited ", path, ".")
}

# list.files() skips dotfiles by default: a free safety win (no .Renviron).
list_files <- function(path = ".") paste(list.files(safe_path(path)), collapse = "\n")

search_files <- function(pattern, path = ".") {
  hits <- character()
  for (file in list.files(safe_path(path), recursive = TRUE, full.names = TRUE)) {
    lines <- tryCatch(readLines(file, warn = FALSE), error = function(e) character())
    i <- grep(pattern, lines)
    if (length(i)) hits <- c(hits, paste0(file, ":", i, ": ", lines[i]))
  }
  paste(hits, collapse = "\n")
}

run_command <- function(command) paste(system(command, intern = TRUE), collapse = "\n")

# The agent -----------------------------------------------------------------------
chat <- demo_chat("
  You are a coding assistant working in the user's current directory.
  Explore with list_files and search_files, read a file before editing it,
  prefer edit_file over write_file for partial changes, and run checks after
  making changes. Keep going until the task is done.
")

path_arg <- type_string("Path relative to the working directory.")
tools <- list(
  define_tool(read_file, "read_file", "Read a text file.", list(path = path_arg)),
  define_tool(write_file, "write_file",
    "Create or fully overwrite a file. Prefer edit_file for partial changes.",
    list(path = path_arg, content = type_string("The full new contents."))),
  define_tool(edit_file, "edit_file",
    "Replace an exact span of text in a file. 'old' must appear exactly once.",
    list(path = path_arg, old = type_string("Exact existing text."),
         new = type_string("Replacement text."))),
  define_tool(list_files, "list_files", "List files and directories at a path.",
    list(path = type_string("Directory to list.", required = FALSE))),
  define_tool(search_files, "search_files",
    "Search file contents for a regular expression; returns 'path:line: text'.",
    list(pattern = type_string("Regular expression."),
         path = type_string("Directory to search.", required = FALSE))),
  define_tool(run_command, "run_command",
    "Run a shell command (tests, git, ...) and return its output.",
    list(command = type_string("The shell command.")))
)
for (tool in tools) chat$register_tool(tool)

if (interactive()) {
  chat$chat("List the files here, then summarise what each one does in one line.")
}
