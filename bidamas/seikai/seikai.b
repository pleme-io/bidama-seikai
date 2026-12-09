@moduledoc """
seikai (正解) — the correct answers: the golden set a factory is graded against.

正解 is the answer key: the column of correct answers held while the papers
are marked. The factory's papers are its models and its gates; this package
is the key they are marked against. A corpus is a list of eval_task rows —
a task's hash, its prompt, its acceptance contract and the verdict a human
gave it — and scoring a run against it returns agreed over total with every
miss named. A measured score below the recorded baseline is a fall,
compared without division, exactly as heni compares caught ratios; the
ratchet row a corpus commits names both counts, so a change that grades
worse than the row it replaces fails.

    clean?(corpus([eval_task("b3:a", "prompt", "contract", :accepted, :human)])) #=> true
"""

use("heni")
use("kyohi", %i[clean? kind refusal])
use("retsu", %i[count_where size])

@doc """
eval_task: one task of the golden set: its hash, the prompt, the acceptance
contract, the verdict a grader gave it and the kind of that grader.

    eval_task("b3:a", "p", "c", :accepted, :human).gold_verdict #=> :accepted
"""
record eval_task(task_b3, prompt, contract, gold_verdict, gold_kind)

@doc """
golden: a golden set: the candidate rows and the refusals they carry as data.

    golden([], []).refusals #=> []
"""
record golden(rows, refusals)

@doc """
score: a run graded against a golden set: the tasks it agreed on, the total,
and the hash of every miss.

    score(1, 2, ["b3:b"]).misses #=> ["b3:b"]
"""
record score(agreed, total, misses)

@doc """
gold_kinds: the closed set a gold verdict stands on: a mechanical gate's
outcome (:mechanical, free and immediate) or a human's judgment (:human,
scarce and gold). The kind is carried, never mixed.

    gold_kinds #=> %i[mechanical human]
"""
def gold_kinds()
  %i[mechanical human]
end

@doc """
gold_kind?: whether `k` is one of `seikai::gold_kinds`, through the
builtin `member?`.

    gold_kind?(:mechanical) #=> true
"""
def gold_kind?(k)
  member?(k, gold_kinds)
end

@doc """
refusals_of: The refusals a list of candidate rows carries: one per task
hash that appears twice, and one per row whose gold verdict is nil. A task
without an answer does not grade, and a task graded twice is not one task.

    size(refusals_of([eval_task("b3:a", "p", "c", nil, :human)])) #=> 1
"""
def refusals_of(rows)
  second(
    reduce(
      fn(acc, t)
        seen = retsu::first(acc)
        miss = if get(seen, t.task_b3).nil?
          if t.gold_verdict.nil?
            [
              refusal(
                :seikai_unlabeled,
                "task #{t.task_b3} carries no gold verdict; unlabeled tasks do not grade"
              )
            ]
          elsif not gold_kind?(t.gold_kind)
            [
              refusal(
                :seikai_bad_kind,
                "task #{t.task_b3} carries gold kind #{to_s(t.gold_kind)}; a gold is mechanical or human"
              )
            ]
          else
            []
          end
        else
          [
            refusal(
              :seikai_duplicate,
              "task #{t.task_b3} appears twice; one hash, one answer"
            )
          ]
        end
        [assoc(seen, t.task_b3, true), append(second(acc), miss)]
      end,
      [{}, []],
      rows
    )
  )
end

@doc """
corpus: The golden set from candidate rows, with every refusal carried as
data in the kyohi shape. Two ways a row does not become an answer: its hash
is already taken, or no human verdict stands behind it.

    size(corpus([eval_task("b3:a", "p", "c", :accepted, :human), eval_task("b3:a", "p", "c", :rejected, :human)]).refusals) #=> 1
"""
def corpus(rows)
  golden(rows, refusals_of(rows))
end

@doc """
scored: A run graded against the golden set. Results is a map from task
hash to the verdict the run gave it; a task the run never answered, or
answered differently from its gold verdict, is a miss by name.

    scored(corpus([eval_task("b3:a", "p", "c", :accepted, :human)]), {}).total #=> 1
"""
def scored(g, results)
  rows = g.rows
  score(
    count_where((t) -> get(results, t.task_b3) == t.gold_verdict, rows),
    size(rows),
    map(
      (t) -> t.task_b3,
      filter((t) -> get(results, t.task_b3) != t.gold_verdict, rows)
    )
  )
