// Ported from QuantLib v1.44 ql/models/marketmodels/models/flatvol.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/models/flatvol.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007 Ferdinando Ametrano
// Copyright (C) 2006 Chiara Fornarola
// Copyright (C) 2006, 2007 StatPro Italia srl
// Copyright (C) 2006 Katiuscia Manzoni

///|
pub fn flatVolCovariance(
  t1 : Double,
  t2 : Double,
  maturity1 : Double,
  maturity2 : Double,
  volatility1 : Double,
  volatility2 : Double,
) -> Double raise @base.QlError {
  @base.ql_require(t1 <= t2, "integrations bounds are in reverse order")
  let cutoff = maturity1.min(maturity2)
  if t1 >= cutoff {
    0.0
  } else {
    (t2.min(cutoff) - t1) * volatility1 * volatility2
  }
}

///|
pub struct FlatVol {
  priv base_ : @marketmodels.MarketModelBase
  priv number_of_factors_ : Int32
  priv number_of_rates_ : Int32
  priv number_of_steps_ : Int32
  priv initial_rates_ : Array[Double]
  priv displacements_ : Array[Double]
  priv evolution_ : @marketmodels.EvolutionDescription
  priv pseudo_roots_ : Array[@linear_algebra.Matrix]
}

///|
// The upstream trait implementation is package-private.
priv struct FlatVolCorrelation(@correlations.TimeHomogeneousForwardCorrelation)

///|
impl @marketmodels.PiecewiseConstantCorrelation for FlatVolCorrelation with fn times(
  self,
) {
  self.0.times()
}

///|
impl @marketmodels.PiecewiseConstantCorrelation for FlatVolCorrelation with fn rate_times(
  self,
) {
  self.0.rate_times()
}

///|
impl @marketmodels.PiecewiseConstantCorrelation for FlatVolCorrelation with fn correlations(
  self,
) {
  self.0.correlations()
}

///|
impl @marketmodels.PiecewiseConstantCorrelation for FlatVolCorrelation with fn number_of_rates(
  self,
) {
  self.0.number_of_rates()
}

///|
pub fn FlatVol::new(
  vols : Array[Double],
  corr : &@marketmodels.PiecewiseConstantCorrelation,
  evolution : @marketmodels.EvolutionDescription,
  number_of_factors : Int32,
  initial_rates : Array[Double],
  displacements : Array[Double],
) -> Self raise @base.QlError {
  let number_of_rates = initial_rates.length()
  let rate_times = evolution.rate_times()
  let number_of_steps = evolution.number_of_steps()
  @base.ql_require(
    number_of_rates == rate_times.length() - 1,
    "mismatch between number of rates and rate times",
  )
  @base.ql_require(
    number_of_rates == displacements.length(),
    "mismatch between number of rates and displacements",
  )
  @base.ql_require(
    number_of_rates == vols.length(),
    "mismatch between number of rates and vols",
  )
  @base.ql_require(
    number_of_rates <= number_of_factors * number_of_steps,
    "number of rates greater than number of factors times number of steps",
  )
  @base.ql_require(
    number_of_factors <= number_of_rates,
    "number of factors cannot be greater than number of rates",
  )
  @base.ql_require(
    number_of_factors > 0,
    "number of factors must be greater than zero",
  )
  let correlation_times = corr.times()
  let evolution_times = evolution.evolution_times()
  let pseudo_roots_ = Array::make(
    number_of_steps,
    @linear_algebra.Matrix::new(0, 0),
  )
  let mut effective_stop_time = 0.0
  let mut correlation_index = 0
  for k in 0..<number_of_steps {
    let covariance = @linear_algebra.Matrix::new(
      number_of_rates, number_of_rates,
    )
    while correlation_index < correlation_times.length() &&
          correlation_times[correlation_index] < evolution_times[k] {
      let effective_start_time = effective_stop_time
      effective_stop_time = correlation_times[correlation_index]
      let correlation = corr.correlation(correlation_index)
      for i in 0..<number_of_rates {
        for j in i..<number_of_rates {
          let cov = flatVolCovariance(
            effective_start_time,
            effective_stop_time,
            rate_times[i],
            rate_times[j],
            vols[i],
            vols[j],
          )
          covariance.set((i, j), covariance[(i, j)] + cov * correlation[(i, j)])
        }
      }
      correlation_index += 1
    }
    let effective_start_time = effective_stop_time
    effective_stop_time = evolution_times[k]
    let correlation = corr.correlation(correlation_index)
    for i in 0..<number_of_rates {
      for j in i..<number_of_rates {
        let cov = flatVolCovariance(
          effective_start_time,
          effective_stop_time,
          rate_times[i],
          rate_times[j],
          vols[i],
          vols[j],
        )
        covariance.set((i, j), covariance[(i, j)] + cov * correlation[(i, j)])
      }
    }
    while correlation_index < correlation_times.length() &&
          correlation_times[correlation_index] <= evolution_times[k] {
      correlation_index += 1
    }
    for i in 0..<number_of_rates {
      for j in (i + 1)..<number_of_rates {
        covariance.set((j, i), covariance[(i, j)])
      }
    }
    let root = @optimization.rankReducedSqrt(covariance, number_of_factors, 1.0)
    @base.ql_ensure(
      root.rows() == number_of_rates,
      "flat vol pseudo-root row count mismatch",
    )
    @base.ql_ensure(
      root.columns() == number_of_factors,
      "flat vol pseudo-root column count mismatch",
    )
    pseudo_roots_[k] = root
  }
  {
    base_: @marketmodels.MarketModelBase::new(),
    number_of_factors_: number_of_factors,
    number_of_rates_: number_of_rates,
    number_of_steps_: number_of_steps,
    initial_rates_: initial_rates.copy(),
    displacements_: displacements.copy(),
    evolution_: copy_evolution_description(evolution),
    pseudo_roots_,
  }
}

