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
  any(vapply(sensitive_patterns, grepl, logical(1), x = name, ignore.case = TRUE))
}

read_file <- function(path, start_line = NULL, end_line = NULL) {
  path <- safe_path(path)
  lines <- readLines(path)
  total <- length(lines)

  start <- as_line_number(start_line)
  end <- as_line_number(end_line)
  if (is.na(start) && is.na(end)) {
    return(truncate_output(paste(lines, collapse = "\n")))
  }

  start <- if (is.na(start)) 1L else max(1L, start)
  end <- if (is.na(end)) total else min(total, end)
  if (start > total) {
    stop("start_line ", start, " is past the end of the file (", total, " lines).")
  }
  if (end < start) stop("end_line must not be before start_line.")

  truncate_output(paste0(
    "[lines ", start, "-", end, " of ", total, "]\n",
    paste(lines[start:end], collapse = "\n")
  ))
}

as_line_number <- function(x) {
  if (is.null(x) || length(x) == 0) return(NA_integer_)
  suppressWarnings(as.integer(x[[1]]))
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

# Recursively list files under `path`, never entering sensitive directories
# (.git, .Rproj.user, ...) and never following a symlink out of the project.
# Paths keep the prefix of `path` ("./a.R" for ".", "src/a.R" for "src").
walk_files <- function(path) {
  root <- project_root()
  out <- character()
  for (name in list.files(path, all.files = TRUE, no.. = TRUE)) {
    if (is_sensitive(name)) next
    entry <- file.path(path, name)
    full <- resolve_path(entry)
    if (!(full == root || startsWith(full, paste0(root, "/")))) next
    if (dir.exists(entry)) {
      out <- c(out, walk_files(entry))
    } else {
      out <- c(out, entry)
    }
  }
  out
}

search_files <- function(pattern, path = ".") {
  path <- safe_path(path)

  hits <- character()
  for (file in walk_files(path)) {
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

# Find files by name. A pattern without "/" matches the file name anywhere
# ("*.R"); a pattern with "/" matches the path ("tests/*.R", "src/**").
glob_files <- function(pattern, path = ".") {
  path <- safe_path(path)
  rx <- glob2rx(pattern)
  files <- walk_files(path)
  target <- if (grepl("/", pattern, fixed = TRUE)) {
    sub("^\\./", "", files)
  } else {
    basename(files)
  }
  truncate_output(paste(files[grepl(rx, target)], collapse = "\n"))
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

# Read-only git tools. They run git directly (no shell, fixed arguments), so
# they need no approval prompt, and they exclude secret files from diffs.
run_git <- function(args) {
  out <- tryCatch(
    suppressWarnings(system2(
      "git", shQuote(c("--no-pager", args)), stdout = TRUE, stderr = TRUE
    )),
    error = function(e) paste("Could not run git:", conditionMessage(e))
  )
  status <- attr(out, "status")
  text <- paste(out, collapse = "\n")
  if (!is.null(status) && status != 0) {
    stop("git failed (exit ", status, "): ", text, call. = FALSE)
  }
  truncate_output(text)
}

git_secret_excludes <- c(
  ":(exclude,glob)**/.Renviron", ":(exclude,glob)**/.env",
  ":(exclude,glob)**/.env.*", ":(exclude,glob)**/.Rhistory",
  ":(exclude,glob)**/.RData", ":(exclude,glob)**/.Rproj.user/**"
)

git_status <- function() {
  out <- run_git(c("status", "--short", "--branch", "--", ".", git_secret_excludes))
  if (nzchar(out)) out else "Working tree clean."
}

git_diff <- function(path = NULL, staged = FALSE) {
  spec <- if (is.null(path) || identical(path, "")) "." else safe_path(path)
  args <- c("diff", "--no-ext-diff", if (isTRUE(staged)) "--staged", "--",
            spec, git_secret_excludes)
  out <- run_git(args)
  if (nzchar(out)) out else "No changes."
}

git_log <- function(n = 10) {
  n <- suppressWarnings(as.integer(n[[1]]))
  if (is.na(n)) n <- 10L
  n <- min(max(n, 1L), 100L)
  run_git(c("log", "-n", as.character(n), "--date=short",
            "--format=%h %ad %an: %s"))
}

# Let the model ask the user a clarifying question mid-task.
ask_user <- function(question) {
  if (!interactive()) {
    return("No user is available to answer in this session. Make a reasonable assumption and state it.")
  }
  cat("\nAgent asks: ", question, "\n", sep = "")
  answer <- readline("> ")
  if (nzchar(trimws(answer))) answer else "(The user gave no answer.)"
}
