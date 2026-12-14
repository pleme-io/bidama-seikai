@moduledoc """
table — a JSON-lines table's file form: the one shape behind the memo and
rejection tables (the duplicate-shape ratchet moved this group to one
word). The row converters stay with their packages - the table owns only
the file form. A sibling level both can use; no level imports its
ancestor.

    is_empty(table_load("/tmp/table-absent.jsonl", (l) -> l)) #=> true
"""

use("retsu", [:is_empty])

@doc """
table_load: a JSON-lines table back from its file, each line through the
package's own reader - an absent file answers an empty table (blind reads
as nothing cached, never an error to survive).

    is_empty(table_load("/tmp/table-absent.jsonl", (l) -> l)) #=> true
"""
def table_load(path, read_line)
  contents = read_file(path) rescue ""
  lines = filter((l) -> l != "", split(contents, line_break))
  map(read_line, lines)
end

@doc """
table_save: a table to its file through the package's own writer, one
row per line; the lines the reader filters on load are the ones written.

    p = path_join(temp_dir("table-doc"), "t.jsonl")
    table_save(p, [{n: 1}, {n: 2}], json_stringify)
    map((r) -> r["n"], table_load(p, json_read)) #=> [1, 2]
"""
def table_save(path, table, write_line)
  write_file(path, unlines([join_lines(map(write_line, table))]))
end

test "a saved table loads back row for row through the package's own reader"
  p = path_join(temp_dir("table-test"), "rows.jsonl")
  rows = [{name: "a", n: 1}, {name: "b", n: 2}]
  table_save(p, rows, json_stringify)
  back = table_load(p, json_read)
  assert map((r) -> r["name"], back) == %w[a b]
  assert map((r) -> r["n"], back) == [1, 2]
end

test "an absent file loads as an empty table and an empty save writes no row"
  d = temp_dir("table-empty")
  assert is_empty(table_load(path_join(d, "absent.jsonl"), json_read))
  p = path_join(d, "empty.jsonl")
  table_save(p, [], json_stringify)
  assert is_empty(table_load(p, json_read))
end
