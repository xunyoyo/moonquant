// Ported from QuantLib v1.44 ql/instruments/forwardrateagreement.hpp.
// Ported from QuantLib v1.44 ql/instruments/forwardrateagreement.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Allen Kuo

///|
/// Forward rate agreement with settlement on its value date.
pub struct ForwardRateAgreement {
  priv instrument : @valuation.InstrumentBase
  priv fra_type : @valuation.Position
  priv mut forward_rate_ : @curvebase.InterestRate
  priv strike_forward_rate : @curvebase.InterestRate
  priv notional_amount : Double
  priv index : @indexes.IborIndex
  priv use_indexed_coupon : Bool
  priv day_counter_ : @time.DayCounter
  priv calendar_ : @time.Calendar
  priv business_day_convention_ : @time.BusinessDayConvention
  priv value_date : @time.Date
  priv maturity_date_ : @time.Date
  priv discount_curve_ : @observe.Handle[&@yield.YieldTermStructure]
  priv mut amount_ : Double
}

///|
/// Constructs an FRA whose fixing is forecast directly from the index.
pub fn ForwardRateAgreement::new(
  index : @indexes.IborIndex,
  value_date : @time.Date,
  fra_type : @valuation.Position,
  strike_forward_rate : Double,
  notional_amount : Double,
  discount_curve? : @observe.Handle[&@yield.YieldTermStructure],
) -> ForwardRateAgreement raise @base.QlError {
  let maturity_date = index.maturity_date(value_date)
  make_forward_rate_agreement(
    index, value_date, maturity_date, fra_type, strike_forward_rate, notional_amount,
    discount_curve, true,
  )
}

///|
/// Constructs an FRA using the par-rate approximation over an explicit term.
pub fn ForwardRateAgreement::with_maturity_date(
  index : @indexes.IborIndex,
  value_date : @time.Date,
  maturity_date : @time.Date,
  fra_type : @valuation.Position,
  strike_forward_rate : Double,
  notional_amount : Double,
  discount_curve? : @observe.Handle[&@yield.YieldTermStructure],
) -> ForwardRateAgreement raise @base.QlError {
  make_forward_rate_agreement(
    index, value_date, maturity_date, fra_type, strike_forward_rate, notional_amount,
    discount_curve, false,
  )
}

///|
fn make_forward_rate_agreement(
  index : @indexes.IborIndex,
  value_date : @time.Date,
  maturity_date : @time.Date,
  fra_type : @valuation.Position,
  strike_forward_rate : Double,
  notional_amount : Double,
  discount_curve : @observe.Handle[&@yield.YieldTermStructure]?,
  use_indexed_coupon : Bool,
) -> ForwardRateAgreement raise @base.QlError {
  let calendar = @curvebase.Index::fixing_calendar(index)
  let business_day_convention = index.business_day_convention()
  let adjusted_maturity = calendar.adjust(
    maturity_date,
    convention=business_day_convention,
  )
  @base.ql_require(notional_amount > 0.0, "notionalAmount must be positive")
  @base.ql_require(
    value_date < adjusted_maturity,
    "valueDate must be earlier than maturityDate",
  )
  let instrument = @valuation.InstrumentBase::new()
  let discount_curve = discount_curve.unwrap_or(empty_forward_yield_handle())
  @observe.Node::register_with(
    @valuation.InstrumentBase::node(instrument),
    @observe.Settings::node(),
  )
  @observe.Node::register_with(
    @valuation.InstrumentBase::node(instrument),
    @observe.Observable::node(discount_curve),
  )
  @observe.Node::register_with(
    @valuation.InstrumentBase::node(instrument),
    @observe.Observable::node(index),
  )
  {
    instrument,
    fra_type,
    forward_rate_: @curvebase.InterestRate::new(),
    strike_forward_rate: @curvebase.InterestRate::from_rate(
      strike_forward_rate,
      @indexes.InterestRateIndex::day_counter(index),
      @curvebase.Simple,
      @time.Once,
    ),
    notional_amount,
    index,
    use_indexed_coupon,
    day_counter_: @indexes.InterestRateIndex::day_counter(index),
    calendar_: calendar,
    business_day_convention_: business_day_convention,
    value_date,
    maturity_date_: adjusted_maturity,
    discount_curve_: discount_curve,
    amount_: 0.0,
  }
}

