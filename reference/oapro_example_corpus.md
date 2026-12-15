# Write a small example corpus (openalexPro ecosystem standard, P7)

Converts two OpenAlex works shipped with the package
(\`inst/extdata/example/json/\`, downloaded with \[pro_request()\]; see
\`data-raw/example_corpus.R\`) with \[pro_request_parquet()\], offline:
the corpus in \`output/parquet/\` (partition \`query=example/\`, with
its \`\_query.json\` and \`\_query.html\`, and \`\_dataset.json\`) and
the link table in \`output/links/\`, as \[pro_fetch()\] writes them.

## Usage

``` r
oapro_example_corpus(output = tempfile())
```

## Arguments

- output:

  Project folder to write into.

## Value

The path of the corpus folder (\`output/parquet\`).

## Details

Used by the package's tests and by the ecosystem's compliance checks.

## Examples

``` r
corpus <- oapro_example_corpus(tempfile())
list.files(corpus, recursive = TRUE, all.files = TRUE)
#> [1] "_dataset.json"                       
#> [2] "_queries_oql.html"                   
#> [3] "_queries_oql.txt"                    
#> [4] "query=example/_query.html"           
#> [5] "query=example/_query.json"           
#> [6] "query=example/_query_oql.txt"        
#> [7] "query=example/results_page_1.parquet"
```
