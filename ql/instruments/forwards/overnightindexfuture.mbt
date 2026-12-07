// Ported from QuantLib v1.44 ql/instruments/overnightindexfuture.hpp.
// Ported from QuantLib v1.44 ql/instruments/overnightindexfuture.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Roy Zywina
// Copyright (C) 2019 Eisuke Tani

///|
/// Future on a compounded overnight index investment.
pub struct OvernightIndexFuture {
  priv instrument : @valuation.InstrumentBase
  priv overnight_index : @indexes.OvernightIndex
  priv value_date_ : @time.Date
  priv maturity_date_ : @time.Date
  priv convexity_adjustment_ : @observe.Handle[&@quotes.Quote]
  priv averaging_method : @core.RateAveraging
}

///|
pub fn OvernightIndexFuture::new(
  overnight_index : @indexes.OvernightIndex,
  value_date : @time.Date,
  maturity_date : @time.Date,
  convexity_adjustment? : @observe.Handle[&@quotes.Quote],
  averaging_method? : @core.RateAveraging,
) -> OvernightIndexFuture raise @base.QlError {
  let instrument = @valuation.InstrumentBase::new()
  let convexity_adjustment = convexity_adjustment.unwrap_or(
    empty_quote_handle(),
  )
  @observe.Node::register_with(
    @valuation.InstrumentBase::node(instrument),
    @observe.Settings::node(),
  )
  @observe.Node::register_with(
    @valuation.InstrumentBase::node(instrument),
    @observe.Observable::node(overnight_index),
  )
  @observe.Node::register_with(
    @valuation.InstrumentBase::node(instrument),
    @observe.Observable::node(convexity_adjustment),
  )
  {
    instrument,
    overnight_index,
    value_date_: value_date,
    maturity_date_: maturity_date,
    convexity_adjustment_: convexity_adjustment,
    averaging_method: averaging_method.unwrap_or(@core.Compound),
  }
}

///|
pub fn OvernightIndexFuture::convexity_adjustment(
  self : OvernightIndexFuture,
) -> Double raise @base.QlError {
  if self.convexity_adjustment_.empty() {
    0.0
  } else {
    self.convexity_adjustment_.get().value()
  }
}

///|
pub fn OvernightIndexFuture::maturity_date(
  self : OvernightIndexFuture,
) -> @time.Date {
  self.maturity_date_
}

///|
pub fn OvernightIndexFuture::overnight_index(
  self : OvernightIndexFuture,
) -> @indexes.OvernightIndex {
  self.overnight_index
}

///|
pub fn OvernightIndexFuture::value_date(
  self : OvernightIndexFuture,
) -> @time.Date {
  self.value_date_
}

///|
pub impl @observe.Observable for OvernightIndexFuture with fn node(self) {
  @valuation.InstrumentBase::node(self.instrument)
}

///|
pub impl @valuation.Instrument for OvernightIndexFuture with fn base(self) {
  self.instrument
}

///|
pub impl @valuation.Instrument for OvernightIndexFuture with fn is_expired(self) raise {
  @observe.Event::has_occurred(@observe.SimpleEvent::new(self.maturity_date_))
}

///|
pub impl @valuation.Instrument for OvernightIndexFuture with fn perform_calculations(
  self,
) raise {
  let rate = self.convexity_adjustment() + self.overnight_future_rate()
  self.instrument.set_results(
    @valuation.InstrumentResults::new(value=100.0 * (1.0 - rate)),
  )
}

///|
fn OvernightIndexFuture::overnight_future_rate(
  self : OvernightIndexFuture,
) -> Double raise @base.QlError {
  match self.averaging_method {
    @core.Simple => self.averaged_overnight_rate()
    @core.Compound => self.compounded_overnight_rate()
  }
}

