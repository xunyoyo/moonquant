///|
struct ZeroDriftProcess {
  base_1d : @processes.StochasticProcess1DBase
}

///|
impl @observe.Observable for ZeroDriftProcess with fn node(self) {
  self.base_1d.node()
}

///|
impl @processes.StochasticProcess1D for ZeroDriftProcess with fn base_1d(self) {
  self.base_1d
}

///|
impl @processes.StochasticProcess1D for ZeroDriftProcess with fn x0(_self) {
  10.0
}

///|
impl @processes.StochasticProcess1D for ZeroDriftProcess with fn drift(
  _self,
  _time,
  _x,
) {
  0.0
}

///|
impl @processes.StochasticProcess1D for ZeroDriftProcess with fn diffusion(
  _self,
  _time,
  _x,
) {
  1.0
}

///|
impl @processes.StochasticProcess1D for ZeroDriftProcess with fn expectation(
  _self,
  _time,
  x,
  _dt,
) {
  x
}

///|
impl @processes.StochasticProcess1D for ZeroDriftProcess with fn variance(
  _self,
  _time,
  _x,
  dt,
) {
  dt
}

///|
struct DerivedTrinomialTree {
  tree : @lattices.TrinomialTree
}

///|
struct NestedTrinomialTree {
  derived : DerivedTrinomialTree
}

///|
fn regular_trinomial_tree() -> @lattices.TrinomialTree raise @base.QlError {
  let process = ZeroDriftProcess::{
    base_1d: @processes.StochasticProcess1DBase::new(),
  }
  @lattices.TrinomialTree::new(process, @lattice.TimeGrid::new(2.0, 2))
}

///|
test "trinomial branching aliases observe edits and assignments" {
  let tree = regular_trinomial_tree()
  let derived = DerivedTrinomialTree::{ tree, }
  let nested = NestedTrinomialTree::{ derived, }
  let trees = [tree, derived.tree, nested.derived.tree]
  let layers = trees.map(tree => tree.branching(0))
  for i, layer in layers {
    assert_eq(layer.probability_at(0, 0), 1.0 / 6.0)
    assert_eq(trees[i].probability(0, 0, 0), 1.0 / 6.0)
  }

  layers[1].set_node(0, 0, 0.2, 0.6, 0.2)
  for i, layer in layers {
    for branch, probability in [0.2, 0.6, 0.2] {
      assert_eq(layer.probability_at(0, branch), probability)
      assert_eq(trees[i].probability(0, 0, branch), probability)
    }
  }

  let replacement = @lattices.TrinomialBranching::new()
  replacement.add_node(2, 0.3, 0.5, 0.2)
  nested.derived.tree.set_branching(0, replacement)
  let snapshot = layers[0].copy()
  replacement.set_node(0, 8, 0.4, 0.4, 0.2)
  layers[2].add_node(0, 0.1, 0.8, 0.1)
  for i, layer in layers {
    let tree = trees[i]
    assert_eq(layer.j_min(), -1)
    assert_eq(layer.j_max(), 3)
    assert_eq(layer.branching_size(), 5)
    assert_eq(tree.size(1), 5)
    assert_eq(tree.underlying(1, 0), 10.0 - tree.dx(1))
    assert_eq(layer.descendant_at(0, 0), 2)
    assert_eq(tree.descendant(0, 0, 0), 2)
    assert_eq(layer.probability_at(0, 0), 0.3)
    assert_eq(tree.probability(0, 0, 0), 0.3)
    assert_eq(tree.probability(0, 1, 1), 0.8)
  }
  assert_eq(snapshot.j_min(), 1)
  assert_eq(snapshot.branching_size(), 3)
}

///|
test "trinomial protected spacing and branching vectors can be shortened" {
  let tree = regular_trinomial_tree()
  let derived = DerivedTrinomialTree::{ tree, }
  let nested = NestedTrinomialTree::{ derived, }
  let trees = [tree, derived.tree, nested.derived.tree]
  let spacings = trees.map(tree => tree.dx_values())
  for i, spacing in spacings {
    assert_eq(spacing.length(), 3)
    assert_eq(trees[i].branching_count(), 2)
  }

  let layer = tree.branching(0)
  derived.tree.add_branching(layer)
  derived.tree.add_dx(3.0)
  layer.set_node(0, 0, 0.25, 0.5, 0.25)
  derived.tree.set_dx(1, 2.0)
  for i, spacing in spacings {
    assert_eq(spacing.length(), 4)
    assert_eq(spacing[3], 3.0)
    assert_eq(spacing[1], 2.0)
    assert_eq(trees[i].branching_count(), 3)
    assert_eq(trees[i].probability(2, 0, 0), 1.0 / 6.0)
  }

  spacings[2].truncate(2)
  spacings[2][1] = 2.5
  nested.derived.tree.truncate_branchings(1)
  nested.derived.tree.set_time_grid(@lattice.TimeGrid::new(1.0, 1))
  nested.derived.tree.set_x0(20.0)
  for i, spacing in spacings {
    let tree = trees[i]
    assert_eq(spacing.length(), 2)
    assert_eq(tree.branching_count(), 1)
    assert_eq(tree.time_grid().size(), 2)
    assert_eq(tree.x0(), 20.0)
    assert_eq(tree.dx(1), 2.5)
    assert_eq(tree.underlying(1, 0), 17.5)
    assert_eq(tree.probability(0, 0, 0), 0.25)
  }
}
