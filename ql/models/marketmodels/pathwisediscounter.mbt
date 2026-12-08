// Ported from QuantLib v1.44 ql/models/marketmodels/pathwisediscounter.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/pathwisediscounter.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Mark Joshi

///|
pub struct MarketModelPathwiseDiscounter {
  before_ : Int32
  number_rates_ : Int32
  before_weight_ : Double
  post_weight_ : Double
  taus_ : Array[Double]
}

///|
pub fn MarketModelPathwiseDiscounter::new(
  payment_time : Double,
  rate_times : ArrayView[Double],
) -> Self raise @base.QlError {
  checkIncreasingTimes(rate_times)
  let number_rates = rate_times.length() - 1
  let mut before = 0
  while before < rate_times.length() && rate_times[before] < payment_time {
    before += 1
  }
  if before > rate_times.length() - 2 {
    before = rate_times.length() - 2
  }
  let before_weight = 1.0 -
    (payment_time - rate_times[before]) /
    (rate_times[before + 1] - rate_times[before])
  let taus = Array::make(number_rates, 0.0)
  for i in 0..<number_rates {
    taus[i] = rate_times[i + 1] - rate_times[i]
  }
  {
    before_: before,
    number_rates_: number_rates,
    before_weight_: before_weight,
    post_weight_: 1.0 - before_weight,
    taus_: taus,
  }
}

///|
pub fn MarketModelPathwiseDiscounter::getFactors(
  self : Self,
  _libor_rates : @linear_algebra.Matrix,
  discounts : @linear_algebra.Matrix,
  current_step : Int32,
  factors : Array[Double],
) -> Unit {
  let pre_df = discounts.at((current_step, self.before_))
  let post_df = discounts.at((current_step, self.before_ + 1))
  for i in (self.before_ + 1)..<self.number_rates_ {
    factors[i + 1] = 0.0
  }
  if self.post_weight_ == 0.0 {
    factors[0] = pre_df
    for i in 0..<self.before_ {
      factors[i + 1] = -pre_df *
        self.taus_[i] *
        discounts.at((current_step, i + 1)) /
        discounts.at((current_step, i))
    }
    factors[self.before_ + 1] = 0.0
    return
  }
  let df = pre_df * (post_df / pre_df).pow(self.post_weight_)
  factors[0] = df
  for i in 0..<=self.before_ {
    factors[i + 1] = -df *
      self.taus_[i] *
      discounts.at((current_step, i + 1)) /
      discounts.at((current_step, i))
  }
  factors[self.before_ + 1] *= self.post_weight_
}
