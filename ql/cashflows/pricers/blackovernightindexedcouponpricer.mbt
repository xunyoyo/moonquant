// Ported from QuantLib v1.44 ql/cashflows/blackovernightindexedcouponpricer.hpp.
// Ported from QuantLib v1.44 ql/cashflows/blackovernightindexedcouponpricer.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2020 Quaternion Risk Management Ltd

///|
priv struct BlackOvernightRate {
  swaplet_rate : Double
  forward : Double
  gearing : Double
}

///|
priv struct BlackOvernightPricing {
  mut rate : BlackOvernightRate?
  mut effective_caplet_volatility : Double
  mut effective_floorlet_volatility : Double
}

///|
fn BlackOvernightPricing::new() -> Self {
  {
    rate: None,
    effective_caplet_volatility: @base.null(),
    effective_floorlet_volatility: @base.null(),
  }
}

///|
fn BlackOvernightPricing::reset(self : Self) -> Unit {
  self.rate = None
  self.effective_caplet_volatility = @base.null()
  self.effective_floorlet_volatility = @base.null()
}

///|
fn BlackOvernightPricing::initialized_rate(
  self : Self,
) -> BlackOvernightRate raise @base.QlError {
  match self.rate {
    Some(rate) => rate
    None => @base.ql_fail("pricer not initialized")
  }
}

///|
fn BlackOvernightPricing::record_volatility(
  self : Self,
  option_type : @valuation.OptionType,
  std_dev : Double,
  effective_time : Double,
) -> Unit {
  let value = std_dev / effective_time.sqrt()
  match option_type {
    @valuation.Call => self.effective_caplet_volatility = value
    @valuation.Put => self.effective_floorlet_volatility = value
  }
}

///|
fn black_overnight_coupon(
  pricer : &@coupons_swaps.OvernightIndexedCouponPricer,
) -> @coupons_swaps.OvernightIndexedCoupon raise @base.QlError {
  match pricer.overnight_coupon() {
    Some(coupon) => coupon
    None => @base.ql_fail("pricer not initialized")
  }
}

///|
fn black_overnight_today() -> @time.Date raise @base.QlError {
  match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
}

///|
fn black_overnight_formula(
  option_type : @valuation.OptionType,
  strike : Double,
  forward : Double,
  std_dev : Double,
  volatility_type : @volatility.VolatilityType,
  shift : Double,
) -> Double raise @base.QlError {
  match volatility_type {
    @volatility.ShiftedLognormal =>
      @formulas.black_formula(
        option_type,
        strike,
        forward,
        std_dev,
        displacement=shift,
      )
    @volatility.Normal =>
      @formulas.bachelier_black_formula(option_type, strike, forward, std_dev)
  }
}

///|
fn BlackOvernightPricing::global_rate(
  self : Self,
  pricer : &@coupons_swaps.OvernightIndexedCouponPricer,
  class_name : String,
  option_type : @valuation.OptionType,
  strike : Double,
) -> Double raise @base.QlError {
  let rate = self.initialized_rate()
  let coupon = black_overnight_coupon(pricer)
  if @coupons_swaps.FloatingRateCoupon::fixingDate(coupon) <=
    black_overnight_today() {
    let intrinsic = match option_type {
      @valuation.Call => rate.forward - strike
      @valuation.Put => strike - rate.forward
    }
    return rate.gearing * intrinsic.max(0.0)
  }

  let handle = pricer.capletVolatility()
  @base.ql_require(
    !handle.empty(),
    "\{class_name}: missing optionlet volatility",
  )
  let fixing_dates = coupon.fixingDates()
  @base.ql_require(
    !fixing_dates.is_empty(),
    "\{class_name}: empty fixing dates",
  )
  let vol = handle.get()
  let volatility_type = vol.volatility_type()
  let shift = vol.displacement()
  let end = fixing_dates[fixing_dates.length() - 1]
  let effective_time = @curvebase.TermStructure::time_from_reference(vol, end)
  let std_dev = if pricer.effectiveVolatilityInput() {
    vol.volatility_date(end, strike) * effective_time.sqrt()
  } else {
    // Lyashenko and Mercurio, section 6.3. Volatility decays linearly over
    // the fixing period.
    let start = fixing_dates[0]
    let start_time = @curvebase.TermStructure::time_from_reference(vol, start)
    let end_time = @curvebase.TermStructure::time_from_reference(vol, end)
    let first_vol_date = @curvebase.TermStructure::reference_date(vol).add_days(
      1,
    )
    let sigma = vol.volatility_date(
      if start > first_vol_date {
        start
      } else {
        first_vol_date
      },
      strike,
    )
    let mut t = start_time.max(0.0)
    if !@qlmath.close_enough(end_time, t) {
      t += @math.pow(end_time - t, 3.0) /
        @math.pow(end_time - start_time, 2.0) /
        3.0
    }
    sigma * t.sqrt()
  }
  self.record_volatility(option_type, std_dev, effective_time)
  rate.gearing *
  black_overnight_formula(
    option_type,
    strike,
    rate.forward,
    std_dev,
    volatility_type,
    shift,
  )
}

