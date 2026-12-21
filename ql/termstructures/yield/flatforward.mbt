// Ported from QuantLib v1.44 ql/termstructures/yield/flatforward.hpp.
// Ported from QuantLib v1.44 ql/termstructures/yield/flatforward.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2007 StatPro Italia srl

///|
struct FlatForward {
  reference_date : @time.Date
  yield_base : YieldTermStructureBase
  rate : @observe.LazyObject[@curvebase.InterestRate]
  compounding_ : @curvebase.Compounding
  frequency_ : @time.Frequency
}

///|
pub fn FlatForward::new(
  reference_date : @time.Date,
  forward : @observe.Handle[&@quotes.Quote],
  day_counter? : @time.DayCounter,
  compounding~ : @curvebase.Compounding = @curvebase.Continuous,
  frequency~ : @time.Frequency = @time.Annual,
) -> FlatForward raise @base.QlError {
  let base = YieldTermStructureBase::with_reference_date(
    reference_date,
    day_counter=day_counter.unwrap_or(
      @daycounters.Actual365Fixed::new().to_day_counter(),
    ),
  )
  make_flat_forward(
    reference_date,
    base,
    forward,
    compounding,
    frequency,
    observe_forward=true,
    require_finite=day_counter is None,
  )
}

///|
pub fn FlatForward::with_rate(
  reference_date : @time.Date,
  forward : Double,
  day_counter : @time.DayCounter,
  compounding~ : @curvebase.Compounding = @curvebase.Continuous,
  frequency~ : @time.Frequency = @time.Annual,
) -> FlatForward raise @base.QlError {
  let base = YieldTermStructureBase::with_reference_date(
    reference_date,
    day_counter~,
  )
  make_flat_forward(
    reference_date,
    base,
    @quotes.make_quote_handle(forward),
    compounding,
    frequency,
    observe_forward=false,
  )
}

///|
pub fn FlatForward::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  forward : @observe.Handle[&@quotes.Quote],
  day_counter : @time.DayCounter,
  compounding~ : @curvebase.Compounding = @curvebase.Continuous,
  frequency~ : @time.Frequency = @time.Annual,
) -> FlatForward raise @base.QlError {
  let base = YieldTermStructureBase::with_settlement_days(
    settlement_days,
    calendar,
    day_counter~,
  )
  let evaluation_date = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @base.ql_fail("evaluation date not set")
  }
  let reference_date = calendar.advance(
    evaluation_date,
    settlement_days,
    @time.Days,
  )
  make_flat_forward(
    reference_date,
    base,
    forward,
    compounding,
    frequency,
    observe_forward=true,
  )
}

///|
pub fn FlatForward::with_settlement_days_rate(
  settlement_days : Int32,
  calendar : @time.Calendar,
  forward : Double,
  day_counter : @time.DayCounter,
  compounding~ : @curvebase.Compounding = @curvebase.Continuous,
  frequency~ : @time.Frequency = @time.Annual,
) -> FlatForward raise @base.QlError {
  let base = YieldTermStructureBase::with_settlement_days(
    settlement_days,
    calendar,
    day_counter~,
  )
  let evaluation_date = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @base.ql_fail("evaluation date not set")
  }
  let reference_date = calendar.advance(
    evaluation_date,
    settlement_days,
    @time.Days,
  )
  make_flat_forward(
    reference_date,
    base,
    @quotes.make_quote_handle(forward),
    compounding,
    frequency,
    observe_forward=false,
  )
}

///|
fn make_flat_forward(
  reference_date : @time.Date,
  yield_base : YieldTermStructureBase,
  forward : @observe.Handle[&@quotes.Quote],
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  observe_forward~ : Bool,
  require_finite~ : Bool = false,
) -> FlatForward raise @base.QlError {
  let term = yield_base.term_structure()
  let rate = @observe.LazyObject::new_with_initial(
    @curvebase.InterestRate::new(),
    fn() raise {
      let value = @quotes.Quote::value(forward.get())
      if require_finite {
        @base.ql_require(value.is_finite(), "forward rate must be finite")
      }
      @curvebase.InterestRate::from_rate(
        value,
        term.day_counter(),
        compounding,
        frequency,
      )
    },
  )
  let rate_node = @observe.Observable::node(rate)
  // 通知时刻采样按拉取式处理，见 K0046。
  if observe_forward {
    rate_node.register_with(@observe.Observable::node(forward))
  }
  if term.moving {
    rate_node.register_with(@observe.Settings::node())
  }
  term.node.register_with(rate_node)
  {
    reference_date,
    yield_base,
    rate,
    compounding_: compounding,
    frequency_: frequency,
  }
}

///|
pub fn FlatForward::compounding(self : FlatForward) -> @curvebase.Compounding {
  self.compounding_
}

///|
pub fn FlatForward::compounding_frequency(
  self : FlatForward,
) -> @time.Frequency {
  self.frequency_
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
pub impl @curvebase.TermStructure for FlatForward with fn update(self) {
  FlatForward::update(self)
}

///|
pub impl YieldTermStructure for FlatForward with fn yield_base(self) {
  self.yield_base
}

///|
pub impl YieldTermStructure for FlatForward with fn discount_impl(self, time) raise @base.QlError {
  let rate = @base.ql_wrap(() => self.rate.get())
  rate.discount_factor(time)
}

///|
pub impl YieldTermStructure for FlatForward with fn curve_description(_) {
  Some(YieldCurveDescription::FlatForward)
}

///|
pub impl YieldTermStructure for FlatForward with fn update(self) {
  FlatForward::update(self)
}

///|
pub impl @curvebase.TermStructure for FlatForward with fn publish_self(self) {
  publish_yield_term_structure(self)
}

///|
pub impl @observe.LazyObjectBehavior for FlatForward with fn base(self) {
  @observe.LazyObjectBehavior::base(self.rate)
}

///|
pub impl @observe.LazyObjectBehavior for FlatForward with fn perform_calculations(
  self,
) {
  @observe.LazyObjectBehavior::perform_calculations(self.rate)
}

///|
pub impl @observe.LazyObjectBehavior for FlatForward with fn update(self) {
  FlatForward::update(self)
}

///|
pub fn FlatForward::update(self : FlatForward) -> Unit {
  self.rate.update()
  self.yield_base.term_structure().update()
  let reference_date = @curvebase.TermStructure::reference_date(self) catch {
    _ => return
  }
  self.yield_base.update_jumps(reference_date) catch {
    _ => ()
  }
}

///|
pub fn FlatForward::calculation_count(self : FlatForward) -> UInt64 {
  self.rate.calculation_count()
}

///|
/// Compatibility helper for callers of the original non-raising method.
/// The reference date is refreshed by the observable curve update.
pub fn FlatForward::time_from_reference(
  self : FlatForward,
  date : @time.Date,
) -> Double {
  @curvebase.TermStructure::time_from_reference(self, date) catch {
    _ => date.days_since(self.reference_date).to_double() / 365.0
  }
}

///|
pub fn FlatForward::discount(
  self : FlatForward,
  date : @time.Date,
  extrapolate? : Bool,
) -> Double raise @base.QlError {
  YieldTermStructure::discount(self, date, extrapolate?)
}
