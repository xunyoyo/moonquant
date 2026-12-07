// Ported from QuantLib v1.44 ql/models/marketmodels/curvestate.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/curvestate.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007 Ferdinando Ametrano
// Copyright (C) 2006, 2007 Mark Joshi

///|
pub struct CurveStateBase {
  number_of_rates : Int32
  rate_times : Array[Double]
  rate_taus : Array[Double]
}

///|
pub fn CurveStateBase::new(
  rate_times : ArrayView[Double],
) -> Self raise @base.QlError {
  let times = rate_times.to_owned()
  let n = if times.length() == 0 { 0 } else { times.length() - 1 }
  let taus = Array::make(n, 0.0)
  checkIncreasingTimesAndCalculateTaus(times, taus)
  { number_of_rates: n, rate_times: times, rate_taus: taus, }
}

///|
pub fn CurveStateBase::number_of_rates(self : Self) -> Int32 {
  self.number_of_rates
}

///|
pub fn CurveStateBase::rate_times(self : Self) -> Array[Double] {
  // C++ returns const references. Return copies so callers cannot mutate state, per K0033.
  self.rate_times.copy()
}

///|
pub fn CurveStateBase::rate_taus(self : Self) -> Array[Double] {
  self.rate_taus.copy()
}

///|
pub fn CurveStateBase::swap_rate(
  self : Self,
  state : &CurveState,
  begin : Int32,
  end : Int32,
) -> Double raise @base.QlError {
  @base.ql_require(end > begin, "empty range specified")
  @base.ql_require(
    begin >= 0 && end <= self.number_of_rates,
    "taus/end mismatch",
  )
  let mut sum = 0.0
  for i in begin..<end {
    sum += self.rate_taus[i] * state.discount_ratio(i + 1, self.number_of_rates)
  }
  (
    state.discount_ratio(begin, self.number_of_rates) -
    state.discount_ratio(end, self.number_of_rates)
  ) /
  sum
}

///|
pub(open) trait CurveState {
  fn base(Self) -> CurveStateBase
  fn discount_ratio(Self, Int32, Int32) -> Double raise @base.QlError
  fn forward_rate(Self, Int32) -> Double raise @base.QlError
  fn coterminal_swap_annuity(Self, Int32, Int32) -> Double raise @base.QlError
  fn coterminal_swap_rate(Self, Int32) -> Double raise @base.QlError
  fn cm_swap_annuity(Self, Int32, Int32, Int32) -> Double raise @base.QlError
  fn cm_swap_rate(Self, Int32, Int32) -> Double raise @base.QlError
  fn forward_rates(Self) -> Array[Double]
  fn coterminal_swap_rates(Self) -> Array[Double]
  fn cm_swap_rates(Self, Int32) -> Array[Double]
  fn clone(Self) -> &CurveState
  fn number_of_rates(Self) -> Int32 = _
  fn rate_times(Self) -> Array[Double] = _
  fn rate_taus(Self) -> Array[Double] = _
  fn swap_rate(Self, Int32, Int32) -> Double raise @base.QlError = _
}

///|
impl CurveState with fn number_of_rates(self) {
  CurveStateBase::number_of_rates(self.base())
}

///|
impl CurveState with fn rate_times(self) {
  CurveStateBase::rate_times(self.base())
}

///|
impl CurveState with fn rate_taus(self) {
  CurveStateBase::rate_taus(self.base())
}

///|
impl CurveState with fn swap_rate(self, begin, end) raise @base.QlError {
  CurveStateBase::swap_rate(self.base(), self, begin, end)
}

///|
pub fn forwardsFromDiscountRatios(
  first_valid_index : Int32,
  ds : ArrayView[Double],
  taus : ArrayView[Double],
  fwds : Array[Double],
) -> Unit raise @base.QlError {
  @base.ql_require(taus.length() == fwds.length(), "taus.size()!=fwds.size()")
  @base.ql_require(ds.length() == fwds.length() + 1, "ds.size()!=fwds.size()+1")
  @base.ql_require(
    first_valid_index >= 0 && first_valid_index <= fwds.length(),
    "firstValidIndex is outside forward-rate range",
  )
  for i in first_valid_index..<fwds.length() {
    fwds[i] = (ds[i] - ds[i + 1]) / (ds[i + 1] * taus[i])
  }
}

