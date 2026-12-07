// Ported from QuantLib v1.44 ql/methods/lattices/trinomialtree.hpp.
// Ported from QuantLib v1.44 ql/methods/lattices/trinomialtree.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2005 StatPro Italia srl

///|
/// Branching records correspond to protected state in the C++ TrinomialTree.
pub struct TrinomialBranching {
  priv mut k_ : Array[Int32]
  priv mut probs_ : Array[Array[Double]]
  priv mut k_min_ : Int32
  priv mut j_min_ : Int32
  priv mut k_max_ : Int32
  priv mut j_max_ : Int32
}

///|
pub fn TrinomialBranching::new() -> TrinomialBranching {
  {
    k_: [],
    probs_: [[], [], []],
    k_min_: 2147483647,
    j_min_: 2147483647,
    k_max_: -2147483648,
    j_max_: -2147483648,
  }
}

///|
/// Makes an independent copy, matching C++ value storage in `branchings_`.
pub fn TrinomialBranching::copy(
  self : TrinomialBranching,
) -> TrinomialBranching {
  {
    k_: self.k_.copy(),
    probs_: [
      self.probs_[0].copy(),
      self.probs_[1].copy(),
      self.probs_[2].copy(),
    ],
    k_min_: self.k_min_,
    j_min_: self.j_min_,
    k_max_: self.k_max_,
    j_max_: self.j_max_,
  }
}

///|
fn TrinomialBranching::add(
  self : TrinomialBranching,
  k : Int32,
  p1 : Double,
  p2 : Double,
  p3 : Double,
) -> Unit {
  self.k_.push(k)
  self.probs_[0].push(p1)
  self.probs_[1].push(p2)
  self.probs_[2].push(p3)
  if k < self.k_min_ {
    self.k_min_ = k
  }
  self.j_min_ = self.k_min_ - 1
  if k > self.k_max_ {
    self.k_max_ = k
  }
  self.j_max_ = self.k_max_ + 1
}

///|
pub fn TrinomialBranching::add_node(
  self : TrinomialBranching,
  k : Int32,
  p1 : Double,
  p2 : Double,
  p3 : Double,
) -> Unit {
  self.add(k, p1, p2, p3)
}

///|
pub fn TrinomialBranching::set_node(
  self : TrinomialBranching,
  index : Int32,
  k : Int32,
  p1 : Double,
  p2 : Double,
  p3 : Double,
) -> Unit {
  self.k_[index] = k
  self.probs_[0][index] = p1
  self.probs_[1][index] = p2
  self.probs_[2][index] = p3
  self.recalculate_bounds()
}

///|
fn TrinomialBranching::recalculate_bounds(self : TrinomialBranching) -> Unit {
  let mut k_min = 2147483647
  let mut k_max = -2147483648
  for k in self.k_ {
    if k < k_min {
      k_min = k
    }
    if k > k_max {
      k_max = k
    }
  }
  self.k_min_ = k_min
  self.k_max_ = k_max
  self.j_min_ = k_min - 1
  self.j_max_ = k_max + 1
}

///|
pub fn TrinomialBranching::j_min(self : TrinomialBranching) -> Int32 {
  self.j_min_
}

///|
pub fn TrinomialBranching::j_max(self : TrinomialBranching) -> Int32 {
  self.j_max_
}

///|
pub fn TrinomialBranching::branching_size(self : TrinomialBranching) -> Int32 {
  self.j_max_ - self.j_min_ + 1
}

///|
pub fn TrinomialBranching::descendant_at(
  self : TrinomialBranching,
  index : Int32,
  branch : Int32,
) -> Int32 {
  self.descendant(index, branch)
}

///|
pub fn TrinomialBranching::probability_at(
  self : TrinomialBranching,
  index : Int32,
  branch : Int32,
) -> Double {
  self.probability(index, branch)
}

///|
fn TrinomialBranching::descendant(
  self : TrinomialBranching,
  index : Int32,
  branch : Int32,
) -> Int32 {
  self.k_[index] - self.j_min_ - 1 + branch
}

