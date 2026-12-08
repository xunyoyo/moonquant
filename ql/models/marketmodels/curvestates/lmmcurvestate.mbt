// Ported from QuantLib v1.44 ql/models/marketmodels/curvestates/lmmcurvestate.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/curvestates/lmmcurvestate.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007 Ferdinando Ametrano
// Copyright (C) 2006 Marco Bianchetti
// Copyright (C) 2006 Cristina Duminuco
// Copyright (C) 2006 Giorgio Facchinetti
// Copyright (C) 2006, 2007 Mark Joshi

///|
priv struct SwapRates {
  rates : Array[Double]
  annuities : Array[Double]
}

///|
fn SwapRates::new(n : Int32, last_tau : Double) -> Self {
  { rates: Array::make(n, 0.0), annuities: Array::make(n, last_tau), }
}

///|
fn SwapRates::copy(self : Self) -> Self {
  { rates: self.rates.copy(), annuities: self.annuities.copy(), }
}

///|
/// Discount ratios and rate buffers used by the three curve states.
priv struct CurveStateData {
  grid : @marketmodels.CurveStateBase
  taus : Array[Double]
  mut first : Int32
  discounts : Array[Double]
  forwards : Array[Double]
  coterminal : SwapRates
  cms : SwapRates
}

///|
fn CurveStateData::new(
  rate_times : ArrayView[Double],
) -> Self raise @base.QlError {
  let grid = @marketmodels.CurveStateBase::new(rate_times)
  let n = grid.number_of_rates()
  let taus = grid.rate_taus()
  let last_tau = taus[n - 1]
  {
    grid,
    taus,
    first: n,
    discounts: Array::make(n + 1, 1.0),
    forwards: Array::make(n, 0.0),
    coterminal: SwapRates::new(n, last_tau),
    cms: SwapRates::new(n, last_tau),
  }
}

///|
fn CurveStateData::copy(self : Self) -> Self {
  {
    ..self,
    discounts: self.discounts.copy(),
    forwards: self.forwards.copy(),
    coterminal: self.coterminal.copy(),
    cms: self.cms.copy(),
  }
}

///|
fn CurveStateData::size(self : Self) -> Int32 {
  self.taus.length()
}

///|
fn require_first_valid_index(
  first : Int32,
  n : Int32,
  advertised_limit : Int32,
) -> Unit raise @base.QlError {
  @base.ql_require(
    first >= 0 && first < n,
    "first valid index must be less than \{advertised_limit}: \{first} not allowed",
  )
}

///|
fn CurveStateData::set_rates(
  self : Self,
  rates : ArrayView[Double],
  first : Int32,
  destination : Array[Double],
) -> Unit raise @base.QlError {
  let n = self.size()
  @base.ql_require(
    rates.length() == n,
    "rates mismatch: \{n} required, \{rates.length()} provided",
  )
  require_first_valid_index(first, n, n)
  self.first = first
  for i in first..<n {
    destination[i] = rates[i]
  }
}

///|
fn CurveStateData::require_initialized(self : Self) -> Unit raise @base.QlError {
  @base.ql_require(self.first < self.size(), "curve state not initialized yet")
}

///|
fn CurveStateData::require_rate_index(
  self : Self,
  i : Int32,
) -> Unit raise @base.QlError {
  // QuantLib's inclusive upper check precedes access to a vector of n rates.
  @base.ql_require(i >= self.first && i < self.size(), "invalid index")
}

///|
fn CurveStateData::require_numeraire(
  self : Self,
  numeraire : Int32,
) -> Unit raise @base.QlError {
  @base.ql_require(
    numeraire >= self.first && numeraire <= self.size(),
    "invalid numeraire",
  )
}

///|
fn CurveStateData::discount_ratio(
  self : Self,
  i : Int32,
  j : Int32,
) -> Double raise @base.QlError {
  self.require_initialized()
  @base.ql_require(
    i.min(j) >= self.first && i.max(j) <= self.size(),
    "invalid index",
  )
  self.discounts[i] / self.discounts[j]
}

