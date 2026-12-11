// Ported from QuantLib v1.44 ql/models/marketmodels/pathwisegreeks/vegabumpcluster.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/pathwisegreeks/vegabumpcluster.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Mark Joshi

///|
pub struct VegaBumpCluster {
  priv factor_begin : Int32
  priv factor_end : Int32
  priv rate_begin : Int32
  priv rate_end : Int32
  priv step_begin : Int32
  priv step_end : Int32
}

///|
pub fn VegaBumpCluster::new(
  factor_begin : Int32,
  factor_end : Int32,
  rate_begin : Int32,
  rate_end : Int32,
  step_begin : Int32,
  step_end : Int32,
) -> Self raise @base.QlError {
  @base.ql_require(
    factor_begin >= 0 && factor_begin < factor_end,
    "must have factorBegin_ < factorEnd_ in VegaBumpCluster ",
  )
  @base.ql_require(
    rate_begin >= 0 && rate_begin < rate_end,
    "must have rateBegin_ < rateEnd_ in VegaBumpCluster ",
  )
  @base.ql_require(
    step_begin >= 0 && step_begin < step_end,
    "must have stepBegin_ < stepEnd_ in VegaBumpCluster ",
  )
  { factor_begin, factor_end, rate_begin, rate_end, step_begin, step_end, }
}

///|
pub fn VegaBumpCluster::factor_begin(self : Self) -> Int32 {
  self.factor_begin
}

///|
pub fn VegaBumpCluster::factor_end(self : Self) -> Int32 {
  self.factor_end
}

///|
pub fn VegaBumpCluster::rate_begin(self : Self) -> Int32 {
  self.rate_begin
}

///|
pub fn VegaBumpCluster::rate_end(self : Self) -> Int32 {
  self.rate_end
}

///|
pub fn VegaBumpCluster::step_begin(self : Self) -> Int32 {
  self.step_begin
}

///|
pub fn VegaBumpCluster::step_end(self : Self) -> Int32 {
  self.step_end
}

///|
pub fn VegaBumpCluster::does_intersect(self : Self, other : Self) -> Bool {
  self.factor_end > other.factor_begin &&
  self.rate_end > other.rate_begin &&
  self.step_end > other.step_begin &&
  other.factor_end > self.factor_begin &&
  other.rate_end > self.rate_begin &&
  other.step_end > self.step_begin
}

///|
pub fn VegaBumpCluster::is_compatible(
  self : Self,
  model : &@marketmodels.MarketModel,
) -> Bool {
  if self.rate_end > model.number_of_rates() ||
    self.step_end > model.number_of_steps() ||
    self.factor_end > model.number_of_factors() {
    return false
  }
  let first_alive = model.evolution().first_alive_rate()
  self.rate_begin >= first_alive[self.step_end - 1]
}

///|
pub struct VegaBumpCollection {
  priv bumps : Array[VegaBumpCluster]
  priv model : &@marketmodels.MarketModel
  priv checked : Bool
}

///|
pub fn VegaBumpCollection::new(
  model : &@marketmodels.MarketModel,
  factorwise_bumping~ : Bool = true,
) -> Self raise @base.QlError {
  let steps = model.number_of_steps()
  let rates = model.number_of_rates()
  let factors = model.number_of_factors()
  let first_alive = model.evolution().first_alive_rate()
  let bumps = []
  for step in 0..<steps {
    for rate in first_alive[step]..<rates {
      if factorwise_bumping {
        for factor in 0..<factors {
          bumps.push(
            VegaBumpCluster::new(
              factor,
              factor + 1,
              rate,
              rate + 1,
              step,
              step + 1,
            ),
          )
        }
      } else {
        bumps.push(
          VegaBumpCluster::new(0, factors, rate, rate + 1, step, step + 1),
        )
      }
    }
  }
  { bumps, model, checked: true, }
}

///|
pub fn VegaBumpCollection::with_bumps(
  all_bumps : ArrayView[VegaBumpCluster],
  model : &@marketmodels.MarketModel,
) -> Self raise @base.QlError {
  for bump in all_bumps {
    @base.ql_require(
      bump.is_compatible(model),
      "incompatible bumps passed to VegaBumpCollection",
    )
  }
  { bumps: all_bumps.to_owned(), model, checked: false, }
}

///|
pub fn VegaBumpCollection::number_bumps(self : Self) -> Int32 {
  self.bumps.length()
}

///|
pub fn VegaBumpCollection::associated_model(
  self : Self,
) -> &@marketmodels.MarketModel {
  self.model
}

///|
pub fn VegaBumpCollection::all_bumps(self : Self) -> ArrayView[VegaBumpCluster] {
  // K0033: read-only view of the collection's immutable list.
  self.bumps[:]
}

///|
fn VegaBumpCollection::mark_bumps(
  self : Self,
) -> (Array[Array[Array[Bool]]], Bool) {
  let rates = self.model.number_of_rates()
  let factors = self.model.number_of_factors()
  let covered = Array::makei(self.model.number_of_steps(), _ => {
    Array::makei(rates, _ => Array::make(factors, false))
  })
  let mut overlaps = false
  for bump in self.bumps {
    for factor in bump.factor_begin..<bump.factor_end {
      for rate in bump.rate_begin..<bump.rate_end {
        for step in bump.step_begin..<bump.step_end {
          let row = covered[step][rate]
          overlaps = overlaps || row[factor]
          row[factor] = true
        }
      }
    }
  }
  (covered, overlaps)
}

///|
pub fn VegaBumpCollection::is_full(self : Self) -> Bool {
  if self.checked {
    return true
  }
  let (covered, _) = self.mark_bumps()
  let first_alive = self.model.evolution().first_alive_rate()
  let rates = self.model.number_of_rates()
  let factors = self.model.number_of_factors()
  // vegabumpcluster.cpp:179 returns numberFailures > 0 for explicit collections (K0078).
  for step in 0..<covered.length() {
    for factor in 0..<factors {
      for rate in first_alive[step]..<rates {
        if !covered[step][rate][factor] {
          return true
        }
      }
    }
  }
  false
}

///|
pub fn VegaBumpCollection::is_non_overlapping(self : Self) -> Bool {
  if self.checked {
    return true
  }
  // vegabumpcluster.cpp:218 returns numberFailures > 0 for explicit collections (K0078).
  let (_, overlaps) = self.mark_bumps()
  overlaps
}

///|
pub fn VegaBumpCollection::is_sensible(self : Self) -> Bool {
  self.checked || (self.is_non_overlapping() && self.is_full())
}