///|
fn TrinomialBranching::probability(
  self : TrinomialBranching,
  index : Int32,
  branch : Int32,
) -> Double {
  self.probs_[branch][index]
}

///|
pub struct TrinomialTree {
  priv tree : TreeBase
  priv branchings_ : Array[TrinomialBranching]
  priv mut x0_ : Double
  priv dx_ : Array[Double]
  priv mut time_grid_ : @lattice.TimeGrid
}

///|
pub fn TrinomialTree::new(
  process : &@processes.StochasticProcess1D,
  time_grid : @lattice.TimeGrid,
  is_positive~ : Bool = false,
) -> TrinomialTree raise @base.QlError {
  let x0 = process.x0()
  let n_time_steps = time_grid.size() - 1
  @base.ql_require(n_time_steps > 0, "null time steps for trinomial tree")
  let mut dt_max = 0.0
  let variances = Array::make(n_time_steps, 0.0)
  let mut dx_floor_variance = 0.0
  for i in 0..<n_time_steps {
    let dt = time_grid.dt(i)
    if dt > dt_max {
      dt_max = dt
    }
    let variance = process.variance(time_grid[i], 0.0, dt)
    variances[i] = variance
    if variance > dx_floor_variance {
      dx_floor_variance = variance
    }
  }
  let dx_floor = (3.0 * dx_floor_variance).sqrt()
  let mut j_min = 0
  let mut j_max = 0
  let dx = [0.0]
  let branchings = []
  for i in 0..<n_time_steps {
    let t = time_grid[i]
    let dt = time_grid.dt(i)
    let variance = variances[i]
    let volatility = variance.sqrt()
    let dx_natural = volatility * 3.0.sqrt()
    let dx_next = if dt < 0.01 * dt_max {
      if dx_natural > dx_floor {
        dx_natural
      } else {
        dx_floor
      }
    } else {
      dx_natural
    }
    dx.push(dx_next)
    let dx_is_floored = dx_next > dx_natural
    let dx2 = dx_next * dx_next
    let branching = TrinomialBranching::new()
    for j in j_min..<=j_max {
      let x = x0 + j.to_double() * dx[i]
      let expectation = process.expectation(t, x, dt)
      let mut temp = ((expectation - x0) / dx[i + 1] + 0.5).floor().to_int()
      let mut temp_bumped = false
      if is_positive {
        while x0 + (temp - 1).to_double() * dx[i + 1] <= 0.0 {
          temp += 1
          temp_bumped = true
        }
      }
      let e = expectation - (x0 + temp.to_double() * dx[i + 1])
      let e2 = e * e
      let (p1, p2, p3) = if dx_is_floored {
        (
          (variance + e2 - e * dx_next) / (2.0 * dx2),
          1.0 - (variance + e2) / dx2,
          (variance + e2 + e * dx_next) / (2.0 * dx2),
        )
      } else {
        let e3 = e * 3.0.sqrt()
        (
          (1.0 + e2 / variance - e3 / volatility) / 6.0,
          (2.0 - e2 / variance) / 3.0,
          (1.0 + e2 / variance + e3 / volatility) / 6.0,
        )
      }
      if !dx_is_floored && !temp_bumped {
        @base.ql_ensure(
          p1 >= 0.0 && p2 >= 0.0 && p3 >= 0.0,
          "negative probability in trinomial tree (unfloored regime) at step \{i}, node \{j}: p1=\{p1}, p2=\{p2}, p3=\{p3} (v=\{volatility}, dx=\{dx_next}, e=\{e})",
        )
      }
      branching.add(temp, p1, p2, p3)
    }
    branchings.push(branching)
    j_min = branching.j_min_
    j_max = branching.j_max_
  }
  {
    tree: TreeBase::new(time_grid.size()),
    branchings_: branchings,
    x0_: x0,
    dx_: dx,
    time_grid_: time_grid,
  }
}

