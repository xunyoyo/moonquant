// Ported from QuantLib v1.44 ql/models/marketmodels/evolvers/lognormalfwdrateeuler.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/evolvers/lognormalfwdrateeuler.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano
// Copyright (C) 2006 Mark Joshi

///|
priv struct LogNormalEvolver {
  market_model : &@marketmodels.MarketModel
  numeraires : Array[Int32]
  initial_step : Int32
  generator : &@marketmodels.BrownianGenerator
  fixed_drifts : Array[Array[Double]]
  alive : Array[Int32]
  displacements : Array[Double]
  brownians : Array[Double]
  rates : Array[Double]
  log_rates : Array[Double]
  mut initial_log_rates : Array[Double]
  initial_drifts : Array[Double]
  drifts : Array[Double]
  mut current_step : Int32
}

///|
fn LogNormalEvolver::new(
  market_model : &@marketmodels.MarketModel,
  factory : &@marketmodels.BrownianGeneratorFactory,
  numeraires : ArrayView[Int32],
  initial_step : Int32,
  evolution : @marketmodels.EvolutionDescription,
  terminal_requirement? : String,
) -> Self raise {
  let rates = market_model.initial_rates().copy()
  let displacements = market_model.displacements().copy()
  let number_of_rates = market_model.number_of_rates()
  let factors = market_model.number_of_factors()
  let alive = evolution.first_alive_rate()
  @marketmodels.checkCompatibility(evolution, numeraires)
  if terminal_requirement is Some(message) {
    @base.ql_require(
      @marketmodels.isInTerminalMeasure(evolution, numeraires),
      message,
    )
  }
  let steps = evolution.number_of_steps()
  @base.ql_require(
    initial_step >= 0 && initial_step < steps,
    "initial step out of range",
  )
  let generator = factory.create(factors, steps - initial_step)
  {
    market_model,
    numeraires: numeraires.to_owned(),
    initial_step,
    generator,
    fixed_drifts: [],
    alive,
    displacements,
    brownians: Array::make(factors, 0.0),
    rates,
    log_rates: Array::make(number_of_rates, 0.0),
    initial_log_rates: Array::make(number_of_rates, 0.0),
    initial_drifts: Array::make(number_of_rates, 0.0),
    drifts: Array::make(number_of_rates, 0.0),
    current_step: initial_step,
  }
}

///|
fn LogNormalEvolver::add_fixed_drifts(
  self : Self,
  pseudo_root : @linear_algebra.Matrix,
  from_covariance? : Int32,
) -> Unit raise @base.QlError {
  let fixed = Array::make(self.log_rates.length(), 0.0)
  match from_covariance {
    Some(step) => {
      let covariance = self.market_model.covariance(step)
      for i in 0..<fixed.length() {
        fixed[i] = -0.5 * covariance[(i, i)]
      }
    }
    None =>
      for i in 0..<fixed.length() {
        let mut variance = 0.0
        for factor in 0..<pseudo_root.columns() {
          let loading = pseudo_root[(i, factor)]
          variance += loading * loading
        }
        fixed[i] = -0.5 * variance
      }
  }
  self.fixed_drifts.push(fixed)
}

///|
fn LogNormalEvolver::displaced_logs(
  self : Self,
  rates : ArrayView[Double],
  mismatch : String,
) -> Array[Double] raise @base.QlError {
  @base.ql_require(rates.length() == self.log_rates.length(), mismatch)
  Array::makei(rates.length(), i => @math.ln(rates[i] + self.displacements[i]))
}

///|
fn LogNormalEvolver::start_new_path(self : Self) -> Double raise {
  self.current_step = self.initial_step
  for i in 0..<self.log_rates.length() {
    self.log_rates[i] = self.initial_log_rates[i]
  }
  self.generator.next_path()
}

///|
fn LogNormalEvolver::require_step(self : Self) -> Unit raise @base.QlError {
  @base.ql_require(
    self.current_step < self.alive.length(),
    "evolution step out of range",
  )
}

///|
fn LogNormalEvolver::evolve_rate(
  self : Self,
  pseudo_root : @linear_algebra.Matrix,
  i : Int32,
  drift : Double,
) -> Unit {
  self.log_rates[i] += drift
  let mut diffusion = 0.0
  for factor in 0..<pseudo_root.columns() {
    diffusion += pseudo_root[(i, factor)] * self.brownians[factor]
  }
  self.log_rates[i] += diffusion
  self.rates[i] = @math.exp(self.log_rates[i]) - self.displacements[i]
}

///|
fn LogNormalEvolver::predict_rates(
  self : Self,
  pseudo_root : @linear_algebra.Matrix,
  drifts : Array[Double],
) -> Unit {
  let step = self.current_step
  let fixed = self.fixed_drifts[step]
  for i in self.alive[step]..<self.rates.length() {
    self.evolve_rate(pseudo_root, i, drifts[i] + fixed[i])
  }
}

