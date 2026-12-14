@moduledoc """
memo — the generation cache: the cascade's cache rung, live.

A flow turn that would consult the model consults the memo first: the same
contract (flow, versions, canonical input) answers the same artifact for
zero cost, and the hit is still an attempt row — verdict `:memo_hit`,
cascade position "cache" (the where-it-lands column's first real cache
landing; see the flows doctrine, software-factories-usecases.md). The
reconciliation close owns the writes: every accepted generation records its
hit, every version bump invalidates (superseded entries answer nil, never a
stale artifact).

    lookup(push([], memo_entry(memo_key(:t, 1, 1, "b"), "c", :generated, 1, 1)), memo_key(:t, 1, 1, "b")).artifact_ref #=> "c"
"""

use("deeta", [:get_or])
use("kansuu", [:constantly])
use("retsu", %i[first is_empty push])
use("seikai/flows/table", %i[table_load table_save])

use(
  "seikai/flows/test_generation",
  %i[generate_test mutant outcome prompt_for stub_ok]
)

use("shomei", [:hash_message])

@doc """
memo_key: what a cached generation is known by: the flow and its version,
the spec version that shaped the prompt, and the canonical input's BLAKE3.

    memo_key(:t, 1, 1, "b3").flow_id #=> :t
"""
record memo_key(flow_id, flow_version, spec_version, input_b3)

@doc """
memo_entry: one cached generation: the key it answers, the artifact it
produced (its reference — the text or its path), the verdict the gates gave
it, what it cost the first time, and when.

    memo_entry(memo_key(:t, 1, 1, "b"), "c", :generated, 10, 1).verdict #=> :generated
"""
record memo_entry(key, artifact_ref, verdict, cost_micros, created_ms)

@doc """
key_of: the key for one flow turn: the canonical input text hashed with
BLAKE3 (the genan::contract_b3 pattern — equal inputs, equal keys, whatever
their order of assembly).

    key_of(:t, 1, 1, "same").input_b3 == key_of(:t, 1, 1, "same").input_b3 #=> true
"""
def key_of(flow_id, flow_version, spec_version, canonical_text)
  memo_key(flow_id, flow_version, spec_version, hash_message(canonical_text))
end

@doc """
lookup: the newest entry answering this key, nil when none does. Newest
wins: entries append, a re-recorded key shadows its past.

    lookup([], memo_key(:t, 1, 1, "b")).nil? #=> true
"""
def lookup(table, k)
  reduce(
    fn(acc, e)
      if e.key == k
        e
      else
        acc
      end
    end,
    nil,
    table
  )
end

@doc """
superseded?: whether an entry answers keys from an older contract — a flow
or spec version bump invalidates it, so a stale artifact can never answer a
new question.

    superseded?(memo_entry(memo_key(:t, 1, 1, "b"), "c", :generated, 1, 1), 2, 1) #=> true
"""
def superseded?(e, flow_version, spec_version)
  e.key.flow_version != flow_version or e.key.spec_version != spec_version
end

@doc """
hit: the usable cache answer for one key under current versions — the entry
when it is fresh, nil when absent or superseded.

    hit([], memo_key(:t, 1, 1, "b"), 1, 1).nil? #=> true
"""
def hit(table, k, flow_version, spec_version)
  e = lookup(table, k)
  if e.nil?
    nil
  elsif superseded?(e, flow_version, spec_version)
    nil
  else
    e
  end
end

@doc """
to_json: one entry as its JSON line (maps render with sorted keys, so the
line is canonical).

    contains?(to_json(memo_entry(memo_key(:t, 1, 1, "b"), "c", :generated, 1, 1)), "artifact_ref") #=> true
"""
def to_json(e)
  json_stringify(
    {
      flow_id: e.key.flow_id,
      flow_version: e.key.flow_version,
      spec_version: e.key.spec_version,
      input_b3: e.key.input_b3,
      artifact_ref: e.artifact_ref,
      verdict: e.verdict,
      cost_micros: e.cost_micros,
      created_ms: e.created_ms
    }
  )
end

@doc """
word_of: a JSON string back to the keyword it was, for the words the memo
carries — the flow ids and the verdicts. An unknown word answers itself as
a string (the honest fallback: exotic ids round-trip, only unkeyworded).

    word_of("generated") #=> :generated
    word_of("mystery") #=> "mystery"
"""
def word_of(s)
  words = {
    "generated" => :generated,
    "refused" => :refused,
    "memo_hit" => :memo_hit,
    "accepted" => :accepted,
    "test_generation" => :test_generation
  }
  get_or(words, s, s)
end

@doc """
from_json: one entry back from its JSON line — the save/load round-trip's
other half.

    from_json(to_json(memo_entry(memo_key(:test_generation, 1, 1, "b"), "c", :generated, 1, 1))) == memo_entry(memo_key(:test_generation, 1, 1, "b"), "c", :generated, 1, 1) #=> true
"""
def from_json(line)
  j = json_read(line)
  memo_entry(
    memo_key(
      word_of(j["flow_id"]),
      j["flow_version"],
      j["spec_version"],
      j["input_b3"]
    ),
    j["artifact_ref"],
    word_of(j["verdict"]),
    j["cost_micros"],
    j["created_ms"]
  )
