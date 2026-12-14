// Ported from QuantLib v1.44 ql/termstructures/volatility/optionlet/optionletstripper2.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/optionlet/optionletstripper2.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2010 Ferdinando Ametrano
// Copyright (C) 2026 Kyrylo Protsenko

///|
/// Extends a first-stage strip with optionlet volatilities calibrated to ATM caps.
pub struct OptionletStripper2 {
  priv state : OptionletStripperBase
  priv stripper1 : OptionletStripper1
  priv atm_curve : @observe.Handle[@capfloor_vol.CapFloorTermVolCurve]
  priv expiry_count : Int32
  priv mut atm_strikes : Array[Double]
  priv mut atm_prices : Array[Double]
  priv mut spreads : Array[Double]
}

///|
pub fn OptionletStripper2::new(
  stripper1 : OptionletStripper1,
  atm_curve : @observe.Handle[@capfloor_vol.CapFloorTermVolCurve],
) -> Self raise @base.QlError {
  let state = OptionletStripperBase::new(
    OptionletStripper::term_vol_surface(stripper1),
    OptionletStripper::ibor_index(stripper1),
    volatility_type=OptionletStripper::volatility_type_base(stripper1),
    displacement=OptionletStripper::displacement_base(stripper1),
    optionlet_frequency?=OptionletStripper::optionlet_frequency(stripper1),
    payment_lag=OptionletStripper::payment_lag(stripper1),
  )
  let day_counter = OptionletStripper::day_counter_base(stripper1)
  let curve = atm_curve.get()
  let expiry_count = curve.option_tenors().length()
  @base.ql_require(
    day_counter.equal(@curvebase.TermStructure::day_counter(curve)),
    "different day counters provided",
  )
  let node = state.stripped_optionlet_base.lazy_base.node()
  node.register_with(@observe.Observable::node(stripper1))
  node.register_with(@observe.Observable::node(atm_curve))
  {
    state,
    stripper1,
    atm_curve,
    expiry_count,
    atm_strikes: Array::make(expiry_count, 0.0),
    atm_prices: Array::make(expiry_count, 0.0),
    spreads: Array::make(expiry_count, 0.0),
  }
}

///|
pub fn OptionletStripper2::atmCapFloorStrikes(
  self : Self,
) -> Array[Double] raise @base.QlError {
  @base.ql_wrap(() => @observe.LazyObjectBehavior::calculate(self))
  self.atm_strikes.copy()
}

///|
pub fn OptionletStripper2::atmCapFloorPrices(
  self : Self,
) -> Array[Double] raise @base.QlError {
  @base.ql_wrap(() => @observe.LazyObjectBehavior::calculate(self))
  self.atm_prices.copy()
}

///|
pub fn OptionletStripper2::spreadsVol(
  self : Self,
) -> Array[Double] raise @base.QlError {
  @base.ql_wrap(() => @observe.LazyObjectBehavior::calculate(self))
  self.spreads.copy()
}

