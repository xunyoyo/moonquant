// Ported from QuantLib v1.44 ql/models/marketmodels/evolvers/svddfwdratepc.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/evolvers/svddfwdratepc.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Mark Joshi

///|
/// Predictor-corrector evolution of displaced forward rates with an external
/// stochastic volatility process.
pub struct SVDDFwdRatePc {
  priv path : SVDDFwdRatePcPath
}

///|
priv struct SVDDFwdRatePcPath {
  market_model : &@marketmodels.MarketModel
  generator : &@marketmodels.BrownianGenerator
  vol_process : &MarketModelVolProcess
  first_volatility_factor : Int32
  vol_factors_per_step : Int32
  numeraires : Array[Int32]
  initial_step : Int32
  fixed_drifts : Array[Array[Double]]
  is_vol_variate : Array[Bool]
  number_of_rates : Int32
  number_of_factors : Int32
  curve_state : @curvestates.LMMCurveState
  mut current_step : Int32
  forwards : Array[Double]
  displacements : Array[Double]
  log_forwards : Array[Double]
  initial_log_forwards : Array[Double]
  drifts1 : Array[Double]
  drifts2 : Array[Double]
  initial_drifts : Array[Double]
  all_brownians : Array[Double]
  brownians : Array[Double]
  vol_brownians : Array[Double]
  alive : Array[Int32]
  calculators : Array[@driftcomputation.LMMDriftCalculator]
}

///|
fn SVDDFwdRatePcPath::new(
  market_model : &@marketmodels.MarketModel,
  factory : &@marketmodels.BrownianGeneratorFactory,
  vol_process : &MarketModelVolProcess,
  first_volatility_factor : Int32,
  volatility_factor_step : Int32,
  numeraires : ArrayView[Int32],
  initial_step : Int32,
) -> Self raise {
  @base.ql_require(
    initial_step == 0,
    "initial step zero only supported currently.",
  )
  let evolution = market_model.evolution()
  @marketmodels.checkCompatibility(evolution, numeraires)
  let number_of_rates = market_model.number_of_rates()
  let number_of_factors = market_model.number_of_factors()
  let vol_factors_per_step = vol_process.variates_per_step()
  // The factor stride in svddfwdratepc.cpp divides by this count (D0317).
  @base.ql_require(
    vol_factors_per_step > 0,
    "SVDDFwdRatePc::new: variates_per_step must be positive",
  )
  let total_variates = number_of_factors + vol_factors_per_step
  let generator = factory.create(
    total_variates,
    evolution.number_of_steps() - initial_step,
  )
  let displacements = market_model.displacements().copy()
  let alive = evolution.first_alive_rate()
  let rate_taus = evolution.rate_taus()
  let calculators = []
  let fixed_drifts = []
  for step in 0..<evolution.number_of_steps() {
    let root = market_model.pseudo_root(step)
    // The fixed-drift loop uses the model's rate count to index this root.
    guard root.rows() == number_of_rates else {
      @base.ql_fail(
        "SVDDFwdRatePc::new: pseudo-root at step \{step} has \{root.rows()} rows for \{number_of_rates} rates",
      )
    }
    calculators.push(
      @driftcomputation.LMMDriftCalculator::new(
        root,
        displacements,
        rate_taus,
        numeraires[step],
        alive[step],
      ),
    )
    let fixed = Array::make(number_of_rates, 0.0)
    for rate in 0..<number_of_rates {
      let mut variance = 0.0
      for factor in 0..<root.columns() {
        let loading = root[(rate, factor)]
        variance += loading * loading
      }
      fixed[rate] = -0.5 * variance
    }
    fixed_drifts.push(fixed)
  }
  let initial_rates = market_model.initial_rates().copy()
  let path = {
    market_model,
    generator,
    vol_process,
    first_volatility_factor,
    vol_factors_per_step,
    numeraires: numeraires.to_owned(),
    initial_step,
    fixed_drifts,
    is_vol_variate: Array::make(total_variates, false),
    number_of_rates,
    number_of_factors,
    curve_state: @curvestates.LMMCurveState::new(evolution.rate_times()),
    current_step: initial_step,
    forwards: initial_rates,
    displacements,
    log_forwards: Array::make(number_of_rates, 0.0),
    initial_log_forwards: Array::make(number_of_rates, 0.0),
    drifts1: Array::make(number_of_rates, 0.0),
    drifts2: Array::make(number_of_rates, 0.0),
    initial_drifts: Array::make(number_of_rates, 0.0),
    all_brownians: Array::make(total_variates, 0.0),
    brownians: Array::make(number_of_factors, 0.0),
    vol_brownians: Array::make(vol_factors_per_step, 0.0),
    alive,
    calculators,
  }
  path.set_forwards(initial_rates)
  let bounded_first_factor = first_volatility_factor.min(
    total_variates - vol_factors_per_step,
  )
  // QuantLib v1.44 accepts volatilityFactorStep and derives the stride here.
  let vol_increment = (total_variates - bounded_first_factor) /
    vol_factors_per_step
  for i in 0..<vol_factors_per_step {
    path.is_vol_variate[bounded_first_factor + i * vol_increment] = true
  }
  path
}