///|
pub fn TrinomialTree::dx(self : TrinomialTree, index : Int32) -> Double {
  self.dx_[index]
}

///|
/// Appends one element to the protected spacing vector.
pub fn TrinomialTree::add_dx(self : TrinomialTree, value : Double) -> Unit {
  self.dx_.push(value)
}

///|
/// Returns the protected initial underlying value.
pub fn TrinomialTree::x0(self : TrinomialTree) -> Double {
  self.x0_
}

///|
/// Updates the protected initial underlying value.
pub fn TrinomialTree::set_x0(self : TrinomialTree, value : Double) -> Unit {
  self.x0_ = value
}

///|
/// Returns the live protected spacing vector, including for resizing.
pub fn TrinomialTree::dx_values(self : TrinomialTree) -> Array[Double] {
  self.dx_
}

///|
/// Updates one element of the protected spacing vector.
pub fn TrinomialTree::set_dx(
  self : TrinomialTree,
  index : Int32,
  value : Double,
) -> Unit {
  self.dx_[index] = value
}

///|
/// Returns the live protected branching record at this level.
pub fn TrinomialTree::branching(
  self : TrinomialTree,
  index : Int32,
) -> TrinomialBranching {
  self.branchings_[index]
}

///|
/// Appends a protected branching record.
pub fn TrinomialTree::add_branching(
  self : TrinomialTree,
  value : TrinomialBranching,
) -> Unit {
  self.branchings_.push(value.copy())
}

///|
/// Assigns a copy into the protected branching record at this level.
/// Existing references to this record observe the assignment.
pub fn TrinomialTree::set_branching(
  self : TrinomialTree,
  index : Int32,
  value : TrinomialBranching,
) -> Unit {
  let branching = self.branchings_[index]
  let replacement = value.copy()
  branching.k_ = replacement.k_
  branching.probs_ = replacement.probs_
  branching.k_min_ = replacement.k_min_
  branching.j_min_ = replacement.j_min_
  branching.k_max_ = replacement.k_max_
  branching.j_max_ = replacement.j_max_
}

///|
/// Returns the current length of the protected branching vector.
pub fn TrinomialTree::branching_count(self : TrinomialTree) -> Int32 {
  self.branchings_.length()
}

///|
/// Shortens the protected branching vector to at most the given length.
pub fn TrinomialTree::truncate_branchings(
  self : TrinomialTree,
  length : Int32,
) -> Unit {
  self.branchings_.truncate(length)
}

///|
pub fn TrinomialTree::time_grid(self : TrinomialTree) -> @lattice.TimeGrid {
  self.time_grid_
}

///|
/// Updates the protected time grid.
pub fn TrinomialTree::set_time_grid(
  self : TrinomialTree,
  value : @lattice.TimeGrid,
) -> Unit {
  self.time_grid_ = value
}

///|
pub fn TrinomialTree::size(self : TrinomialTree, level : Int32) -> Int32 {
  if level == 0 {
    1
  } else {
    self.branchings_[level - 1].j_max_ - self.branchings_[level - 1].j_min_ + 1
  }
}

///|
pub fn TrinomialTree::underlying(
  self : TrinomialTree,
  level : Int32,
  index : Int32,
) -> Double {
  if level == 0 {
    self.x0_
  } else {
    self.x0_ +
    (self.branchings_[level - 1].j_min_ + index).to_double() * self.dx(level)
  }
}

///|
pub fn TrinomialTree::descendant(
  self : TrinomialTree,
  level : Int32,
  index : Int32,
  branch : Int32,
) -> Int32 {
  self.branchings_[level].descendant(index, branch)
}

///|
pub fn TrinomialTree::probability(
  self : TrinomialTree,
  level : Int32,
  index : Int32,
  branch : Int32,
) -> Double {
  self.branchings_[level].probability(index, branch)
}

///|
pub impl Tree for TrinomialTree with fn base(self) {
  self.tree
}
