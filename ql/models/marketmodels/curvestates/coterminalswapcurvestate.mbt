// Ported from QuantLib v1.44 ql/models/marketmodels/curvestates/coterminalswapcurvestate.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/curvestates/coterminalswapcurvestate.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007 Ferdinando Ametrano
// Copyright (C) 2006, 2007 Mark Joshi
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Marco Bianchetti
// Copyright (C) 2007 Cristina Duminuco

///|
pub struct CoterminalSwapCurveState {
  priv data : CurveStateData
}

///|
pub fn CoterminalSwapCurveState::new(
  rate_times : ArrayView[Double],
) -> Self raise @base.QlError {
  { data: CurveStateData::new(rate_times), }
}

///|
pub fn CoterminalSwapCurveState::set_on_coterminal_swap_rates(
  self : Self,
  rates : ArrayView[Double],
  first_valid_index~ : Int32 = 0,
) -> Unit raise @base.QlError {
  let data = self.data
  let coterminal = data.coterminal
  data.set_rates(rates, first_valid_index, coterminal.rates)
  let last = data.size() - 1
  coterminal.annuities[last] = data.taus[last]
  for i = last; i > first_valid_index; i = i - 1 {
    data.discounts[i] = 1.0 + coterminal.rates[i] * coterminal.annuities[i]
    coterminal.annuities[i - 1] = coterminal.annuities[i] +
      data.taus[i - 1] * data.discounts[i]
  }
  data.discounts[first_valid_index] = 1.0 +
    coterminal.rates[first_valid_index] *
    coterminal.annuities[first_valid_index]
}

///|
pub impl @marketmodels.CurveState for CoterminalSwapCurveState with fn base(
  self,
) {
  self.data.grid
}

///|
pub impl @marketmodels.CurveState for CoterminalSwapCurveState with fn discount_ratio(
  self,
  i,
  j,
) raise @base.QlError {
  self.data.discount_ratio(i, j)
}

///|
pub impl @marketmodels.CurveState for CoterminalSwapCurveState with fn forward_rate(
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
pub impl @marketmodels.CurveState for CoterminalSwapCurveState with fn coterminal_swap_annuity(
  self,
  numeraire,
  i,
) raise @base.QlError {
  let data = self.data
  data.require_initialized()
  data.require_numeraire(numeraire)
  data.require_rate_index(i)
  data.coterminal.annuities[i] / data.discounts[numeraire]
}

///|
pub impl @marketmodels.CurveState for CoterminalSwapCurveState with fn coterminal_swap_rate(
  self,
  i,
) raise @base.QlError {
  self.data.require_initialized()
  self.data.require_rate_index(i)
  self.data.coterminal.rates[i]
}

///|
pub impl @marketmodels.CurveState for CoterminalSwapCurveState with fn cm_swap_annuity(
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
pub impl @marketmodels.CurveState for CoterminalSwapCurveState with fn cm_swap_rate(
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
/// QuantLib coterminalswapcurvestate.cpp:125 checks initialization with QL_REQUIRE.
pub fn CoterminalSwapCurveState::forward_rates_checked(
  self : Self,
) -> Array[Double] raise @base.QlError {
  self.data.require_initialized()
  self.data.calculate_forwards()
  self.data.forwards.copy()
}

///|
/// QuantLib coterminalswapcurvestate.cpp:131 checks initialization with QL_REQUIRE.
pub fn CoterminalSwapCurveState::coterminal_swap_rates_checked(
  self : Self,
) -> Array[Double] raise @base.QlError {
  self.data.require_initialized()
  self.data.coterminal.rates.copy()
}

///|
/// QuantLib coterminalswapcurvestate.cpp:136 checks initialization with QL_REQUIRE.
pub fn CoterminalSwapCurveState::cm_swap_rates_checked(
  self : Self,
  spanning_forwards : Int32,
) -> Array[Double] raise @base.QlError {
  let data = self.data
  data.require_initialized()
  data.calculate_cms(spanning_forwards, data.cms)
  data.cms.rates.copy()
}

///|
pub impl @marketmodels.CurveState for CoterminalSwapCurveState with fn forward_rates(
  self,
) {
  self.forward_rates_checked() catch {
    error => abort(error.message())
  }
}

///|
pub impl @marketmodels.CurveState for CoterminalSwapCurveState with fn coterminal_swap_rates(
  self,
) {
  self.coterminal_swap_rates_checked() catch {
    error => abort(error.message())
  }
}

///|
pub impl @marketmodels.CurveState for CoterminalSwapCurveState with fn cm_swap_rates(
  self,
  spanning_forwards,
) {
  self.cm_swap_rates_checked(spanning_forwards) catch {
    error => abort(error.message())
  }
}

///|
pub impl @marketmodels.CurveState for CoterminalSwapCurveState with fn clone(
  self,
) {
  let clone : CoterminalSwapCurveState = { data: self.data.copy(), }
  clone
}

///|
pub extend CoterminalSwapCurveState with @marketmodels.CurveState::{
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
