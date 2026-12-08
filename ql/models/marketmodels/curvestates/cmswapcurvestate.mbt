// Ported from QuantLib v1.44 ql/models/marketmodels/curvestates/cmswapcurvestate.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/curvestates/cmswapcurvestate.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007 Ferdinando Ametrano
// Copyright (C) 2007 François du Vignaud
// Copyright (C) 2006, 2007 Mark Joshi

///|
pub struct CMSwapCurveState {
  priv data : CurveStateData
  priv spanning_forwards : Int32
  priv irregular_cms : SwapRates
}

///|
pub fn CMSwapCurveState::new(
  rate_times : ArrayView[Double],
  spanning_forwards : Int32,
) -> Self raise @base.QlError {
  let data = CurveStateData::new(rate_times)
  @base.ql_require(
    spanning_forwards >= 0,
    "spanningForwards must not be negative",
  )
  let n = data.size()
  {
    data,
    spanning_forwards,
    irregular_cms: SwapRates::new(n, data.taus[n - 1]),
  }
}

///|
pub fn CMSwapCurveState::set_on_cm_swap_rates(
  self : Self,
  rates : ArrayView[Double],
  first_valid_index~ : Int32 = 0,
) -> Unit raise @base.QlError {
  let data = self.data
  let cms = data.cms
  data.set_rates(rates, first_valid_index, cms.rates)
  let n = data.size()
  let span = self.spanning_forwards
  let mut old_annuity_end = n
  for i = n - 1; i > first_valid_index; i = i - 1 {
    // Formula 6.1 of Joshi and Liesch. Cap the span before adding to the index.
    let end = i + span.min(n - i)
    let annuity_end = i + (span - 1).min(n - i)
    data.discounts[i] = data.discounts[end] + cms.rates[i] * cms.annuities[i]
    cms.annuities[i - 1] = cms.annuities[i] +
      data.discounts[i] * data.taus[i - 1]
    if annuity_end < old_annuity_end {
      cms.annuities[i - 1] -= data.discounts[old_annuity_end] *
        data.taus[old_annuity_end - 1]
    }
    old_annuity_end = annuity_end
  }
  let first = first_valid_index
  let end = first + span.min(n - first)
  data.discounts[first] = data.discounts[end] +
    cms.rates[first] * cms.annuities[first]
}

///|
fn CMSwapCurveState::swaps_for_span(
  self : Self,
  spanning_forwards : Int32,
) -> SwapRates raise @base.QlError {
  if spanning_forwards == self.spanning_forwards {
    self.data.cms
  } else {
    self.data.calculate_cms(spanning_forwards, self.irregular_cms)
    self.irregular_cms
  }
}

///|
pub impl @marketmodels.CurveState for CMSwapCurveState with fn base(self) {
  self.data.grid
}

///|
pub impl @marketmodels.CurveState for CMSwapCurveState with fn discount_ratio(
  self,
  i,
  j,
) raise @base.QlError {
  self.data.discount_ratio(i, j)
}

///|
pub impl @marketmodels.CurveState for CMSwapCurveState with fn forward_rate(
  self,
  i,
) raise @base.QlError {
  let data = self.data
  data.require_initialized()
  data.require_rate_index(i)
  data.calculate_forwards()
  data.forwards[i]
}

///|
pub impl @marketmodels.CurveState for CMSwapCurveState with fn coterminal_swap_annuity(
  self,
  numeraire,
  i,
) raise @base.QlError {
  let data = self.data
  data.require_initialized()
  data.require_numeraire(numeraire)
  data.require_rate_index(i)
  data.calculate_coterminal()
  data.coterminal.annuities[i] / data.discounts[numeraire]
}

///|
pub impl @marketmodels.CurveState for CMSwapCurveState with fn coterminal_swap_rate(
  self,
  i,
) raise @base.QlError {
  let data = self.data
  data.require_initialized()
  data.require_rate_index(i)
  data.calculate_coterminal()
  data.coterminal.rates[i]
}

///|
pub impl @marketmodels.CurveState for CMSwapCurveState with fn cm_swap_annuity(
  self,
  numeraire,
  i,
  spanning_forwards,
) raise @base.QlError {
  let data = self.data
  data.require_initialized()
  data.require_numeraire(numeraire)
  data.require_rate_index(i)
  let swaps = self.swaps_for_span(spanning_forwards)
  swaps.annuities[i] / data.discounts[numeraire]
}

///|
pub impl @marketmodels.CurveState for CMSwapCurveState with fn cm_swap_rate(
  self,
  i,
  spanning_forwards,
) raise @base.QlError {
  self.data.require_initialized()
  self.data.require_rate_index(i)
  self.swaps_for_span(spanning_forwards).rates[i]
}

///|
/// The three checked accessors return copies of QuantLib's const references
/// (K0033). Their trait slots use the precondition mapping in D0225, D0226, K0057.
/// QuantLib cmswapcurvestate.cpp:156 checks initialization with QL_REQUIRE.
pub fn CMSwapCurveState::forward_rates_checked(
  self : Self,
) -> Array[Double] raise @base.QlError {
  self.data.require_initialized()
  self.data.calculate_forwards()
  self.data.forwards.copy()
}

///|
/// QuantLib cmswapcurvestate.cpp:162 checks initialization with QL_REQUIRE.
pub fn CMSwapCurveState::coterminal_swap_rates_checked(
  self : Self,
) -> Array[Double] raise @base.QlError {
  self.data.require_initialized()
  self.data.calculate_coterminal()
  self.data.coterminal.rates.copy()
}

///|
/// QuantLib cmswapcurvestate.cpp:170 checks initialization with QL_REQUIRE.
pub fn CMSwapCurveState::cm_swap_rates_checked(
  self : Self,
  spanning_forwards : Int32,
) -> Array[Double] raise @base.QlError {
  self.data.require_initialized()
  self.swaps_for_span(spanning_forwards).rates.copy()
}

///|
pub impl @marketmodels.CurveState for CMSwapCurveState with fn forward_rates(
  self,
) {
  self.forward_rates_checked() catch {
    error => abort(error.message())
  }
}

///|
pub impl @marketmodels.CurveState for CMSwapCurveState with fn coterminal_swap_rates(
  self,
) {
  self.coterminal_swap_rates_checked() catch {
    error => abort(error.message())
  }
}

///|
pub impl @marketmodels.CurveState for CMSwapCurveState with fn cm_swap_rates(
  self,
  spanning_forwards,
) {
  self.cm_swap_rates_checked(spanning_forwards) catch {
    error => abort(error.message())
  }
}

///|
pub impl @marketmodels.CurveState for CMSwapCurveState with fn clone(self) {
  let clone : CMSwapCurveState = {
    ..self,
    data: self.data.copy(),
    irregular_cms: self.irregular_cms.copy(),
  }
  clone
}

///|
pub extend CMSwapCurveState with @marketmodels.CurveState::{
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
