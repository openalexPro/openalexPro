test_that("the package's skills are valid", {
  openalexEcosystemCore::expect_valid_skills(system.file(
    "skills",
    package = "openalexPro"
  ))
})
