// Ported from QuantLib v1.44 ql/pricingengines/bond/discretizedconvertible.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/bond/discretizedconvertible.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006 Theo Boafo
// Copyright (C) 2006, 2007 StatPro Italia srl

///|
pub struct DiscretizedConvertible {
  priv base : @lattice.DiscretizedAssetBase
  priv arguments : @bond.ConvertibleBondArguments
  priv process : @equity.GeneralizedBlackScholesProcess
  priv credit_spread : @observe.Handle[&@quotes.Quote]
  priv stopping_times : Array[Double]
  priv callability_times : Array[Double]
  priv coupon_times : Array[Double]
  priv coupon_amounts : Array[Double]
  priv dividend_times : Array[Double]
  priv dividends : @instruments.DividendSchedule
  priv conversion_probability : @linear_algebra.QlArray
  priv spread_adjusted_rate : @linear_algebra.QlArray
  priv dividend_values : @linear_algebra.QlArray
}

///|
pub fn DiscretizedConvertible::new(
  arguments : @bond.ConvertibleBondArguments,
  process : @equity.GeneralizedBlackScholesProcess,
  dividends : @instruments.DividendSchedule,
  credit_spread : @observe.Handle[&@quotes.Quote],
  grid~ : @lattice.TimeGrid = @lattice.TimeGrid::default(),
) -> DiscretizedConvertible raise @base.QlError {
  // The C++ constructor takes arguments by value, including its vectors.
  let arguments = {
    ..arguments,
    callability_dates: arguments.callability_dates.copy(),
    callability_types: arguments.callability_types.copy(),
    callability_prices: arguments.callability_prices.copy(),
    callability_triggers: arguments.callability_triggers.copy(),
    cashflows: arguments.cashflows.copy(),
  }
  let settlement = arguments.settlement_date
  let kept_dividends : @instruments.DividendSchedule = []
  let dividend_dates = []
  for dividend in dividends {
    if !@core.CashFlow::has_occurred(
        dividend,
        ref_date=settlement,
        include_ref_date=Some(false),
      ) {
      kept_dividends.push(dividend)
      dividend_dates.push(@observe.Event::date(dividend))
    }
  }
  let dividend_values = @linear_algebra.QlArray::new(
    kept_dividends.length(),
    fill=0.0,
  )
  for i, dividend in kept_dividends {
    dividend_values[i] = @core.CashFlow::amount(dividend) *
      process.risk_free_rate().get().discount(dividend_dates[i])
  }
  let day_counter = @curvebase.TermStructure::day_counter(
    process.risk_free_rate().get(),
  )
  guard arguments.exercise is Some(exercise) else {
    @base.ql_fail("no exercise given")
  }
  let stopping_times = []
  for i in 0..<exercise.dates().length() {
    stopping_times.push(day_counter.year_fraction(settlement, exercise.date(i)))
  }
  let callability_times = []
  for date in arguments.callability_dates {
    callability_times.push(day_counter.year_fraction(settlement, date))
  }
  let coupon_times = []
  let coupon_amounts = []
  // The last cash flow is the redemption, already included by reset.
  for i in 0..<(arguments.cashflows.length() - 1) {
    let cashflow = arguments.cashflows[i]
    if !@core.CashFlow::has_occurred(
        cashflow,
        ref_date=settlement,
        include_ref_date=Some(false),
      ) {
      coupon_times.push(
        day_counter.year_fraction(settlement, @observe.Event::date(cashflow)),
      )
      coupon_amounts.push(cashflow.amount())
    }
  }
  let dividend_times = []
  for date in dividend_dates {
    dividend_times.push(day_counter.year_fraction(settlement, date))
  }
  if !grid.empty() {
    for
      times in [stopping_times, coupon_times, callability_times, dividend_times] {
      for i, time in times {
        times[i] = grid.closest_time(time)
      }
    }
  }
  {
    base: @lattice.DiscretizedAssetBase::new(),
    arguments,
    process,
    credit_spread,
    stopping_times,
    callability_times,
    coupon_times,
    coupon_amounts,
    dividend_times,
    dividends: kept_dividends,
    dividend_values,
    conversion_probability: @linear_algebra.QlArray::from_buffer([]),
    spread_adjusted_rate: @linear_algebra.QlArray::from_buffer([]),
  }
}

///|
/// Snapshot of the const conversionProbability overload (K0033).
#alias(conversionProbability)
pub fn DiscretizedConvertible::conversion_probability(
  self : Self,
) -> @linear_algebra.QlArray {
  self.conversion_probability.copy()
}

///|
pub fn DiscretizedConvertible::conversion_probability_mut(
  self : Self,
) -> @linear_algebra.QlArray {
  self.conversion_probability
}

///|
/// Snapshot of the const spreadAdjustedRate overload (K0033).
#alias(spreadAdjustedRate)
pub fn DiscretizedConvertible::spread_adjusted_rate(
  self : Self,
) -> @linear_algebra.QlArray {
  self.spread_adjusted_rate.copy()
}

///|
pub fn DiscretizedConvertible::spread_adjusted_rate_mut(
  self : Self,
) -> @linear_algebra.QlArray {
  self.spread_adjusted_rate
}

///|
/// Snapshot of the const dividendValues overload (K0033).
#alias(dividendValues)
pub fn DiscretizedConvertible::dividend_values(
  self : Self,
) -> @linear_algebra.QlArray {
  self.dividend_values.copy()
}

