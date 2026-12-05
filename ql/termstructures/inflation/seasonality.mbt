// Ported from QuantLib v1.44 ql/termstructures/inflation/seasonality.hpp.
// Ported from QuantLib v1.44 ql/termstructures/inflation/seasonality.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Piero Del Boca
// Copyright (C) 2009 Chris Kenyon
// Copyright (C) 2015 Bernd Lewerenz

///|
pub(open) trait Seasonality {
  fn correct_zero_rate(Self, @time.Date, Double, &InflationTermStructure) -> Double raise @base.QlError
  fn correct_yoy_rate(Self, @time.Date, Double, &InflationTermStructure) -> Double raise @base.QlError
  fn is_consistent(Self, &InflationTermStructure) -> Bool raise @base.QlError = _
}

///|
impl Seasonality with fn is_consistent(_, _) {
  true
}

///|
/// State and ordinary implementation of multiplicative price seasonality (K0016).
pub struct MultiplicativePriceSeasonalityBase {
  priv mut base_date_ : @time.Date
  priv mut frequency_ : @time.Frequency
  priv mut factors_ : Array[Double]
}

///|
/// The C++ virtual operations are dispatched through this trait, including
/// when the receiver is a KerkhofSeasonality.
pub(open) trait MultiplicativePriceSeasonality: Seasonality {
  fn multiplicative_base(Self) -> MultiplicativePriceSeasonalityBase
  fn set(Self, @time.Date, @time.Frequency, Array[Double]) -> Unit raise @base.QlError = _
  fn seasonality_base_date(Self) -> @time.Date = _
  fn frequency(Self) -> @time.Frequency = _
  fn seasonality_factors(Self) -> Array[Double] = _
  fn seasonality_factor(Self, @time.Date) -> Double raise @base.QlError = _
  // Protected virtual hooks in C++.
  fn validate(Self) -> Unit raise @base.QlError = _
  fn seasonality_correction(
    Self,
    Double,
    @time.Date,
    @time.DayCounter,
    @time.Date,
    Bool,
  ) -> Double raise @base.QlError = _
}

///|
pub impl Default for MultiplicativePriceSeasonalityBase with fn default() {
  {
    base_date_: Default::default(),
    frequency_: @time.NoFrequency,
    factors_: [],
  }
}

///|
pub fn MultiplicativePriceSeasonalityBase::new(
  base_date : @time.Date,
  frequency : @time.Frequency,
  factors : Array[Double],
) -> MultiplicativePriceSeasonalityBase raise @base.QlError {
  let self : MultiplicativePriceSeasonalityBase = Default::default()
  MultiplicativePriceSeasonality::set(self, base_date, frequency, factors)
  self
}

///|
impl MultiplicativePriceSeasonality with fn set(
  self,
  base_date,
  frequency,
  factors,
) raise @base.QlError {
  let state = self.multiplicative_base()
  state.frequency_ = frequency
  state.factors_ = factors.copy()
  state.base_date_ = base_date
  self.validate()
}

///|
impl MultiplicativePriceSeasonality with fn seasonality_base_date(self) {
  self.multiplicative_base().base_date_
}

///|
impl MultiplicativePriceSeasonality with fn frequency(self) {
  self.multiplicative_base().frequency_
}

///|
/// Returns a copy of the factors (K0033).
impl MultiplicativePriceSeasonality with fn seasonality_factors(self) {
  self.multiplicative_base().factors_.copy()
}

///|
impl MultiplicativePriceSeasonality with fn validate(self) raise @base.QlError {
  let frequency = self.frequency()
  match frequency {
    @time.Semiannual
    | @time.EveryFourthMonth
    | @time.Quarterly
    | @time.Bimonthly
    | @time.Monthly
    | @time.Biweekly
    | @time.Weekly
    | @time.Daily => {
      let count = self.seasonality_factors().length()
      @base.ql_require(count != 0, "no seasonality factors given")
      @base.ql_require(
        count % frequency.to_int() == 0,
        "For frequency \{frequency} require multiple of \{frequency.to_int()} factors \{count} were given.",
      )
    }
    _ =>
      @base.ql_fail(
        "bad frequency specified: \{frequency}, only semi-annual through daily permitted.",
      )
  }
}

