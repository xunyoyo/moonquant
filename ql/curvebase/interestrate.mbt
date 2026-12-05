// Ported from QuantLib v1.44 ql/interestrate.hpp.
// Ported from QuantLib v1.44 ql/interestrate.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Ferdinando Ametrano

///|
/// QuantLib rate type.
pub type Rate = Double

///|
/// A rate together with its day-counting and compounding conventions.
pub struct InterestRate {
  priv rate_ : Rate
  priv day_counter_ : @time.DayCounter
  priv compounding_ : Compounding
  priv frequency_makes_sense : Bool
  priv frequency_ : Double
}

///|
/// Returns a null interest rate.
pub fn InterestRate::new() -> InterestRate {
  {
    rate_: @base.null(),
    day_counter_: @time.DayCounter::new(),
    compounding_: Simple,
    frequency_makes_sense: false,
    frequency_: 0.0,
  }
}

///|
/// Creates an interest rate and validates its frequency when required.
pub fn InterestRate::from_rate(
  rate : Rate,
  day_counter : @time.DayCounter,
  compounding : Compounding,
  frequency : @time.Frequency,
) -> InterestRate raise @base.QlError {
  let frequency_makes_sense = match compounding {
    Compounded | SimpleThenCompounded | CompoundedThenSimple => true
    Simple | Continuous => false
  }
  if frequency_makes_sense {
    @base.ql_require(
      frequency != @time.Once && frequency != @time.NoFrequency,
      "frequency not allowed for this interest rate",
    )
  }
  {
    rate_: rate,
    day_counter_: day_counter,
    compounding_: compounding,
    frequency_makes_sense,
    frequency_: @time.Frequency::to_int(frequency).to_double(),
  }
}

///|
pub fn InterestRate::rate(self : InterestRate) -> Rate {
  self.rate_
}

///|
pub fn InterestRate::day_counter(self : InterestRate) -> @time.DayCounter {
  self.day_counter_
}

///|
pub fn InterestRate::compounding(self : InterestRate) -> Compounding {
  self.compounding_
}

///|
pub fn InterestRate::frequency(self : InterestRate) -> @time.Frequency {
  if self.frequency_makes_sense {
    @time.Frequency::from_int(self.frequency_.to_int()) catch {
      _ => NoFrequency
    }
  } else {
    @time.NoFrequency
  }
}

///|
/// Returns the compound factor at a time measured with this rate's day counter.
pub fn InterestRate::compound_factor(
  self : InterestRate,
  time : Double,
) -> Double raise @base.QlError {
  @base.ql_require(
    time >= 0.0,
    "negative time (" + Show::to_string(time) + ") not allowed",
  )
  @base.ql_require(!@base.is_null(self.rate_), "null interest rate")
  match self.compounding_ {
    Simple => 1.0 + self.rate_ * time
    Compounded =>
      @core_math.pow(1.0 + self.rate_ / self.frequency_, self.frequency_ * time)
    Continuous => @core_math.exp(self.rate_ * time)
    SimpleThenCompounded | CompoundedThenSimple =>
      @base.ql_fail(
        Show::to_string(self.compounding_) +
        " is not supported for direct calculations: use the CashFlow methods",
      )
  }
}

///|
pub fn InterestRate::compound_factor_between(
  self : InterestRate,
  first : @time.Date,
  second : @time.Date,
  reference_period_start~ : @time.Date = Default::default(),
  reference_period_end~ : @time.Date = Default::default(),
) -> Double raise @base.QlError {
  @base.ql_require(
    second >= first,
    "d1 (" +
    Show::to_string(first) +
    ") later than d2 (" +
    Show::to_string(second) +
    ")",
  )
  let time = self.day_counter_.year_fraction(
    first,
    second,
    reference_period_start~,
    reference_period_end~,
  )
  self.compound_factor(time)
}

///|
/// Returns the discount factor at a time measured with this rate's day counter.
pub fn InterestRate::discount_factor(
  self : InterestRate,
  time : Double,
) -> Double raise @base.QlError {
  1.0 / self.compound_factor(time)
}

///|
pub fn InterestRate::discount_factor_between(
  self : InterestRate,
  first : @time.Date,
  second : @time.Date,
  reference_period_start~ : @time.Date = Default::default(),
  reference_period_end~ : @time.Date = Default::default(),
) -> Double raise @base.QlError {
  1.0 /
  self.compound_factor_between(
    first,
    second,
    reference_period_start~,
    reference_period_end~,
  )
}

