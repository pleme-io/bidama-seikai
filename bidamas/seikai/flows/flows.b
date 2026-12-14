@moduledoc """
flows — a factory flow as typed data: the contract a use case runs under.

A flow is not a script; it is a versioned contract (see the doctrine in
blackmatter-pleme docs, `software-factories-usecases.md` § Flows): what
triggers it, what it takes, which organs it traverses, which gates dispose,
what it lands. Two ledger rows belong to one flow iff they share this
contract; a gate change bumps the version, never silently.

    test_generation_v1.id #=> :test_generation
"""

use("retsu", [:size])

@doc """
flow: a factory flow's contract: its id and version, what triggers it, the
input it takes, the organs it traverses, the gates that dispose and what it
lands.

    flow(:x, 1, :manual, [], [], [], []).version #=> 1
"""
record flow(id, version, trigger, input_shape, organs, gate_set, output_shape)

@doc """
test_generation_v1: the factory's first standing flow, declared exactly as
run on 2026-12-08 (receipt: bidama-fairu docs/FACTORY-RUN-1.md): ergo
drafts a test that kills a named surviving mutant; three mechanical gates
dispose; accepted tests land in the package; every attempt prices into a
row. The runner is `seikai::flows::test_generation::generate_test`.

    test_generation_v1.version #=> 1
"""
def test_generation_v1()
  flow(
    :test_generation,
    1,
    :manual_or_scheduled,
    [
      [:package_dir, "a bidama package with a surviving heni mutant"],
      [:mutant, "the fault no current test kills"]
    ],
    %i[sodan heni tesuto],
    %i[suite_green_no_regression mutant_killed heni_ratio_rises],
    %i[accepted_test_block attempt_rows]
  )
end

@doc """
organs_of: the organs a declared flow traverses, in order.

    size(organs_of(test_generation_v1)) #=> 3
"""
def organs_of(f)
  f.organs
end

test "the first standing flow declares its full contract"
  f = test_generation_v1
  assert f.id == :test_generation
  assert f.version == 1
  assert size(f.gate_set) == 3
  assert member?(:mutant_killed, f.gate_set)
end

test "the organs of a flow are its declared organs in order"
  assert organs_of(test_generation_v1) == %i[sodan heni tesuto]
  assert organs_of(flow(:x, 1, :manual, [], [], [], [])) == []
end

test "a flow record carries its output shape"
  f = flow(:x, 1, :manual, [], [], [], %i[a b])
  assert f.output_shape == %i[a b]
end

@doc """
table_load: a JSON-lines table back from its file - an absent file answers
an empty table (blind reads as nothing cached, never an error to survive).
The one shape behind the memo and rejection tables (the duplicate-shape
ratchet moved this group to one word).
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
