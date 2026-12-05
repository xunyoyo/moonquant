// Ported from QuantLib v1.44 `ql/math/solver1d.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// Function object evaluated by a one-dimensional solver. Implementations can
/// expose an analytic derivative to algorithms such as Newton's method.
pub(open) trait SolverFunction {
  fn value(Self, Double) -> Double raise
  fn derivative(Self, Double) -> Double? raise
}

///|
/// A solver function that provides the second derivative required by Halley's method.
pub(open) trait HalleyFunction: SolverFunction {
  fn second_derivative(Self, Double) -> Double raise
}

///|
/// State exposed to a concrete solver implementation, corresponding to the
/// protected data members of QuantLib's CRTP base class.
pub(all) struct Solver1DState {
  mut root : Double
  mut x_min : Double
  mut x_max : Double
  mut fx_min : Double
  mut fx_max : Double
  mut max_evaluations : Int32
  mut evaluation_number : Int32
  mut lower_bound : Double
  mut upper_bound : Double
  mut lower_bound_enforced : Bool
  mut upper_bound_enforced : Bool
}

///|
/// One-dimensional solver base. A concrete algorithm supplies `solve_impl`,
/// which receives the function and the bracket prepared by this base.
pub struct Solver1D {
  state : Solver1DState
  solve_impl : (&SolverFunction, Double, Solver1DState) -> Double raise
}

///|
/// Creates a base solver with a concrete algorithm callback.
pub fn Solver1D::new(
  solve_impl : (&SolverFunction, Double, Solver1DState) -> Double raise,
) -> Solver1D {
  {
    state: {
      root: 0.0,
      x_min: 0.0,
      x_max: 0.0,
      fx_min: 0.0,
      fx_max: 0.0,
      max_evaluations: 100,
      evaluation_number: 0,
      lower_bound: 0.0,
      upper_bound: 0.0,
      lower_bound_enforced: false,
      upper_bound_enforced: false,
    },
    solve_impl,
  }
}

///|
/// Sets the maximum number of evaluations used while searching for a bracket.
pub fn Solver1D::set_max_evaluations(
  self : Solver1D,
  evaluations : Int32,
) -> Unit {
  self.state.max_evaluations = evaluations
}

///|
/// Enforces the lower edge of the function domain.
pub fn Solver1D::set_lower_bound(self : Solver1D, lower_bound : Double) -> Unit {
  self.state.lower_bound = lower_bound
  self.state.lower_bound_enforced = true
}

///|
/// Enforces the upper edge of the function domain.
pub fn Solver1D::set_upper_bound(self : Solver1D, upper_bound : Double) -> Unit {
  self.state.upper_bound = upper_bound
  self.state.upper_bound_enforced = true
}

///|
fn Solver1D::enforce_bounds(self : Solver1D, x : Double) -> Double {
  if self.state.lower_bound_enforced && x < self.state.lower_bound {
    self.state.lower_bound
  } else if self.state.upper_bound_enforced && x > self.state.upper_bound {
    self.state.upper_bound
  } else {
    x
  }
}

