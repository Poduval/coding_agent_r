# Regenerate the tables of contents in the Markdown docs and check internal
# links. Run from the project root after editing any heading:
#
#   Rscript docs/update_toc.R
#
# A TOC lives between `<!-- toc -->` and `<!-- /toc -->` markers. Anchors follow
# GitHub's rules: lowercase, drop emoji and punctuation, spaces become hyphens.

md_files <- c("README.md", "CLAUDE.md", file.path("docs", c("HANDBOOK.md", "TUTORIAL.md", "WORKSHOP.md")))

slugify <- function(title) {
  title <- gsub("`", "", title, fixed = TRUE)
  title <- gsub("\\[([^]]*)\\]\\([^)]*\\)", "\\1", title)
  title <- tolower(trimws(title))
  title <- gsub("[^[:alnum:]_ -]", "", title)
  gsub(" ", "-", title, fixed = TRUE)
}

# Headings outside code fences, with GitHub's duplicate suffixes (-1, -2, ...).
md_headings <- function(lines, max_level = 3) {
  in_fence <- cumsum(grepl("^```", lines)) %% 2 == 1
  lines <- lines[!in_fence & !grepl("^```", lines)]
  m <- regmatches(lines, regexec("^(#{2,4}) (.+)$", lines))
  m <- Filter(length, m)
  level <- vapply(m, function(x) nchar(x[2]), integer(1))
  title <- vapply(m, function(x) trimws(x[3]), character(1))
  slug <- slugify(title)
  seen <- ave(seq_along(slug), slug, FUN = seq_along) - 1
  slug <- ifelse(seen == 0, slug, paste0(slug, "-", seen))
  data.frame(level = level, title = title, slug = slug)[level <= max_level, ]
}

toc_for <- function(lines) {
  h <- md_headings(lines)
  h <- h[!grepl("^.{0,4}table of contents", tolower(h$title)), ]
  paste0(strrep("  ", h$level - 2), "- [", h$title, "](#", h$slug, ")")
}

update_toc <- function(path) {
  lines <- readLines(path, encoding = "UTF-8", warn = FALSE)
  start <- match("<!-- toc -->", lines)
  end <- match("<!-- /toc -->", lines)
  if (is.na(start) || is.na(end)) return(invisible(FALSE))
  rest <- lines[-(start:end)]
  new <- c("<!-- toc -->", "## \U0001F4D1 Table of contents", "", toc_for(rest), "<!-- /toc -->")
  out <- c(lines[seq_len(start - 1)], new, lines[-seq_len(end)])
  changed <- !identical(out, lines)
  if (changed) writeLines(out, path, useBytes = TRUE)
  invisible(changed)
}

# TRUE when the TOC block already matches the headings (used by the tests).
toc_is_current <- function(path) {
  lines <- readLines(path, encoding = "UTF-8", warn = FALSE)
  start <- match("<!-- toc -->", lines)
  end <- match("<!-- /toc -->", lines)
  if (is.na(start) || is.na(end)) return(TRUE)
  current <- lines[(start + 3):(end - 1)]
  identical(current, toc_for(lines[-(start:end)]))
}

check_links <- function(paths) {
  anchors <- lapply(paths, function(p) md_headings(readLines(p, encoding = "UTF-8", warn = FALSE), 4)$slug)
  names(anchors) <- normalizePath(paths)
  problems <- character()
  for (p in paths) {
    text <- paste(readLines(p, encoding = "UTF-8", warn = FALSE), collapse = "\n")
    text <- gsub("```.*?```", "", text)
    links <- regmatches(text, gregexpr("\\]\\(([^)[:space:]]+)\\)|<img src=\"[^\"]+\"", text))[[1]]
    links <- sub("^\\]\\(", "", sub("\\)$", "", sub("^<img src=\"", "", sub("\"$", "", links))))
    for (l in links[!grepl("^(https?:|mailto:)", links)]) {
      target <- sub("#.*$", "", l)
      frag <- if (grepl("#", l, fixed = TRUE)) sub("^[^#]*#", "", l) else ""
      file <- if (nzchar(target)) file.path(dirname(p), target) else p
      if (!file.exists(file)) {
        problems <- c(problems, paste0(p, ": missing file ", l))
      } else if (nzchar(frag) && grepl("\\.md$", file)) {
        key <- normalizePath(file)
        if (is.null(anchors[[key]])) {
          anchors[[key]] <- md_headings(readLines(file, encoding = "UTF-8", warn = FALSE), 4)$slug
        }
        if (!frag %in% anchors[[key]]) problems <- c(problems, paste0(p, ": missing anchor ", l))
      }
    }
  }
  problems
}

if (sys.nframe() == 0) {
  for (f in md_files[file.exists(md_files)]) {
    if (isTRUE(update_toc(f))) message("updated TOC: ", f)
  }
  problems <- check_links(md_files[file.exists(md_files)])
  if (length(problems)) {
    message("Broken internal links:\n", paste0("  ", problems, collapse = "\n"))
    quit(status = 1)
  }
  message("All internal links OK.")
}
