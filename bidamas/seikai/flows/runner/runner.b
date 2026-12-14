@moduledoc """
runner — flow v2's composition: the hardened generation turn.

generate_with_memo's evolution (the memo level stays v1 and untouched): the
turn now consults EVERY mechanical rung before the model — the sibling guard
(a target that renders the item NOW answers :template and the transport is
never called; a broken engine labels the row :bridge), the rejection
library (in-scope patterns become pre-strip instructions in the prompt; a
dead-end class escalates instead of generating), the exemplar corpus (the
target's own style rides the prompt), and only then the memo and the
transport. The batch driver folds turns into a batch_result the
reconciliation close consumes: enumerate → sibling → rejection → memo →
generate → gate → land → reconcile, every phase present, none skipped — a
loop with a missing phase does not compound.

    generate_hardened(constantly(nil), [], [], [], 1, 1, "pkg", "z", mutant("d", "s", "f")).hard.row.verdict #=> :refused
"""

use("deeta", [:get_or])
use("kansuu", [:constantly])
use("retsu", %i[first is_empty size])

use("seikai/flows/memo", %i[hit key_of memo_entry])
use("seikai/flows/reconciliation", [:batch_result])

use(
  "seikai/flows/rejection",
  %i[consult must_escalate? pre_strip_instructions rejection]
)

use(
  "seikai/flows/sibling",
  %i[cascade_position_for render_from sibling_exists? sibling_target]
)

use("seikai/flows/test_generation", %i[attempt mutant prompt_for stub_ok])

@doc """
hard_row: one hardened turn's priced row — the v1 attempt beside its
cascade position (:template, :bridge, :cache, :generated — where the turn
landed, the column the SLO reads).

    hard_row(attempt("j", "m", :ergo, :generated, 1, 1), :generated).position #=> :generated
"""
record hard_row(row, position)

@doc """
hard_outcome: one hardened turn's result — the candidate beside its
hard_row.

    hard_outcome(nil, hard_row(attempt("j", "m", :none, :refused, 0, 0), :generated)).candidate #=> nil
"""
record hard_outcome(candidate, hard)

@doc """
hardened_prompt: the prompt a v2 turn actually sends: the flow's base
prompt, the exemplar context, and the rejection library's pre-strip
instructions — every mechanical rung's knowledge rides along.

    contains?(hardened_prompt(mutant("d", "s", "f"), [], []), "fault") #=> true
"""
def hardened_prompt(m, exemplar_context, strip_lines)
  sections = [prompt_for(m)]
  with_context = if is_empty(exemplar_context)
    sections
  else
    append(sections, [sections_join(exemplar_context)])
  end
  with_strip = if is_empty(strip_lines)
    with_context
  else
    append(with_context, [sections_join(strip_lines)])
  end
  sections_join(with_strip)
end

@doc """
sections_join: prompt sections as one text, a line each, ending in a line
break.

    sections_join(["a", "b"]) #=> "a\nb\n"
"""
def sections_join(sections)
  unlines([join_lines(sections)])
end

@doc """
generate_hardened: the v2 turn — every rung in order, none skipped: the
sibling guard first (a live render answers :template at zero cost, no
transport; a broken engine labels :bridge and bridges), then the rejection
library (a dead-end escalates as a nil candidate and a :refused row; live
patterns pre-strip the prompt), then the memo (a fresh hit answers
:cache), and only then the transport — whose row carries the position the
earlier rungs decided.

    generate_hardened(constantly(nil), [], [], [], 1, 1, "pkg", "item", mutant("d", "s", "f")).hard.position #=> :generated
"""
def generate_hardened(
  transport,
  rejection_table,
  memo_table,
  targets,
  flow_version,
  spec_version,
  package_dir,
  item,
  m
)
  position_and_target = cascade_position_for(item, targets)
  position = first(position_and_target)
  if position == :template
    t = sibling_exists?(item, targets)
    rendered = render_from(t, item)
    hard_outcome(
      rendered,
      hard_row(
        attempt("template", "sibling", :none, :generated, 0, 0),
        :template
      )
    )
  else
    escalate_check(
      transport,
      rejection_table,
      memo_table,
      flow_version,
      spec_version,
      package_dir,
      m,
      position
    )
  end
end

@doc """
escalate_check: the rejection rung of a turn that no sibling renders: a
dead-end class in the library escalates as a nil candidate and a :refused
row with no transport call; otherwise the turn moves on to `memo_check`
with the live patterns as pre-strip lines.

    escalate_check(constantly(nil), [], [], 1, 1, "pkg", mutant("d", "s", "f"), :generated).hard.row.junction #=> "test-generation"
"""
def escalate_check(
  transport,
  rejection_table,
  memo_table,
  flow_version,
  spec_version,
  package_dir,
  m,
  position
)
  matches = consult(rejection_table, :test_generation, prompt_for(m))
  if must_escalate?(matches)
    hard_outcome(
      nil,
      hard_row(attempt("escalate", "none", :none, :refused, 0, 0), position)
    )
  else
    memo_check(
      transport,
      memo_table,
      pre_strip_instructions(matches),
      flow_version,
      spec_version,
      package_dir,
      m,
      position
    )
  end
