// Ported from QuantLib v1.44 ql/instruments/forward.hpp.
// Ported from QuantLib v1.44 ql/instruments/forward.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Allen Kuo

///|
/// State corresponding to the protected members of the C++ Forward base.
pub struct ForwardBase {
  instrument : @valuation.InstrumentBase
  mut underlying_income : Double
  mut underlying_spot_value : Double
  day_counter : @time.DayCounter
  calendar : @time.Calendar
  business_day_convention : @time.BusinessDayConvention
  settlement_days : Int32
  payoff : &@valuation.Payoff
  value_date : @time.Date
  maturity_date : @time.Date
  discount_curve : @observe.Handle[&@yield.YieldTermStructure]
  mut income_discount_curve : @observe.Handle[&@yield.YieldTermStructure]
}

///|
/// Constructs shared state for a derived forward. The C++ members used by
/// derived classes are protected, so their state remains available here.
pub fn ForwardBase::new(
  day_counter : @time.DayCounter,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  settlement_days : Int32,
  payoff : &@valuation.Payoff,
  value_date : @time.Date,
  maturity_date : @time.Date,
  discount_curve? : @observe.Handle[&@yield.YieldTermStructure],
) -> ForwardBase raise @base.QlError {
  let curve = discount_curve.unwrap_or(empty_yield_handle())
  let adjusted_maturity = calendar.adjust(
    maturity_date,
    convention=business_day_convention,
  )
  let instrument = @valuation.InstrumentBase::new()
  @observe.Node::register_with(
    @valuation.InstrumentBase::node(instrument),
    @observe.Settings::node(),
  )
  if !curve.empty() {
    @observe.Node::register_with(
      @valuation.InstrumentBase::node(instrument),
      @observe.Observable::node(curve),
    )
  }
  {
    instrument,
    underlying_income: 0.0,
    underlying_spot_value: 0.0,
    day_counter,
    calendar,
    business_day_convention,
    settlement_days,
    payoff,
    value_date,
    maturity_date: adjusted_maturity,
    discount_curve: curve,
    income_discount_curve: empty_yield_handle(),
  }
}

///|
/// The C++ `Forward` is abstract. Derived instruments supply spot value and
/// income and call the shared calculations from their instrument hook.
pub(open) trait Forward: @valuation.Instrument {
  fn forward_base(Self) -> ForwardBase
  fn spot_value(Self) -> Double raise
  fn spot_income(Self, @observe.Handle[&@yield.YieldTermStructure]) -> Double raise
  /// C++ Forward overrides Instrument::isExpired; concrete MoonBit
  /// Instrument implementations delegate their is_expired slot here (K0055).
  fn forward_is_expired(Self) -> Bool raise = _
  fn settlement_date(Self) -> @time.Date raise = _
  fn calendar(Self) -> @time.Calendar = _
  fn business_day_convention(Self) -> @time.BusinessDayConvention = _
  fn day_counter(Self) -> @time.DayCounter = _
  fn discount_curve(Self) -> @observe.Handle[&@yield.YieldTermStructure] = _
  fn income_discount_curve(Self) -> @observe.Handle[&@yield.YieldTermStructure] = _
  fn forward_value(Self) -> Double raise = _
  fn implied_yield(
    Self,
    Double,
    Double,
    @time.Date,
    @curvebase.Compounding,
    @time.DayCounter,
  ) -> @curvebase.InterestRate raise = _
}

///|
impl Forward with fn forward_is_expired(self) raise {
  self.forward_base().is_expired()
}

///|
impl Forward with fn settlement_date(self) raise {
  let base = self.forward_base()
  let evaluation_date = forward_evaluation_date()
  let date = base.calendar.advance(
    evaluation_date,
    base.settlement_days,
    @time.Days,
  )
  if date > base.value_date {
    date
  } else {
    base.value_date
  }
}

///|
impl Forward with fn calendar(self) {
  self.forward_base().calendar
}

///|
impl Forward with fn business_day_convention(self) {
  self.forward_base().business_day_convention
}

///|
impl Forward with fn day_counter(self) {
  self.forward_base().day_counter
}

///|
impl Forward with fn discount_curve(self) {
  self.forward_base().discount_curve
}

///|
impl Forward with fn income_discount_curve(self) {
  self.forward_base().income_discount_curve
}

///|
impl Forward with fn forward_value(self) raise {
  let base = self.forward_base()
  @valuation.Instrument::calculate(self)
  let discount_curve = base.discount_curve.get()
  (base.underlying_spot_value - base.underlying_income) /
  @yield.YieldTermStructure::discount(discount_curve, base.maturity_date)
}