end

@doc """
save: the table as an append-shaped JSONL file — one entry per line, the
ledger's shape.

    contains?(to_json(memo_entry(memo_key(:t, 1, 1, "b"), "c", :generated, 1, 1)), "artifact_ref") #=> true
"""
def save(path, table)
  table_save(path, table, to_json)
end

@doc """
load: the table back from its file — an absent file answers an empty table
(blind reads as nothing cached, never as an error the flow must survive).

    is_empty(load("/tmp/memo-absent.jsonl")) #=> true
"""
def load(path)
  table_load(path, from_json)
end

@doc """
generate_with_memo: the flow runner with the cache rung live — the memo is
consulted BEFORE the transport: a fresh hit answers the cached artifact for
zero cost with a `:memo_hit` row; a miss or a superseded entry consults the
transport as `seikai::flows::test_generation::generate_test` does, and the
accepted generation is recorded into the table the caller reconciles.

    generate_with_memo(constantly(nil), [], 1, 1, "pkg", mutant("d", "s", "f")).row.verdict #=> :refused
"""
def generate_with_memo(
  transport,
  table,
  flow_version,
  spec_version,
  package_dir,
  m
)
  k = key_of(:test_generation, flow_version, spec_version, prompt_for(m))
  cached = hit(table, k, flow_version, spec_version)
  if cached.nil?
    generate_test(transport, package_dir, m)
  else
    outcome(
      cached.artifact_ref,
      seikai::flows::test_generation::attempt(
        "test-generation",
        "memo",
        :cache,
        :memo_hit,
        0,
        0
      )
    )
  end
end

test "a hit answers the cached artifact and never calls the transport"
  calls = [0]
  counting = fn(p)
    set!(calls, [first(calls) + 1])
    stub_ok(p)
  end
  m = mutant("d", "s", "f")
  k = key_of(:test_generation, 1, 1, prompt_for(m))
  table = [memo_entry(k, "cached test", :generated, 25, 1)]
  r = generate_with_memo(counting, table, 1, 1, "pkg", mutant("d", "s", "f"))
  assert r.candidate == "cached test"
  assert r.row.verdict == :memo_hit
  assert r.row.cost_micros == 0
  assert first(calls) == 0
end

test "a control: without a recorded hit, the transport is consulted"
  calls = [0]
  counting = fn(p)
    set!(calls, [first(calls) + 1])
    stub_ok(p)
  end
  r = generate_with_memo(counting, [], 1, 1, "pkg", mutant("d", "s", "f"))
  assert first(calls) == 1
  assert r.row.verdict == :generated
end

test "a version bump invalidates: the superseded entry answers nil"
  m = mutant("d", "s", "f")
  k = key_of(:test_generation, 1, 1, prompt_for(m))
  table = [memo_entry(k, "old", :generated, 25, 1)]
  r = generate_with_memo(
    constantly(nil),
    table,
    2,
    1,
    "pkg",
    mutant("d", "s", "f")
  )
  assert r.candidate.nil?
  assert superseded?(memo_entry(k, "old", :generated, 25, 1), 1, 2)
end

test "the empty table misses and the absent file loads as empty"
  assert lookup([], memo_key(:t, 1, 1, "b")).nil?
  assert is_empty(load("/tmp/memo-definitely-absent.jsonl"))
end

test "save and load round-trip identically"
  e1 = memo_entry(
    memo_key(:test_generation, 1, 1, "one"),
    "a1",
    :generated,
    10,
    1
  )
  e2 = memo_entry(
    memo_key(:test_generation, 1, 1, "two"),
    "a2",
    :generated,
    20,
    2
  )
  p = path_join(temp_dir("seikai-roundtrip"), "memo-roundtrip.jsonl")
  save(p, [e1, e2])
  assert load(p) == [e1, e2]
end

test "newest wins: a re-recorded key shadows its past"
  k = memo_key(:t, 1, 1, "b")
  table = push(
    push([], memo_entry(k, "old", :generated, 1, 1)),
    memo_entry(k, "new", :generated, 2, 2)
  )
  assert lookup(table, k).artifact_ref == "new"
end

test "hit answers a fresh entry, and nil for an absent key or a superseded one"
  k = memo_key(:t, 1, 1, "b")
  e = memo_entry(k, "c", :generated, 1, 1)
  assert hit([e], k, 1, 1) == e
  assert hit([e], memo_key(:t, 1, 1, "other"), 1, 1).nil?
  assert hit([e], k, 2, 1).nil?
  assert hit([e], k, 1, 2).nil?
end

test "an entry's JSON line names every field and reads back through word_of"
  e = memo_entry(memo_key(:test_generation, 3, 4, "b3"), "ref", :memo_hit, 7, 9)
  line = to_json(e)
  assert contains?(line, "\"verdict\":\"memo_hit\"")
  assert contains?(line, "\"input_b3\":\"b3\"")
  assert from_json(line) == e
  assert from_json(line).verdict == :memo_hit
  assert word_of("refused") == :refused
  assert word_of("exotic_flow") == "exotic_flow"
end
