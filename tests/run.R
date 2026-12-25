# Run the suite from the project root: Rscript tests/run.R
testthat::test_dir("tests/testthat", stop_on_failure = TRUE)
