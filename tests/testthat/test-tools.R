describe("safe_path()", {
  it("allows paths inside the project and returns them unchanged", {
    tools <- local_project(list("a.R" = "x"))
    expect_equal(tools$safe_path("a.R"), "a.R")
    expect_equal(tools$safe_path("new/dir/file.R"), "new/dir/file.R")
    expect_equal(tools$safe_path(""), ".")
    expect_equal(tools$safe_path(NULL), ".")
  })

  it("rejects paths that escape the project", {
    tools <- local_project()
    expect_error(tools$safe_path(".."), "outside the project")
    expect_error(tools$safe_path("../x.txt"), "outside the project")
    expect_error(tools$safe_path("a/../../x.txt"), "outside the project")
    expect_error(tools$safe_path("/etc/hosts"), "outside the project")
  })

  it("collapses .. through directories that do not exist yet", {
    tools <- local_project(list("real/a.R" = "x"))
    expect_equal(tools$safe_path("missing/../b.txt"), "missing/../b.txt")
    expect_error(tools$safe_path("missing/../../b.txt"), "outside the project")
    expect_error(tools$safe_path("missing/./../../b.txt"), "outside the project")
    expect_equal(tools$safe_path("real/../real/a.R"), "real/../real/a.R")
    expect_error(tools$safe_path("real/../../x"), "outside the project")
  })

  it("does not treat a sibling directory with the same prefix as inside", {
    tools <- local_project()
    sibling <- paste0(normalizePath(".", winslash = "/"), "-evil")
    expect_error(tools$safe_path(sibling), "outside the project")
  })

  it("rejects symlinks that point outside the project", {
    skip_on_os("windows")
    tools <- local_project()
    outside <- withr::local_tempdir()
    writeLines("secret", file.path(outside, "s.txt"))
    file.symlink(outside, "link")
    expect_error(tools$safe_path("link"), "outside the project")
    expect_error(tools$safe_path("link/s.txt"), "outside the project")
  })

  it("allows symlinks that stay inside the project", {
    skip_on_os("windows")
    tools <- local_project(list("real/a.R" = "x"))
    file.symlink("real", "alias")
    expect_equal(tools$safe_path("alias/a.R"), "alias/a.R")
  })

  it("blocks sensitive files and directories", {
    tools <- local_project(list(".Renviron" = "K=1", ".git/config" = "c"))
    expect_error(tools$safe_path(".Renviron"), "not allowed")
    expect_error(tools$safe_path(".env"), "not allowed")
    expect_error(tools$safe_path(".env.local"), "not allowed")
    expect_error(tools$safe_path(".git"), "not allowed")
    expect_error(tools$safe_path(".git/config"), "not allowed")
    expect_error(tools$safe_path(".Rproj.user/x"), "not allowed")
    expect_error(tools$safe_path("sub/.Rhistory"), "not allowed")
  })

  it("blocks sensitive names regardless of case", {
    tools <- local_project()
    expect_error(tools$safe_path(".RENVIRON"), "not allowed")
    expect_error(tools$safe_path(".Git/config"), "not allowed")
    expect_error(tools$safe_path(".ENV"), "not allowed")
  })

  it("does not block look-alike names", {
    tools <- local_project()
    expect_equal(tools$safe_path(".gitignore"), ".gitignore")
    expect_equal(tools$safe_path("environment.R"), "environment.R")
  })
})

describe("read_file()", {
  it("returns file contents joined by newlines", {
    tools <- local_project(list("a.txt" = c("one", "two")))
    expect_equal(tools$read_file("a.txt"), "one\ntwo")
  })

  it("refuses sensitive and outside files", {
    tools <- local_project(list(".Renviron" = "GROQ_API_KEY=abc"))
    expect_error(tools$read_file(".Renviron"), "not allowed")
    expect_error(tools$read_file("../anything"), "outside the project")
  })
})

describe("write_file()", {
  it("writes content and reports the path", {
    tools <- local_project()
    expect_equal(tools$write_file("out.txt", "hi"), "Wrote out.txt.")
    expect_equal(readLines("out.txt"), "hi")
  })

  it("overwrites existing files", {
    tools <- local_project(list("out.txt" = "old"))
    tools$write_file("out.txt", "new")
    expect_equal(readLines("out.txt"), "new")
  })

  it("creates missing parent directories", {
    tools <- local_project()
    tools$write_file("a/b/c.txt", "x")
    expect_true(file.exists("a/b/c.txt"))
  })

  it("refuses to write outside the project or to sensitive files", {
    tools <- local_project()
    expect_error(tools$write_file("../evil.txt", "x"), "outside the project")
    expect_error(tools$write_file(".Renviron", "x"), "not allowed")
    expect_false(file.exists(".Renviron"))
  })
})

