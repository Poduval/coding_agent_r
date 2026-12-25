# Documentation hygiene: tables of contents current, internal links valid,
# images present. Fix failures with `Rscript docs/update_toc.R`.
skip_if_not(l10n_info()[["UTF-8"]], "needs a UTF-8 locale")

root <- normalizePath(test_path("../.."), mustWork = TRUE)
withr::local_dir(root)
env <- new.env(parent = globalenv())
sys.source("docs/update_toc.R", envir = env)
docs <- env$md_files[file.exists(env$md_files)]

describe("markdown docs", {
  it("have tables of contents that match their headings", {
    for (f in docs) expect_true(env$toc_is_current(f), info = f)
  })

  it("have no broken internal links, anchors or images", {
    expect_equal(env$check_links(docs), character())
  })

  it("README, handbook, tutorial and workshop each have a table of contents", {
    for (f in c("README.md", "docs/HANDBOOK.md", "docs/TUTORIAL.md", "docs/WORKSHOP.md")) {
      expect_true(any(grepl("<!-- toc -->", readLines(f, warn = FALSE), fixed = TRUE)), info = f)
    }
  })

  it("ship every SVG as well-formed XML", {
    skip_if_not_installed("xml2")
    for (f in list.files("docs/images", pattern = "\\.svg$", full.names = TRUE)) {
      expect_no_error(xml2::read_xml(f))
    }
  })
})