///|
fn SVDDFwdRatePcPath::set_forwards(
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
pub fn SVDDFwdRatePc::new(
  market_model : &@marketmodels.MarketModel,
  factory : &@marketmodels.BrownianGeneratorFactory,
  vol_process : &MarketModelVolProcess,
  first_volatility_factor : Int32,
  volatility_factor_step : Int32,
  numeraires : ArrayView[Int32],
  initial_step~ : Int32 = 0,
) -> Self raise {
  {
    path: SVDDFwdRatePcPath::new(
      market_model, factory, vol_process, first_volatility_factor, volatility_factor_step,
      numeraires, initial_step,
    ),
  }
}

///|
pub fn SVDDFwdRatePc::advance_step(self : Self) -> Double raise {
  let path = self.path
  let step = path.current_step
  guard step < path.calculators.length() else {
    @base.ql_fail(
      "SVDDFwdRatePc::advance_step: step \{step} exceeds the last evolution step",
    )
  }
  if step > path.initial_step {
    path.calculators[step].compute_forwards(path.forwards, path.drifts1)
  } else {
    for i in 0..<path.number_of_rates {
      path.drifts1[i] = path.initial_drifts[i]
    }
  }
  let weight = path.generator.next_step(path.all_brownians)
  let mut vol_index = 0
  let mut factor_index = 0
  for i in 0..<path.all_brownians.length() {
    if path.is_vol_variate[i] {
      path.vol_brownians[vol_index] = path.all_brownians[i]
      vol_index += 1
    } else {
      path.brownians[factor_index] = path.all_brownians[i]
      factor_index += 1
    }
  }
  let weight2 = path.vol_process.next_step(path.vol_brownians)
  let sd_multiplier = path.vol_process.step_sd()
  let variance_multiplier = sd_multiplier * sd_multiplier
  let root = path.market_model.pseudo_root(step)
  // The model supplies the root again here. Its rows index forwards and
  // its columns index the rate Brownian vector in the diffusion product.
  guard root.rows() == path.number_of_rates &&
    root.columns() == path.number_of_factors else {
    @base.ql_fail(
      "SVDDFwdRatePc::advance_step: pseudo-root at step \{step} is \{root.rows()}x\{root.columns()}, expected \{path.number_of_rates}x\{path.number_of_factors}",
    )
  }
  let fixed = path.fixed_drifts[step]
  let alive = path.alive[step]
  for i in alive..<path.number_of_rates {
    path.log_forwards[i] += variance_multiplier * (path.drifts1[i] + fixed[i])
    let mut diffusion = 0.0
    for factor in 0..<root.columns() {
      diffusion += root[(i, factor)] * path.brownians[factor]
    }
    path.log_forwards[i] += sd_multiplier * diffusion
    path.forwards[i] = @math.exp(path.log_forwards[i]) - path.displacements[i]
  }
  path.calculators[step].compute_forwards(path.forwards, path.drifts2)
  for i in alive..<path.number_of_rates {
    path.log_forwards[i] += variance_multiplier *
      (path.drifts2[i] - path.drifts1[i]) /
      2.0
    path.forwards[i] = @math.exp(path.log_forwards[i]) - path.displacements[i]
  }
  path.curve_state.set_on_forward_rates(path.forwards)
  path.current_step += 1
  weight * weight2
}

///|
pub fn SVDDFwdRatePc::numeraires(self : Self) -> Array[Int32] {
  self.path.numeraires.copy()
}

///|
pub fn SVDDFwdRatePc::start_new_path(self : Self) -> Double raise {
  let path = self.path
  path.current_step = path.initial_step
  for i in 0..<path.number_of_rates {
    path.log_forwards[i] = path.initial_log_forwards[i]
  }
  path.vol_process.next_path()
  path.generator.next_path()
}

///|
pub fn SVDDFwdRatePc::current_step(self : Self) -> Int32 {
  self.path.current_step
}

///|
pub fn SVDDFwdRatePc::current_state(self : Self) -> &@marketmodels.CurveState {
  self.path.curve_state
}

///|
pub fn SVDDFwdRatePc::set_initial_state(
  self : Self,
  state : &@marketmodels.CurveState,
) -> Unit raise {
  self.path.set_forwards(state.forward_rates())
}

///|
pub impl @marketmodels.MarketModelEvolver for SVDDFwdRatePc with fn advance_step(
  self,
) -> Double raise {
  self.advance_step()
}

///|
pub impl @marketmodels.MarketModelEvolver for SVDDFwdRatePc with fn numeraires(
  self,
) {
  self.numeraires()
}

///|
pub impl @marketmodels.MarketModelEvolver for SVDDFwdRatePc with fn start_new_path(
  self,
) -> Double raise {
  self.start_new_path()
}

///|
pub impl @marketmodels.MarketModelEvolver for SVDDFwdRatePc with fn current_step(
  self,
) {
  self.current_step()
}

///|
pub impl @marketmodels.MarketModelEvolver for SVDDFwdRatePc with fn current_state(
  self,
) {
  self.current_state()
}

///|
pub impl @marketmodels.MarketModelEvolver for SVDDFwdRatePc with fn set_initial_state(
  self,
  state,
) -> Unit raise {
  self.set_initial_state(state)
}