///|
fn CurveStateData::calculate_forwards(self : Self) -> Unit raise @base.QlError {
  @marketmodels.forwardsFromDiscountRatios(
    self.first,
    self.discounts,
    self.taus,
    self.forwards,
  )
}

///|
fn CurveStateData::calculate_coterminal(
  self : Self,
) -> Unit raise @base.QlError {
  @marketmodels.coterminalFromDiscountRatios(
    self.first,
    self.discounts,
    self.taus,
    self.coterminal.rates,
    self.coterminal.annuities,
  )
}

///|
fn CurveStateData::calculate_cms(
  self : Self,
  spanning_forwards : Int32,
  swaps : SwapRates,
) -> Unit raise @base.QlError {
  // Maturities beyond the last rate time are capped by the original formula.
  @marketmodels.constantMaturityFromDiscountRatios(
    spanning_forwards.min(self.size()),
    self.first,
    self.discounts,
    self.taus,
    swaps.rates,
    swaps.annuities,
  )
}

///|
pub struct LMMCurveState {
  priv data : CurveStateData
  priv mut first_coterminal_annuity_computed : Int32
}

///|
pub fn LMMCurveState::new(
  rate_times : ArrayView[Double],
) -> Self raise @base.QlError {
  let data = CurveStateData::new(rate_times)
  { data, first_coterminal_annuity_computed: data.size(), }
}

///|
pub fn LMMCurveState::set_on_forward_rates(
  self : Self,
  rates : ArrayView[Double],
  first_valid_index~ : Int32 = 0,
) -> Unit raise @base.QlError {
  let data = self.data
  data.set_rates(rates, first_valid_index, data.forwards)
  let n = data.size()
  for i in first_valid_index..<n {
    data.discounts[i + 1] = data.discounts[i] /
      (1.0 + data.forwards[i] * data.taus[i])
  }
  self.first_coterminal_annuity_computed = n
}

///|
pub fn LMMCurveState::set_on_discount_ratios(
  self : Self,
  discount_ratios : ArrayView[Double],
  first_valid_index~ : Int32 = 0,
) -> Unit raise @base.QlError {
  let data = self.data
  let n = data.size()
  @base.ql_require(
    discount_ratios.length() == n + 1,
    "too many discount ratios: \{n + 1} required, \{discount_ratios.length()} provided",
  )
  require_first_valid_index(first_valid_index, n, n + 1)
  data.first = first_valid_index
  for i in first_valid_index..<=n {
    data.discounts[i] = discount_ratios[i]
  }
  for i in first_valid_index..<n {
    data.forwards[i] = (data.discounts[i] / data.discounts[i + 1] - 1.0) /
      data.taus[i]
  }
  self.first_coterminal_annuity_computed = n
}

///|
pub impl @marketmodels.CurveState for LMMCurveState with fn base(self) {
  self.data.grid
}

///|
pub impl @marketmodels.CurveState for LMMCurveState with fn discount_ratio(
  self,
  i,
  j,
) raise @base.QlError {
  self.data.discount_ratio(i, j)
}

///|
pub impl @marketmodels.CurveState for LMMCurveState with fn forward_rate(
  self,
  i,
) raise @base.QlError {
  self.data.require_initialized()
  self.data.require_rate_index(i)
  self.data.forwards[i]
}

///|
pub impl @marketmodels.CurveState for LMMCurveState with fn coterminal_swap_annuity(
  self,
  numeraire,
  i,
) raise @base.QlError {
  let data = self.data
  data.require_initialized()
  data.require_numeraire(numeraire)
  data.require_rate_index(i)
  let annuities = data.coterminal.annuities
  if self.first_coterminal_annuity_computed <= i {
    return annuities[i] / data.discounts[numeraire]
  }
  let n = data.size()
  if self.first_coterminal_annuity_computed == n {
    annuities[n - 1] = data.taus[n - 1] * data.discounts[n]
    self.first_coterminal_annuity_computed = n - 1
  }
  for j = self.first_coterminal_annuity_computed - 1; j >= i; j = j - 1 {
    annuities[j] = annuities[j + 1] + data.taus[j] * data.discounts[j + 1]
  }
  self.first_coterminal_annuity_computed = i
  annuities[i] / data.discounts[numeraire]
}

