// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/blackconstantvol.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2003, 2004, 2005, 2006, 2007 StatPro Italia srl

///|
/// Constant Black volatility with no time or strike dependence.
pub struct BlackConstantVol {
  priv base_ : BlackVolTermStructureBase
  priv volatility_ : @observe.Handle[&@quotes.Quote]
}

///|
fn BlackConstantVol::with_observed_quote(
  base : BlackVolTermStructureBase,
  volatility : @observe.Handle[&@quotes.Quote],
) -> BlackConstantVol raise @base.QlError {
  base.volatility_base().term_structure().node.register_with(
    @observe.Observable::node(volatility),
  )
  { base_: base, volatility_: volatility, }
}

///|
/// Creates a constant-volatility structure with a fixed reference date and a value.
pub fn BlackConstantVol::new(
  reference_date : @time.Date,
  calendar : @time.Calendar,
  volatility : Double,
  day_counter : @time.DayCounter,
) -> BlackConstantVol {
  {
    base_: BlackVolTermStructureBase::with_reference_date(
      reference_date,
      calendar~,
      day_counter~,
    ),
    volatility_: @quotes.make_quote_handle(volatility),
  }
}

///|
/// Creates a constant-volatility structure with a fixed reference date and quote handle.
pub fn BlackConstantVol::with_reference_date_quote(
  reference_date : @time.Date,
  calendar : @time.Calendar,
  volatility : @observe.Handle[&@quotes.Quote],
  day_counter : @time.DayCounter,
) -> BlackConstantVol raise @base.QlError {
  BlackConstantVol::with_observed_quote(
    BlackVolTermStructureBase::with_reference_date(
      reference_date,
      calendar~,
      day_counter~,
    ),
    volatility,
  )
}

///|
/// Creates a moving-reference-date constant-volatility structure with a value.
pub fn BlackConstantVol::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  volatility : Double,
  day_counter : @time.DayCounter,
) -> BlackConstantVol raise @base.QlError {
  {
    base_: BlackVolTermStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      day_counter~,
    ),
    volatility_: @quotes.make_quote_handle(volatility),
  }
}

///|
/// Creates a moving-reference-date constant-volatility structure with a quote handle.
pub fn BlackConstantVol::with_settlement_days_quote(
  settlement_days : Int32,
  calendar : @time.Calendar,
  volatility : @observe.Handle[&@quotes.Quote],
  day_counter : @time.DayCounter,
) -> BlackConstantVol raise @base.QlError {
  BlackConstantVol::with_observed_quote(
    BlackVolTermStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      day_counter~,
    ),
    volatility,
  )
}

///|
/// State required by the Black-volatility term-structure interfaces.
pub impl BlackVolTermStructure for BlackConstantVol with fn black_vol_base(self) {
  self.base_
}

///|
pub impl BlackVolTermStructure for BlackConstantVol with fn as_black_constant_vol(
  self,
) {
  Some(self)
}

///|
pub impl BlackVolatilityTermStructure for BlackConstantVol

///|
pub impl @observe.Observable for BlackConstantVol with fn node(self) {
  self.base_.volatility_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for BlackConstantVol with fn base(self) {
  self.base_.volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for BlackConstantVol with fn max_date(_) {
  @time.Date::max_date()
}

///|
pub impl @volatility.VolatilityTermStructure for BlackConstantVol with fn volatility_base(
  self,
) {
  self.base_.volatility_base()
}

///|
pub impl @volatility.VolatilityTermStructure for BlackConstantVol with fn min_strike(
  _,
) {
  @base.QL_MIN_REAL
}

///|
pub impl @volatility.VolatilityTermStructure for BlackConstantVol with fn max_strike(
  _,
) {
  @base.QL_MAX_REAL
}

///|
/// Returns the constant quote value through the protected C++ blackVolImpl hook.
pub impl BlackVolTermStructure for BlackConstantVol with fn black_vol_impl(
  self,
  _,
  _,
) raise @base.QlError {
  self.volatility_.get().value()
}

///|
/// Calls the concrete visitor using the typed callback mapping in K0001.
/// Use the corresponding parent trait's accept method for a base visitor.
pub fn BlackConstantVol::accept(
  self : BlackConstantVol,
  visitor : @observe.Visitor[BlackConstantVol],
) -> Unit raise {
  (visitor.visit)(self)
}
