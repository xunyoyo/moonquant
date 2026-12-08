// Ported from QuantLib v1.44 ql/models/marketmodels/models/fwdperiodadapter.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/models/fwdperiodadapter.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano
// Copyright (C) 2006 Mark Joshi
// Copyright (C) 2007 StatPro Italia srl

///|
pub struct FwdPeriodAdapter {
  priv base_ : @marketmodels.MarketModelBase
  priv evolution_ : @marketmodels.EvolutionDescription
  priv number_of_factors_ : Int32
  priv number_of_steps_ : Int32
  priv initial_rates_ : Array[Double]
  priv pseudo_roots_ : Array[@linear_algebra.Matrix]
  priv displacements_ : Array[Double]
}

///|
pub fn FwdPeriodAdapter::new(
  large_model : &@marketmodels.MarketModel,
  period : Int32,
  offset : Int32,
  new_displacements : Array[Double],
) -> Self raise @base.QlError {
  @base.ql_require(
    period > 0,
    "period must be greater than zero in fwdperiodadapter",
  )
  @base.ql_require(
    period > offset,
    "period must be greater than offset in fwdperiodadapter",
  )
  let large_evolution = large_model.evolution()
  let large_curve = @curvestates.LMMCurveState::new(
    large_evolution.rate_times(),
  )
  large_curve.set_on_forward_rates(large_model.initial_rates())
  let small_curve = @curvestates.restrict_curve_state(
    large_curve, period, offset,
  )
  let number_of_rates = small_curve.number_of_rates()
  let large_displacements = large_model.displacements()
  let displacements = if new_displacements.length() == 1 {
    Array::make(number_of_rates, new_displacements[0])
  } else if new_displacements.is_empty() {
    let result = Array::make(number_of_rates, 0.0)
    let mut sum = 0.0
    for k in 0..<number_of_rates {
      for l in 0..<period {
        sum += large_displacements[k * period + l]
      }
      result[k] = sum / period.to_double()
    }
    result
  } else {
    new_displacements.copy()
  }
  @base.ql_require(
    displacements.length() == number_of_rates,
    "newDisplacements should be empty, 1, or number of new rates in fwdperiodadapter",
  )
  let initial_rates_ = small_curve.forward_rates()
  let final_reset = small_curve.rate_times()[number_of_rates - 1]
  let old_times = large_evolution.evolution_times()
  let kept_times = old_times.filter(t => t <= final_reset)
  let evolution_ = @marketmodels.EvolutionDescription::new(
    small_curve.rate_times(),
    evolution_times=kept_times,
  )
  let new_rate_times = small_curve.rate_times()
  let new_evolution_times = evolution_.evolution_times()
  for i in 0..<(new_rate_times.length() - 1) {
    @base.ql_require(
      new_evolution_times.contains(new_rate_times[i]),
      "every new rate time except last must be an evolution time in fwdperiod adapter",
    )
  }
  let mapping = @curvestates.y_matrix(
    large_curve, large_displacements, displacements, period, offset,
  )
  // An empty input selects the default grid in EvolutionDescription.
  // The adapter still has only the steps retained from the original model.
  let roots = Array::make(
    kept_times.length(),
    @linear_algebra.Matrix::new(0, 0),
  )
  let alive = evolution_.first_alive_rate()
  for k in 0..<roots.length() {
    let root = mapping.mul_checked(large_model.pseudo_root(k))
    for i in 0..<alive[k] {
      for j in 0..<root.columns() {
        root.set((i, j), 0.0)
      }
    }
    roots[k] = root
  }
  {
    base_: @marketmodels.MarketModelBase::new(),
    evolution_,
    number_of_factors_: large_model.number_of_factors(),
    number_of_steps_: kept_times.length(),
    initial_rates_,
    pseudo_roots_: roots,
    displacements_: displacements,
  }
}

///|
pub impl @marketmodels.MarketModel for FwdPeriodAdapter with fn base(self) {
  self.base_
}

///|
pub impl @marketmodels.MarketModel for FwdPeriodAdapter with fn initial_rates(
  self,
) {
  self.initial_rates_.copy()
}

///|
pub impl @marketmodels.MarketModel for FwdPeriodAdapter with fn displacements(
  self,
) {
  self.displacements_.copy()
}

///|
pub impl @marketmodels.MarketModel for FwdPeriodAdapter with fn evolution(self) {
  try! copy_evolution_description(self.evolution_)
}

///|
pub impl @marketmodels.MarketModel for FwdPeriodAdapter with fn number_of_rates(
  self,
) {
  self.initial_rates_.length()
}

///|
pub impl @marketmodels.MarketModel for FwdPeriodAdapter with fn number_of_factors(
  self,
) {
  self.number_of_factors_
}

///|
pub impl @marketmodels.MarketModel for FwdPeriodAdapter with fn number_of_steps(
  self,
) {
  self.number_of_steps_
}

///|
pub impl @marketmodels.MarketModel for FwdPeriodAdapter with fn pseudo_root(
  self,
  i,
) raise @base.QlError {
  @base.ql_require(
    i >= 0 && i < self.pseudo_roots_.length(),
    "invalid step index",
  )
  self.pseudo_roots_[i].copy()
}

///|
fn copy_evolution_description(
  evolution : @marketmodels.EvolutionDescription,
) -> @marketmodels.EvolutionDescription raise @base.QlError {
  // K0033: reconstruct a detached copy through the public constructor.
  if evolution.number_of_rates() == 0 {
    return @marketmodels.EvolutionDescription::default()
  }
  @marketmodels.EvolutionDescription::new(
    evolution.rate_times(),
    evolution_times=evolution.evolution_times(),
    relevance_rates=evolution.relevance_rates(),
  )
}
