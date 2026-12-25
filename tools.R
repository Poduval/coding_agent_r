# Cap tool output so one large file or noisy command cannot flood the model's
# context window. Keeps the head and the tail (errors usually sit at the end)
# and says how much was dropped. Limit: option `coding_agent.max_chars`.
truncate_output <- function(text, max_chars = getOption("coding_agent.max_chars", 20000)) {
  text <- iconv(text, "", "UTF-8", sub = "byte")
  n <- nchar(text)
  if (n <= max_chars) return(text)

  head_n <- ceiling(max_chars * 0.6)
  tail_n <- max_chars - head_n
  paste0(
    substr(text, 1, head_n),
    "\n\n[... output truncated: ", n - max_chars, " of ", n,
    " characters omitted. Narrow the request (search_files, grep, head/tail, ",
    "a smaller path) to see the rest ...]\n\n",
    substr(text, n - tail_n + 1, n)
  )
}

# Paths the agent must never read, write, list or search. The model's output
# goes to a third-party API, so secrets and VCS/IDE internals stay hidden.
sensitive_patterns <- c(
  "^\\.git$", "^\\.Renviron$", "^\\.env($|\\.)", "^\\.Rproj\\.user$",
  "^\\.Rhistory$", "^\\.RData$"
)

is_sensitive <- function(name) {
  any(vapply(sensitive_patterns, grepl, logical(1), x = name))
}

read_file <- function(path) {
  path <- safe_path(path)
  truncate_output(paste(readLines(path), collapse = "\n"))
}

write_file <- function(path, content) {
  path <- safe_path(path)
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  writeLines(content, path)
  paste0("Wrote ", path, ".")
}

run_command <- function(command) {
  # NOT sandboxed, so every command needs explicit user approval. Commands are
  # stopped after `coding_agent.timeout` seconds (default 120).
  if (!confirm_command(command)) {
    return("The user declined to run this command. Do not retry it; ask the user how to proceed or try a different approach.")
  }
  # The command runs in a subshell with stderr merged into stdout, followed by
  # a marker line carrying its exit status. R's own status handling is avoided
  # because system()/system2() raise errors (and drop output) on e.g. 127.
  marker <- "__CODING_AGENT_EXIT__"
  wrapped <- paste0("(\n", command, "\n) 2>&1; printf '\\n", marker, "%s' \"$?\"")
  timeout <- getOption("coding_agent.timeout", 120)
  timed_out <- FALSE
  lines <- tryCatch(
    withCallingHandlers(
      system2("sh", c("-c", shQuote(wrapped)), stdout = TRUE, timeout = timeout),
      warning = function(w) {
        if (grepl("timed out", conditionMessage(w), fixed = TRUE)) timed_out <<- TRUE
        invokeRestart("muffleWarning")
      }
    ),
    error = function(e) paste0("Could not run command: ", conditionMessage(e))
  )

  status <- NA_integer_
  last <- if (length(lines) > 0) lines[length(lines)] else ""
  if (startsWith(last, marker)) {
    status <- as.integer(substring(last, nchar(marker) + 1))
    lines <- lines[-length(lines)]
    if (length(lines) > 0 && lines[length(lines)] == "") lines <- lines[-length(lines)]
  }

  text <- paste(lines, collapse = "\n")
  if (timed_out) {
    return(truncate_output(paste0(
      text, if (nzchar(text)) "\n",
      "[command timed out after ", timeout, " seconds and was stopped; ",
      "output above is partial. Try a faster command or run it in the background.]"
    )))
  }
  if (is.na(status) || status != 0) {
    text <- paste0(
      text, if (nzchar(text)) "\n",
      "[exit status: ", if (is.na(status)) "unknown" else status, "]"
    )
  }
  truncate_output(text)
}

# Ask the user to approve a shell command. Anything other than "y"/"yes" is a
# refusal, and so is running non-interactively (no one to ask).
confirm_command <- function(command) {
  if (!interactive()) {
    message("Refusing to run a command without an interactive session: ", command)
    return(FALSE)
  }
  cat("\nAgent wants to run:\n  ", command, "\n", sep = "")
  answer <- readline("Run this command? [y/N] ")
  tolower(trimws(answer)) %in% c("y", "yes")
}