///|
pub fn OptionletStripper2::performCalculations(
  self : Self,
) -> Unit raise @base.QlError {
  let source = self.stripper1
  let dates = StrippedOptionletBase::optionlet_fixing_dates(source)
  let payment_dates = OptionletStripper::optionlet_payment_dates(source)
  let accrual_periods = OptionletStripper::optionlet_accrual_periods(source)
  let times = StrippedOptionletBase::optionlet_fixing_times(source)
  let rates = StrippedOptionletBase::atm_optionlet_rates(source)
  let strikes = Array(capacity=times.length())
  let vols = Array(capacity=times.length())
  for i in 0..<times.length() {
    strikes.push(
      StrippedOptionletBase::checked_optionlet_strikes(source, i).to_owned(),
    )
    vols.push(
      StrippedOptionletBase::optionlet_volatilities(source, i).to_owned(),
    )
  }

  let curve = self.atm_curve.get()
  let expiries = curve.option_tenors()
  let expiry_times = curve.option_times()
  let expiry_count = self.expiry_count
  // D0317: a shorter relinked ATM curve would index past the C++ vectors.
  @base.ql_require(
    expiries.length() >= expiry_count,
    "ATM curve has fewer than \{expiry_count} option expiries",
  )
  let forwarding = self.state.ibor_index.ibor_base().term_structure_
  let caps = Array(capacity=expiry_count)
  let counts = Array(capacity=expiry_count)
  let atm_strikes = Array(capacity=expiry_count)
  let atm_prices = Array(capacity=expiry_count)
  for j in 0..<expiry_count {
    let atm_vol = @capfloor_vol.CapFloorTermVolatilityStructure::volatility_time(
      curve,
      expiry_times[j],
      33.3333,
    )
    let engine = self.state.make_cap_floor_pricing_engine_with_quote(
      forwarding,
      @quotes.make_quote_handle(atm_vol),
    )
    let leg = self.state.make_cap_floor_leg(expiries[j])
    if self.state.is_overnight_index() && leg.length() > vols.length() {
      @base.ql_require(
        false,
        "ATM cap/floor for expiry \{@time.short_period(expiries[j]).format()} extends beyond the source optionlet surface",
      )
    }
    // D0317: guard the C++ front() call for an empty leg.
    guard leg.get(0) is Some(first) else {
      @base.ql_fail(
        "empty cap/floor leg for option expiry \{@time.short_period(expiries[j]).format()}",
      )
    }
    let first_fixing = stripper2_fixing_date(first)
    let count = leg.length().min(vols.length())
    // A fixing before the first node uses the first two nodes for extrapolation.
    counts.push(
      if first_fixing < dates[0] {
        @base.ql_require(
          vols.length() >= 2,
          "cannot extrapolate an ATM cap/floor fixing before the first optionlet date from fewer than two optionlet nodes",
        )
        count.max(2)
      } else {
        count
      },
    )
    let discount = forwarding.get()
    let strike = @cashflows.CashFlows::atmRate(
      leg,
      discount,
      include_settlement_date_flows=Some(false),
      settlement_date=@curvebase.TermStructure::reference_date(discount),
    )
    let cap = @capfloor_engine.CapFloor::with_strikes(Cap, leg, [strike])
    cap.set_pricing_engine(engine)
    caps.push(cap)
    atm_strikes.push(strike)
    atm_prices.push(@base.ql_wrap(() => @valuation.Instrument::npv(cap)))
  }

  let adapter = StrippedOptionletAdapter::new(source)
  @curvebase.TermStructure::enable_extrapolation(adapter)
  let base_vol : @observe.Handle[&@optionlet.OptionletVolatilityStructure] = @observe.Handle::new(vol => {
      @observe.Observable::node(vol)
    },
  )
  base_vol.link_to(Some(adapter))
  let spreads = Array(capacity=expiry_count)
  let solver = @solvers1d.Brent::new()
  solver.set_max_evaluations(10000)
  for j in 0..<expiry_count {
    spreads.push(
      self.implied_spread(
        base_vol,
        caps[j],
        atm_strikes[j],
        atm_prices[j],
        expiries[j],
        solver,
      ),
    )
  }

  for j in 0..<expiry_count {
    let strike = atm_strikes[j]
    for i in 0..<counts[j] {
      let unadjusted = @optionlet.OptionletVolatilityStructure::volatility_time(
        adapter,
        times[i],
        strike,
      )
      let row = strikes[i]
      let insert_at = for lo = 0, hi = row.length(); lo < hi; {
        let mid = lo + (hi - lo) / 2
        if row[mid] < strike {
          continue mid + 1, hi
        }
        continue lo, mid
      } nobreak {
        lo
      }
      row.insert(insert_at, strike)
      vols[i].insert(insert_at, unadjusted + spreads[j])
    }
  }

  // Publish a complete calibration only after all caps and rows succeed.
  for i in 0..<times.length() {
    self.state.optionlet_dates[i] = dates[i]
    self.state.optionlet_payment_dates[i] = payment_dates[i]
    self.state.optionlet_accrual_periods[i] = accrual_periods[i]
    self.state.optionlet_times[i] = times[i]
    self.state.atm_optionlet_rates[i] = rates[i]
    self.state.optionlet_strikes[i] = strikes[i]
    self.state.optionlet_volatilities[i] = vols[i]
  }
  self.atm_strikes = atm_strikes
  self.atm_prices = atm_prices
  self.spreads = spreads
}

