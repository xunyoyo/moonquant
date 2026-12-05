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
  yield_base : YieldTermStructureBase
  rate : @observe.LazyObject[Double]
}

///|
pub fn FlatForward::new(
  reference_date : @time.Date,
  forward : @observe.Handle[&@quotes.Quote],
) -> FlatForward raise @base.QlError {
  let yield_base = YieldTermStructureBase::with_reference_date(
    reference_date,
    day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let rate = @observe.LazyObject::new(fn() raise {
    let value = @quotes.Quote::value(forward.get())
    @base.ql_require(value.is_finite(), "forward rate must be finite")
    value
  })
  @observe.Observable::node(rate).register_with(
    @observe.Observable::node(forward),
  )
  yield_base.term_structure().node.register_with(
    @observe.Observable::node(rate),
  )
  { reference_date, yield_base, rate, }
}

///|
pub impl @observe.Observable for FlatForward with fn node(self) {
  self.yield_base.term_structure().node
}

///|
pub impl @curvebase.TermStructure for FlatForward with fn base(self) {
  self.yield_base.term_structure()
}

///|
pub impl @curvebase.TermStructure for FlatForward with fn max_date(_) {
  @time.Date::max_date()
}

///|
pub impl YieldTermStructure for FlatForward with fn yield_base(self) {
  self.yield_base
}

///|
pub impl YieldTermStructure for FlatForward with fn discount_impl(self, time) raise @base.QlError {
  let rate = self.rate.get() catch { error => @base.ql_fail(error.to_string()) }
  @math.exp(-rate * time)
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
pub fn FlatForward::discount(
  self : FlatForward,
  date : @time.Date,
) -> Double raise @base.QlError {
  YieldTermStructure::discount(self, date)
}

///|