///|
fn capped_floored_rate(
  rate : Double,
  option_type : @valuation.OptionType,
  strike : Double,
) -> Double {
  match option_type {
    @valuation.Call => rate.min(strike)
    @valuation.Put => rate.max(strike)
  }
}

///|
fn accumulate_daily_rate(
  averaging : @core.RateAveraging,
  accumulated : Double,
  rate : Double,
  dt : Double,
) -> Double {
  match averaging {
    @core.Compound => accumulated * (1.0 + rate * dt)
    @core.Simple => accumulated + rate * dt
  }
}

///|
fn BlackOvernightPricing::local_rate(
  self : Self,
  pricer : &@coupons_swaps.OvernightIndexedCouponPricer,
  class_name : String,
  option_type : @valuation.OptionType,
  strike : Double,
) -> Double raise @base.QlError {
  @base.ql_require(
    !pricer.effectiveVolatilityInput(),
    "\{class_name}::optionletRateLocal() does not support effective volatility input.",
  )
  ignore(self.initialized_rate())
  let coupon = black_overnight_coupon(pricer)
  let averaging = pricer.averaging_method()
  let spread = @coupons_swaps.FloatingRateCoupon::spread(coupon)
  let compound_spread = coupon.compoundSpreadDaily()
  let abs_strike = if compound_spread { strike + spread } else { strike }

  let index = coupon.index
  let fixing_dates = coupon.fixingDates()
  let dt = coupon.dt()
  let n = dt.length()
  let lockout = coupon.lockoutDays()
  @base.ql_require(
    lockout < n,
    "rate cutoff (\{lockout}) must be less than number of fixings in period (\{n})",
  )
  let cutoff = n - lockout
  let today = black_overnight_today()
  let mut i = 0
  let initial = if averaging == @core.Compound { 1.0 } else { 0.0 }
  let mut adjusted = initial
  let mut raw = adjusted
  while i < n {
    let date = fixing_dates[i.min(cutoff)]
    if date > today {
      break
    }
    let fixing = if date == today {
      // Today's historical fixing is optional. Forecast if it is unavailable.
      @curvebase.Index::past_fixing(index, today) catch {
        _ => @base.null()
      }
    } else {
      let past = @curvebase.Index::past_fixing(index, date)
      @base.ql_require(
        !@base.is_null(past),
        "Missing \{@curvebase.Index::name(index)} fixing for \{date}",
      )
      past
    }
    if @base.is_null(fixing) {
      break
    }
    let rate = if compound_spread { fixing + spread } else { fixing }
    adjusted = accumulate_daily_rate(
      averaging,
      adjusted,
      capped_floored_rate(rate, option_type, abs_strike),
      dt[i],
    )
    raw = accumulate_daily_rate(averaging, raw, rate, dt[i])
    i += 1
    if date == today {
      break
    }
  }

  let dates = coupon.valueDates()
  let day_counter = @core.Coupon::day_counter(coupon)
  let sign = match option_type {
    @valuation.Call => -1.0
    @valuation.Put => 1.0
  }
  if i < n {
    let forwarding = index.as_ibor_index().forwarding_term_structure()
    @base.ql_require(
      !forwarding.empty(),
      "null term structure set to this instance of \{@curvebase.Index::name(index)}",
    )
    let curve = forwarding.get()
    let start_discount = curve.discount(dates[i])
    let mut end_discount = curve.discount(dates[cutoff.max(i)])
    if cutoff < n {
      // Continue the one-calendar-day discount factor through the lockout.
      let cutoff_discount = curve.discount(dates[cutoff].add_days(1)) /
        curve.discount(dates[cutoff])
      end_discount *= @math.pow(
        cutoff_discount,
        dates[n].days_since(dates[cutoff]).to_double(),
      )
    }

    let end = dates[dates.length() - 1]
    let tau = day_counter.year_fraction(dates[i], end)
    let average = -@math.ln(end_discount / start_discount) / tau
    let vol = pricer.capletVolatility().get()
    let midpoint = (
        @curvebase.TermStructure::time_from_reference(vol, dates[i]) +
        @curvebase.TermStructure::time_from_reference(vol, dates[cutoff])
      ) /
      2.0
    let std_dev = vol.volatility_time(midpoint, strike) * midpoint.sqrt()
    let shift = vol.displacement()
    let volatility_type = vol.volatility_type()
    let option_value = black_overnight_formula(
      option_type, strike, average, std_dev, volatility_type, shift,
    )
    let effective_time = @curvebase.TermStructure::time_from_reference(
      vol,
      fixing_dates[fixing_dates.length() - 1],
    )
    self.record_volatility(option_type, std_dev, effective_time)

    let raw_average = if compound_spread { average + spread } else { average }
    let adjusted_average = raw_average + sign * option_value
    let days = end.days_since(dates[i]).to_double()
    let daily_tau = day_counter.year_fraction(dates[i], end) / days
    match averaging {
      @core.Compound => {
        adjusted *= @math.pow(1.0 + daily_tau * adjusted_average, days)
        raw *= @math.pow(1.0 + daily_tau * raw_average, days)
      }
      @core.Simple => {
        adjusted += daily_tau * adjusted_average * days
        raw += daily_tau * raw_average * days
      }
    }
  }

  let use_accrual = match averaging {
    @core.Compound => lockout == 0
    @core.Simple => @coupons_swaps.FloatingRateCoupon::fixingDays(coupon) == 0
  }
  let tau = if use_accrual {
    @core.Coupon::accrual_period(coupon)
  } else {
    day_counter.year_fraction(dates[0], dates[dates.length() - 1])
  }
  let gearing = @coupons_swaps.FloatingRateCoupon::gearing(coupon)
  let mut rate = (adjusted - initial) / tau * gearing
  let mut raw_rate = (raw - initial) / tau * gearing
  if !compound_spread {
    rate += spread
    raw_rate += spread
  }
  sign * (rate - raw_rate)
}

