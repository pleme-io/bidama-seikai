@moduledoc """
rejection — the library of what the gates have refused, consulted BEFORE the
model is asked.

Every gate refusal is a lesson about what the target's own idiom forbids;
season 1 paid for two (ergo's invented `required_properties = set([...])`
construct, absent from the entire python SDK; the terraform example whose
core resource no longer exists — a structural dead end no generation can
fix). The library turns them into pre-strip instructions: the patterns a
prompt must forbid up front, and the classes that must escalate as a typed
decision instead of retrying. File-backed JSONL like the memo table; the
reconciliation close owns the writes.

    size(seed_table()) == 2

    must_escalate?([]) #=> false
"""

use("deeta", [:get_or])
use("retsu", %i[first is_empty push size])
use("seikai/flows/table", %i[table_load table_save])

@doc """
rejection: one refused shape: the flow it belongs to (or :any), the pattern
whose presence in a prompt marks the risk, the reason it is forbidden (the
receipt), the action a flow takes — :pre_strip (instruct the model never to
emit it) or :escalate (no generation can fix this; a human decides) — and
when it was learned.

    rejection(:any, "pattern", "reason", :pre_strip, 1).action #=> :pre_strip
"""
record rejection(flow_id, pattern, reason, action, added_ms)

@doc """
seed_table: season 1's two lessons, learned and paid for (see the
retrospective): the python SDK's positional-args law, and the terraform
structural dead end.

    member?("required_properties", map((r) -> r.pattern, seed_table)) #=> true
"""
def seed_table()
  [
    rejection(
      :sdk_delta_regen,
      "required_properties",
      "the python SDK never declares a required-properties set; required fields are enforced by positional constructor args (gate receipt, batch 4 2026-12-09: three models carried it, all stripped, all still green)",
      :pre_strip,
      1_765_243_200_000
    ),
    rejection(
      :integration_modernization,
      "akeyless_producer_mongo",
      "the provider no longer ships this resource; a modernization cannot regenerate what the API has removed — rewrite or deprecate is a human decision (gate receipt, batch 1 2026-12-08)",
      :escalate,
      1_765_156_800_000
    )
  ]
end

@doc """
applies_to: whether one rejection is in scope for a consultation: its flow
matches (:any scopes to every flow) — the pattern is matched against the
prompt separately, so a table row fires only when both hold.

    applies_to(rejection(:any, "p", "r", :pre_strip, 1), :test_generation) #=> true
"""
def applies_to(r, flow_id)
  r.flow_id == :any or r.flow_id == flow_id
end

@doc """
consult: the rejections in scope for one consultation — the flow applies AND
the pattern appears in the prompt (the risk is live, not hypothetical).
Escalations match on flow alone: a dead-end class must surface even before
any prompt names it.

    is_empty(consult(seed_table, :test_generation, "fresh prompt")) #=> true
"""
def consult(table, flow_id, prompt)
  filter(
    fn(r)
      if applies_to(r, flow_id)
        if r.action == :escalate
          true
        else
          contains?(prompt, r.pattern)
        end
      else
        false
      end
    end,
    table
  )
end

@doc """
pre_strip_instructions: the lines a hardened prompt gains from the consulted
rejections — each forbidden pattern with its reason. Escalations add no
prompt line (they stop the flow, they do not instruct it).

    is_empty(pre_strip_instructions(filter((r) -> r.action == :escalate, seed_table))) #=> true
"""
def pre_strip_instructions(matches)
  map(
    (r) -> "NEVER emit #{r.pattern}: #{r.reason}.",
    filter((r) -> r.action == :pre_strip, matches)
  )
end

@doc """
must_escalate?: whether a consultation hit a dead-end class — no generation
should run; a typed decision replaces it.

    must_escalate?(consult(seed_table, :integration_modernization, "the example uses akeyless_producer_mongo here")) #=> true
"""
def must_escalate?(matches)
  not is_empty(filter((r) -> r.action == :escalate, matches))
end