///|
impl Forward with fn implied_yield(
  self,
  underlying_spot_value,
  forward_value,
  settlement_date,
  compounding,
  day_counter,
) raise {
  let base = self.forward_base()
  let time = day_counter.year_fraction(settlement_date, base.maturity_date)
  let income = self.spot_income(base.income_discount_curve)
  let factor = forward_value / (underlying_spot_value - income)
  @curvebase.InterestRate::implied_rate(
    factor,
    day_counter,
    compounding,
    @time.Annual,
    time,
  )
}

///|
/// Updates the protected spot inputs and prices the ForwardTypePayoff.
pub fn ForwardBase::calculate(
  self : ForwardBase,
  underlying_spot_value : Double,
  underlying_income : Double,
) -> Unit raise {
  @base.ql_require(
    !self.discount_curve.empty(),
    "null term structure set to Forward",
  )
  self.underlying_spot_value = underlying_spot_value
  self.underlying_income = underlying_income
  let curve = self.discount_curve.get()
  let discount = @yield.YieldTermStructure::discount(curve, self.maturity_date)
  let forward_value = (self.underlying_spot_value - self.underlying_income) /
    discount
  let value = @valuation.Payoff::evaluate(self.payoff, forward_value) * discount
  @valuation.InstrumentBase::set_results(
    self.instrument,
    @valuation.InstrumentResults::new(value~),
  )
}

///|
/// Shared settlement, expiry, observer and instrument state for subclasses.
pub fn ForwardBase::instrument(self : ForwardBase) -> @valuation.InstrumentBase {
  self.instrument
}

///|
pub fn ForwardBase::maturity_date(self : ForwardBase) -> @time.Date {
  self.maturity_date
}

///|
pub fn ForwardBase::value_date(self : ForwardBase) -> @time.Date {
  self.value_date
}

///|
pub fn ForwardBase::set_income_discount_curve(
  self : ForwardBase,
  curve : @observe.Handle[&@yield.YieldTermStructure],
) -> Unit raise @base.QlError {
  self.income_discount_curve = curve
  @observe.Node::register_with(
    @valuation.InstrumentBase::node(self.instrument),
    @observe.Observable::node(curve),
  )
}

///|
pub fn ForwardBase::is_expired(self : ForwardBase) -> Bool raise @base.QlError {
  let settlement = self.calendar.advance(
    forward_evaluation_date(),
    self.settlement_days,
    @time.Days,
  )
  let settlement = if settlement > self.value_date {
    settlement
  } else {
    self.value_date
  }
  @observe.Event::has_occurred(
    @observe.SimpleEvent::new(self.maturity_date),
    ref_date=settlement,
  )
}

///|
fn empty_yield_handle() -> @observe.Handle[&@yield.YieldTermStructure] {
  @observe.Handle::new(fn(curve) { @observe.Observable::node(curve) })
}

///|
fn forward_evaluation_date() -> @time.Date raise @base.QlError {
  @observe.Settings::current()
  .evaluation_date()
  .unwrap_or(@time.Date::todays_date())
}

///|

///|
/// A forward payoff with a long or short position and nonnegative strike.
pub struct ForwardTypePayoff {
  forward_type : @valuation.Position
  strike : Double
}

///|
pub fn ForwardTypePayoff::new(
  forward_type : @valuation.Position,
  strike : Double,
) -> ForwardTypePayoff raise @base.QlError {
  @base.ql_require(strike >= 0.0, "negative strike given")
  { forward_type, strike, }
}

///|
pub fn ForwardTypePayoff::forward_type(
  self : ForwardTypePayoff,
) -> @valuation.Position {
  self.forward_type
}

///|
pub fn ForwardTypePayoff::strike(self : ForwardTypePayoff) -> Double {
  self.strike
}

///|
pub impl @valuation.Payoff for ForwardTypePayoff with fn name(_) {
  "Forward"
}

///|
pub impl @valuation.Payoff for ForwardTypePayoff with fn description(self) {
  @valuation.Payoff::name(self) + ", " + self.strike.to_string() + " strike"
}

///|
/// Corresponds to C++ `ForwardTypePayoff::operator()`.
pub impl @valuation.Payoff for ForwardTypePayoff with fn evaluate(self, price) {
  match self.forward_type {
    Long => price - self.strike
    Short => self.strike - price
  }
}
