@moduledoc """
reconciliation — the batch close AS A FUNCTION: exhaust becomes fuel.

The doctrine (software-factories-usecases.md, the reconciliation close): a
batch that did not reconcile its learnings into every store is not finished,
no matter what it shipped. This level is that phase as typed code: accepted
artifacts enter the exemplar corpus, gate refusals enter the rejection
library, the verbatim prompt prefix is observed into memo stats, and the
batch's SLO row is computed — accepted/total, cost, where the attempts
landed on the cascade — with the MARGINAL delta against the previous batch:
the diminishing-returns measurement, computed, not felt.

    size(reconcile(empty_stores, batch_result(:t, 1, [], [], "pfx", [])).slo_rows) #=> 1
"""

use("retsu", %i[first size])
use("seikai/flows/exemplar", [:corpus_file])
use("seikai/flows/rejection", [:rejection])
use("seikai/flows/test_generation", [:attempt])

@doc """
stores: the machine's accumulating state a batch reconciles into — the
exemplar corpus, the rejection library, the memo-stats observations, and the
SLO rows (the time series the next batch's design reads).

    empty_stores.exemplars #=> []
"""
record stores(exemplars, rejections, memo_stats, slo_rows)

@doc """
empty_stores: the machine before any batch — every store empty, ready.

    empty_stores.rejections #=> []
"""
def empty_stores()
  stores([], [], [], [])
end

@doc """
memo_stat: one observation about a batch's prompts: the prefix that was
verbatim across the batch's calls and how many calls shared it — the
prompt-cache's design input (season 1: the prefix was verbatim in every
batch; the stat makes that a measurement).

    memo_stat("style:", 5).calls #=> 5
"""
record memo_stat(prefix, calls)

@doc """
batch_result: what one batch hands the close: its flow and number, the
artifact refs its gates accepted, the rejections its gates taught, the
prompt prefix its calls shared, and its attempt rows.

    batch_result(:t, 1, [], [], "p", []).flow_id #=> :t
"""
record batch_result(
  flow_id,
  batch_no,
  accepted_refs,
  taught_rejections,
  prompt_prefix,
  attempts
)

@doc """
slo_row: one batch's score, the time series' unit: accepted and total
attempts, the total cost, and where the attempts landed — counts per
cascade position (:template, :bridge, :generated, :cache).

    slo_row(:t, 1, 2, 3, 100, {template: 1, bridge: 0, generated: 1, cache: 1}).total #=> 3
"""
record slo_row(flow_id, batch_no, accepted, total, cost_micros, positions)

@doc """
slo_for: the SLO row one batch's attempts compute to — accepted (generated
plus memo hits), total, summed cost, and the cascade counts read from the
verdicts (:memo_hit is the cache landing; template and bridge counts arrive
when the runner's rows carry those positions in the junction field).

    slo_for(:t, 1, [attempt("j", "m", :ergo, :generated, 10, 1)]).total #=> 1
"""
def slo_for(flow_id, batch_no, attempts)
  generated = count_verdict(:generated, attempts)
  cached = count_verdict(:memo_hit, attempts)
  slo_row(
    flow_id,
    batch_no,
    generated + cached,
    size(attempts),
    sum_costs(attempts),
    {
      template: count_junction("template", attempts),
      bridge: count_junction("bridge", attempts),
      generated:,
      cache: cached
    }
  )
end

@doc """
count_verdict: how many attempts carry this verdict.

    count_verdict(:memo_hit, [attempt("j", "m", :ergo, :memo_hit, 0, 0)]) #=> 1
"""
def count_verdict(v, attempts)
  size(filter((a) -> a.verdict == v, attempts))
end

@doc """
count_junction: how many attempts ran at this junction — the runner marks
the cascade position there ("template", "bridge", "cache", or the flow's
own junction for a plain generation).

    count_junction("cache", [attempt("cache", "m", :ergo, :memo_hit, 0, 0)]) #=> 1
"""
def count_junction(j, attempts)
  size(filter((a) -> a.junction == j, attempts))
end

@doc """
sum_costs: the attempts' total cost.

    sum_costs([attempt("j", "m", :ergo, :generated, 10, 1), attempt("j", "m", :ergo, :generated, 5, 1)]) #=> 15
"""
def sum_costs(attempts)
  reduce((acc, a) -> acc + a.cost_micros, 0, attempts)
end

@doc """
marginal: the delta between two consecutive SLO rows — the
diminishing-returns measurement: acceptance, cost and volume, batch over
batch. Flattening deltas (both near their noise floor) are the typed
graduation-or-saturate signal.

    marginal(1, 2, 2).cost_delta #=> 2
"""
record marginal(accepted_delta, cost_delta, total_delta)