end

@doc """
fell?: whether a measured agreement fell below the recorded one, compared
without division; a corpus whose tasks all vanished fell too. The arithmetic
is heni's, for caught ratios: cross-multiplied counts, never ratios of
counts. This word only maps seikai's score records onto heni's counts.

    fell?(score(3, 3, []), score(2, 3, [])) #=> true
"""
def fell?(baseline, measured)
  heni::fell?(
    {caught: baseline.agreed, total: baseline.total},
    {caught: measured.agreed, total: measured.total}
  )
end

@doc """
ratchet_row: The baseline rows a score commits, in heni's ratio.baseline
shape: one agreed line and one total line, so a change that grades worse
than the row it replaces fails the freshness check.

    ratchet_row("sodan", score(9, 10, [])) == unlines(["seikai-agreed: sodan 9", "seikai-total: sodan 10"]) #=> true
"""
def ratchet_row(name, s)
  unlines(
    [
      "seikai-agreed: #{name} #{to_s(s.agreed)}",
      "seikai-total: #{name} #{to_s(s.total)}"
    ]
  )
end

test "the gold kinds are mechanical and human, and nothing else is one"
  assert gold_kinds == %i[mechanical human]
  assert gold_kind?(:mechanical) == true
  assert gold_kind?(:human) == true
  assert gold_kind?(:guessed) == false
  assert gold_kind?(nil) == false
end

test "refusals name each duplicate, unlabelled and badly kinded row by kind"
  assert refusals_of([]) == []
  a = eval_task("b3:a", "p", "c", :accepted, :human)
  assert refusals_of([a]) == []
  kinds = map(
    (r) -> kind(r),
    refusals_of(
      [
        a,
        a,
        eval_task("b3:b", "p", "c", nil, :human),
        eval_task("b3:c", "p", "c", :pass, :guessed)
      ]
    )
  )
  assert kinds == %i[seikai_duplicate seikai_unlabeled seikai_bad_kind]
end

test "a golden set built by hand keeps its rows and refusals"
  t = eval_task("b3:a", "p", "c", :accepted, :human)
  g = golden([t], [])
  assert g.rows == [t]
  assert clean?(g) == true
  assert corpus([t]) == golden([t], [])
end

test "an empty corpus is ok and scores zero over zero"
  g = corpus([])
  assert clean?(g) == true
  s = scored(g, {})
  assert s == score(0, 0, [])
end

test "a duplicate hash and an unlabelled task each refuse as data"
  t = eval_task("b3:a", "p", "c", :accepted, :human)
  assert size(corpus([t, t]).refusals) == 1
  assert size(corpus([eval_task("b3:b", "p", "c", nil, :human)]).refusals) == 1
  assert size(
    corpus([eval_task("b3:z", "p", "c", :pass, :guessed)]).refusals
  ) == 1
  assert clean?(corpus([eval_task("b3:m", "p", "c", :pass, :mechanical)])) ==
    true
  assert clean?(corpus([t, t])) == false
end

test "scoring counts agreement and names every miss"
  a = eval_task("b3:a", "p", "c", :accepted, :human)
  b = eval_task("b3:b", "p", "c", :rejected, :human)
  g = corpus([a, b])
  s = scored(g, assoc(assoc({}, "b3:a", :accepted), "b3:b", :accepted))
  assert s.agreed == 1
  assert s.total == 2
  assert s.misses == ["b3:b"]
end

test "the identity: a run that answers every gold verdict scores total agreement"
  a = eval_task("b3:a", "p", "c", :accepted, :human)
  b = eval_task("b3:b", "p", "c", :rejected, :human)
  g = corpus([a, b])
  r = reduce((acc, t) -> assoc(acc, t.task_b3, t.gold_verdict), {}, g.rows)
  s = scored(g, r)
  assert s == score(2, 2, [])
end

test "a fall is cross-multiplied, never divided, and an emptied corpus fell"
  assert fell?(score(3, 3, []), score(2, 3, [])) == true
  assert fell?(score(2, 3, []), score(3, 3, [])) == false
  assert fell?(score(3, 3, []), score(0, 0, [])) == true
  assert fell?(score(0, 0, []), score(0, 0, [])) == false
end

test "the ratchet row names both counts"
  assert ratchet_row("sodan", score(9, 10, [])) ==
    unlines(["seikai-agreed: sodan 9", "seikai-total: sodan 10"])
end