///|
impl MultiplicativePriceSeasonality with fn seasonality_factor(self, to) raise @base.QlError {
  let from = self.seasonality_base_date()
  let frequency = self.frequency()
  let factors = self.seasonality_factors()
  let period = @time.Period::from_frequency(frequency)
  let count = factors.length()
  @base.ql_require(count != 0, "no seasonality factors given")
  if from == to {
    return factors[0]
  }
  let days = to.days_since(from)
  let direction = if days < 0 { -1 } else { 1 }
  let distance = days.abs()
  let difference = match period.units() {
    @time.Days => days
    @time.Weeks => direction * (distance / 7)
    @time.Months => {
      let (start, end) = inflation_period(to, frequency)
      let mut steps = distance / (31 * period.length())
      let mut date = from.add_period(period.multiply(direction * steps))
      let stride = period.multiply(direction)
      while date < start || date > end {
        date = date.add_period(stride)
        steps += 1
      }
      direction * steps
    }
    @time.Years =>
      @base.ql_fail(
        "seasonality period time unit is not allowed to be : \{period.units()}",
      )
    unit => @base.ql_fail("Unknown time unit: \{unit}")
  }
  let index = if direction == 1 {
    difference % count
  } else {
    (count - -difference % count) % count
  }
  factors[index]
}

///|
impl MultiplicativePriceSeasonality with fn seasonality_correction(
  self,
  rate,
  date,
  day_counter,
  curve_base_date,
  is_zero_rate,
) raise @base.QlError {
  let factor_at = self.seasonality_factor(date)
  let correction = if is_zero_rate {
    let factor_base = self.seasonality_factor(curve_base_date)
    let seasonality_at = factor_at / factor_base
    let (start, _) = inflation_period(date, self.frequency())
    let time = day_counter.year_fraction(curve_base_date, start)
    @core_math.pow(seasonality_at, 1.0 / time)
  } else {
    let previous = date.sub_period(@time.Period::new(1, @time.Years))
    factor_at / self.seasonality_factor(previous)
  }
  (rate + 1.0) * correction - 1.0
}

///|
/// Shared C++ parent implementation. Pass the derived object as the receiver.
pub fn MultiplicativePriceSeasonalityBase::correct_zero_rate(
  seasonality : &MultiplicativePriceSeasonality,
  date : @time.Date,
  rate : Double,
  curve : &InflationTermStructure,
) -> Double raise @base.QlError {
  let base_date = curve.base_date()
  let (fixing_date, _) = inflation_period(date, curve.frequency())
  seasonality.seasonality_correction(
    rate,
    fixing_date,
    @curvebase.TermStructure::day_counter(curve),
    base_date,
    true,
  )
}

///|
/// Shared C++ parent implementation. Pass the derived object as the receiver.
pub fn MultiplicativePriceSeasonalityBase::correct_yoy_rate(
  seasonality : &MultiplicativePriceSeasonality,
  date : @time.Date,
  rate : Double,
  curve : &InflationTermStructure,
) -> Double raise @base.QlError {
  let (_, base_date) = inflation_period(curve.base_date(), curve.frequency())
  seasonality.seasonality_correction(
    rate,
    date,
    @curvebase.TermStructure::day_counter(curve),
    base_date,
    false,
  )
}

///|
pub fn MultiplicativePriceSeasonalityBase::is_consistent(
  seasonality : &MultiplicativePriceSeasonality,
  curve : &InflationTermStructure,
) -> Bool raise @base.QlError {
  let frequency = seasonality.frequency()
  if frequency == @time.Daily {
    return true
  }
  let count = seasonality.seasonality_factors().length()
  let periods_per_year = frequency.to_int()
  if periods_per_year == count {
    return true
  }
  @base.ql_require(
    periods_per_year > 0,
    "bad frequency specified: \{frequency}",
  )
  let years_to_check = count / periods_per_year
  let (_, base_date) = inflation_period(curve.base_date(), curve.frequency())
  let base_factor = seasonality.seasonality_factor(base_date)
  for year in 1..<years_to_check {
    let date = base_date.add_period(@time.Period::new(year, @time.Years))
    let factor = seasonality.seasonality_factor(date)
    @base.ql_require(
      (factor - base_factor).abs() < 0.00001,
      "seasonality is inconsistent with inflation term structure, factors \{base_factor} and later factor \{factor}, \{year} years later from inflation curve with base date at \{base_date}",
    )
  }
  true
}