@doc """
delta_between: the marginal from one SLO row to the next, each field the
current batch less the previous one.

    delta_between(slo_row(:t, 1, 1, 2, 10, {}), slo_row(:t, 2, 2, 4, 12, {})).accepted_delta #=> 1
"""
def delta_between(prev, curr)
  marginal(
    curr.accepted - prev.accepted,
    curr.cost_micros - prev.cost_micros,
    curr.total - prev.total
  )
end

@doc """
reconcile: the close — one batch result folded into the stores: accepted
artifacts become exemplar corpus files (the style the next prompts carry),
taught rejections append to the library, the shared prefix becomes a memo
stat, and the SLO row computed from the attempts joins the time series.
Pure: new stores answered, nothing mutated.

    s = reconcile(empty_stores, batch_result(:t, 1, ["a"], [], "pfx", [attempt("j", "m", :ergo, :generated, 7, 1)]))
    size(s.exemplars) == 1 && size(s.slo_rows) == 1 #=> true
"""
def reconcile(s, b)
  stores(
    append(s.exemplars, map(exemplar_of, b.accepted_refs)),
    append(s.rejections, b.taught_rejections),
    append(s.memo_stats, [memo_stat(b.prompt_prefix, size(b.attempts))]),
    append(s.slo_rows, [slo_for(b.flow_id, b.batch_no, b.attempts)])
  )
end

@doc """
exemplar_of: an accepted artifact as a corpus file — the artifact is its
own exemplar, sized by its own length.

    exemplar_of("some accepted text").size #=> 18
"""
def exemplar_of(text)
  corpus_file("accepted-#{length(text)}", text, length(text), 0)
end

test "the close folds every batch product into its store"
  b = batch_result(
    :test_generation,
    2,
    ["accepted artifact"],
    [rejection(:t, "p", "r", :pre_strip, 1)],
    "the verbatim prefix:",
    [
      attempt("test-generation", "m", :ergo, :generated, 7, 1),
      attempt("cache", "m", :ergo, :memo_hit, 0, 0)
    ]
  )
  s = reconcile(empty_stores, b)
  assert size(s.exemplars) == 1
  assert size(s.rejections) == 1
  assert size(s.memo_stats) == 1
  assert size(s.slo_rows) == 1
end

test "the slo row counts accepted, total, cost and cascade positions"
  attempts = [
    attempt("test-generation", "m", :ergo, :generated, 10, 1),
    attempt("test-generation", "m", :ergo, :generated, 5, 1),
    attempt("cache", "m", :ergo, :memo_hit, 0, 0),
    attempt("test-generation", "m", :none, :refused, 0, 0)
  ]
  row = slo_for(:t, 3, attempts)
  assert row.accepted == 3
  assert row.total == 4
  assert row.cost_micros == 15
  assert row.positions[:cache] == 1
  assert row.positions[:generated] == 2
end

test "marginal deltas compute batch over batch"
  prev = slo_row(:t, 1, 1, 2, 10, {})
  curr = slo_row(:t, 2, 2, 4, 12, {})
  m = delta_between(prev, curr)
  assert m.accepted_delta == 1
  assert m.cost_delta == 2
  assert m.total_delta == 2
end

test "a batch with nothing still produces its row"
  s = reconcile(empty_stores, batch_result(:t, 1, [], [], "p", []))
  assert size(s.slo_rows) == 1
  assert first(s.slo_rows).total == 0
end

test "a control: reconcile never mutates the stores it was given"
  s0 = empty_stores
  b = batch_result(
    :t,
    1,
    ["x"],
    [],
    "p",
    [attempt("j", "m", :ergo, :generated, 1, 1)]
  )
  reconcile(s0, b)
  assert s0 == empty_stores
end

test "count_verdict, count_junction and sum_costs each read one column of the rows"
  rows = [
    attempt("template", "sibling", :none, :generated, 0, 0),
    attempt("bridge", "m", :ergo, :generated, 12, 3),
    attempt("cache", "memo", :none, :memo_hit, 0, 0),
    attempt("test-generation", "m", :ergo, :refused, 4, 1)
  ]
  assert count_verdict(:generated, rows) == 2
  assert count_verdict(:memo_hit, rows) == 1
  assert count_verdict(:escalated, rows) == 0
  assert count_junction("bridge", rows) == 1
  assert count_junction("nowhere", rows) == 0
  assert sum_costs(rows) == 16
  assert sum_costs([]) == 0
end

test "the stores hold what the close folds: exemplar files, memo stats and a marginal between rows"
  s = stores([], [], [memo_stat("pfx:", 2)], [])
  assert first(s.memo_stats).prefix == "pfx:"
  assert first(s.memo_stats).calls == 2
  e = exemplar_of("accepted text")
  assert e.size == 13
  assert e == exemplar_of("accepted text")
  m = delta_between(slo_row(:t, 1, 3, 4, 20, {}), slo_row(:t, 2, 1, 4, 5, {}))
  assert m == marginal(-2, -15, 0)
end
