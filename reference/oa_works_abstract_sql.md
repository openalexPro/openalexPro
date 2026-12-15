# Return the DuckDB SQL expression that reconstructs a plain-text abstract from the `abstract_inverted_index` column in OpenAlex works data.

The expression reads the (word, positions) pairs with `json_each()`,
sorts the words by position ascending, and joins them with single
spaces. Returns NULL when `abstract_inverted_index` is NULL or empty.

## Usage

``` r
oa_works_abstract_sql()
```

## Value

A character scalar containing the SQL expression.

## Details

`abstract_inverted_index` is cast to `JSON` first, so the expression
works whether DuckDB inferred the column as `MAP`, `STRUCT`, or
`VARCHAR` (raw JSON text). `json_each()` keeps repeated keys: OpenAlex
sometimes writes the same word twice
(`{"the": [0, 3], ..., "the": [4]}`), and the positions of both are
kept. (A cast to `MAP` fails on such keys in DuckDB \>= 2.0 and dropped
one of them before.)

The expression is a correlated subquery (already in parentheses); it
works in a `SELECT`, in `COPY ... TO` and in views.
