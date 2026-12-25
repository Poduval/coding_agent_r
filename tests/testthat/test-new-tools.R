describe("read_file() line ranges", {
  it("returns only the requested lines with a header", {
    tools <- local_project(list("a.txt" = paste("line", 1:10)))
    expect_equal(
      tools$read_file("a.txt", start_line = 3, end_line = 5),
      "[lines 3-5 of 10]\nline 3\nline 4\nline 5"
    )
  })

  it("supports open-ended ranges and clamps to the file", {
    tools <- local_project(list("a.txt" = paste("line", 1:4)))
    expect_equal(tools$read_file("a.txt", start_line = 3), "[lines 3-4 of 4]\nline 3\nline 4")
    expect_equal(tools$read_file("a.txt", end_line = 2), "[lines 1-2 of 4]\nline 1\nline 2")
    expect_match(tools$read_file("a.txt", start_line = 0, end_line = 99), "lines 1-4 of 4")
  })

  it("treats NULL, NA and empty values as no range", {
    tools <- local_project(list("a.txt" = c("x", "y")))
    expect_equal(tools$read_file("a.txt", NULL, NULL), "x\ny")
    expect_equal(tools$read_file("a.txt", NA, NA), "x\ny")
  })

  it("errors on impossible ranges", {
    tools <- local_project(list("a.txt" = c("x", "y")))
    expect_error(tools$read_file("a.txt", start_line = 5), "past the end")
    expect_error(tools$read_file("a.txt", start_line = 2, end_line = 1), "before start_line")
  })
})

describe("glob_files()", {
  it("matches file names anywhere in the tree", {
    tools <- local_project(list("a.R" = "x", "src/b.R" = "x", "src/c.txt" = "x"))
    found <- strsplit(tools$glob_files("*.R"), "\n")[[1]]
    expect_setequal(found, c("./a.R", "./src/b.R"))
  })

  it("matches paths when the pattern has a slash", {
    tools <- local_project(list("a.R" = "x", "src/b.R" = "x", "other/c.R" = "x"))
    expect_equal(tools$glob_files("src/*.R"), "./src/b.R")
  })

  it("never returns sensitive files", {
    tools <- local_project(list(".Renviron" = "x", ".git/config" = "x", "ok.R" = "x"))
    expect_equal(tools$glob_files("*"), "./ok.R")
  })

  it("returns an empty string when nothing matches", {
    tools <- local_project(list("a.R" = "x"))
    expect_equal(tools$glob_files("*.py"), "")
  })
})

describe("walk_files()", {
  it("does not follow symlinks out of the project", {
    skip_on_os("windows")
    tools <- local_project(list("ok.R" = "needle"))
    outside <- withr::local_tempdir()
    writeLines("needle", file.path(outside, "leak.txt"))
    file.symlink(outside, "link")
    expect_equal(tools$search_files("needle"), "./ok.R:1: needle")
    expect_equal(tools$glob_files("*.txt"), "")
  })
})

describe("git tools", {
  local_repo <- function(env = parent.frame()) {
    skip_if(Sys.which("git") == "", "git not available")
    tools <- local_project(list("a.txt" = "one"), .env = env)
    git <- function(...) system2("git", shQuote(c(
      "-c", "user.email=t@t", "-c", "user.name=t", "-c", "commit.gpgsign=false", ...
    )), stdout = FALSE, stderr = FALSE)
    git("init", "-q"); git("add", "."); git("commit", "-q", "-m", "first commit")
    tools
  }

  it("git_status reports a clean tree and changes", {
    tools <- local_repo()
    expect_match(tools$git_status(), "clean|##")
    writeLines("two", "a.txt")
    writeLines("new", "b.txt")
    out <- tools$git_status()
    expect_match(out, "a.txt", fixed = TRUE)
    expect_match(out, "b.txt", fixed = TRUE)
  })

  it("git_diff shows changes and honours path and staged", {
    tools <- local_repo()
    expect_equal(tools$git_diff(), "No changes.")
    writeLines("two", "a.txt")
    expect_match(tools$git_diff(), "+two", fixed = TRUE)
    expect_match(tools$git_diff("a.txt"), "+two", fixed = TRUE)
    expect_equal(tools$git_diff(staged = TRUE), "No changes.")
    system2("git", c("add", "a.txt"))
    expect_match(tools$git_diff(staged = TRUE), "+two", fixed = TRUE)
  })

  it("git_diff never includes secret files, even when tracked", {
    tools <- local_repo()
    writeLines("KEY=supersecret", ".Renviron")
    system2("git", c("add", "-f", ".Renviron"), stdout = FALSE)
    expect_no_match(tools$git_diff(staged = TRUE), "supersecret")
    expect_no_match(tools$git_status(), "Renviron")
    expect_error(tools$git_diff(".Renviron"), "not allowed")
  })

  it("git_diff refuses paths outside the project", {
    tools <- local_repo()
    expect_error(tools$git_diff("../x"), "outside the project")
  })

  it("git_log lists commits and clamps n", {
    tools <- local_repo()
    expect_match(tools$git_log(), "first commit", fixed = TRUE)
    expect_match(tools$git_log(n = 0), "first commit", fixed = TRUE)
    expect_match(tools$git_log(n = "abc"), "first commit", fixed = TRUE)
  })

  it("errors clearly outside a git repository", {
    skip_if(Sys.which("git") == "", "git not available")
    tools <- local_project(list("a.txt" = "x"))
    withr::local_envvar(GIT_CEILING_DIRECTORIES = dirname(getwd()))
    expect_error(tools$git_status(), "git failed")
  })
})

describe("ask_user()", {
  it("tells the model no one is available when non-interactive", {
    skip_if(interactive(), "needs a non-interactive session")
    tools <- local_project()
    expect_match(tools$ask_user("Which file?"), "No user is available")
  })
})