///|
/// Pricer for compounded overnight coupons with global or daily caps and floors.
pub struct BlackCompoundingOvernightIndexedCouponPricer {
  priv underlying_pricer : @coupons_swaps.CompoundingOvernightIndexedCouponPricer
  priv pricing : BlackOvernightPricing
}

///|
pub fn BlackCompoundingOvernightIndexedCouponPricer::new(
  volatility? : @observe.Handle[&@optionlet.OptionletVolatilityStructure],
  effective_volatility_input~ : Bool = false,
) -> Self raise @base.QlError {
  let underlying_pricer = @coupons_swaps.CompoundingOvernightIndexedCouponPricer::new(
    volatility?,
    effective_volatility_input~,
  )
  observe_caplet_handle(underlying_pricer)
  { underlying_pricer, pricing: BlackOvernightPricing::new(), }
}

///|
/// Pricer for arithmetically averaged overnight coupons with global or daily caps and floors.
pub struct BlackAveragingOvernightIndexedCouponPricer {
  priv underlying_pricer : @coupons_swaps.ArithmeticAveragedOvernightIndexedCouponPricer
  priv pricing : BlackOvernightPricing
}

///|
pub fn BlackAveragingOvernightIndexedCouponPricer::new(
  volatility? : @observe.Handle[&@optionlet.OptionletVolatilityStructure],
  effective_volatility_input~ : Bool = false,
) -> Self raise @base.QlError {
  let underlying_pricer = @coupons_swaps.ArithmeticAveragedOvernightIndexedCouponPricer::new(
    mean_reversion=0.03,
    volatility=0.0,
    by_approx=false,
    caplet_volatility?=volatility,
    effective_volatility_input~,
  )
  observe_caplet_handle(underlying_pricer)
  { underlying_pricer, pricing: BlackOvernightPricing::new(), }
}

///|
fn observe_caplet_handle(
  pricer : &@coupons_swaps.OvernightIndexedCouponPricer,
) -> Unit raise @base.QlError {
  // QuantLib also observes empty handles, which can be linked after binding.
  let handle = pricer.capletVolatility()
  @observe.Observable::node(pricer).register_with(
    @observe.Observable::node(handle),
  )
}