///|
pub fn coterminalFromDiscountRatios(
  first_valid_index : Int32,
  discount_factors : ArrayView[Double],
  taus : ArrayView[Double],
  cot_swap_rates : Array[Double],
  cot_swap_annuities : Array[Double],
) -> Unit raise @base.QlError {
  let n = cot_swap_rates.length()
  @base.ql_require(n > 0, "at least one coterminal rate is required")
  @base.ql_require(taus.length() == n, "taus.size()!=cotSwapRates.size()")
  @base.ql_require(
    cot_swap_annuities.length() == n,
    "cotSwapAnnuities.size()!=cotSwapRates.size()",
  )
  @base.ql_require(
    discount_factors.length() == n + 1,
    "discountFactors.size()!=cotSwapRates.size()+1",
  )
  @base.ql_require(
    first_valid_index >= 0 && first_valid_index <= n,
    "firstValidIndex is outside coterminal-rate range",
  )
  cot_swap_annuities[n - 1] = taus[n - 1] * discount_factors[n]
  cot_swap_rates[n - 1] = (discount_factors[n - 1] - discount_factors[n]) /
    cot_swap_annuities[n - 1]
  for i in (first_valid_index + 1)..<n {
    let index = n - 1 - (i - first_valid_index - 1)
    cot_swap_annuities[index - 1] = cot_swap_annuities[index] +
      taus[index - 1] * discount_factors[index]
    cot_swap_rates[index - 1] = (
        discount_factors[index - 1] - discount_factors[n]
      ) /
      cot_swap_annuities[index - 1]
  }
}

///|
pub fn constantMaturityFromDiscountRatios(
  spanning_forwards : Int32,
  first_valid_index : Int32,
  ds : ArrayView[Double],
  taus : ArrayView[Double],
  const_mat_swap_rates : Array[Double],
  const_mat_swap_annuities : Array[Double],
) -> Unit raise @base.QlError {
  let n = const_mat_swap_rates.length()
  @base.ql_require(taus.length() == n, "taus.size()!=nConstMatSwapRates")
  @base.ql_require(
    const_mat_swap_annuities.length() == n,
    "constMatSwapAnnuities.size()!=nConstMatSwapRates",
  )
  @base.ql_require(ds.length() == n + 1, "ds.size()!=nConstMatSwapRates+1")
  @base.ql_require(
    first_valid_index >= 0 && first_valid_index < n,
    "firstValidIndex is outside constant-maturity-rate range",
  )
  @base.ql_require(
    spanning_forwards >= 0,
    "spanningForwards must not be negative",
  )
  const_mat_swap_annuities[first_valid_index] = 0.0
  let mut last_index = if first_valid_index + spanning_forwards < n {
    first_valid_index + spanning_forwards
  } else {
    n
  }
  for i in first_valid_index..<last_index {
    const_mat_swap_annuities[first_valid_index] += taus[i] * ds[i + 1]
  }
  const_mat_swap_rates[first_valid_index] = (
      ds[first_valid_index] - ds[last_index]
    ) /
    const_mat_swap_annuities[first_valid_index]
  let mut old_last_index = last_index
  for i in (first_valid_index + 1)..<n {
    last_index = if i + spanning_forwards < n {
      i + spanning_forwards
    } else {
      n
    }
    const_mat_swap_annuities[i] = const_mat_swap_annuities[i - 1] -
      taus[i - 1] * ds[i]
    if last_index != old_last_index {
      const_mat_swap_annuities[i] += taus[last_index - 1] * ds[last_index]
    }
    const_mat_swap_rates[i] = (ds[i] - ds[last_index]) /
      const_mat_swap_annuities[i]
    old_last_index = last_index
  }
}