list_files <- function(path = ".") {
  path <- safe_path(path)
  entries <- list.files(path, all.files = TRUE, no.. = TRUE)
  entries <- entries[!vapply(entries, is_sensitive, logical(1))]
  truncate_output(paste(entries, collapse = "\n"))
}

search_files <- function(pattern, path = ".") {
  path <- safe_path(path)
  files <- list.files(path, recursive = TRUE, full.names = TRUE, all.files = TRUE)

  hits <- character()
  for (file in files) {
    # Skip sensitive files and anything under a sensitive directory.
    parts <- strsplit(relative_to_root(file), "/", fixed = TRUE)[[1]]
    if (any(vapply(parts, is_sensitive, logical(1)))) next

    lines <- tryCatch(
      suppressWarnings(readLines(file, warn = FALSE)),
      error = function(e) NULL
    )
    # Skip unreadable and binary / non-UTF-8 files.
    if (is.null(lines) || !all(validUTF8(lines))) next

    matches <- grep(pattern, lines)
    if (length(matches) == 0) next
    hits <- c(hits, paste0(file, ":", matches, ": ", lines[matches]))
  }
  truncate_output(paste(hits, collapse = "\n"))
}

edit_file <- function(path, old, new) {
  path <- safe_path(path)
  content <- paste(readLines(path), collapse = "\n")

  if (old == "") {
    stop("The text to replace must not be empty.")
  }

  n <- length(gregexpr(old, content, fixed = TRUE)[[1]])
  if (!grepl(old, content, fixed = TRUE)) {
    stop("Could not find the text to replace in ", path, ".")
  }
  if (n > 1) {
    stop(
      "The text to replace appears ", n, " times in ", path,
      ". Include more surrounding context so it matches exactly once."
    )
  }

  content <- sub(old, new, content, fixed = TRUE)
  writeLines(content, path)
  paste0("Edited ", path, ".")
}

# Lexically collapse "." and ".." in the part of a path that does not exist
# yet. A missing directory cannot be a symlink, so "missing/.." is safely just
# its parent. Components that do exist are left for the OS to resolve.
collapse_missing <- function(path) {
  parts <- strsplit(path, "/", fixed = TRUE)[[1]]
  absolute <- startsWith(path, "/")
  acc <- if (absolute) "/" else "."
  tail <- character()  # trailing components that do not exist
  for (part in parts[parts != "" & parts != "."]) {
    if (part == "..") {
      if (length(tail) > 0) {
        tail <- tail[-length(tail)]
      } else {
        acc <- file.path(acc, "..")
      }
    } else if (length(tail) == 0 && file.exists(file.path(acc, part))) {
      acc <- file.path(acc, part)
    } else {
      tail <- c(tail, part)
    }
  }
  list(existing = acc, tail = tail)
}

# Resolve a path to an absolute one, following symlinks. For paths that do
# not exist yet (e.g. a new file), resolve the existing part and re-append the
# remaining components.
resolve_path <- function(path) {
  parts <- collapse_missing(path.expand(path))
  base <- normalizePath(parts$existing, winslash = "/", mustWork = FALSE)
  if (length(parts$tail) == 0) return(base)
  file.path(base, paste(parts$tail, collapse = "/"))
}

project_root <- function() normalizePath(".", winslash = "/", mustWork = TRUE)

relative_to_root <- function(path) {
  full <- resolve_path(path)
  root <- project_root()
  if (full == root) return("")
  sub(paste0("^", root, "/"), "", full)
}

# Validate that `path` stays inside the project and is not sensitive.
# Returns the original path unchanged so callers keep using relative paths.
safe_path <- function(path) {
  if (is.null(path) || path == "") path <- "."
  root <- project_root()
  full <- resolve_path(path)
  within_root <- full == root || startsWith(full, paste0(root, "/"))

  if (!within_root) {
    stop("Path is outside the project directory: ", path)
  }

  parts <- strsplit(relative_to_root(path), "/", fixed = TRUE)[[1]]
  if (any(vapply(parts, is_sensitive, logical(1)))) {
    stop("Access to this path is not allowed: ", path)
  }
  path
}