///|
pub impl @marketmodels.CurveState for LMMCurveState with fn coterminal_swap_rate(
  self,
  i,
) raise @base.QlError {
  let data = self.data
  data.require_initialized()
  data.require_rate_index(i)
  let n = data.size()
  (data.discounts[i] / data.discounts[n] - 1.0) /
  @marketmodels.CurveState::coterminal_swap_annuity(self, n, i)
}

///|
pub impl @marketmodels.CurveState for LMMCurveState with fn cm_swap_annuity(
  self,
  numeraire,
  i,
  spanning_forwards,
) raise @base.QlError {
  let data = self.data
  data.require_initialized()
  data.require_numeraire(numeraire)
  data.require_rate_index(i)
  data.calculate_cms(spanning_forwards, data.cms)
  data.cms.annuities[i] / data.discounts[numeraire]
}

///|
pub impl @marketmodels.CurveState for LMMCurveState with fn cm_swap_rate(
  self,
  i,
  spanning_forwards,
) raise @base.QlError {
  let data = self.data
  data.require_initialized()
  data.require_rate_index(i)
  data.calculate_cms(spanning_forwards, data.cms)
  data.cms.rates[i]
}

///|
/// The three checked accessors return copies of QuantLib's const references
/// (K0033). Their trait slots use the precondition mapping in D0225, D0226, K0057.
/// QuantLib lmmcurvestate.cpp:178 checks initialization with QL_REQUIRE.
pub fn LMMCurveState::forward_rates_checked(
  self : Self,
) -> Array[Double] raise @base.QlError {
  self.data.require_initialized()
  self.data.forwards.copy()
}

///|
/// QuantLib lmmcurvestate.cpp:183 checks initialization with QL_REQUIRE.
pub fn LMMCurveState::coterminal_swap_rates_checked(
  self : Self,
) -> Array[Double] raise @base.QlError {
  self.data.require_initialized()
  self.data.calculate_coterminal()
  self.data.coterminal.rates.copy()
}

///|
/// QuantLib lmmcurvestate.cpp:191 checks initialization with QL_REQUIRE.
pub fn LMMCurveState::cm_swap_rates_checked(
  self : Self,
  spanning_forwards : Int32,
) -> Array[Double] raise @base.QlError {
  let data = self.data
  data.require_initialized()
  data.calculate_cms(spanning_forwards, data.cms)
  data.cms.rates.copy()
}

///|
pub impl @marketmodels.CurveState for LMMCurveState with fn forward_rates(self) {
  self.forward_rates_checked() catch {
    error => abort(error.message())
  }
}

///|
pub impl @marketmodels.CurveState for LMMCurveState with fn coterminal_swap_rates(
  self,
) {
  self.coterminal_swap_rates_checked() catch {
    error => abort(error.message())
  }
}

///|
pub impl @marketmodels.CurveState for LMMCurveState with fn cm_swap_rates(
  self,
  spanning_forwards,
) {
  self.cm_swap_rates_checked(spanning_forwards) catch {
    error => abort(error.message())
  }
}

///|
pub impl @marketmodels.CurveState for LMMCurveState with fn clone(self) {
  let clone : LMMCurveState = { ..self, data: self.data.copy(), }
  clone
}

///|
pub extend LMMCurveState with @marketmodels.CurveState::{
  discount_ratio,
  forward_rate,
  coterminal_swap_annuity,
  coterminal_swap_rate,
  cm_swap_annuity,
  cm_swap_rate,
  forward_rates,
  coterminal_swap_rates,
  cm_swap_rates,
  clone,
  number_of_rates,
  rate_times,
  rate_taus,
  swap_rate,
}