end

@doc """
memo_check: the memo and transport rungs of a turn: a fresh memo hit for
the hardened prompt answers the cached artifact as :cache for zero cost;
a miss consults the transport, whose answer is :generated at the position
the earlier rungs decided, and whose nil is a :refused row.

    memo_check(stub_ok, [], [], 1, 1, "pkg", mutant("d", "s", "f"), :bridge).hard.position #=> :bridge
"""
def memo_check(
  transport,
  memo_table,
  strip_lines,
  flow_version,
  spec_version,
  _package_dir,
  m,
  position
)
  p = hardened_prompt(m, [], strip_lines)
  k = key_of(:test_generation, flow_version, spec_version, p)
  cached = hit(memo_table, k, flow_version, spec_version)
  if cached.nil?
    r = transport(p)
    if r.nil?
      hard_outcome(
        nil,
        hard_row(
          attempt("test-generation", "none", :none, :refused, 0, 0),
          position
        )
      )
    else
      hard_outcome(
        r[:text],
        hard_row(
          attempt(
            "test-generation",
            get_or(r, :model, "unknown"),
            get_or(r, :tier, :none),
            :generated,
            get_or(r, :cost_micros, 0),
            get_or(r, :latency_ms, 0)
          ),
          position
        )
      )
    end
  else
    hard_outcome(
      cached.artifact_ref,
      hard_row(attempt("cache", "memo", :none, :memo_hit, 0, 0), :cache)
    )
  end
end

@doc """
batch_item: one item of a batch: the key the sibling guard looks up and the
mutant the turn must kill.

    batch_item("a", mutant("d", "s", "f")).item_key #=> "a"
"""
record batch_item(item_key, m)

@doc """
item_of: a batch item from its key and the mutant's doc, source and fault
texts.

    item_of("a", "d", "s", "f").m.fault_text #=> "f"
"""
def item_of(item_key, doc_text, source_text, fault_text)
  batch_item(item_key, mutant(doc_text, source_text, fault_text))
end

@doc """
batch_turns: a batch's generation phase answered: every turn's hard_outcome
in item order, beside the batch_result the reconciliation close consumes.

    batch_turns([], batch_result(:t, 0, [], [], "p", [])).outcomes #=> []
"""
record batch_turns(outcomes, result)

@doc """
run_batch: the batch driver's generation phase — every item through the
hardened turn, the outcomes collected beside the batch_result the
reconciliation close consumes (gates and landing stay the caller's: they
touch repos; this stays pure).

    size(run_batch(constantly(nil), [], [], [], 1, 1, "pkg", [item_of("a", "d", "s", "f")]).outcomes) #=> 1
"""
def run_batch(
  transport,
  rejection_table,
  memo_table,
  targets,
  flow_version,
  spec_version,
  package_dir,
  items
)
  turns = map(
    fn(bi)
      generate_hardened(
        transport,
        rejection_table,
        memo_table,
        targets,
        flow_version,
        spec_version,
        package_dir,
        bi.item_key,
        bi.m
      )
    end,
    items
  )
  attempts = map((o) -> o.hard.row, turns)
  batch_turns(
    turns,
    batch_result(:test_generation, 0, [], [], "verbatim:", attempts)
  )
end

test "a sibling that renders now answers template and never calls the transport"
  calls = [0]
  counting = fn(p)
    set!(calls, [first(calls) + 1])
    stub_ok(p)
  end
  targets = [
    sibling_target(:go, ["item-a"], {"item-a" => "the rendered artifact"})
  ]
  r = generate_hardened(
    counting,
    [],
    [],
    targets,
    1,
    1,
    "pkg",
    "item-a",
    mutant("d", "s", "f")
  )
  assert r.candidate == "the rendered artifact"
  assert r.hard.position == :template
  assert r.hard.row.cost_micros == 0
  assert first(calls) == 0
end

test "a broken sibling engine bridges: the row says so"
  targets = [sibling_target(:go, ["item-a"], {})]
  r = generate_hardened(
    stub_ok,
    [],
    [],
    targets,
    1,
    1,
    "pkg",
    "item-a",
    mutant("d", "s", "f")
  )
  assert r.hard.position == :bridge
  assert r.hard.row.verdict == :generated
end

test "a dead-end rejection escalates: nil candidate, refused row, no transport"
  calls = [0]
  counting = fn(p)
    set!(calls, [first(calls) + 1])
    stub_ok(p)
  end
  table = [
    rejection(
      :test_generation,
      "dead-end-marker",
      "the resource no longer exists",
      :escalate,
      1
    )
  ]
  m = mutant("doc mentioning dead-end-marker", "src", "fault")
  r = generate_hardened(counting, table, [], [], 1, 1, "pkg", "z", m)
  assert r.candidate.nil?
  assert r.hard.row.verdict == :refused
  assert r.hard.row.junction == "escalate"
  assert first(calls) == 0