///|
fn stripper2_fixing_date(
  cashflow : &@cashflows.CashFlow,
) -> @time.Date raise @base.QlError {
  guard @coupons.as_floating_rate_coupon(cashflow) is Some(coupon) else {
    @base.ql_fail("ATM cap/floor cashflow is not a floating-rate coupon")
  }
  @coupons.FloatingRateCoupon::fixingDate(coupon)
}

///|
fn OptionletStripper2::implied_spread(
  self : Self,
  base_vol : @observe.Handle[&@optionlet.OptionletVolatilityStructure],
  cap : @capfloor_engine.CapFloor,
  strike : Double,
  price : Double,
  expiry : @time.Period,
  solver : @solvers1d.Brent,
) -> Double raise @base.QlError {
  let underlying = base_vol.get()
  let mut min_base_vol = @base.QL_MAX_REAL
  for cashflow in cap.floatingLeg() {
    let vol = @optionlet.OptionletVolatilityStructure::volatility_date(
      underlying,
      stripper2_fixing_date(cashflow),
      strike,
      extrapolate=true,
    )
    if vol < min_base_vol {
      min_base_vol = vol
    }
  }
  @base.ql_require(
    min_base_vol != @base.QL_MAX_REAL,
    "empty cap/floor leg for option expiry \{@time.short_period(expiry).format()}",
  )
  @base.ql_require(
    min_base_vol >= 0.0,
    "negative optionlet volatility at ATM strike \{strike}",
  )

  let spread = @quotes.SimpleQuote::new(Some(-1.0))
  let spreaded = @optionlet.SpreadedOptionletVolatility::new(
    base_vol,
    @quotes.quote_handle(spread),
  )
  let spreaded_handle : @observe.Handle[
    &@optionlet.OptionletVolatilityStructure,
  ] = @observe.Handle::new(vol => @observe.Observable::node(vol))
  spreaded_handle.link_to(Some(spreaded))
  cap.set_pricing_engine(
    self.state.make_cap_floor_pricing_engine(
      self.state.ibor_index.ibor_base().term_structure_,
      spreaded_handle,
    ),
  )
  let objective : AtmCapPriceError = { cap, spread, price, }
  let value_at_zero = objective.price_error(0.0)
  if @math.close(value_at_zero, 0.0) {
    return 0.0
  }
  let accuracy = 1.0e-6
  if value_at_zero > 0.0 {
    let min_spread = -min_base_vol
    if !(min_base_vol > 0.0) || !(objective.price_error(min_spread) <= 0.0) {
      @base.ql_require(
        false,
        "ATM cap/floor price for option expiry \{@time.short_period(expiry).format()} is below the minimum attainable price",
      )
    }
    return @base.ql_wrap(() => {
      solver.solve_with_bracket(
        objective,
        accuracy,
        0.5 * min_spread,
        min_spread,
        0.0,
      )
    })
  }
  let max_spread = 0.1
  let value_at_max = objective.price_error(max_spread)
  if !(value_at_max >= 0.0) {
    @base.ql_require(
      false,
      "ATM cap/floor price for option expiry \{@time.short_period(expiry).format()} requires a volatility spread greater than \{max_spread}",
    )
  }
  @base.ql_wrap(() => {
    solver.solve_with_bracket(
      objective,
      accuracy,
      0.5 * max_spread,
      0.0,
      max_spread,
    )
  })
}

