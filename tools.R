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

list_files <- function(path = ".") {
  if (is.null(path) || path == "") path <- "."
  paste(list.files(path), collapse = "\n")
}

search_files <- function(pattern, path = ".") {
  if (is.null(path) || path == "") path <- "."
  files <- list.files(safe_path(path), recursive = TRUE, full.names = TRUE)
  
  hits <- character()
  for (file in files) {
    lines <- readLines(file, warn = FALSE)
    matches <- grep(pattern, lines)
    hits <- c(hits, paste0(file, ":", matches, ": ", lines[matches]))
  }
  paste(hits, collapse = "\n")
}

edit_file <- function(path, old, new) {
  path <- safe_path(path)
  content <- paste(readLines(path), collapse = "\n")
  
  if (!grepl(old, content, fixed = TRUE)) {
    stop("Could not find the text to replace in ", path, ".")
  }
  
  content <- sub(old, new, content, fixed = TRUE)
  writeLines(content, path)
  paste0("Edited ", path, ".")
}

safe_path <- function(path) {
  if (is.null(path) || path == "") path <- "."
  root <- normalizePath(".", winslash = "/", mustWork = TRUE)
  full <- normalizePath(path, winslash = "/", mustWork = FALSE)
  within_root <- full == root || startsWith(full, paste0(root, "/"))
  
  if (!within_root) {
    stop("Path is outside the project directory: ", path)
  }
  path
}