///|
fn set_black_overnight_volatility(
  pricer : &@coupons_swaps.OvernightIndexedCouponPricer,
  value : @observe.Handle[&@optionlet.OptionletVolatilityStructure],
) -> Unit raise @base.QlError {
  let node = @observe.Observable::node(pricer)
  let dependency = @observe.Observable::node(value)
  // Check for a dependency cycle before the base setter detaches the old handle.
  node.register_with(dependency)
  pricer.setCapletVolatility(value)
  if value.empty() {
    node.register_with(dependency)
  }
}

///|
let black_compounding_pricer_name = "BlackCompoundingOvernightIndexedCouponPricer"

///|
let black_averaging_pricer_name = "BlackAveragingOvernightIndexedCouponPricer"

///|
fn initialize_black_overnight_base(
  pricer : &@coupons_swaps.FloatingRateCouponPricer,
  coupon : &@coupons_swaps.FloatingRateCoupon,
) -> Unit raise @base.QlError {
  pricer.initialize(coupon) catch {
    @base.QlError::Failure(
      "OvernightIndexedCouponPricer: expected OvernightIndexedCoupon",
    ) => @base.ql_fail("OvernightIndexedCouponPricer: unsupported coupon type")
    error => raise error
  }
}

///|
pub impl @observe.Observable for BlackCompoundingOvernightIndexedCouponPricer with fn node(
  self,
) {
  @observe.Observable::node(self.underlying_pricer)
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for BlackCompoundingOvernightIndexedCouponPricer with fn as_overnight_pricer(
  self,
) {
  Some(self)
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for BlackCompoundingOvernightIndexedCouponPricer with fn initialize(
  self,
  coupon,
) raise @base.QlError {
  let underlying = self.underlying_pricer
  initialize_black_overnight_base(underlying, coupon)
  self.pricing.reset()
  let gearing = @coupons_swaps.FloatingRateCoupon::gearing(coupon)
  // The base swaplet calculation also stores the effective spread and index
  // fixing from the same compounding pass.
  let swaplet_rate = @coupons_swaps.FloatingRateCouponPricer::swapletRate(
    underlying,
  )
  self.pricing.rate = Some({
    swaplet_rate,
    forward: underlying.effective_index_fixing,
    gearing,
  })
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for BlackCompoundingOvernightIndexedCouponPricer with fn swapletRate(
  self,
) raise @base.QlError {
  self.pricing.initialized_rate().swaplet_rate
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for BlackCompoundingOvernightIndexedCouponPricer with fn swapletPrice(
  _self,
) raise @base.QlError {
  @base.ql_fail(
    "BlackCompoundingOvernightIndexedCouponPricer::swapletPrice() not provided",
  )
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for BlackCompoundingOvernightIndexedCouponPricer with fn capletPrice(
  _self,
  _strike,
) raise @base.QlError {
  @base.ql_fail(
    "BlackCompoundingOvernightIndexedCouponPricer::capletPrice() not provided",
  )
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for BlackCompoundingOvernightIndexedCouponPricer with fn floorletPrice(
  _self,
  _strike,
) raise @base.QlError {
  @base.ql_fail(
    "BlackCompoundingOvernightIndexedCouponPricer::floorletPrice() not provided",
  )
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for BlackCompoundingOvernightIndexedCouponPricer with fn capletRate(
  self,
  strike,
) raise @base.QlError {
  @coupons_swaps.OvernightIndexedCouponPricer::caplet_rate_for(
    self, strike, false,
  )
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for BlackCompoundingOvernightIndexedCouponPricer with fn floorletRate(
  self,
  strike,
) raise @base.QlError {
  @coupons_swaps.OvernightIndexedCouponPricer::floorlet_rate_for(
    self, strike, false,
  )
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackCompoundingOvernightIndexedCouponPricer with fn caplet_rate_for(
  self,
  strike,
  daily,
) raise @base.QlError {
  if daily {
    self.pricing.local_rate(
      self,
      "BlackAverageONIndexedCouponPricer",
      @valuation.Call,
      strike,
    )
  } else {
    self.pricing.global_rate(
      self,
      black_compounding_pricer_name,
      @valuation.Call,
      strike,
    )
  }
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackCompoundingOvernightIndexedCouponPricer with fn floorlet_rate_for(
  self,
  strike,
  daily,
) raise @base.QlError {
  if daily {
    self.pricing.local_rate(
      self,
      "BlackAverageONIndexedCouponPricer",
      @valuation.Put,
      strike,
    )
  } else {
    self.pricing.global_rate(
      self,
      black_compounding_pricer_name,
      @valuation.Put,
      strike,
    )
  }
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackCompoundingOvernightIndexedCouponPricer with fn overnight_coupon(
  self,
) {
  @coupons_swaps.OvernightIndexedCouponPricer::overnight_coupon(
    self.underlying_pricer,
  )
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackCompoundingOvernightIndexedCouponPricer with fn overnight_pricer_base(
  self,
) {
  @coupons_swaps.OvernightIndexedCouponPricer::overnight_pricer_base(
    self.underlying_pricer,
  )
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackCompoundingOvernightIndexedCouponPricer with fn averaging_method(
  _self,
) {
  @core.Compound
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackCompoundingOvernightIndexedCouponPricer with fn effectiveVolatilityInput(
  self,
) {
  @coupons_swaps.OvernightIndexedCouponPricer::effectiveVolatilityInput(
    self.underlying_pricer,
  )
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackCompoundingOvernightIndexedCouponPricer with fn setEffectiveVolatilityInput(
  self,
  value,
) {
  @coupons_swaps.OvernightIndexedCouponPricer::setEffectiveVolatilityInput(
    self.underlying_pricer,
    value,
  )
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackCompoundingOvernightIndexedCouponPricer with fn capletVolatility(
  self,
) {
  @coupons_swaps.OvernightIndexedCouponPricer::capletVolatility(
    self.underlying_pricer,
  )
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackCompoundingOvernightIndexedCouponPricer with fn setCapletVolatility(
  self,
  value,
) raise @base.QlError {
  set_black_overnight_volatility(self.underlying_pricer, value)
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackCompoundingOvernightIndexedCouponPricer with fn effectiveCapletVolatility(
  self,
) {
  self.pricing.effective_caplet_volatility
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackCompoundingOvernightIndexedCouponPricer with fn effectiveFloorletVolatility(
  self,
) {
  self.pricing.effective_floorlet_volatility
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackCompoundingOvernightIndexedCouponPricer with fn averageRate(
  self,
  date,
) raise @base.QlError {
  @coupons_swaps.OvernightIndexedCouponPricer::averageRate(
    self.underlying_pricer,
    date,
  )
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackCompoundingOvernightIndexedCouponPricer with fn effectiveSpread(
  self,
) raise @base.QlError {
  @coupons_swaps.OvernightIndexedCouponPricer::effectiveSpread(
    self.underlying_pricer,
  )
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackCompoundingOvernightIndexedCouponPricer with fn effectiveIndexFixing(
  self,
) raise @base.QlError {
  @coupons_swaps.OvernightIndexedCouponPricer::effectiveIndexFixing(
    self.underlying_pricer,
  )
}

///|
pub impl @observe.Observable for BlackAveragingOvernightIndexedCouponPricer with fn node(
  self,
) {
  @observe.Observable::node(self.underlying_pricer)
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for BlackAveragingOvernightIndexedCouponPricer with fn as_overnight_pricer(
  self,
) {
  Some(self)
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for BlackAveragingOvernightIndexedCouponPricer with fn initialize(
  self,
  coupon,
) raise @base.QlError {
  let underlying = self.underlying_pricer
  initialize_black_overnight_base(underlying, coupon)
  self.pricing.reset()
  let overnight = black_overnight_coupon(underlying)
  if overnight.averagingMethod() == @core.Compound {
    @base.ql_fail(
      "Averaging method required to be simple for BlackAveragingOvernightIndexedCouponPricer",
    )
  }
  let gearing = @coupons_swaps.FloatingRateCoupon::gearing(coupon)
  let swaplet_rate = @coupons_swaps.FloatingRateCouponPricer::swapletRate(
    underlying,
  )
  let forward = (
      swaplet_rate - @coupons_swaps.FloatingRateCoupon::spread(overnight)
    ) /
    @coupons_swaps.FloatingRateCoupon::gearing(overnight)
  self.pricing.rate = Some({ swaplet_rate, forward, gearing, })
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for BlackAveragingOvernightIndexedCouponPricer with fn swapletRate(
  self,
) raise @base.QlError {
  self.pricing.initialized_rate().swaplet_rate
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for BlackAveragingOvernightIndexedCouponPricer with fn swapletPrice(
  _self,
) raise @base.QlError {
  @base.ql_fail(
    "BlackAveragingOvernightIndexedCouponPricer::swapletPrice() not provided",
  )
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for BlackAveragingOvernightIndexedCouponPricer with fn capletPrice(
  _self,
  _strike,
) raise @base.QlError {
  @base.ql_fail(
    "BlackAveragingOvernightIndexedCouponPricer::capletPrice() not provided",
  )
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for BlackAveragingOvernightIndexedCouponPricer with fn floorletPrice(
  _self,
  _strike,
) raise @base.QlError {
  @base.ql_fail(
    "BlackAveragingOvernightIndexedCouponPricer::floorletPrice() not provided",
  )
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for BlackAveragingOvernightIndexedCouponPricer with fn capletRate(
  self,
  strike,
) raise @base.QlError {
  @coupons_swaps.OvernightIndexedCouponPricer::caplet_rate_for(
    self, strike, false,
  )
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for BlackAveragingOvernightIndexedCouponPricer with fn floorletRate(
  self,
  strike,
) raise @base.QlError {
  @coupons_swaps.OvernightIndexedCouponPricer::floorlet_rate_for(
    self, strike, false,
  )
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackAveragingOvernightIndexedCouponPricer with fn caplet_rate_for(
  self,
  strike,
  daily,
) raise @base.QlError {
  if daily {
    self.pricing.local_rate(
      self,
      black_averaging_pricer_name,
      @valuation.Call,
      strike,
    )
  } else {
    self.pricing.global_rate(
      self,
      black_averaging_pricer_name,
      @valuation.Call,
      strike,
    )
  }
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackAveragingOvernightIndexedCouponPricer with fn floorlet_rate_for(
  self,
  strike,
  daily,
) raise @base.QlError {
  if daily {
    self.pricing.local_rate(
      self,
      black_averaging_pricer_name,
      @valuation.Put,
      strike,
    )
  } else {
    self.pricing.global_rate(
      self,
      black_averaging_pricer_name,
      @valuation.Put,
      strike,
    )
  }
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackAveragingOvernightIndexedCouponPricer with fn overnight_coupon(
  self,
) {
  @coupons_swaps.OvernightIndexedCouponPricer::overnight_coupon(
    self.underlying_pricer,
  )
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackAveragingOvernightIndexedCouponPricer with fn overnight_pricer_base(
  self,
) {
  @coupons_swaps.OvernightIndexedCouponPricer::overnight_pricer_base(
    self.underlying_pricer,
  )
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackAveragingOvernightIndexedCouponPricer with fn averaging_method(
  _self,
) {
  @core.Simple
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackAveragingOvernightIndexedCouponPricer with fn effectiveVolatilityInput(
  self,
) {
  @coupons_swaps.OvernightIndexedCouponPricer::effectiveVolatilityInput(
    self.underlying_pricer,
  )
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackAveragingOvernightIndexedCouponPricer with fn setEffectiveVolatilityInput(
  self,
  value,
) {
  @coupons_swaps.OvernightIndexedCouponPricer::setEffectiveVolatilityInput(
    self.underlying_pricer,
    value,
  )
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackAveragingOvernightIndexedCouponPricer with fn capletVolatility(
  self,
) {
  @coupons_swaps.OvernightIndexedCouponPricer::capletVolatility(
    self.underlying_pricer,
  )
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackAveragingOvernightIndexedCouponPricer with fn setCapletVolatility(
  self,
  value,
) raise @base.QlError {
  set_black_overnight_volatility(self.underlying_pricer, value)
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackAveragingOvernightIndexedCouponPricer with fn effectiveCapletVolatility(
  self,
) {
  self.pricing.effective_caplet_volatility
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackAveragingOvernightIndexedCouponPricer with fn effectiveFloorletVolatility(
  self,
) {
  self.pricing.effective_floorlet_volatility
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackAveragingOvernightIndexedCouponPricer with fn averageRate(
  self,
  date,
) raise @base.QlError {
  @coupons_swaps.OvernightIndexedCouponPricer::averageRate(
    self.underlying_pricer,
    date,
  )
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackAveragingOvernightIndexedCouponPricer with fn effectiveSpread(
  self,
) raise @base.QlError {
  @coupons_swaps.OvernightIndexedCouponPricer::effectiveSpread(
    self.underlying_pricer,
  )
}

///|
pub impl @coupons_swaps.OvernightIndexedCouponPricer for BlackAveragingOvernightIndexedCouponPricer with fn effectiveIndexFixing(
  self,
) raise @base.QlError {
  @coupons_swaps.OvernightIndexedCouponPricer::effectiveIndexFixing(
    self.underlying_pricer,
  )
}
