@moduledoc """
sibling — the enumerate-phase guard: does this item's deterministic output
already exist in another target?

Season 1's sharpest lesson (the retrospective's sibling-exists section): a
delta item that a sibling SDK already renders is NOT generation work — it is
mechanical work with a broken engine. The guard answers which: a target that
knows the item, and whether its renderer can produce the artifact NOW
(:template — skip the model) or is broken (:bridge — the model fills in,
honestly labeled, and converges to what the engine would produce).

    sibling_exists?("kmip_list_cas", [sibling_target(:go, ["kmip_list_cas"], {})]).name #=> :go
"""

use("deeta", [:get_or])
use("retsu", [:size])

@doc """
sibling_target: one deterministic sibling: its name, the item keys it has
already rendered, and the renders it can produce NOW — a map from item key
to its rendered text. An empty render map is a broken engine (season 1's
akeyless-python: the keys exist in go, the python renderer dropped).

    sibling_target(:go, ["a"], {}).name #=> :go
"""
record sibling_target(name, known_keys, renders)

@doc """
sibling_exists?: the first target that has already rendered this item, nil
when none has. A target knows an item when the item is among its keys.

    sibling_exists?("a", [sibling_target(:go, ["a"], {})]).name #=> :go
    sibling_exists?("z", [sibling_target(:go, ["a"], {})]).nil? #=> true
"""
def sibling_exists?(item, targets)
  reduce(
    fn(acc, t)
      if acc.nil? and member?(item, t.known_keys)
        t
      else
        acc
      end
    end,
    nil,
    targets
  )
end

@doc """
render_from: the sibling's rendered artifact for this item, NOW — nil when
the engine is broken (the key is known but nothing renders). This is the
only answer that lets a flow skip the model entirely.

    render_from(sibling_target(:go, ["a"], {"a" => "rendered"}), "a") #=> "rendered"
    render_from(sibling_target(:go, ["a"], {}), "a").nil? #=> true
"""
def render_from(t, item)
  get_or(t.renders, item, nil)
end

@doc """
cascade_position_for: where this item lands on the cascade, decided BEFORE
any spend: `[:template, target]` — the sibling renders it now, skip the
model; `[:bridge, target]` — the mechanical output exists but its engine is
broken here, the model bridges and must converge to it; `[:generated, nil]`
— no sibling has it, this is genuinely generative work.

    retsu::first(cascade_position_for("a", [sibling_target(:go, ["a"], {})])) #=> :bridge
"""
def cascade_position_for(item, targets)
  t = sibling_exists?(item, targets)
  if t.nil?
    [:generated, nil]
  elsif render_from(t, item).nil?
    [:bridge, t.name]
  else
    [:template, t.name]
  end
end

test "a target that renders now answers template and needs no model"
  targets = [sibling_target(:go, ["a"], {"a" => "the rendered artifact"})]
  assert cascade_position_for("a", targets) == %i[template go]
end

test "a known key with a broken engine answers bridge"
  targets = [sibling_target(:go, ["a"], {})]
  assert cascade_position_for("a", targets) == %i[bridge go]
end

test "an unknown item answers generated"
  assert cascade_position_for("z", [sibling_target(:go, ["a"], {})]) ==
    [:generated, nil]
  assert cascade_position_for("z", []) == [:generated, nil]
end

test "the first knowing target wins"
  t1 = sibling_target(:go, ["a"], {})
  t2 = sibling_target(:java, ["a"], {"a" => "r"})
  assert sibling_exists?("a", [t1, t2]) == t1
  assert retsu::first(cascade_position_for("a", [t1, t2])) == :bridge
end

test "a control: an empty target list never finds"
  assert sibling_exists?("a", []).nil?
  assert size([]) == 0
end

test "render_from answers the rendered text now, and nil when the engine renders nothing for the item"
  t = sibling_target(:go, %w[a b], {"a" => "rendered a"})
  assert render_from(t, "a") == "rendered a"
  assert render_from(t, "b").nil?
  assert render_from(t, "z").nil?
end