describe("list_files()", {
  it("lists entries including dotfiles but hides sensitive ones", {
    tools <- local_project(list(
      "a.R" = "x", ".gitignore" = "x", ".Renviron" = "x", ".git/config" = "x",
      ".Rproj.user/x" = "x"
    ))
    listed <- strsplit(tools$list_files("."), "\n")[[1]]
    expect_setequal(listed, c("a.R", ".gitignore"))
  })

  it("defaults to the working directory for empty or NULL paths", {
    tools <- local_project(list("a.R" = "x"))
    expect_equal(tools$list_files(""), "a.R")
    expect_equal(tools$list_files(NULL), "a.R")
    expect_equal(tools$list_files(), "a.R")
  })

  it("refuses paths outside the project", {
    tools <- local_project()
    expect_error(tools$list_files(".."), "outside the project")
  })
})

describe("search_files()", {
  it("returns matching lines as path:line: text", {
    tools <- local_project(list("a.R" = c("foo", "bar", "foo bar")))
    expect_equal(
      strsplit(tools$search_files("foo"), "\n")[[1]],
      c("./a.R:1: foo", "./a.R:3: foo bar")
    )
  })

  it("returns an empty string when nothing matches", {
    tools <- local_project(list("a.R" = "foo"))
    expect_equal(tools$search_files("zzz"), "")
  })

  it("omits files without matches (no bogus empty hits)", {
    tools <- local_project(list("a.R" = "foo", "b.R" = "bar"))
    expect_equal(tools$search_files("foo"), "./a.R:1: foo")
  })

  it("never searches sensitive files or directories", {
    tools <- local_project(list(
      ".Renviron" = "GROQ_API_KEY=secret", ".env" = "TOKEN=secret",
      ".git/config" = "secret", ".Rproj.user/x/y" = "secret",
      "ok.R" = "secret"
    ))
    expect_equal(tools$search_files("secret"), "./ok.R:1: secret")
  })

  it("skips binary files without erroring", {
    tools <- local_project(list("ok.R" = "needle"))
    writeBin(as.raw(c(0xff, 0xfe, 0x6e, 0x65, 0x65, 0x64, 0x6c, 0x65)), "bin.dat")
    expect_equal(tools$search_files("needle"), "./ok.R:1: needle")
  })

  it("searches subdirectories and honours the path argument", {
    tools <- local_project(list("src/a.R" = "foo", "other/b.R" = "foo"))
    expect_equal(tools$search_files("foo", "src"), "src/a.R:1: foo")
    expect_match(tools$search_files("foo"), "src/a.R", fixed = TRUE)
    expect_match(tools$search_files("foo"), "other/b.R", fixed = TRUE)
  })

  it("refuses sensitive and outside search roots", {
    tools <- local_project()
    expect_error(tools$search_files("x", ".git"), "not allowed")
    expect_error(tools$search_files("x", ".."), "outside the project")
  })
})

describe("edit_file()", {
  it("replaces text that appears exactly once", {
    tools <- local_project(list("a.txt" = c("alpha", "beta")))
    expect_equal(tools$edit_file("a.txt", "beta", "gamma"), "Edited a.txt.")
    expect_equal(readLines("a.txt"), c("alpha", "gamma"))
  })

  it("supports multi-line and regex-special text literally", {
    tools <- local_project(list("a.txt" = c("f(x) + 1", "[y]")))
    tools$edit_file("a.txt", "f(x) + 1\n[y]", "done")
    expect_equal(readLines("a.txt"), "done")
  })

  it("errors and leaves the file untouched when text appears more than once", {
    tools <- local_project(list("a.txt" = "a b a"))
    expect_error(tools$edit_file("a.txt", "a", "z"), "appears 2 times")
    expect_equal(readLines("a.txt"), "a b a")
  })

  it("errors when the text is not found", {
    tools <- local_project(list("a.txt" = "abc"))
    expect_error(tools$edit_file("a.txt", "zzz", "y"), "Could not find")
    expect_equal(readLines("a.txt"), "abc")
  })

  it("rejects empty old text", {
    tools <- local_project(list("a.txt" = "abc"))
    expect_error(tools$edit_file("a.txt", "", "y"), "must not be empty")
  })

  it("refuses sensitive and outside paths", {
    tools <- local_project(list(".Renviron" = "K=1"))
    expect_error(tools$edit_file(".Renviron", "K", "J"), "not allowed")
    expect_error(tools$edit_file("../x", "a", "b"), "outside the project")
  })
})

