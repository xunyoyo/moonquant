// Ported from QuantLib v1.44 ql/models/marketmodels/discounter.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/discounter.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mark Joshi

///|
pub struct MarketModelDiscounter {
  before_ : Int32
  before_weight_ : Double
}

///|
pub fn MarketModelDiscounter::new(
  payment_time : Double,
  rate_times : ArrayView[Double],
) -> Self raise @base.QlError {
  checkIncreasingTimes(rate_times)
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
  { before_: before, before_weight_: before_weight, }
}

///|
pub fn MarketModelDiscounter::numeraireBonds(
  self : Self,
  curve_state : &CurveState,
  numeraire : Int32,
) -> Double raise @base.QlError {
  let pre_df = curve_state.discount_ratio(self.before_, numeraire)
  if self.before_weight_ == 1.0 {
    return pre_df
  }
  let post_df = curve_state.discount_ratio(self.before_ + 1, numeraire)
  if self.before_weight_ == 0.0 {
    return post_df
  }
  pre_df.pow(self.before_weight_) * post_df.pow(1.0 - self.before_weight_)
}