///|
pub impl @marketmodels.MarketModel for FlatVol with fn base(self) {
  self.base_
}

///|
pub impl @marketmodels.MarketModel for FlatVol with fn initial_rates(self) {
  self.initial_rates_.copy()
}

///|
pub impl @marketmodels.MarketModel for FlatVol with fn displacements(self) {
  self.displacements_.copy()
}

///|
pub impl @marketmodels.MarketModel for FlatVol with fn evolution(self) {
  try! copy_evolution_description(self.evolution_)
}

///|
pub impl @marketmodels.MarketModel for FlatVol with fn number_of_rates(self) {
  self.number_of_rates_
}

///|
pub impl @marketmodels.MarketModel for FlatVol with fn number_of_factors(self) {
  self.number_of_factors_
}

///|
pub impl @marketmodels.MarketModel for FlatVol with fn number_of_steps(self) {
  self.number_of_steps_
}

///|
pub impl @marketmodels.MarketModel for FlatVol with fn pseudo_root(self, i) raise @base.QlError {
  @base.ql_require(
    i >= 0 && i < self.number_of_steps_,
    "invalid pseudo-root step index",
  )
  self.pseudo_roots_[i].copy()
}

///|
pub struct FlatVolFactory {
  priv node_ : @observe.Node
  priv long_term_correlation_ : Double
  priv beta_ : Double
  priv volatility_ : @interpolations.Interpolation
  priv yield_curve_ : @observe.Handle[&@yield.YieldTermStructure]
  priv displacement_ : Double
}

///|
pub fn FlatVolFactory::new(
  long_term_correlation : Double,
  beta : Double,
  times : Array[Double],
  vols : Array[Double],
  yield_curve : @observe.Handle[&@yield.YieldTermStructure],
  displacement : Double,
) -> Self raise @base.QlError {
  let volatility_ = @interpolations.LinearInterpolation::new(
    times.copy(),
    vols.copy(),
  )
  let node_ = @observe.Node::new()
  node_.register_with(@observe.Observable::node(yield_curve))
  {
    node_,
    long_term_correlation_: long_term_correlation,
    beta_: beta,
    volatility_,
    yield_curve_: yield_curve,
    displacement_: displacement,
  }
}

///|
pub fn FlatVolFactory::create(
  self : Self,
  evolution : @marketmodels.EvolutionDescription,
  number_of_factors : Int32,
) -> &@marketmodels.MarketModel raise @base.QlError {
  let rate_times = evolution.rate_times()
  let number_of_rates = rate_times.length() - 1
  let initial_rates = Array::make(number_of_rates, 0.0)
  let displaced_volatilities = Array::make(number_of_rates, 0.0)
  let curve = self.yield_curve_.get()
  for i in 0..<number_of_rates {
    initial_rates[i] = @yield.YieldTermStructure::forward_rate_times(
      curve,
      rate_times[i],
      rate_times[i + 1],
      @curvebase.Simple,
    ).rate()
    let vol = self.volatility_.call(rate_times[i])
    displaced_volatilities[i] = initial_rates[i] *
      vol /
      (initial_rates[i] + self.displacement_)
  }
  let displacements = Array::make(number_of_rates, self.displacement_)
  let correlations = @correlations.exponentialCorrelations(
    rate_times,
    long_term_corr=self.long_term_correlation_,
    beta=self.beta_,
  )
  let correlation = FlatVolCorrelation(
    @correlations.TimeHomogeneousForwardCorrelation::new(
      correlations, rate_times,
    ),
  )
  FlatVol::new(
    displaced_volatilities, correlation, evolution, number_of_factors, initial_rates,
    displacements,
  )
}

///|
pub fn FlatVolFactory::update(self : Self) -> Unit {
  self.node_.touch()
}

///|
pub impl @observe.Observable for FlatVolFactory with fn node(self) {
  self.node_
}

///|
pub impl @marketmodels.MarketModelFactory for FlatVolFactory with fn create(
  self,
  evolution,
  factors,
) raise @base.QlError {
  self.create(evolution, factors)
}
