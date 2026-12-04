// Ported from QuantLib v1.44 `ql/termstructures/yield/flatforward.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2007 StatPro Italia srl
//
// Ported from QuantLib v1.44 `ql/time/daycounters/actual365fixed.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2004 Ferdinando Ametrano
// Copyright (C) 2013 BGC Partners L.P.

///|
struct FlatForward {
  reference_date : @time.Date
  rate : @observe.LazyObject[Double]
}

///|
pub fn FlatForward::new(
  reference_date : @time.Date,
  forward : @observe.Handle[&@quotes.Quote],
) -> FlatForward raise @base.QlError {
  let rate = @observe.LazyObject::new(fn() raise {
    let value = @quotes.Quote::value(forward.get())
    @base.ql_require(value.is_finite(), "forward rate must be finite")
    value
  })
  @observe.Observable::node(rate).register_with(
    @observe.Observable::node(forward),
  )
  { reference_date, rate, }
}

///|
pub impl @observe.Observable for FlatForward with fn node(self) {
  @observe.Observable::node(self.rate)
}

///|
pub fn FlatForward::calculation_count(self : FlatForward) -> UInt64 {
  self.rate.calculation_count()
}

///|
pub fn FlatForward::time_from_reference(
  self : FlatForward,
  date : @time.Date,
) -> Double {
  date.days_since(self.reference_date).to_double() / 365.0
}

///|
/// Discounts using continuous compounding and Actual/365 (Fixed).
pub fn FlatForward::discount(
  self : FlatForward,
  date : @time.Date,
) -> Double raise {
  let time = self.time_from_reference(date)
  @base.ql_require(time >= 0.0, "discount date precedes the reference date")
  @math.exp(-self.rate.get() * time)
}