///|
pub fn DiscretizedConvertible::dividend_values_mut(
  self : Self,
) -> @linear_algebra.QlArray {
  self.dividend_values
}

///|
#alias(mandatoryTimes)
pub fn DiscretizedConvertible::mandatory_times(self : Self) -> Array[Double] {
  let result = self.stopping_times.copy()
  result.append(self.callability_times)
  result.append(self.coupon_times)
  result
}

///|
pub fn DiscretizedConvertible::reset(self : Self, size : Int32) -> Unit raise {
  let values = @lattice.DiscretizedAsset::values_mut(self)
  values.resize(size)
  self.conversion_probability.resize(size)
  self.spread_adjusted_rate.resize(size)
  for j in 0..<size {
    values[j] = self.arguments.redemption
    self.conversion_probability[j] = 0.0
    self.spread_adjusted_rate[j] = 0.0
  }
  let day_counter = @curvebase.TermStructure::day_counter(
    self.process.risk_free_rate().get(),
  )
  @lattice.DiscretizedAsset::adjust_values(self)
  let credit_spread = self.credit_spread.get().value()
  guard self.arguments.exercise is Some(exercise) else {
    @base.ql_fail("no exercise given")
  }
  let risk_free_rate = self.process
    .risk_free_rate()
    .get()
    .zero_rate_date(
      exercise.last_date(),
      day_counter,
      @curvebase.Continuous,
      frequency=@time.NoFrequency,
    )
    .rate()
  for j in 0..<values.length() {
    let probability = self.conversion_probability[j]
    self.spread_adjusted_rate[j] = probability * risk_free_rate +
      (1.0 - probability) * (risk_free_rate + credit_spread)
  }
}

///|
/// Implementation of the protected post-adjustment hook for derived assets (K0016).
pub fn DiscretizedConvertible::post_adjust_values_impl(
  self : Self,
) -> Unit raise {
  guard self.arguments.exercise is Some(exercise) else {
    @base.ql_fail("no exercise given")
  }
  let now = @lattice.DiscretizedAsset::time(self)
  let convertible = match exercise.type_() {
    American => now <= self.stopping_times[1] && now >= self.stopping_times[0]
    European => self.base.is_on_time(self.stopping_times[0])
    Bermudan => {
      let mut convertible = false
      for t in self.stopping_times {
        if self.base.is_on_time(t) {
          convertible = true
        }
      }
      convertible
    }
  }
  for i, t in self.callability_times {
    if self.base.is_on_time(t) {
      self.apply_callability(i, convertible)
    }
  }
  let values = @lattice.DiscretizedAsset::values_mut(self)
  for i, t in self.coupon_times {
    if self.base.is_on_time(t) {
      values.add_scalar_assign(self.coupon_amounts[i])
    }
  }
  if convertible {
    let grid = self.adjusted_grid()
    for j in 0..<values.length() {
      let payoff = self.arguments.conversion_ratio * grid[j]
      if values[j] <= payoff {
        values[j] = payoff
        self.conversion_probability[j] = 1.0
      }
    }
  }
}

///|
fn DiscretizedConvertible::apply_callability(
  self : Self,
  i : Int32,
  convertible : Bool,
) -> Unit raise {
  let grid = self.adjusted_grid()
  let values = @lattice.DiscretizedAsset::values_mut(self)
  let price = self.arguments.callability_prices[i]
  match self.arguments.callability_types[i] {
    Call => {
      let ratio = self.arguments.conversion_ratio
      let trigger = self.arguments.callability_triggers[i]
      if !@base.is_null(trigger) {
        let threshold = self.arguments.redemption / ratio * trigger
        for j in 0..<values.length() {
          if grid[j] >= threshold {
            values[j] = @cmp.minimum(
              @cmp.maximum(ratio * grid[j], price),
              values[j],
            )
          }
        }
      } else if convertible {
        for j in 0..<values.length() {
          values[j] = @cmp.minimum(
            @cmp.maximum(ratio * grid[j], price),
            values[j],
          )
        }
      } else {
        for j in 0..<values.length() {
          values[j] = @cmp.minimum(price, values[j])
        }
      }
    }
    Put =>
      for j in 0..<values.length() {
        values[j] = @cmp.maximum(price, values[j])
      }
  }
}

///|
fn DiscretizedConvertible::adjusted_grid(
  self : Self,
) -> @linear_algebra.QlArray raise {
  let now = @lattice.DiscretizedAsset::time(self)
  guard @lattice.DiscretizedAsset::method_(self) is Some(lattice) else {
    @base.ql_fail("discretized asset has no lattice method")
  }
  let grid = lattice.grid(now).copy()
  for i, t in self.dividend_times {
    if t >= now || @math.close(t, now) {
      let risk_free = self.process.risk_free_rate()
      let discount = risk_free.get().discount_time(t) /
        risk_free.get().discount_time(now)
      for j in 0..<grid.length() {
        grid[j] += self.dividends[i].amount_for(grid[j]) * discount
      }
    }
  }
  grid
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedConvertible with fn base(self) {
  self.base
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedConvertible with fn publish_self(
  self,
) {
  publish_discretized_convertible(self)
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedConvertible with fn reset(
  self,
  size,
) {
  self.reset(size)
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedConvertible with fn mandatory_times(
  self,
) {
  self.mandatory_times()
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedConvertible with fn post_adjust_values_impl(
  self,
) {
  self.post_adjust_values_impl()
}
