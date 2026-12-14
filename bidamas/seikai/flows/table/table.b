@moduledoc """
table — a JSON-lines table's file form: the one shape behind the memo and
rejection tables (the duplicate-shape ratchet moved this group to one
word). A sibling level both can use; no level imports its ancestor.
"""

@doc """
table_load: a JSON-lines table back from its file - an absent file answers
an empty table (blind reads as nothing cached, never an error to survive).

    is_empty(table_load("/tmp/absent.jsonl")) #=> true
"""
def table_load(path)
  contents = read_file(path) rescue ""
  lines = filter((l) -> l != "", split(contents, line_break))
  map(from_json, lines)
end

@doc """
table_save: a JSON-lines table to its file, one row per line.
"""
def table_save(path, table)
  write_file(path, unlines([join_lines(map(to_json, table))]))
end
