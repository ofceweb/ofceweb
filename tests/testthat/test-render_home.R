test_that("rscript_expr() extracts the expression of a simple `Rscript -e`", {
  expect_equal(rscript_expr('Rscript -e "ofceweb::update_quarto_ife()"'),
               "ofceweb::update_quarto_ife()")
  expect_equal(rscript_expr("Rscript -e 'f(\"a\")'"), 'f("a")')
  expect_equal(rscript_expr('Rscript -e "f(\\"a\\")"'), 'f("a")')
  expect_null(rscript_expr("Rscript scripts/pre.R"))
  expect_null(rscript_expr('Rscript -e "a" -e "b"'))
  expect_null(rscript_expr("make site"))
})

test_that("run_render_scripts() evaluates `Rscript -e` and sources `Rscript file`", {
  dir <- withr::local_tempdir()
  writeLines("assign('.rrs_file', TRUE, envir = globalenv())",
             fs::path(dir, "pre.R"))
  withr::defer(rm(list = intersect(c(".rrs_expr", ".rrs_file"), ls(globalenv(), all.names = TRUE)),
                  envir = globalenv()))
  withr::local_dir(dir)

  suppressMessages(run_render_scripts(c(
    'Rscript -e "assign(\'.rrs_expr\', TRUE, envir = globalenv())"',
    "Rscript pre.R")))
  expect_true(.rrs_expr)
  expect_true(.rrs_file)
})

test_that("run_render_scripts() runs other commands through the shell", {
  dir <- withr::local_tempdir()
  withr::local_dir(dir)
  suppressMessages(run_render_scripts("touch fait.txt"))
  expect_true(fs::file_exists("fait.txt"))
})
