test_that(".pr_bare_ids strips entity URLs only (STANDARD I1)", {
  body <- '{"id":"https://openalex.org/W1","r":["https://openalex.org/W2"],"d":"https://openalex.org/domains/2","t":"see https://openalex.org/W3"}'
  resp <- httr2::response(body = charToRaw(body))
  expect_identical(.pr_bare_ids(resp),
                   '{"id":"W1","r":["W2"],"d":"https://openalex.org/domains/2","t":"see https://openalex.org/W3"}')
})