///|
priv struct AtmCapPriceError {
  cap : @capfloor_engine.CapFloor
  spread : @quotes.SimpleQuote
  price : Double
}

///|
fn AtmCapPriceError::price_error(
  self : Self,
  spread : Double,
) -> Double raise @base.QlError {
  if spread != @quotes.Quote::value(self.spread) {
    self.spread.set_value(spread)
  }
  @base.ql_wrap(() => @valuation.Instrument::npv(self.cap)) - self.price
}

///|
impl @solvers1d.SolverFunction for AtmCapPriceError with fn value(self, spread) {
  self.price_error(spread)
}

///|
impl @solvers1d.SolverFunction for AtmCapPriceError with fn derivative(_, _) {
  None
}

///|
pub impl OptionletStripper for OptionletStripper2 with fn optionlet_stripper_base(
  self,
) {
  self.state
}

///|
pub impl StrippedOptionletBase for OptionletStripper2 with fn stripped_optionlet_base(
  self,
) {
  self.state.stripped_optionlet_base
}

///|
pub impl StrippedOptionletBase for OptionletStripper2 with fn as_optionlet_stripper(
  self,
) {
  let stripper : &OptionletStripper = self
  Some(stripper)
}

///|
pub impl StrippedOptionletBase for OptionletStripper2 with fn checked_optionlet_strikes(
  self,
  index,
) {
  OptionletStripper::optionlet_strikes_checked(self, index)
}

///|
pub impl StrippedOptionletBase for OptionletStripper2 with fn optionlet_volatilities(
  self,
  index,
) {
  OptionletStripper::optionlet_volatilities_base(self, index)
}

///|
pub impl StrippedOptionletBase for OptionletStripper2 with fn optionlet_fixing_dates(
  self,
) {
  OptionletStripper::optionlet_fixing_dates_base(self)
}

///|
pub impl StrippedOptionletBase for OptionletStripper2 with fn optionlet_fixing_times(
  self,
) {
  OptionletStripper::optionlet_fixing_times_base(self)
}

///|
pub impl StrippedOptionletBase for OptionletStripper2 with fn optionlet_maturities(
  self,
) {
  OptionletStripper::optionlet_maturities_base(self)
}

///|
pub impl StrippedOptionletBase for OptionletStripper2 with fn atm_optionlet_rates(
  self,
) {
  OptionletStripper::atm_optionlet_rates_base(self)
}

///|
pub impl StrippedOptionletBase for OptionletStripper2 with fn day_counter(self) {
  OptionletStripper::day_counter_base(self)
}

///|
pub impl StrippedOptionletBase for OptionletStripper2 with fn calendar(self) {
  OptionletStripper::calendar_base(self)
}

///|
pub impl StrippedOptionletBase for OptionletStripper2 with fn checked_settlement_days(
  self,
) {
  OptionletStripper::settlement_days_checked(self)
}

///|
pub impl StrippedOptionletBase for OptionletStripper2 with fn business_day_convention(
  self,
) {
  OptionletStripper::business_day_convention_base(self)
}

///|
pub impl StrippedOptionletBase for OptionletStripper2 with fn volatility_type(
  self,
) {
  OptionletStripper::volatility_type_base(self)
}

///|
pub impl StrippedOptionletBase for OptionletStripper2 with fn displacement(self) {
  OptionletStripper::displacement_base(self)
}

///|
pub impl @observe.Observable for OptionletStripper2 with fn node(self) {
  self.state.stripped_optionlet_base.lazy_base.node()
}

///|
pub impl @observe.LazyObjectBehavior for OptionletStripper2 with fn base(self) {
  self.state.stripped_optionlet_base.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for OptionletStripper2 with fn perform_calculations(
  self,
) {
  self.performCalculations()
}