///|
/// Scans outwards from an initial guess until it finds a bracket, then calls
/// the concrete algorithm. The step argument is kept separate from the
/// already-bracketed overload in C++.
pub fn Solver1D::solve_with_step(
  self : Solver1D,
  f : &SolverFunction,
  accuracy : Double,
  guess : Double,
  step : Double,
) -> Double raise {
  @base.ql_require(
    accuracy > 0.0,
    "accuracy (" + accuracy.to_string() + ") must be positive",
  )
  let accuracy = if accuracy < @base.QL_EPSILON {
    @base.QL_EPSILON
  } else {
    accuracy
  }
  let growth_factor = 1.6
  let mut flipflop = -1
  self.state.root = guess
  self.state.fx_max = f.value(self.state.root)
  if @math.close(self.state.fx_max, 0.0) {
    return self.state.root
  } else if self.state.fx_max > 0.0 {
    self.state.x_min = self.enforce_bounds(self.state.root - step)
    self.state.fx_min = f.value(self.state.x_min)
    self.state.x_max = self.state.root
  } else {
    self.state.x_min = self.state.root
    self.state.fx_min = self.state.fx_max
    self.state.x_max = self.enforce_bounds(self.state.root + step)
    self.state.fx_max = f.value(self.state.x_max)
  }
  self.state.evaluation_number = 2
  while self.state.evaluation_number <= self.state.max_evaluations {
    if self.state.fx_min * self.state.fx_max <= 0.0 {
      if @math.close(self.state.fx_min, 0.0) {
        return self.state.x_min
      }
      if @math.close(self.state.fx_max, 0.0) {
        return self.state.x_max
      }
      self.state.root = (self.state.x_max + self.state.x_min) / 2.0
      return (self.solve_impl)(f, accuracy, self.state)
    }
    if self.state.fx_min.abs() < self.state.fx_max.abs() {
      self.state.x_min = self.enforce_bounds(
        self.state.x_min + growth_factor * (self.state.x_min - self.state.x_max),
      )
      self.state.fx_min = f.value(self.state.x_min)
    } else if self.state.fx_min.abs() > self.state.fx_max.abs() {
      self.state.x_max = self.enforce_bounds(
        self.state.x_max + growth_factor * (self.state.x_max - self.state.x_min),
      )
      self.state.fx_max = f.value(self.state.x_max)
    } else if flipflop == -1 {
      self.state.x_min = self.enforce_bounds(
        self.state.x_min + growth_factor * (self.state.x_min - self.state.x_max),
      )
      self.state.fx_min = f.value(self.state.x_min)
      self.state.evaluation_number += 1
      flipflop = 1
    } else if flipflop == 1 {
      self.state.x_max = self.enforce_bounds(
        self.state.x_max + growth_factor * (self.state.x_max - self.state.x_min),
      )
      self.state.fx_max = f.value(self.state.x_max)
      flipflop = -1
    }
    self.state.evaluation_number += 1
  }
  @base.ql_fail(
    "unable to bracket root in " +
    self.state.max_evaluations.to_string() +
    " function evaluations (last bracket attempt: f[" +
    self.state.x_min.to_string() +
    "," +
    self.state.x_max.to_string() +
    "] -> [" +
    self.state.fx_min.to_string() +
    "," +
    self.state.fx_max.to_string() +
    "]) ",
  )
}

///|
/// Solves with an explicit bracket and initial guess.
pub fn Solver1D::solve_with_bracket(
  self : Solver1D,
  f : &SolverFunction,
  accuracy : Double,
  guess : Double,
  x_min : Double,
  x_max : Double,
) -> Double raise {
  @base.ql_require(
    accuracy > 0.0,
    "accuracy (" + accuracy.to_string() + ") must be positive",
  )
  let accuracy = if accuracy < @base.QL_EPSILON {
    @base.QL_EPSILON
  } else {
    accuracy
  }
  self.state.x_min = x_min
  self.state.x_max = x_max
  @base.ql_require(
    self.state.x_min < self.state.x_max,
    "invalid range: xMin_ (" +
    self.state.x_min.to_string() +
    ") >= xMax_ (" +
    self.state.x_max.to_string() +
    ")",
  )
  @base.ql_require(
    !self.state.lower_bound_enforced ||
    self.state.x_min >= self.state.lower_bound,
    "xMin_ (" +
    self.state.x_min.to_string() +
    ") < enforced low bound (" +
    self.state.lower_bound.to_string() +
    ")",
  )
  @base.ql_require(
    !self.state.upper_bound_enforced ||
    self.state.x_max <= self.state.upper_bound,
    "xMax_ (" +
    self.state.x_max.to_string() +
    ") > enforced hi bound (" +
    self.state.upper_bound.to_string() +
    ")",
  )
  self.state.fx_min = f.value(self.state.x_min)
  if @math.close(self.state.fx_min, 0.0) {
    return self.state.x_min
  }
  self.state.fx_max = f.value(self.state.x_max)
  if @math.close(self.state.fx_max, 0.0) {
    return self.state.x_max
  }
  self.state.evaluation_number = 2
  @base.ql_require(
    self.state.fx_min * self.state.fx_max < 0.0,
    "root not bracketed: f[" +
    self.state.x_min.to_string() +
    "," +
    self.state.x_max.to_string() +
    "] -> [" +
    self.state.fx_min.to_string() +
    "," +
    self.state.fx_max.to_string() +
    "]",
  )
  @base.ql_require(
    guess > self.state.x_min,
    "guess (" +
    guess.to_string() +
    ") < xMin_ (" +
    self.state.x_min.to_string() +
    ")",
  )
  @base.ql_require(
    guess < self.state.x_max,
    "guess (" +
    guess.to_string() +
    ") > xMax_ (" +
    self.state.x_max.to_string() +
    ")",
  )
  self.state.root = guess
  (self.solve_impl)(f, accuracy, self.state)
}
