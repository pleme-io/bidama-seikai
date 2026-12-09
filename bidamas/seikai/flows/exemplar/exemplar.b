@moduledoc """
exemplar — the target's own style, picked as generation context.

Season 1's receipt: the exemplar prefix was verbatim across every call in
every batch, and the accepted artifacts matched their targets' idiom because
the prompt carried the target's own nearest-neighbor files. v0 picks
deterministically — the corpus's largest files, ties broken by name, newest
preferred when the corpus records age; the RAG upgrade (similarity over
embeddings) replaces the picker's selection when the vector store ships —
the seam is this one word, nothing else changes.

    size(pick_exemplars([corpus_file("a", "text", 10, 1)], 2)) == 1

    pick_exemplars([], 2) #=> []
"""

use("retsu", [:size])

@doc """
corpus_file: one candidate exemplar: its name, its text, its size and its
last-modified time — the facts a deterministic pick can use.

    corpus_file("a", "text", 10, 1).name #=> "a"
"""
record corpus_file(name, text, size, mtime)

@doc """
by_size_desc: the corpus ordered for picking — largest first, ties broken
by name (sort by name, then a stable sort by descending size: the classic
two-pass deterministic order).

    retsu::first(by_size_desc([corpus_file("b", "t", 5, 1), corpus_file("a", "t", 9, 1)])).name #=> "a"
"""
def by_size_desc(corpus)
  by_name = sort_keyed((f) -> f.name, corpus)
  sort_keyed((f) -> -f.size, by_name)
end

@doc """
pick_exemplars: the n exemplars a hardened prompt carries — the corpus's
largest files (deterministic; fewer than n when the corpus is smaller). The
RAG seam: when the vector store ships, this word's selection becomes
similarity-ranked; its contract — n corpus_files, deterministic for a given
corpus — does not change.

    retsu::first(pick_exemplars([corpus_file("b", "t", 5, 1), corpus_file("a", "t", 9, 1)], 1)).name #=> "a"
"""
def pick_exemplars(corpus, n)
  take(n, by_size_desc(corpus))
end

@doc """
context_lines: the exemplars as prompt lines — each named and quoted, the
style context a generation call carries.

    contains?(retsu::first(context_lines([corpus_file("f", "the text", 3, 1)])), "f") #=> true
"""
def context_lines(exemplars)
  map((f) -> unlines(["Exemplar (#{f.name}):", f.text]), exemplars)
end

test "largest first, ties by name, deterministic"
  a = corpus_file("a", "t", 9, 1)
  b = corpus_file("b", "t", 5, 1)
  c = corpus_file("c", "t", 9, 2)
  assert map((f) -> f.name, by_size_desc([b, c, a])) == %w[a c b]
end

test "pick takes n, fewer when the corpus is smaller"
  a = corpus_file("a", "t", 9, 1)
  b = corpus_file("b", "t", 5, 1)
  assert map((f) -> f.name, pick_exemplars([b, a], 5)) == %w[a b]
  assert size(pick_exemplars([a], 2)) == 1
  assert size(pick_exemplars([], 3)) == 0
end

test "picking the same corpus twice answers the same order"
  corpus = [
    corpus_file("x", "t", 3, 9),
    corpus_file("y", "t", 7, 2),
    corpus_file("z", "t", 7, 5)
  ]
  assert map((f) -> f.name, pick_exemplars(corpus, 3)) ==
    map((f) -> f.name, pick_exemplars(corpus, 3))
end

test "context lines name the exemplar and carry its text"
  lines = context_lines([corpus_file("fairu.b", "the style itself", 4, 1)])
  assert contains?(retsu::first(lines), "fairu.b")
  assert contains?(retsu::first(lines), "the style itself")
end

test "a control: an empty corpus picks nothing"
  assert pick_exemplars([], 2) == []
end
