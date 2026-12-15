// Ported from QuantLib v1.44 ql/experimental/credit/cdo.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/cdo.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Roland Lichters

///|
/// Collateralized debt obligation tranche.
pub struct CDO {
  priv instrument : @valuation.InstrumentBase
  priv attachment_ : Double
  priv detachment_ : Double
  priv nominals_ : Array[Double]
  priv basket_ : Array[
    @observe.Handle[&@credit_ts.DefaultProbabilityTermStructure],
  ]
  priv copula_ : @observe.Handle[&OneFactorCopula]
  priv protection_seller : Bool
  priv premium_schedule : @schedules.Schedule
  priv premium_rate : Double
  priv day_counter : @time.DayCounter
  priv recovery_rate : Double
  priv upfront_premium_rate : Double
  priv yield_ts : @observe.Handle[&@yield.YieldTermStructure]
  priv n_buckets : Int32
  priv integration_step : @time.Period
  priv lgds : Array[Double]
  priv nominal_ : Double
  priv lgd_ : Double
  priv x_max : Double
  priv x_min : Double
  priv mut error_ : Int32
  priv mut premium_value : Double
  priv mut protection_value : Double
  priv mut upfront_premium_value : Double
}

///|
pub fn CDO::new(
  attachment : Double,
  detachment : Double,
  nominals : Array[Double],
  basket : Array[@observe.Handle[&@credit_ts.DefaultProbabilityTermStructure]],
  copula : @observe.Handle[&OneFactorCopula],
  protection_seller : Bool,
  premium_schedule : @schedules.Schedule,
  premium_rate : Double,
  day_counter : @time.DayCounter,
  recovery_rate : Double,
  upfront_premium_rate : Double,
  yield_ts : @observe.Handle[&@yield.YieldTermStructure],
  n_buckets : Int32,
  integration_step~ : @time.Period = @time.Period::new(10, @time.Years),
) -> Self raise @base.QlError {
  @base.ql_require(basket.length() > 0, "basket is empty")
  @base.ql_require(
    attachment >= 0.0 && attachment < detachment && detachment <= 1.0,
    "illegal attachment/detachment point",
  )
  @base.ql_require(
    nominals.length() <= basket.length(),
    "nominal vector size too large",
  )
  @base.ql_require(nominals.length() > 0, "nominal vector is empty")
  let notionals = nominals.copy()
  for _ in 0..<(basket.length() - notionals.length()) {
    notionals.push(notionals[notionals.length() - 1])
  }
  @base.ql_require(
    notionals.length() == basket.length(),
    "nominal size differs from basket size",
  )
  let lgds = []
  let mut nominal_total = 0.0
  let mut lgd_total = 0.0
  for notional in notionals {
    let lgd = notional * (1.0 - recovery_rate)
    lgds.push(lgd)
    nominal_total += notional
    lgd_total += lgd
  }
  let instrument = @valuation.InstrumentBase::new()
  instrument.node().register_with(@observe.Observable::node(yield_ts))
  instrument.node().register_with(@observe.Observable::node(copula))
  for probability in basket {
    instrument.node().register_with(@observe.Observable::node(probability))
  }
  {
    instrument,
    attachment_: attachment,
    detachment_: detachment,
    nominals_: notionals,
    basket_: basket.copy(),
    copula_: copula,
    protection_seller,
    premium_schedule,
    premium_rate,
    day_counter,
    recovery_rate,
    upfront_premium_rate,
    yield_ts,
    n_buckets,
    integration_step: integration_step.copy(),
    lgds,
    nominal_: nominal_total,
    lgd_: lgd_total,
    x_max: detachment * nominal_total,
    x_min: attachment * nominal_total,
    error_: 0,
    premium_value: 0.0,
    protection_value: 0.0,
    upfront_premium_value: 0.0,
  }
}

///|
pub fn CDO::nominal(self : Self) -> Double {
  self.nominal_
}

///|
pub fn CDO::lgd(self : Self) -> Double {
  self.lgd_
}

///|
pub fn CDO::attachment(self : Self) -> Double {
  self.attachment_
}

///|
pub fn CDO::detachment(self : Self) -> Double {
  self.detachment_
}

///|
pub fn CDO::nominals(self : Self) -> Array[Double] {
  self.nominals_.copy()
}

///|
pub fn CDO::size(self : Self) -> Int32 {
  self.basket_.length()
}

