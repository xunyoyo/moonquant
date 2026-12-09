// Ported from QuantLib v1.44 ql/models/marketmodels/models/abcdvol.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/models/abcdvol.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007 Ferdinando Ametrano
// Copyright (C) 2006 Mark Joshi
// Copyright (C) 2005, 2006 Klaus Spanderen

///|
/// Volatility structure whose rate volatilities follow an ABCD function.
pub struct AbcdVol {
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
pub fn AbcdVol::new(
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  ks : Array[Double],
  corr : &@marketmodels.PiecewiseConstantCorrelation,
  evolution : @marketmodels.EvolutionDescription,
  number_of_factors : Int32,
  initial_rates : Array[Double],
  displacements : Array[Double],
) -> Self raise @base.QlError {
  let number_of_rates = initial_rates.length()
  let number_of_steps = evolution.number_of_steps()
  let rate_times = evolution.rate_times()
  @base.ql_require(
    number_of_rates == rate_times.length() - 1,
    "mismatch between number of rates and rate times",
  )
  @base.ql_require(
    number_of_rates == displacements.length(),
    "mismatch between number of rates and displacements",
  )
  @base.ql_require(
    number_of_rates == ks.length(),
    "mismatch between number of rates and ks",
  )
  @base.ql_require(
    number_of_factors <= number_of_rates,
    "number of factors cannot be greater than number of rates",
  )
  @base.ql_require(
    number_of_factors > 0,
    "number of factors must be greater than zero",
  )
  let abcd = @parametric.AbcdFunction::new(a~, b~, c~, d~)
  let correlation_times = corr.times()
  let evolution_times = evolution.evolution_times()
  let pseudo_roots = Array::make(
    number_of_steps,
    @linear_algebra.Matrix::new(0, 0),
  )
  let mut effective_stop_time = 0.0
  let mut correlation_index = 0
  for k, evolution_time in evolution_times {
    let covariance = @linear_algebra.Matrix::new(
      number_of_rates, number_of_rates,
    )
    // A step may span multiple piecewise constant correlation intervals.
    while true {
      @base.ql_require(
        correlation_index < correlation_times.length(),
        "correlation times do not cover evolution step \{k}",
      )
      let correlation_end = correlation_times[correlation_index]
      let ends_step = !(correlation_end < evolution_time)
      let effective_start_time = effective_stop_time
      effective_stop_time = if ends_step {
        evolution_time
      } else {
        correlation_end
      }
      let correlation = corr.correlation(correlation_index)
      for i in 0..<number_of_rates {
        for j in i..<number_of_rates {
          let cov = ks[i] *
            ks[j] *
            abcd.integrated_covariance(
              effective_start_time,
              effective_stop_time,
              rate_times[i],
              rate_times[j],
            )
          covariance.set((i, j), covariance[(i, j)] + cov * correlation[(i, j)])
        }
      }
      if ends_step {
        break
      }
      correlation_index += 1
    }
    while correlation_index < correlation_times.length() &&
          correlation_times[correlation_index] <= evolution_time {
      correlation_index += 1
    }
    for i in 0..<number_of_rates {
      for j in (i + 1)..<number_of_rates {
        covariance.set((j, i), covariance[(i, j)])
      }
    }
    let root = @optimization.rankReducedSqrt(
      covariance,
      number_of_factors,
      1.0,
      salvaging_algorithm=NoSalvaging,
    )
    @base.ql_ensure(
      root.rows() == number_of_rates,
      "step {k} abcd vol wrong number of rows: {root.rows()} instead of {number_of_rates}",
    )
    @base.ql_ensure(
      root.columns() == number_of_factors,
      "step {k} abcd vol wrong number of columns: {root.columns()} instead of {number_of_factors}",
    )
    pseudo_roots[k] = root
  }
  {
    base_: @marketmodels.MarketModelBase::new(),
    number_of_factors_: number_of_factors,
    number_of_rates_: number_of_rates,
    number_of_steps_: number_of_steps,
    initial_rates_: initial_rates.copy(),
    displacements_: displacements.copy(),
    evolution_: copy_evolution_description(evolution),
    pseudo_roots_: pseudo_roots,
  }
}

///|
pub impl @marketmodels.MarketModel for AbcdVol with fn base(self) {
  self.base_
}

///|
// Return snapshots of the C++ const-reference data, per K0033.
pub impl @marketmodels.MarketModel for AbcdVol with fn initial_rates(self) {
  self.initial_rates_.copy()
}

///|
pub impl @marketmodels.MarketModel for AbcdVol with fn displacements(self) {
  self.displacements_.copy()
}

///|
pub impl @marketmodels.MarketModel for AbcdVol with fn evolution(self) {
  try! copy_evolution_description(self.evolution_)
}

///|
pub impl @marketmodels.MarketModel for AbcdVol with fn number_of_rates(self) {
  self.number_of_rates_
}

///|
pub impl @marketmodels.MarketModel for AbcdVol with fn number_of_factors(self) {
  self.number_of_factors_
}

///|
pub impl @marketmodels.MarketModel for AbcdVol with fn number_of_steps(self) {
  self.number_of_steps_
}

///|
pub impl @marketmodels.MarketModel for AbcdVol with fn pseudo_root(self, i) raise @base.QlError {
  @base.ql_require(
    i >= 0 && i < self.number_of_steps_,
    "the index {i} is invalid: it must be less than number of steps ({self.number_of_steps_})",
  )
  self.pseudo_roots_[i].copy()
}
