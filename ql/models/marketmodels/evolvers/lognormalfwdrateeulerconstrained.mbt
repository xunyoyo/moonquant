// Ported from QuantLib v1.44 ql/models/marketmodels/evolvers/lognormalfwdrateeulerconstrained.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/evolvers/lognormalfwdrateeulerconstrained.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano
// Copyright (C) 2006 Mark Joshi

///|
/// Euler evolution of displaced lognormal forwards with rate constraints.
pub struct LogNormalFwdRateEulerConstrained {
  priv market_model : &@marketmodels.MarketModel
  priv numeraires_ : Array[Int32]
  priv initial_step : Int32
  priv generator : &@marketmodels.BrownianGenerator
  priv mut starts : Array[Int32]
  priv mut ends : Array[Int32]
  priv rate_constraints : Array[Double]
  priv active : Array[Bool]
  priv fixed_drifts : Array[Array[Double]]
  priv variances : Array[Array[Double]]
  priv mut covariances : Array[Array[Double]]
  priv number_of_rates : Int32
  priv factors : Int32
  priv curve_state : @curvestates.LMMCurveState
  priv mut current_step_ : Int32
  priv forwards : Array[Double]
  priv displacements : Array[Double]
  priv log_forwards : Array[Double]
  priv initial_log_forwards : Array[Double]
  priv drifts1 : Array[Double]
  priv initial_drifts : Array[Double]
  priv brownians : Array[Double]
  priv alive : Array[Int32]
  priv calculators : Array[@driftcomputation.LMMDriftCalculator]
}

///|
pub fn LogNormalFwdRateEulerConstrained::new(
  market_model : &@marketmodels.MarketModel,
  factory : &@marketmodels.BrownianGeneratorFactory,
  numeraires : ArrayView[Int32],
  initial_step~ : Int32 = 0,
) -> Self raise {
  let evolution = market_model.evolution()
  @marketmodels.checkCompatibility(evolution, numeraires)
  let number_of_rates = market_model.number_of_rates()
  let factors = market_model.number_of_factors()
  let steps = evolution.number_of_steps()
  let alive = evolution.first_alive_rate()
  let displacements = market_model.displacements().copy()
  let calculators = []
  let fixed_drifts = []
  let variances = []
  for step in 0..<steps {
    let root = market_model.pseudo_root(step)
    calculators.push(
      @driftcomputation.LMMDriftCalculator::new(
        root,
        displacements,
        evolution.rate_taus(),
        numeraires[step],
        alive[step],
      ),
    )
    let fixed = Array::make(number_of_rates, 0.0)
    let variance_row = Array::make(number_of_rates, 0.0)
    for i in 0..<number_of_rates {
      for factor in 0..<factors {
        let loading = root[(i, factor)]
        variance_row[i] += loading * loading
      }
      fixed[i] = -0.5 * variance_row[i]
    }
    fixed_drifts.push(fixed)
    variances.push(variance_row)
  }
  let initial_rates = market_model.initial_rates().copy()
  let self = {
    market_model,
    numeraires_: numeraires.to_owned(),
    initial_step,
    generator: factory.create(factors, steps - initial_step),
    starts: [],
    ends: [],
    rate_constraints: Array::make(numeraires.length(), 0.0),
    active: Array::make(numeraires.length(), false),
    fixed_drifts,
    variances,
    covariances: [],
    number_of_rates,
    factors,
    curve_state: @curvestates.LMMCurveState::new(evolution.rate_times()),
    current_step_: initial_step,
    forwards: initial_rates,
    displacements,
    log_forwards: Array::make(number_of_rates, 0.0),
    initial_log_forwards: Array::make(number_of_rates, 0.0),
    drifts1: Array::make(number_of_rates, 0.0),
    initial_drifts: Array::make(number_of_rates, 0.0),
    brownians: Array::make(factors, 0.0),
    alive,
    calculators,
  }
  self.set_forwards(initial_rates)
  self
}

///|
fn LogNormalFwdRateEulerConstrained::set_forwards(
  self : Self,
  forwards : ArrayView[Double],
) -> Unit raise @base.QlError {
  @base.ql_require(
    forwards.length() == self.number_of_rates,
    "mismatch between forwards and rateTimes",
  )
  for i in 0..<self.number_of_rates {
    self.initial_log_forwards[i] = @math.ln(forwards[i] + self.displacements[i])
  }
  self.calculators[self.initial_step].compute_forwards(
    forwards,
    self.initial_drifts,
  )
}