///|
pub fn CDO::isExpired(self : Self) -> Bool raise @base.QlError {
  let end_date = @schedules.Schedule::back(self.premium_schedule)
  @observe.Event::has_occurred(
    @observe.SimpleEvent::new(end_date),
    ref_date=@curvebase.TermStructure::reference_date(self.yield_ts.get()),
  )
}

///|
fn CDO::expected_tranche_loss(
  self : Self,
  date : @time.Date,
) -> Double raise @base.QlError {
  if date <= @curvebase.TermStructure::reference_date(self.basket_[0].get()) {
    return 0.0
  }
  let probabilities = []
  for curve in self.basket_ {
    probabilities.push(
      @credit_ts.DefaultProbabilityTermStructure::default_probability(
        curve.get(),
        date,
      ),
    )
  }
  let bucketer = LossDistBucketing::new(self.n_buckets, self.x_max)
  let dist = @base.ql_wrap(fn() raise {
    self.copula_
    .get()
    .integral_distribution(
      fn(volumes, conditional_probabilities) raise {
        bucketer.call(volumes, conditional_probabilities)
      },
      self.lgds[:],
      probabilities[:],
      buckets=self.n_buckets,
      maximum=self.x_max,
    )
  })
  dist.tranche_expected_value(self.x_min, self.x_max)
}

///|
fn CDO::perform_cdo_calculations(self : Self) -> Unit raise @base.QlError {
  @base.ql_require(!self.yield_ts.empty(), "no yield term structure set")
  let yield_curve = self.yield_ts.get()
  let today = @curvebase.TermStructure::reference_date(yield_curve)
  let dates = @schedules.Schedule::dates(self.premium_schedule)
  @base.ql_require(dates.length() > 0, "empty premium schedule")
  self.error_ = 0
  self.premium_value = 0.0
  self.protection_value = 0.0
  let mut previous_expected_loss = 0.0
  if dates[0] > today {
    previous_expected_loss = self.expected_tranche_loss(dates[0])
  }
  for i in 1..<dates.length() {
    let end_date = dates[i]
    if end_date < today {
      continue
    }
    let mut period_start = dates[i - 1]
    while true {
      let base_date = if period_start > today { period_start } else { today }
      let next_date = @time.Calendar::advance_period(
        @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
        base_date,
        self.integration_step,
      )
      let date = if next_date > end_date { end_date } else { next_date }
      @base.ql_require(
        date >= end_date || date > period_start,
        "CDO integration step does not advance the date",
      )
      let expected_loss = self.expected_tranche_loss(date)
      let discount = @yield.YieldTermStructure::discount(yield_curve, date)
      self.premium_value += (self.x_max - self.x_min - expected_loss) *
        self.premium_rate *
        @time.DayCounter::year_fraction(self.day_counter, period_start, date) *
        discount
      if expected_loss < previous_expected_loss {
        self.error_ += 1
      }
      self.protection_value -= (expected_loss - previous_expected_loss) *
        discount
      period_start = date
      previous_expected_loss = expected_loss
      if date >= end_date {
        break
      }
    }
  }
  self.upfront_premium_value = if dates[0] >= today {
    (self.x_max - self.x_min) *
    self.upfront_premium_rate *
    @yield.YieldTermStructure::discount(yield_curve, dates[0])
  } else {
    0.0
  }
  if !self.protection_seller {
    self.premium_value *= -1.0
    self.upfront_premium_value *= -1.0
    self.protection_value *= -1.0
  }
  self.instrument.set_results(
    @valuation.InstrumentResults::new(
      value=self.premium_value +
        self.protection_value +
        self.upfront_premium_value,
    ),
  )
}

///|
pub fn CDO::fairPremium(self : Self) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  -self.premium_rate * self.protection_value / self.premium_value
}

///|
pub fn CDO::premiumValue(self : Self) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  self.premium_value
}

///|
pub fn CDO::protectionValue(self : Self) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  self.protection_value
}

///|
pub fn CDO::error(self : Self) -> Int32 raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  self.error_
}

///|
pub impl @observe.Observable for CDO with fn node(self) {
  self.instrument.node()
}

///|
pub impl @valuation.Instrument for CDO with fn base(self) {
  self.instrument
}

///|
pub impl @valuation.Instrument for CDO with fn is_expired(self) raise {
  self.isExpired()
}

///|
pub impl @valuation.Instrument for CDO with fn perform_calculations(self) raise {
  self.perform_cdo_calculations()
}
