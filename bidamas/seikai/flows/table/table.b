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
"""
def table_save(path, table, write_line)
  write_file(path, unlines([join_lines(map(write_line, table))]))
end