///|
pub fn InterestRate::discount_factor_first_derivative(
  self : InterestRate,
  time : Double,
) -> Double raise @base.QlError {
  let discount = self.discount_factor(time)
  match self.compounding_ {
    Simple => -time * discount * discount
    Compounded => {
      let frequency = self.frequency().to_int().to_double()
      let compound = 1.0 + self.rate_ / frequency
      -time * discount / compound
    }
    Continuous => -time * discount
    SimpleThenCompounded | CompoundedThenSimple =>
      @base.ql_fail(
        Show::to_string(self.compounding_) +
        " is not supported for direct calculations: use the CashFlow methods",
      )
  }
}

///|
pub fn InterestRate::discount_factor_second_derivative(
  self : InterestRate,
  time : Double,
) -> Double raise @base.QlError {
  let discount = self.discount_factor(time)
  match self.compounding_ {
    Simple => 2.0 * time * time * discount * discount * discount
    Compounded => {
      let frequency = self.frequency().to_int().to_double()
      let compound = 1.0 + self.rate_ / frequency
      discount *
      time *
      (frequency * time + 1.0) /
      (frequency * compound * compound)
    }
    Continuous => time * time * discount
    SimpleThenCompounded | CompoundedThenSimple =>
      @base.ql_fail(
        Show::to_string(self.compounding_) +
        " is not supported for direct calculations: use the CashFlow methods",
      )
  }
}

///|
/// Calculates a rate for a compound factor over a time interval.
pub fn InterestRate::implied_rate(
  compound : Double,
  result_day_counter : @time.DayCounter,
  compounding : Compounding,
  frequency : @time.Frequency,
  time : Double,
) -> InterestRate raise @base.QlError {
  @base.ql_require(compound > 0.0, "positive compound factor required")
  let rate = if compound == 1.0 {
    @base.ql_require(
      time >= 0.0,
      "non negative time (" + Show::to_string(time) + ") required",
    )
    0.0
  } else {
    @base.ql_require(
      time > 0.0,
      "positive time (" + Show::to_string(time) + ") required",
    )
    match compounding {
      Simple => (compound - 1.0) / time
      Compounded => {
        let frequency_value = @time.Frequency::to_int(frequency).to_double()
        (@core_math.pow(compound, 1.0 / (frequency_value * time)) - 1.0) *
        frequency_value
      }
      Continuous => @core_math.ln(compound) / time
      SimpleThenCompounded | CompoundedThenSimple =>
        @base.ql_fail(
          Show::to_string(compounding) +
          " is not supported for direct calculations: use the CashFlow methods",
        )
    }
  }
  InterestRate::from_rate(rate, result_day_counter, compounding, frequency)
}

///|
pub fn InterestRate::implied_rate_between(
  compound : Double,
  result_day_counter : @time.DayCounter,
  compounding : Compounding,
  frequency : @time.Frequency,
  first : @time.Date,
  second : @time.Date,
  reference_period_start~ : @time.Date = Default::default(),
  reference_period_end~ : @time.Date = Default::default(),
) -> InterestRate raise @base.QlError {
  @base.ql_require(
    second >= first,
    "d1 (" +
    Show::to_string(first) +
    ") later than d2 (" +
    Show::to_string(second) +
    ")",
  )
  let time = result_day_counter.year_fraction(
    first,
    second,
    reference_period_start~,
    reference_period_end~,
  )
  InterestRate::implied_rate(
    compound, result_day_counter, compounding, frequency, time,
  )
}

///|
pub fn InterestRate::equivalent_rate(
  self : InterestRate,
  compounding : Compounding,
  frequency : @time.Frequency,
  time : Double,
) -> InterestRate raise @base.QlError {
  InterestRate::implied_rate(
    self.compound_factor(time),
    self.day_counter_,
    compounding,
    frequency,
    time,
  )
}

///|
pub fn InterestRate::equivalent_rate_between(
  self : InterestRate,
  result_day_counter : @time.DayCounter,
  compounding : Compounding,
  frequency : @time.Frequency,
  first : @time.Date,
  second : @time.Date,
  reference_period_start~ : @time.Date = Default::default(),
  reference_period_end~ : @time.Date = Default::default(),
) -> InterestRate raise @base.QlError {
  @base.ql_require(
    second >= first,
    "d1 (" +
    Show::to_string(first) +
    ") later than d2 (" +
    Show::to_string(second) +
    ")",
  )
  let original_time = self.day_counter_.year_fraction(
    first,
    second,
    reference_period_start~,
    reference_period_end~,
  )
  let result_time = result_day_counter.year_fraction(
    first,
    second,
    reference_period_start~,
    reference_period_end~,
  )
  InterestRate::implied_rate(
    self.compound_factor(original_time),
    result_day_counter,
    compounding,
    frequency,
    result_time,
  )
}