@doc """
to_json: one rejection as its JSON line (maps render with sorted keys, so
the line is canonical).

    contains?(to_json(first(seed_table)), "required_properties") #=> true
"""
def to_json(r)
  json_stringify(
    {
      flow_id: r.flow_id,
      pattern: r.pattern,
      reason: r.reason,
      action: r.action,
      added_ms: r.added_ms
    }
  )
end

@doc """
word_of: a JSON string back to the keyword it was — the flow ids and
actions the library carries. An unknown word answers itself as a string
(the honest fallback).

    word_of("pre_strip") #=> :pre_strip
"""
def word_of(s)
  words = {
    "any" => :any,
    "pre_strip" => :pre_strip,
    "escalate" => :escalate,
    "test_generation" => :test_generation,
    "sdk_delta_regen" => :sdk_delta_regen,
    "integration_modernization" => :integration_modernization
  }
  get_or(words, s, s)
end

@doc """
from_json: one rejection back from its line — the round-trip's other half.

    from_json(to_json(first(seed_table))) == first(seed_table) #=> true
"""
def from_json(line)
  j = json_read(line)
  rejection(
    word_of(j["flow_id"]),
    j["pattern"],
    j["reason"],
    word_of(j["action"]),
    j["added_ms"]
  )
end

@doc """
save: the table as an append-shaped JSONL file, the ledger's shape.

    p = path_join(temp_dir("rejection-doc"), "rej.jsonl")
    save(p, seed_table)
    load(p) == seed_table #=> true
"""
def save(path, table)
  table_save(path, table, to_json)
end

@doc """
load: the table back from its file — an absent file answers an empty table.

    is_empty(load("/tmp/rej-absent.jsonl")) #=> true
"""
def load(path)
  table_load(path, from_json)
end

test "the seed carries season 1's two paid lessons"
  t = seed_table
  assert size(t) == 2
  assert member?(:pre_strip, map((r) -> r.action, t))
  assert member?(:escalate, map((r) -> r.action, t))
end

test "a matching pattern consults; a fresh prompt does not"
  t = seed_table
  assert is_empty(
    consult(t, :sdk_delta_regen, "write create_mcp_secret_bearer_token")
  )
  assert is_empty(
    consult(t, :sdk_delta_regen, "a prompt about kmip and targets only")
  )
  hit = consult(
    t,
    :sdk_delta_regen,
    "a prompt that says required_properties somewhere"
  )
  assert first(hit).pattern == "required_properties"
end

test "an escalation surfaces on flow scope alone"
  m = consult(seed_table, :integration_modernization, "any prompt at all")
  assert must_escalate?(m)
  assert first(m).action == :escalate
end

test "pre-strip instructions name the pattern and the reason"
  m = consult(
    seed_table,
    :sdk_delta_regen,
    "mentions required_properties inline"
  )
  lines = pre_strip_instructions(m)
  assert contains?(first(lines), "required_properties")
  assert contains?(first(lines), "positional")
end

test "a learned rejection appends and save/load round-trips"
  r = rejection(:test_generation, "new-pattern", "a new reason", :pre_strip, 9)
  t = push(seed_table, r)
  assert size(t) == 3
  p = path_join(temp_dir("seikai-roundtrip"), "rej-roundtrip.jsonl")
  save(p, t)
  assert load(p) == t
end

test "a control: an empty library never consults"
  assert is_empty(
    consult([], :any, "required_properties akeyless_producer_mongo")
  )
  assert must_escalate?([]) == false
end

test "applies_to scopes a rejection to its own flow, or to every flow under :any"
  own = rejection(:sdk_delta_regen, "p", "r", :pre_strip, 1)
  assert applies_to(own, :sdk_delta_regen)
  assert not applies_to(own, :test_generation)
  assert applies_to(rejection(:any, "p", "r", :escalate, 1), :test_generation)
end

test "a rejection's JSON line reads back through word_of, keywords and all"
  r = rejection(:integration_modernization, "pat", "why", :escalate, 5)
  line = to_json(r)
  assert contains?(line, "\"action\":\"escalate\"")
  assert from_json(line) == r
  assert from_json(line).flow_id == :integration_modernization
  assert word_of("any") == :any
  assert word_of("not_a_word") == "not_a_word"
end
