// Ported from QuantLib v1.44 ql/experimental/inflation/yoyoptionlethelpers.hpp.
// Ported from QuantLib v1.44 ql/experimental/inflation/yoyoptionlethelpers.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Chris Kenyon

///|
pub(all) struct YoYOptionletHelperBase {
  /// State for a YoY optionlet bootstrap helper. Members mirror the C++
  /// protected members so downstream helpers can extend the state.
  bootstrap_base : @termstructures.BootstrapHelperBase
  mut notional_ : Double
  mut cap_floor_type_ : @rates_options.YoYInflationCapFloorType
  mut lag_ : @time.Period
  mut fixing_days_ : UInt32
  mut index_ : @inflation_term.YoYInflationIndex
  mut strike_ : Double
  mut n_ : Int32
  mut yoy_day_counter_ : @time.DayCounter
  mut calendar_ : @time.Calendar
  mut pricer_ : &@inflation_engine.YoYInflationCapFloorEngine
  mut yoy_cap_floor_ : @rates_options.YoYInflationCapFloor
  mut volatility_handle_ : @observe.Handle[
    &@inflation_volatility.YoYOptionletVolatilitySurface,
  ]
}

///|
/// YoY inflation optionlet helper used to bootstrap volatility curves.
pub struct YoYOptionletHelper {
  helper_base : YoYOptionletHelperBase
}

///|
priv struct YoYOptionletHelperState {
  state : @termstructures.BootstrapHelperBase
}

///|
impl @observe.Observable for YoYOptionletHelperState with fn node(self) {
  self.state.node
}

///|
impl @termstructures.BootstrapHelper for YoYOptionletHelperState with fn base(
  self,
) {
  self.state
}

///|
impl @termstructures.BootstrapHelper for YoYOptionletHelperState with fn implied_quote(
  _,
) raise @base.QlError {
  @base.ql_fail("YoY optionlet helper state does not calculate quotes")
}

///|
pub fn YoYOptionletHelper::protected_state(
  self : YoYOptionletHelper,
) -> YoYOptionletHelperBase {
  self.helper_base
}

///|
pub fn YoYOptionletHelper::new(
  price : @quotes.QuoteHandleInput,
  notional : Double,
  cap_floor_type : @rates_options.YoYInflationCapFloorType,
  lag : @time.Period,
  yoy_day_counter : @time.DayCounter,
  payment_calendar : @time.Calendar,
  fixing_days : UInt32,
  index : @inflation_term.YoYInflationIndex,
  interpolation : @inflation_term.InterpolationType,
  strike : Double,
  n : Int32,
  pricer : &@inflation_engine.YoYInflationCapFloorEngine,
) -> YoYOptionletHelper raise @base.QlError {
  let helper_state = @termstructures.BootstrapHelperBase::new(price)
  let volatility_handle : @observe.Handle[
    &@inflation_volatility.YoYOptionletVolatilitySurface,
  ] = @observe.Handle::new(@observe.Observable::node)
  let instrument = @builders.MakeYoYInflationCapFloor::new(
      cap_floor_type, index, n, payment_calendar, lag, interpolation,
    )
    .with_nominal(notional)
    .with_fixing_days(fixing_days)
    .with_payment_day_counter(yoy_day_counter)
    .with_strike(strike)
    .build()
  instrument.set_pricing_engine(pricer)
  let leg = instrument.yoyLeg()
  @base.ql_require(!leg.is_empty(), "YoY cap/floor helper has no cashflows")
  let first_cashflow = leg[0]
  let last_cashflow = leg[leg.length() - 1]
  let first_coupon = match
    @inflation_cashflows.as_inflation_coupon(first_cashflow) {
    Some(coupon) =>
      match @inflation_cashflows.InflationCoupon::as_yoy_coupon(coupon) {
        Some(yoy_coupon) => yoy_coupon
        None =>
          @base.ql_fail("first helper cashflow is not a YoY inflation coupon")
      }
    None => @base.ql_fail("first helper cashflow is not an inflation coupon")
  }
  let last_coupon = match
    @inflation_cashflows.as_inflation_coupon(last_cashflow) {
    Some(coupon) =>
      match @inflation_cashflows.InflationCoupon::as_yoy_coupon(coupon) {
        Some(yoy_coupon) => yoy_coupon
        None =>
          @base.ql_fail("last helper cashflow is not a YoY inflation coupon")
      }
    None => @base.ql_fail("last helper cashflow is not an inflation coupon")
  }
  helper_state.set_earliest_date(
    @inflation_cashflows.InflationCoupon::fixingDate(first_coupon),
  )
  helper_state.set_latest_date(
    @inflation_cashflows.InflationCoupon::fixingDate(last_coupon),
  )
  let state : YoYOptionletHelperBase = {
    bootstrap_base: helper_state,
    notional_: notional,
    cap_floor_type_: cap_floor_type,
    lag_: lag.copy(),
    fixing_days_: fixing_days,
    index_: index,
    strike_: strike,
    n_: n,
    yoy_day_counter_: yoy_day_counter,
    calendar_: payment_calendar,
    pricer_: pricer,
    yoy_cap_floor_: instrument,
    volatility_handle_: volatility_handle,
  }
  { helper_base: state, }
}

///|
pub fn YoYOptionletHelper::impliedQuote(
  self : YoYOptionletHelper,
) -> Double raise @base.QlError {
  @valuation.Instrument::deep_update(self.helper_base.yoy_cap_floor_)
  @base.ql_wrap(() => {
    @valuation.Instrument::npv(self.helper_base.yoy_cap_floor_)
  })
}

///|
pub fn YoYOptionletHelper::setTermStructure(
  self : YoYOptionletHelper,
  surface : &@inflation_volatility.YoYOptionletVolatilitySurface?,
) -> Unit raise @base.QlError {
  let surface = match surface {
    Some(value) => value
    None => @base.ql_fail("null term structure given")
  }
  let term_structure : &@curvebase.TermStructure = surface
  @termstructures.BootstrapHelper::set_term_structure(
    YoYOptionletHelperState::{ state: self.helper_base.bootstrap_base, },
    Some(term_structure),
  )
  let volatility_handle : @observe.Handle[
    &@inflation_volatility.YoYOptionletVolatilitySurface,
  ] = @observe.Handle::new(@observe.Observable::node)
  volatility_handle.link_to(Some(surface), register_as_observer=false)
  self.helper_base.volatility_handle_ = volatility_handle
  @inflation_engine.YoYInflationCapFloorEngine::setVolatility(
    self.helper_base.pricer_,
    self.helper_base.volatility_handle_,
  )
}

///|
pub impl @observe.Observable for YoYOptionletHelper with fn node(self) {
  self.helper_base.bootstrap_base.node
}

///|
pub impl @termstructures.BootstrapHelper for YoYOptionletHelper with fn base(
  self,
) {
  self.helper_base.bootstrap_base
}

///|
pub impl @termstructures.BootstrapHelper for YoYOptionletHelper with fn implied_quote(
  self,
) raise {
  YoYOptionletHelper::impliedQuote(self)
}

///|
pub impl @termstructures.BootstrapHelper for YoYOptionletHelper with fn set_term_structure(
  self,
  term_structure,
) raise {
  let structure = match term_structure {
    Some(value) => value
    None => @base.ql_fail("null term structure given")
  }
  let surface = match
    @inflation_volatility.as_yoy_optionlet_volatility_surface(structure) {
    Some(value) => value
    None =>
      @base.ql_fail("term structure is not a YoY optionlet volatility surface")
  }
  YoYOptionletHelper::setTermStructure(self, Some(surface))
}