///|
fn OvernightIndexFuture::averaged_overnight_rate(
  self : OvernightIndexFuture,
) -> Double raise @base.QlError {
  let today = overnight_future_evaluation_date()
  let calendar = @curvebase.Index::fixing_calendar(self.overnight_index)
  let day_counter = @indexes.InterestRateIndex::day_counter(
    self.overnight_index,
  )
  let forwarding = self.overnight_index
    .as_ibor_index()
    .forwarding_term_structure()
  let forward_curve = forwarding.get()
  let history = @curvebase.Index::time_series(self.overnight_index)
  let mut average = 0.0
  let mut d1 = self.value_date_
  let mut fixing_date = calendar.adjust(d1, convention=@time.Preceding)
  while d1 < self.maturity_date_ {
    let d2 = calendar.advance(d1, 1, @time.Days)
    let forward = if fixing_date < today {
      let historical = history.get(fixing_date)
      @base.ql_require(
        !@base.is_null(historical),
        "missing rate on " +
        Show::to_string(fixing_date) +
        " for index " +
        @curvebase.Index::name(self.overnight_index),
      )
      historical
    } else if fixing_date == today {
      let historical = history.get(fixing_date)
      if @base.is_null(historical) {
        @yield.YieldTermStructure::forward_rate_dates(
          forward_curve,
          fixing_date,
          d2,
          day_counter,
          @curvebase.Simple,
        ).rate()
      } else {
        historical
      }
    } else {
      @yield.YieldTermStructure::forward_rate_dates(
        forward_curve,
        fixing_date,
        d2,
        day_counter,
        @curvebase.Simple,
      ).rate()
    }
    let accrual_end = if d2 < self.maturity_date_ {
      d2
    } else {
      self.maturity_date_
    }
    average += forward * day_counter.year_fraction(d1, accrual_end)
    fixing_date = d2
    d1 = d2
  }
  average / day_counter.year_fraction(self.value_date_, self.maturity_date_)
}

///|
fn OvernightIndexFuture::compounded_overnight_rate(
  self : OvernightIndexFuture,
) -> Double raise @base.QlError {
  let mut today = overnight_future_evaluation_date()
  let calendar = @curvebase.Index::fixing_calendar(self.overnight_index)
  let day_counter = @indexes.InterestRateIndex::day_counter(
    self.overnight_index,
  )
  let forwarding = self.overnight_index
    .as_ibor_index()
    .forwarding_term_structure()
  let forward_curve = forwarding.get()
  let mut product = 1.0
  let mut forward_discount_start = self.value_date_
  if today > self.value_date_ {
    today = calendar.adjust(today)
    forward_discount_start = today
    let history = @curvebase.Index::time_series(self.overnight_index)
    let mut d1 = self.value_date_
    let mut fixing_date = calendar.adjust(d1, convention=@time.Preceding)
    while d1 < today {
      let rate = history.get(fixing_date)
      @base.ql_require(
        !@base.is_null(rate),
        "missing rate on " +
        Show::to_string(fixing_date) +
        " for index " +
        @curvebase.Index::name(self.overnight_index),
      )
      let d2 = calendar.advance(d1, 1, @time.Days)
      product *= 1.0 + rate * day_counter.year_fraction(d1, d2)
      fixing_date = d2
      d1 = d2
    }
    if today < self.maturity_date_ {
      let rate = history.get(today)
      if !@base.is_null(rate) {
        let tomorrow = calendar.advance(today, 1, @time.Days)
        let accrual_end = if tomorrow < self.maturity_date_ {
          tomorrow
        } else {
          self.maturity_date_
        }
        product *= 1.0 + rate * day_counter.year_fraction(today, accrual_end)
        forward_discount_start = accrual_end
      }
    }
  }
  let forward_discount = @yield.YieldTermStructure::discount(
      forward_curve,
      self.maturity_date_,
    ) /
    @yield.YieldTermStructure::discount(forward_curve, forward_discount_start)
  product /= forward_discount
  (product - 1.0) /
  day_counter.year_fraction(self.value_date_, self.maturity_date_)
}

///|
fn overnight_future_evaluation_date() -> @time.Date raise @base.QlError {
  match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
}

///|
fn empty_quote_handle() -> @observe.Handle[&@quotes.Quote] {
  @observe.Handle::new(fn(quote) { @observe.Observable::node(quote) })
}
