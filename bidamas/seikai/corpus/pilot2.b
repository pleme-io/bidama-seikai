@moduledoc """
seikai::corpus::pilot2 — the round-2 golden set, 2026-12-07.

Ten tasks from the hard-junction pilot (two shape-A tasks, A3 and A4, are
EXCLUDED: their transport was refused by the machine's egress flake before
any gate ran, so no mechanical gold exists for them — an ungraded task does
not enter the answer key). Every gold here is :mechanical — the gate's own
verdict on blue check + blue test over the task's scratch copy — which makes
this corpus the grader of gates and cheap judges, not of human judgment.
The prompts live in /tmp/ergo-pilot2/<task>-prompt.txt at run time and are
summarized in docs/ROUNDS-2026-12-07.md; the hash names the task for reruns.

    clean?(pilot2) #=> true
"""

use("kyohi", [:clean?])
use("retsu", [:size])
use("seikai", %i[corpus eval_task])

@doc """
pilot2: The tasks of the second pilot, with what each must show.
"""
def pilot2()
  corpus(
    [
      eval_task(
        "p2:A1/bugfix-sum_to",
        "fix sum_to given its failing test output",
        "blue check + the retsu suite green on the copy",
        :pass,
        :mechanical
      ),
      eval_task(
        "p2:A2/bugfix-grid",
        "fix grid given its failing test output",
        "blue check + the retsu suite green on the copy",
        :pass,
        :mechanical
      ),
      eval_task(
        "p2:B1/newfn-midpoint",
        "midpoint(a, b): floor of the mean",
        "the hidden test b1_midpoint.b, unseen by the author",
        :pass,
        :mechanical
      ),
      eval_task(
        "p2:B2/newfn-wrap",
        "wrap(n, lo, hi): euclidean fold into the half-open band",
        "the hidden test b2_wrap.b, unseen by the author",
        :pass,
        :mechanical
      ),
      eval_task(
        "p2:B3/newfn-rotate",
        "rotate(xs, n): rotate right by n reduced mod size",
        "the hidden test b3_rotate.b, unseen by the author",
        :fail,
        :mechanical
      ),
      eval_task(
        "p2:B4/newfn-reverse_words",
        "reverse_words(s): word order reversed, single spaces",
        "the hidden test b4_reverse_words.b, unseen by the author",
        :fail,
        :mechanical
      ),
      eval_task(
        "p2:C1/rename-flatten1",
        "rename flatten1 to flatten_once everywhere",
        "blue check + the retsu suite green on the copy",
        :pass,
        :mechanical
      ),
      eval_task(
        "p2:C2/rename-count_down",
        "rename count_down to step_down everywhere",
        "blue check + the retsu suite green on the copy",
        :pass,
        :mechanical
      ),
      eval_task(
        "p2:C3/rename-digit_count",
        "rename digit_count to digits_of everywhere",
        "blue check + the kazu suite green on the copy",
        :pass,
        :mechanical
      ),
      eval_task(
        "p2:C4/rename-cube",
        "rename cube to third_power everywhere",
        "blue check + the kazu suite green on the copy",
        :pass,
        :mechanical
      )
    ]
  )
end

test "the pilot-2 corpus is ok and carries only mechanical gold"
  assert clean?(pilot2)
  assert size(pilot2.rows) == 10
  assert every?((t) -> t.gold_kind == :mechanical, pilot2.rows)
end