///|
pub impl MultiplicativePriceSeasonality for MultiplicativePriceSeasonalityBase with fn multiplicative_base(
  self,
) {
  self
}

///|
pub impl Seasonality for MultiplicativePriceSeasonalityBase with fn correct_zero_rate(
  self,
  date,
  rate,
  curve,
) raise @base.QlError {
  MultiplicativePriceSeasonalityBase::correct_zero_rate(self, date, rate, curve)
}

///|
pub impl Seasonality for MultiplicativePriceSeasonalityBase with fn correct_yoy_rate(
  self,
  date,
  rate,
  curve,
) raise @base.QlError {
  MultiplicativePriceSeasonalityBase::correct_yoy_rate(self, date, rate, curve)
}

///|
pub impl Seasonality for MultiplicativePriceSeasonalityBase with fn is_consistent(
  self,
  curve,
) raise @base.QlError {
  MultiplicativePriceSeasonalityBase::is_consistent(self, curve)
}

///|
pub struct KerkhofSeasonality {
  priv state : MultiplicativePriceSeasonalityBase
}

///|
pub fn KerkhofSeasonality::new(
  base_date : @time.Date,
  factors : Array[Double],
) -> KerkhofSeasonality raise @base.QlError {
  {
    state: MultiplicativePriceSeasonalityBase::new(
      base_date,
      @time.Monthly,
      factors,
    ),
  }
}

///|
pub impl MultiplicativePriceSeasonality for KerkhofSeasonality with fn multiplicative_base(
  self,
) {
  self.state
}

///|
pub impl MultiplicativePriceSeasonality for KerkhofSeasonality with fn seasonality_factor(
  self,
  to,
) raise @base.QlError {
  let from_month = MultiplicativePriceSeasonality::seasonality_base_date(self).month()
  let to_month = to.month()
  let period = @time.Period::from_frequency(
    MultiplicativePriceSeasonality::frequency(self),
  )
  let factors = MultiplicativePriceSeasonality::seasonality_factors(self)
  @base.ql_require(
    factors.length() == 12 && period.units() == @time.Months,
    "12 monthly seasonal factors needed for Kerkhof Seasonality: got \{factors.length()}",
  )
  let inverse = to_month < from_month
  let (first_month, end_month) = if inverse {
    (to_month, from_month)
  } else {
    (from_month, to_month)
  }
  let mut correction = 1.0
  for month in first_month..<end_month {
    correction *= factors[month]
  }
  if inverse {
    1.0 / correction
  } else {
    correction
  }
}

///|
pub impl MultiplicativePriceSeasonality for KerkhofSeasonality with fn seasonality_correction(
  self,
  rate,
  date,
  day_counter,
  curve_base_date,
  is_zero_rate,
) raise @base.QlError {
  let index_factor = MultiplicativePriceSeasonality::seasonality_factor(
    self, date,
  )
  if !is_zero_rate {
    return @base.ql_fail("Seasonal Kerkhof model is not defined on YoY rates")
  }
  let (start, _) = inflation_period(curve_base_date, @time.Monthly)
  let time = day_counter.year_fraction(start, date)
  (rate + 1.0) * @core_math.pow(index_factor, 1.0 / time) - 1.0
}

///|
pub impl Seasonality for KerkhofSeasonality with fn correct_zero_rate(
  self,
  date,
  rate,
  curve,
) raise @base.QlError {
  MultiplicativePriceSeasonalityBase::correct_zero_rate(self, date, rate, curve)
}

///|
pub impl Seasonality for KerkhofSeasonality with fn correct_yoy_rate(
  self,
  date,
  rate,
  curve,
) raise @base.QlError {
  MultiplicativePriceSeasonalityBase::correct_yoy_rate(self, date, rate, curve)
}

///|
pub impl Seasonality for KerkhofSeasonality with fn is_consistent(self, curve) raise @base.QlError {
  MultiplicativePriceSeasonalityBase::is_consistent(self, curve)
}