///|
fn LogNormalFwdRateEulerConstrained::set_constraint_type(
  self : Self,
  starts : ArrayView[Int32],
  ends : ArrayView[Int32],
) -> Unit raise @base.QlError {
  @base.ql_require(
    starts.length() == self.numeraires_.length() &&
    ends.length() == self.numeraires_.length(),
    "Size mismatch in constraint specification.",
  )
  self.starts = starts.to_owned()
  self.ends = ends.to_owned()
  self.covariances = []
  let root = self.market_model.pseudo_root(self.current_step_)
  for i in 0..<self.starts.length() {
    @base.ql_require(
      self.starts[i] + 1 == self.ends[i],
      "constrained euler currently only implemented for forward rates",
    )
    let row = Array::make(self.number_of_rates, 0.0)
    for j in 0..<self.number_of_rates {
      for k in 0..<self.factors {
        row[j] += root[(self.starts[i], k)] * root[(j, k)]
      }
    }
    self.covariances.push(row)
  }
}

///|
fn LogNormalFwdRateEulerConstrained::set_this_constraint(
  self : Self,
  rate_constraints : ArrayView[Double],
  is_constraint_active : ArrayView[Bool],
) -> Unit raise @base.QlError {
  @base.ql_require(
    rate_constraints.length() == self.numeraires_.length(),
    "wrong number of constraints specified",
  )
  @base.ql_require(
    is_constraint_active.length() == self.numeraires_.length(),
    "wrong number of isConstraintActive specified",
  )
  for i in 0..<rate_constraints.length() {
    self.rate_constraints[i] = @math.ln(
      rate_constraints[i] + self.displacements[i],
    )
    self.active[i] = is_constraint_active[i]
  }
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateEulerConstrained with fn advance_step(
  self,
) -> Double raise {
  let step = self.current_step_
  let alive = self.alive[step]
  if step > self.initial_step {
    self.calculators[step].compute_forwards(self.forwards, self.drifts1)
  } else {
    for i in 0..<self.number_of_rates {
      self.drifts1[i] = self.initial_drifts[i]
    }
  }
  let mut weight = self.generator.next_step(self.brownians)
  let root = self.market_model.pseudo_root(step)
  let fixed = self.fixed_drifts[step]
  for i in alive..<self.number_of_rates {
    self.log_forwards[i] += self.drifts1[i] + fixed[i]
    for k in 0..<self.factors {
      self.log_forwards[i] += root[(i, k)] * self.brownians[k]
    }
  }
  if self.active[step] {
    let index = self.starts[step]
    let multiplier = (self.rate_constraints[step] - self.log_forwards[index]) /
      self.variances[step][index]
    for i in alive..<self.number_of_rates {
      self.log_forwards[i] += multiplier * self.covariances[step][i]
    }
    for k in 0..<self.factors {
      let shift = multiplier * root[(index, k)]
      weight *= @math.exp(-self.brownians[k] * shift - 0.5 * shift * shift)
    }
  }
  for i in alive..<self.number_of_rates {
    self.forwards[i] = @math.exp(self.log_forwards[i]) - self.displacements[i]
  }
  self.curve_state.set_on_forward_rates(self.forwards)
  self.current_step_ += 1
  weight
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateEulerConstrained with fn numeraires(
  self,
) {
  self.numeraires_.copy()
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateEulerConstrained with fn start_new_path(
  self,
) -> Double raise {
  self.current_step_ = self.initial_step
  for i in 0..<self.number_of_rates {
    self.log_forwards[i] = self.initial_log_forwards[i]
  }
  self.generator.next_path()
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateEulerConstrained with fn current_step(
  self,
) {
  self.current_step_
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateEulerConstrained with fn current_state(
  self,
) {
  self.curve_state
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateEulerConstrained with fn set_initial_state(
  self,
  state,
) {
  self.set_forwards(state.forward_rates())
}

///|
pub impl @marketmodels.ConstrainedEvolver for LogNormalFwdRateEulerConstrained with fn setConstraintType(
  self,
  starts : ArrayView[Int32],
  ends : ArrayView[Int32],
) -> Unit raise @base.QlError {
  LogNormalFwdRateEulerConstrained::set_constraint_type(self, starts, ends)
}

///|
pub impl @marketmodels.ConstrainedEvolver for LogNormalFwdRateEulerConstrained with fn setThisConstraint(
  self,
  constraints : ArrayView[Double],
  active : ArrayView[Bool],
) -> Unit raise @base.QlError {
  LogNormalFwdRateEulerConstrained::set_this_constraint(
    self, constraints, active,
  )
}

///|
pub extend LogNormalFwdRateEulerConstrained with @marketmodels.MarketModelEvolver::{
  numeraires,
  start_new_path,
  advance_step,
  current_step,
  current_state,
  set_initial_state,
}

///|
pub extend LogNormalFwdRateEulerConstrained with @marketmodels.ConstrainedEvolver::{
  setConstraintType,
  setThisConstraint,
}