end

test "a live rejection pattern pre-strips: the prompt carries the instruction"
  table = [
    rejection(
      :test_generation,
      "required_properties",
      "never emit it; positional args enforce",
      :pre_strip,
      1
    )
  ]
  m = mutant("doc that says required_properties inline", "src", "fault")
  lines = pre_strip_instructions(
    consult(table, :test_generation, prompt_for(m))
  )
  assert contains?(first(lines), "required_properties")
end

test "a memo hit answers cache with zero cost and no transport"
  calls = [0]
  counting = fn(p)
    set!(calls, [first(calls) + 1])
    stub_ok(p)
  end
  m = mutant("d", "s", "f")
  strip = pre_strip_instructions(consult([], :test_generation, prompt_for(m)))
  p = hardened_prompt(m, [], strip)
  k = key_of(:test_generation, 1, 1, p)
  table = [memo_entry(k, "cached artifact", :generated, 25, 1)]
  r = generate_hardened(counting, [], table, [], 1, 1, "pkg", "z", m)
  assert r.candidate == "cached artifact"
  assert r.hard.position == :cache
  assert r.hard.row.cost_micros == 0
  assert first(calls) == 0
end

test "run_batch folds every turn into a reconciliation-ready result"
  r = run_batch(
    stub_ok,
    [],
    [],
    [],
    1,
    1,
    "pkg",
    [item_of("a", "d", "s", "f"), item_of("b", "d2", "s2", "f2")]
  )
  assert size(r.outcomes) == 2
  assert size(r.result.attempts) == 2
  assert first(r.outcomes).hard.row.verdict == :generated
end

test "a control: an unknown item with empty stores is a plain generation"
  r = generate_hardened(
    stub_ok,
    [],
    [],
    [],
    1,
    1,
    "pkg",
    "z",
    mutant("d", "s", "f")
  )
  assert r.hard.position == :generated
  assert r.hard.row.cost_micros == 10
end

test "escalate_check refuses a dead-end class without the transport, and hands a live pattern to the prompt"
  calls = cell(0)
  counting = fn(p)
    cell_put(calls, cell_get(calls) + 1)
    stub_ok(p)
  end
  dead = [rejection(:test_generation, "x", "gone", :escalate, 1)]
  r = escalate_check(
    counting,
    dead,
    [],
    1,
    1,
    "pkg",
    mutant("d", "s", "f"),
    :bridge
  )
  assert r.candidate.nil?
  assert r.hard ==
    hard_row(attempt("escalate", "none", :none, :refused, 0, 0), :bridge)
  assert cell_get(calls) == 0
  live = [rejection(:test_generation, "fault", "never this", :pre_strip, 1)]
  ok = escalate_check(
    counting,
    live,
    [],
    1,
    1,
    "pkg",
    mutant("d", "s", "fault"),
    :generated
  )
  assert ok.hard.row.verdict == :generated
  assert cell_get(calls) == 1
end

test "memo_check answers a hit as cache, a miss through the transport at its position, and a nil transport as refused"
  m = mutant("d", "s", "f")
  k = key_of(:test_generation, 1, 1, hardened_prompt(m, [], ["strip"]))
  table = [memo_entry(k, "cached", :generated, 25, 1)]
  hit = memo_check(constantly(nil), table, ["strip"], 1, 1, "pkg", m, :bridge)
  assert hit ==
    hard_outcome(
      "cached",
      hard_row(attempt("cache", "memo", :none, :memo_hit, 0, 0), :cache)
    )
  miss = memo_check(stub_ok, table, [], 1, 1, "pkg", m, :bridge)
  assert miss.hard.position == :bridge
  assert miss.hard.row.cost_micros == 10
  refused = memo_check(constantly(nil), [], [], 1, 1, "pkg", m, :generated)
  assert refused.candidate.nil?
  assert refused.hard.row.verdict == :refused
end

test "a batch keeps its items in order and its turns beside the result"
  items = [
    item_of("a", "d", "s", "f"),
    batch_item("b", mutant("d2", "s2", "f2"))
  ]
  assert first(items) == batch_item("a", mutant("d", "s", "f"))
  r = run_batch(stub_ok, [], [], [], 1, 1, "pkg", items)
  assert r == batch_turns(r.outcomes, r.result)
  assert r.result.flow_id == :test_generation
  assert map((o) -> o.hard.position, r.outcomes) == %i[generated generated]
end

test "sections_join lays each section on its own line, and the hardened prompt is built from it"
  assert sections_join(%w[one two]) == unlines(%w[one two])
  assert sections_join([]) == line_break
  m = mutant("d", "s", "f")
  assert hardened_prompt(m, ["ctx"], []) ==
    sections_join([prompt_for(m), sections_join(["ctx"])])
end