///|
priv struct ForwardRateEvolver {
  path : LogNormalEvolver
  curve_state : @curvestates.LMMCurveState
  calculators : Array[@driftcomputation.LMMDriftCalculator]
  rate_taus : Array[Double]
}

///|
fn ForwardRateEvolver::new(
  market_model : &@marketmodels.MarketModel,
  factory : &@marketmodels.BrownianGeneratorFactory,
  numeraires : ArrayView[Int32],
  initial_step : Int32,
  use_covariance~ : Bool,
  terminal_requirement? : String,
) -> Self raise {
  let evolution = market_model.evolution()
  let curve_state = @curvestates.LMMCurveState::new(evolution.rate_times())
  let path = LogNormalEvolver::new(
    market_model,
    factory,
    numeraires,
    initial_step,
    evolution,
    terminal_requirement?,
  )
  let rate_taus = evolution.rate_taus()
  let calculators = []
  for step in 0..<evolution.number_of_steps() {
    let pseudo_root = market_model.pseudo_root(step)
    calculators.push(
      @driftcomputation.LMMDriftCalculator::new(
        pseudo_root,
        path.displacements,
        rate_taus,
        path.numeraires[step],
        path.alive[step],
      ),
    )
    if use_covariance {
      path.add_fixed_drifts(pseudo_root, from_covariance=step)
    } else {
      path.add_fixed_drifts(pseudo_root)
    }
  }
  let self = { path, curve_state, calculators, rate_taus, }
  self.set_forwards(market_model.initial_rates())
  self
}

///|
fn ForwardRateEvolver::set_forwards(
  self : Self,
  forwards : ArrayView[Double],
) -> Unit raise @base.QlError {
  let path = self.path
  let logs = path.displaced_logs(
    forwards, "mismatch between forwards and rateTimes",
  )
  self.calculators[path.initial_step].compute_forwards(
    forwards,
    path.initial_drifts,
  )
  path.initial_log_rates = logs
}

///|
fn ForwardRateEvolver::compute_drifts(
  self : Self,
) -> Array[Double] raise @base.QlError {
  let path = self.path
  if path.current_step > path.initial_step {
    self.calculators[path.current_step].compute_forwards(
      path.rates,
      path.drifts,
    )
    path.drifts
  } else {
    path.initial_drifts
  }
}

///|
fn ForwardRateEvolver::finish_step(self : Self) -> Unit raise @base.QlError {
  self.curve_state.set_on_forward_rates(self.path.rates)
  self.path.current_step += 1
}

///|
/// Euler evolution of displaced lognormal forward rates.
pub struct LogNormalFwdRateEuler {
  priv forward : ForwardRateEvolver
}

///|
pub fn LogNormalFwdRateEuler::new(
  market_model : &@marketmodels.MarketModel,
  factory : &@marketmodels.BrownianGeneratorFactory,
  numeraires : ArrayView[Int32],
  initial_step~ : Int32 = 0,
) -> Self raise {
  {
    forward: ForwardRateEvolver::new(
      market_model,
      factory,
      numeraires,
      initial_step,
      use_covariance=false,
    ),
  }
}

///|
pub fn LogNormalFwdRateEuler::brownians_this_step(self : Self) -> Array[Double] {
  // Snapshot of the C++ const reference (K0033).
  self.forward.path.brownians.copy()
}

///|
pub fn LogNormalFwdRateEuler::set_forwards(
  self : Self,
  forwards : ArrayView[Double],
) -> Unit raise @base.QlError {
  self.forward.set_forwards(forwards)
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateEuler with fn advance_step(
  self,
) {
  let path = self.forward.path
  path.require_step()
  let drifts = self.forward.compute_drifts()
  let weight = path.generator.next_step(path.brownians)
  let pseudo_root = path.market_model.pseudo_root(path.current_step)
  path.predict_rates(pseudo_root, drifts)
  self.forward.finish_step()
  weight
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateEuler with fn numeraires(
  self,
) {
  // Snapshot of the C++ const reference (K0033).
  self.forward.path.numeraires.copy()
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateEuler with fn start_new_path(
  self,
) {
  self.forward.path.start_new_path()
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateEuler with fn current_step(
  self,
) {
  self.forward.path.current_step
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateEuler with fn current_state(
  self,
) {
  self.forward.curve_state
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateEuler with fn set_initial_state(
  self,
  state,
) {
  self.forward.set_forwards(state.forward_rates())
}

///|
pub extend LogNormalFwdRateEuler with @marketmodels.MarketModelEvolver::{
  numeraires,
  start_new_path,
  advance_step,
  current_step,
  current_state,
  set_initial_state,
}
