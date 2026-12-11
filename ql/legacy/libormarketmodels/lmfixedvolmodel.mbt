// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lmfixedvolmodel.hpp.
// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lmfixedvolmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006 Klaus Spanderen

///|
/// Piecewise-constant caplet volatility model.
pub struct LmFixedVolatilityModel {
  base : LmVolatilityModelBase
  priv volatilities : @linear_algebra.QlArray
  priv start_times : Array[Double]
}

///|
pub fn LmFixedVolatilityModel::new(
  volatilities : @linear_algebra.QlArray,
  start_times : Array[Double],
) -> Self raise @base.QlError {
  @base.ql_require(start_times.length() > 1, "too few dates")
  @base.ql_require(
    volatilities.length() == start_times.length(),
    "volatility array and fixing time array have to have the same size",
  )
  for i in 1..<start_times.length() {
    @base.ql_require(
      start_times[i] > start_times[i - 1],
      "invalid time (" +
      start_times[i].to_string() +
      ", vs " +
      start_times[i - 1].to_string() +
      ")",
    )
  }
  {
    base: LmVolatilityModelBase::new(start_times.length(), 0),
    volatilities: volatilities.copy(),
    start_times: start_times.copy(),
  }
}

///|
pub impl LmVolatilityModel for LmFixedVolatilityModel with fn base(self) {
  self.base
}

///|
pub impl LmVolatilityModel for LmFixedVolatilityModel with fn generate_arguments(
  _,
) {
  ()
}

///|
fn LmFixedVolatilityModel::segment(
  self : Self,
  time : Double,
) -> Int32 raise @base.QlError {
  @base.ql_require(
    time >= self.start_times[0] &&
    time <= self.start_times[self.start_times.length() - 1],
    "invalid time given for volatility model",
  )
  lfm_upper_bound(self.start_times, self.start_times.length() - 1, time) - 1
}

///|
pub impl LmVolatilityModel for LmFixedVolatilityModel with fn volatility(
  self,
  time,
  _state,
) raise @base.QlError {
  let ti = self.segment(time)
  let result = @linear_algebra.QlArray::new(self.base.size())
  for i in ti..<self.base.size() {
    result.set(i, self.volatilities[i - ti])
  }
  result
}

///|
pub impl LmVolatilityModel for LmFixedVolatilityModel with fn volatility_at(
  self,
  i,
  time,
  _state,
) raise @base.QlError {
  let ti = self.segment(time)
  // A rate before the time segment underflows the C++ index (D0317).
  self.volatilities.get_checked(i - ti)
}