///|
pub fn ForwardRateAgreement::amount(
  self : ForwardRateAgreement,
) -> Double raise {
  @valuation.Instrument::calculate(self)
  self.amount_
}

///|
pub fn ForwardRateAgreement::business_day_convention(
  self : ForwardRateAgreement,
) -> @time.BusinessDayConvention {
  self.business_day_convention_
}

///|
pub fn ForwardRateAgreement::calendar(
  self : ForwardRateAgreement,
) -> @time.Calendar {
  self.calendar_
}

///|
pub fn ForwardRateAgreement::day_counter(
  self : ForwardRateAgreement,
) -> @time.DayCounter {
  self.day_counter_
}

///|
pub fn ForwardRateAgreement::discount_curve(
  self : ForwardRateAgreement,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.discount_curve_
}

///|
pub fn ForwardRateAgreement::fixing_date(
  self : ForwardRateAgreement,
) -> @time.Date raise @base.QlError {
  @indexes.InterestRateIndex::fixing_date(self.index, self.value_date)
}

///|
pub fn ForwardRateAgreement::forward_rate(
  self : ForwardRateAgreement,
) -> @curvebase.InterestRate raise {
  @valuation.Instrument::calculate(self)
  self.forward_rate_
}

///|
pub impl @observe.Observable for ForwardRateAgreement with fn node(self) {
  @valuation.InstrumentBase::node(self.instrument)
}

///|
pub impl @valuation.Instrument for ForwardRateAgreement with fn base(self) {
  self.instrument
}

///|
pub impl @valuation.Instrument for ForwardRateAgreement with fn is_expired(self) raise {
  @observe.Event::has_occurred(@observe.SimpleEvent::new(self.value_date))
}

///|
pub impl @valuation.Instrument for ForwardRateAgreement with fn setup_expired(
  self,
) raise {
  @valuation.Instrument::setup_expired(self)
  self.calculate_fra_forward_rate()
}

///|
pub impl @valuation.Instrument for ForwardRateAgreement with fn perform_calculations(
  self,
) raise {
  self.calculate_fra_amount()
  let curve = if self.discount_curve_.empty() {
    self.index.forwarding_term_structure().get()
  } else {
    self.discount_curve_.get()
  }
  let npv = self.amount_ *
    @yield.YieldTermStructure::discount(curve, self.value_date)
  self.instrument.set_results(@valuation.InstrumentResults::new(value=npv))
}

///|
fn ForwardRateAgreement::calculate_fra_forward_rate(
  self : ForwardRateAgreement,
) -> Unit raise @base.QlError {
  if self.use_indexed_coupon {
    let fixing_date = self.fixing_date()
    let rate = @curvebase.Index::fixing(self.index, fixing_date)
    self.forward_rate_ = @curvebase.InterestRate::from_rate(
      rate,
      @indexes.InterestRateIndex::day_counter(self.index),
      @curvebase.Simple,
      @time.Once,
    )
  } else {
    let forwarding = self.index.forwarding_term_structure()
    let curve = forwarding.get()
    let start_discount = @yield.YieldTermStructure::discount(
      curve,
      self.value_date,
    )
    let end_discount = @yield.YieldTermStructure::discount(
      curve,
      self.maturity_date_,
    )
    let day_counter = @indexes.InterestRateIndex::day_counter(self.index)
    let accrual = day_counter.year_fraction(
      self.value_date,
      self.maturity_date_,
    )
    self.forward_rate_ = @curvebase.InterestRate::from_rate(
      (start_discount / end_discount - 1.0) / accrual,
      day_counter,
      @curvebase.Simple,
      @time.Once,
    )
  }
}

///|
fn ForwardRateAgreement::calculate_fra_amount(
  self : ForwardRateAgreement,
) -> Unit raise @base.QlError {
  self.calculate_fra_forward_rate()
  let sign = match self.fra_type {
    Long => 1.0
    Short => -1.0
  }
  let forward = self.forward_rate_.rate()
  let strike = self.strike_forward_rate.rate()
  let time = self.forward_rate_
    .day_counter()
    .year_fraction(self.value_date, self.maturity_date_)
  self.amount_ = self.notional_amount *
    sign *
    (forward - strike) *
    time /
    (1.0 + forward * time)
}

///|
fn empty_forward_yield_handle() -> @observe.Handle[&@yield.YieldTermStructure] {
  @observe.Handle::new(fn(curve) { @observe.Observable::node(curve) })
}