describe("run_command()", {
  it("runs the command and returns stdout when approved", {
    tools <- local_project()
    tools$confirm_command <- function(command) TRUE
    expect_equal(tools$run_command("echo hello"), "hello")
    expect_equal(tools$run_command("printf 'a\\nb\\n'"), "a\nb")
  })

  it("does not run the command when declined", {
    tools <- local_project()
    tools$confirm_command <- function(command) FALSE
    expect_match(tools$run_command("touch should_not_exist"), "declined")
    expect_false(file.exists("should_not_exist"))
  })

  it("captures stderr alongside stdout", {
    tools <- local_project()
    tools$confirm_command <- function(command) TRUE
    out <- tools$run_command("echo out; echo err >&2")
    expect_match(out, "out", fixed = TRUE)
    expect_match(out, "err", fixed = TRUE)
  })

  it("reports a non-zero exit status with the command's output", {
    tools <- local_project()
    tools$confirm_command <- function(command) TRUE
    out <- tools$run_command("echo boom >&2; exit 3")
    expect_match(out, "boom", fixed = TRUE)
    expect_match(out, "[exit status: 3]", fixed = TRUE)
  })

  it("reports a missing command instead of returning nothing", {
    tools <- local_project()
    tools$confirm_command <- function(command) TRUE
    out <- tools$run_command("definitely_not_a_command_xyz")
    expect_match(out, "not found", ignore.case = TRUE)
    expect_match(out, "[exit status: 127]", fixed = TRUE)
  })

  it("does not append an exit status on success", {
    tools <- local_project()
    tools$confirm_command <- function(command) TRUE
    expect_no_match(tools$run_command("true"), "exit status")
  })

  it("handles commands with quotes", {
    tools <- local_project()
    tools$confirm_command <- function(command) TRUE
    expect_equal(tools$run_command("echo \"it's fine\""), "it's fine")
  })

  it("handles trailing comments and multi-line commands", {
    tools <- local_project()
    tools$confirm_command <- function(command) TRUE
    expect_equal(tools$run_command("echo a # trailing comment"), "a")
    expect_equal(tools$run_command("echo a\necho b"), "a\nb")
  })

  it("stops a command that exceeds the timeout and keeps partial output", {
    skip_on_os("windows")
    tools <- local_project()
    tools$confirm_command <- function(command) TRUE
    withr::local_options(coding_agent.timeout = 1)
    started <- Sys.time()
    out <- tools$run_command("echo started; sleep 10; echo finished")
    expect_lt(as.numeric(Sys.time() - started, units = "secs"), 8)
    expect_match(out, "started", fixed = TRUE)
    expect_match(out, "timed out after 1 seconds", fixed = TRUE)
    expect_no_match(out, "finished")
  })

  it("does not report a timeout for commands that finish in time", {
    tools <- local_project()
    tools$confirm_command <- function(command) TRUE
    withr::local_options(coding_agent.timeout = 10)
    expect_equal(tools$run_command("echo quick"), "quick")
  })

  it("truncates very long output", {
    tools <- local_project()
    tools$confirm_command <- function(command) TRUE
    withr::local_options(coding_agent.max_chars = 200)
    out <- tools$run_command("seq 1 5000")
    expect_lt(nchar(out), 600)
    expect_match(out, "truncated", fixed = TRUE)
    expect_match(out, "^1\n")
    expect_match(out, "5000$")
  })

  it("asks for approval of the exact command", {
    tools <- local_project()
    asked <- NULL
    tools$confirm_command <- function(command) {
      asked <<- command
      FALSE
    }
    tools$run_command("ls -la")
    expect_equal(asked, "ls -la")
  })
})

describe("confirm_command()", {
  it("refuses when the session is not interactive", {
    skip_if(interactive(), "needs a non-interactive session")
    tools <- local_project()
    expect_message(
      expect_false(tools$confirm_command("echo hi")),
      "interactive"
    )
  })
})

describe("truncate_output()", {
  it("returns short text unchanged", {
    tools <- local_project()
    expect_equal(tools$truncate_output("hello", max_chars = 10), "hello")
    expect_equal(tools$truncate_output("1234567890", max_chars = 10), "1234567890")
  })

  it("keeps head and tail and reports how much was omitted", {
    tools <- local_project()
    text <- paste(rep("a", 100), collapse = "")
    out <- tools$truncate_output(paste0("HEAD", text, "TAIL"), max_chars = 50)
    expect_match(out, "^HEAD")
    expect_match(out, "TAIL$")
    expect_match(out, "58 of 108 characters omitted", fixed = TRUE)
  })

  it("uses the coding_agent.max_chars option by default", {
    tools <- local_project()
    withr::local_options(coding_agent.max_chars = 10)
    expect_match(tools$truncate_output(strrep("x", 100)), "truncated")
  })

  it("survives invalid UTF-8", {
    tools <- local_project()
    bad <- rawToChar(as.raw(c(0x61, 0xff, 0x62)))
    expect_no_error(tools$truncate_output(bad, max_chars = 100))
  })
})

describe("output limits on file tools", {
  it("truncates large files from read_file", {
    tools <- local_project(list("big.txt" = strrep("line of text", 1000)))
    withr::local_options(coding_agent.max_chars = 100)
    expect_match(tools$read_file("big.txt"), "truncated")
  })

  it("truncates large search results", {
    tools <- local_project(list("big.txt" = rep("needle", 500)))
    withr::local_options(coding_agent.max_chars = 100)
    expect_match(tools$search_files("needle"), "truncated")
  })

  it("does not truncate normal-sized results", {
    tools <- local_project(list("a.txt" = "needle"))
    expect_equal(tools$read_file("a.txt"), "needle")
  })
})
