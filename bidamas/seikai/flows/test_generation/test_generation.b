@moduledoc """
test_generation — flow v1's runner: ergo drafts a mutant-killing test.

Pure: the transport is injected — a function taking the prompt and answering
a map with `text`, `cost_micros` and `latency_ms` on success, or nil on
refusal. The live transport is `sodan::bedrock::converse` composed with its
credentials (see bidama-sodan); tests inject stubs and spend nothing. The
gates that dispose of the candidate live outside this word: suite green,
mutant killed, heni ratio risen (receipt: bidama-fairu
docs/FACTORY-RUN-1.md).

    generate_test(stub_ok, "pkg", mutant("d", "s", "f")).row.verdict #=> :generated
"""

use("deeta", [:get_or])
use("kansuu", [:constantly])
use("retsu", [:size])

@doc """
mutant: the fault a test must kill: the doc and source of the function under
test, and the text that names the fault.

    mutant("d", "s", "f").fault_text #=> "f"
"""
record mutant(doc_text, source_text, fault_text)

@doc """
attempt: one priced flow attempt: the junction, the model and tier that
answered, the verdict, the cost in micro-dollars and the latency.

    attempt("test-generation", "none", :none, :refused, 0, 0).verdict #=> :refused
"""
record attempt(junction, model, tier, verdict, cost_micros, latency_ms)

@doc """
outcome: one flow turn's result: the candidate test, nil when refused, beside
its attempt row.

    outcome(nil, attempt("j", "m", :none, :refused, 0, 0)).candidate #=> nil
"""
record outcome(candidate, row)

@doc """
prompt_for: the consultation prompt for one mutant: the syntax rules, the
function under test, and the fault to kill. Output is the test block alone.

    size(prompt_for(mutant("d", "def x", "fault"))) > 100 #=> true
"""
def prompt_for(m)
  unlines(
    [
      "You write tests for a blue-language package (Ruby/Elixir-like syntax; `test \"...\"` blocks with plain `assert lhs == rhs` lines; no `then`; one statement per line; string interpolation is #\u{7b}x}).",
      "",
      "Here is the function under test:",
      "",
      m.doc_text,
      m.source_text,
      "",
      "A fault was injected: #{m.fault_text} Every other case is unchanged.",
      "",
      "Write ONE blue test block that kills this fault: a `test \"...\"` block (title at most 78 characters, describing the behavior not the fault) whose asserts FAIL on the faulty version and PASS on the correct one. Output ONLY the test block, nothing else."
    ]
  )
end

@doc """
generate_test: one flow turn — consult the transport for a killing test,
and return the candidate beside its priced attempt row. A refused
transport answers a nil candidate and a `:refused` row; the caller's gates
decide the rest.

    generate_test(constantly(nil), "pkg", mutant("d", "s", "f")).candidate #=> nil
"""
def generate_test(transport, _package_dir, m)
  r = transport(prompt_for(m))
  if r.nil?
    outcome(nil, attempt("test-generation", "none", :none, :refused, 0, 0))
  else
    outcome(
      r[:text],
      attempt(
        "test-generation",
        get_or(r, :model, "unknown"),
        get_or(r, :tier, :none),
        :generated,
        get_or(r, :cost_micros, 0),
        get_or(r, :latency_ms, 0)
      )
    )
  end
end

@doc """
stub_ok: a test transport that answers a fixed candidate with priced usage
— no network, no spend.

    generate_test(stub_ok, "pkg", mutant("d", "s", "f")).row.verdict #=> :generated
"""
def stub_ok(_prompt)
  {
    text: join_lines(["test \"the behavior\"", "  assert true", "end"]),
    model: "stub",
    tier: :ergo,
    cost_micros: 10,
    latency_ms: 1
  }
end

test "a stubbed success returns a candidate and a priced row"
  r = generate_test(stub_ok, "pkg", mutant("doc", "def x", "the fault"))
  assert r.candidate ==
    join_lines(["test \"the behavior\"", "  assert true", "end"])
  assert r.row.verdict == :generated
  assert r.row.cost_micros == 10
  assert r.row.junction == "test-generation"
end

test "a refused transport answers a nil candidate and a refused row"
  r = generate_test(constantly(nil), "pkg", mutant("doc", "def x", "the fault"))
  assert r.candidate.nil?
  assert r.row.verdict == :refused
  assert r.row.cost_micros == 0
end

test "a usage map without model or tier prices as unknown and none"
  r = generate_test(constantly({text: "t"}), "pkg", mutant("d", "s", "f"))
  assert r ==
    outcome("t", attempt("test-generation", "unknown", :none, :generated, 0, 0))
  assert r.row.model == "unknown"
  assert r.row.latency_ms == 0
end

test "an attempt row carries every priced field"
  a = attempt("test-generation", "stub", :ergo, :generated, 10, 1)
  assert a.model == "stub"
  assert a.tier == :ergo
  assert a.latency_ms == 1
  assert outcome("c", a).row == a
end

test "the prompt carries the fault and the syntax rules"
  p = prompt_for(mutant("THE-DOC", "THE-SOURCE", "THE-FAULT"))
  assert contains?(p, "THE-DOC")
  assert contains?(p, "THE-SOURCE")
  assert contains?(p, "THE-FAULT")
  assert contains?(p, "test")
end

test "a control: without the stub, generate_test cannot answer"
  r = generate_test((_p) -> nil, "pkg", mutant("d", "s", "f"))
  assert r.candidate.nil?
end
