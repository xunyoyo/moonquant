// Ported from QuantLib v1.44 ql/models/marketmodels/marketmodel.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/marketmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007 Ferdinando Ametrano
// Copyright (C) 2006, 2007 Mark Joshi
// Copyright (C) 2007 StatPro Italia srl

///|
pub(open) trait MarketModel {
  fn base(Self) -> MarketModelBase
  fn initial_rates(Self) -> Array[Double]
  fn displacements(Self) -> Array[Double]
  fn evolution(Self) -> EvolutionDescription
  fn number_of_rates(Self) -> Int32
  fn number_of_factors(Self) -> Int32
  fn number_of_steps(Self) -> Int32
  fn pseudo_root(Self, Int32) -> @linear_algebra.Matrix raise @base.QlError
  fn covariance(Self, Int32) -> @linear_algebra.Matrix raise @base.QlError = _
  fn total_covariance(Self, Int32) -> @linear_algebra.Matrix raise @base.QlError = _
  fn time_dependent_volatility(Self, Int32) -> Array[Double] raise @base.QlError = _
}

///|
impl MarketModel with fn covariance(self, index) raise @base.QlError {
  MarketModelBase::covariance_impl(self.base(), self, index)
}

///|
impl MarketModel with fn total_covariance(self, end_index) raise @base.QlError {
  MarketModelBase::total_covariance_impl(self.base(), self, end_index)
}

///|
impl MarketModel with fn time_dependent_volatility(self, index) raise @base.QlError {
  MarketModelBase::time_dependent_volatility_impl(self.base(), self, index)
}

///|
pub struct MarketModelBase {
  covariance_ : @ref.Ref[Array[@linear_algebra.Matrix]]
  total_covariance_ : @ref.Ref[Array[@linear_algebra.Matrix]]
}

///|
pub fn MarketModelBase::new() -> Self {
  { covariance_: @ref.Ref([]), total_covariance_: @ref.Ref([]), }
}

///|
pub fn MarketModelBase::covariance_impl(
  self : Self,
  model : &MarketModel,
  index : Int32,
) -> @linear_algebra.Matrix raise @base.QlError {
  if self.covariance_.val.is_empty() {
    let covariances = Array::make(
      model.number_of_steps(),
      @linear_algebra.Matrix::new(0, 0),
    )
    for j in 0..<model.number_of_steps() {
      let root = model.pseudo_root(j)
      covariances[j] = root.mul_checked(@linear_algebra.transpose(root))
    }
    self.covariance_.val = covariances
  }
  @base.ql_require(
    index >= 0 && index < self.covariance_.val.length(),
    "i must be less than covariance_.size()",
  )
  self.covariance_.val[index]
}

///|
pub fn MarketModelBase::total_covariance_impl(
  self : Self,
  model : &MarketModel,
  end_index : Int32,
) -> @linear_algebra.Matrix raise @base.QlError {
  if self.total_covariance_.val.is_empty() {
    let n = model.number_of_steps()
    let totals = Array::make(n, @linear_algebra.Matrix::new(0, 0))
    if n > 0 {
      totals[0] = self.covariance_impl(model, 0)
      for j in 1..<n {
        totals[j] = totals[j - 1].add_checked(self.covariance_.val[j])
      }
    }
    self.total_covariance_.val = totals
  }
  @base.ql_require(
    end_index >= 0 && end_index < self.covariance_.val.length(),
    "endIndex must be less than covariance_.size()",
  )
  self.total_covariance_.val[end_index]
}

///|
pub fn MarketModelBase::time_dependent_volatility_impl(
  self : Self,
  model : &MarketModel,
  index : Int32,
) -> Array[Double] raise @base.QlError {
  @base.ql_require(
    index >= 0 && index < model.number_of_rates(),
    "index must be less than number of rates",
  )
  let result = Array::make(model.number_of_steps(), 0.0)
  let evolution_times = model.evolution().evolution_times()
  let mut last_time = 0.0
  for j in 0..<model.number_of_steps() {
    let tau = evolution_times[j] - last_time
    let covariance = self.covariance_impl(model, j)
    let variance = covariance.at((index, index))
    result[j] = (variance / tau).sqrt()
    last_time = evolution_times[j]
  }
  result
}

///|
pub(open) trait MarketModelFactory: @observe.Observable {
  fn create(Self, EvolutionDescription, Int32) -> &MarketModel raise @base.QlError
}
