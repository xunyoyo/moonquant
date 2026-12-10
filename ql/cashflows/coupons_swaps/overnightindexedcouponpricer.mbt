// Ported from QuantLib v1.44 ql/cashflows/overnightindexedcouponpricer.hpp.
// Ported from QuantLib v1.44 ql/cashflows/overnightindexedcouponpricer.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Roland Lichters
// Copyright (C) 2009 Ferdinando Ametrano
// Copyright (C) 2014 Peter Caspers
// Copyright (C) 2016 Stefano Fondi
// Copyright (C) 2017 Joseph Jeisman
// Copyright (C) 2017 Fabrice Lecuyer

///|
pub(open) trait OvernightIndexedCouponPricer: FloatingRateCouponPricer {
  fn overnight_coupon(Self) -> OvernightIndexedCoupon?
  fn overnight_pricer_base(Self) -> OvernightIndexedCouponPricerBase
  fn averaging_method(Self) -> @core.RateAveraging
  fn effectiveVolatilityInput(Self) -> Bool
  fn setEffectiveVolatilityInput(Self, Bool) -> Unit
  fn capletVolatility(Self) -> @observe.Handle[
    &@optionlet.OptionletVolatilityStructure,
  ]
  fn setCapletVolatility(
    Self,
    @observe.Handle[&@optionlet.OptionletVolatilityStructure],
  ) -> Unit raise @base.QlError
  fn effectiveCapletVolatility(Self) -> Double
  fn effectiveFloorletVolatility(Self) -> Double
  fn averageRate(Self, @time.Date) -> Double raise @base.QlError
  fn caplet_rate_for(Self, Double, Bool) -> Double raise @base.QlError
  fn floorlet_rate_for(Self, Double, Bool) -> Double raise @base.QlError
  fn effectiveSpread(Self) -> Double raise @base.QlError
  fn effectiveIndexFixing(Self) -> Double raise @base.QlError
}

///|
pub struct OvernightIndexedCouponPricerBase {
  node : @observe.Node
  mut coupon : OvernightIndexedCoupon?
  mut effective_volatility_input : Bool
  mut caplet_volatility : @observe.Handle[
    &@optionlet.OptionletVolatilityStructure,
  ]
  effective_caplet_volatility : Double
  effective_floorlet_volatility : Double
}

///|
pub fn OvernightIndexedCouponPricerBase::new(
  volatility? : @observe.Handle[&@optionlet.OptionletVolatilityStructure],
  effective_volatility_input? : Bool,
) -> OvernightIndexedCouponPricerBase raise @base.QlError {
  let handle = match volatility {
    Some(value) => value
    None => @observe.Handle::new(value => @observe.Observable::node(value))
  }
  let node = @observe.Node::new()
  if !handle.empty() {
    ignore(node.register_with(@observe.Observable::node(handle)))
  }
  {
    node,
    coupon: None,
    effective_volatility_input: effective_volatility_input.unwrap_or(false),
    caplet_volatility: handle,
    effective_caplet_volatility: @base.null(),
    effective_floorlet_volatility: @base.null(),
  }
}

///|
pub impl @observe.Observable for OvernightIndexedCouponPricerBase with fn node(
  self,
) {
  self.node
}

///|
pub struct CompoundingOvernightIndexedCouponPricer {
  base : OvernightIndexedCouponPricerBase
  mut swaplet_rate : Double
  mut effective_spread : Double
  mut effective_index_fixing : Double
}

///|
pub fn CompoundingOvernightIndexedCouponPricer::new(
  volatility? : @observe.Handle[&@optionlet.OptionletVolatilityStructure],
  effective_volatility_input? : Bool,
) -> CompoundingOvernightIndexedCouponPricer raise @base.QlError {
  {
    base: OvernightIndexedCouponPricerBase::new(
      volatility?,
      effective_volatility_input?,
    ),
    swaplet_rate: @base.null(),
    effective_spread: @base.null(),
    effective_index_fixing: @base.null(),
  }
}

///|
pub impl @observe.Observable for CompoundingOvernightIndexedCouponPricer with fn node(
  self,
) {
  self.base.node
}

///|
pub impl FloatingRateCouponPricer for CompoundingOvernightIndexedCouponPricer with fn as_overnight_pricer(
  self,
) {
  Some(self)
}

///|
pub impl FloatingRateCouponPricer for CompoundingOvernightIndexedCouponPricer with fn initialize(
  self,
  coupon,
) raise @base.QlError {
  let overnight_coupon = match as_overnight_indexed_coupon(coupon) {
    Some(value) => value
    None =>
      @base.ql_fail(
        "OvernightIndexedCouponPricer: expected OvernightIndexedCoupon",
      )
  }
  self.base.coupon = Some(overnight_coupon)
}

///|
pub impl FloatingRateCouponPricer for CompoundingOvernightIndexedCouponPricer with fn swapletRate(
  self,
) raise @base.QlError {
  let coupon = match self.base.coupon {
    Some(value) => value
    None => @base.ql_fail("pricer not initialized")
  }
  let result = self.compute(coupon, @core.Coupon::accrual_end_date(coupon))
  self.swaplet_rate = result.0
  self.effective_spread = result.1
  self.effective_index_fixing = result.2
  self.swaplet_rate
}

///|
pub impl FloatingRateCouponPricer for CompoundingOvernightIndexedCouponPricer with fn swapletPrice(
  self,
) raise @base.QlError {
  @base.ql_fail("swapletPrice not available")
}

///|
pub impl FloatingRateCouponPricer for CompoundingOvernightIndexedCouponPricer with fn capletPrice(
  self,
  _strike,
) raise @base.QlError {
  @base.ql_fail("capletPrice not available")
}

///|
pub impl FloatingRateCouponPricer for CompoundingOvernightIndexedCouponPricer with fn floorletPrice(
  self,
  _strike,
) raise @base.QlError {
  @base.ql_fail("floorletPrice not available")
}

///|
pub impl FloatingRateCouponPricer for CompoundingOvernightIndexedCouponPricer with fn capletRate(
  self,
  _strike,
) raise @base.QlError {
  @base.ql_fail("capletRate not available")
}

///|
pub impl FloatingRateCouponPricer for CompoundingOvernightIndexedCouponPricer with fn floorletRate(
  self,
  _strike,
) raise @base.QlError {
  @base.ql_fail("floorletRate not available")
}

///|
pub impl OvernightIndexedCouponPricer for CompoundingOvernightIndexedCouponPricer with fn overnight_coupon(
  self,
) {
  self.base.coupon
}

///|
pub impl OvernightIndexedCouponPricer for CompoundingOvernightIndexedCouponPricer with fn overnight_pricer_base(
  self,
) {
  self.base
}

///|
pub impl OvernightIndexedCouponPricer for CompoundingOvernightIndexedCouponPricer with fn averaging_method(
  _self,
) {
  @core.Compound
}

///|
pub impl OvernightIndexedCouponPricer for CompoundingOvernightIndexedCouponPricer with fn effectiveVolatilityInput(
  self,
) {
  self.base.effective_volatility_input
}

///|
pub impl OvernightIndexedCouponPricer for CompoundingOvernightIndexedCouponPricer with fn setEffectiveVolatilityInput(
  self,
  value,
) {
  self.base.effective_volatility_input = value
}

///|
pub impl OvernightIndexedCouponPricer for CompoundingOvernightIndexedCouponPricer with fn capletVolatility(
  self,
) {
  self.base.caplet_volatility
}

///|
pub impl OvernightIndexedCouponPricer for CompoundingOvernightIndexedCouponPricer with fn setCapletVolatility(
  self,
  value,
) raise @base.QlError {
  let old_node = @observe.Observable::node(self.base.caplet_volatility)
  let _ = self.base.node.unregister_with(old_node)
  self.base.caplet_volatility = value
  if !value.empty() {
    ignore(self.base.node.register_with(@observe.Observable::node(value)))
  }
  FloatingRateCouponPricer::update(self)
}

///|
pub impl OvernightIndexedCouponPricer for CompoundingOvernightIndexedCouponPricer with fn effectiveCapletVolatility(
  self,
) {
  self.base.effective_caplet_volatility
}

///|
pub impl OvernightIndexedCouponPricer for CompoundingOvernightIndexedCouponPricer with fn effectiveFloorletVolatility(
  self,
) {
  self.base.effective_floorlet_volatility
}

///|
pub impl OvernightIndexedCouponPricer for CompoundingOvernightIndexedCouponPricer with fn averageRate(
  self,
  date,
) raise @base.QlError {
  let coupon = match self.base.coupon {
    Some(value) => value
    None => @base.ql_fail("pricer not initialized")
  }
  self.compute(coupon, date).0
}

///|
pub impl OvernightIndexedCouponPricer for CompoundingOvernightIndexedCouponPricer with fn effectiveSpread(
  self,
) raise @base.QlError {
  let coupon = match self.base.coupon {
    Some(value) => value
    None => @base.ql_fail("pricer not initialized")
  }
  let result = self.compute(coupon, @core.Coupon::accrual_end_date(coupon))
  self.effective_spread = result.1
  self.effective_spread
}

///|
pub impl OvernightIndexedCouponPricer for CompoundingOvernightIndexedCouponPricer with fn effectiveIndexFixing(
  self,
) raise @base.QlError {
  let coupon = match self.base.coupon {
    Some(value) => value
    None => @base.ql_fail("pricer not initialized")
  }
  let result = self.compute(coupon, @core.Coupon::accrual_end_date(coupon))
  self.effective_index_fixing = result.2
  self.effective_index_fixing
}

///|
pub impl OvernightIndexedCouponPricer for CompoundingOvernightIndexedCouponPricer with fn caplet_rate_for(
  _self,
  _strike,
  _daily,
) raise @base.QlError {
  @base.ql_fail(
    "CompoundingOvernightIndexedCouponPricer::capletRate(Rate, bool) not implemented",
  )
}

///|
pub impl OvernightIndexedCouponPricer for CompoundingOvernightIndexedCouponPricer with fn floorlet_rate_for(
  _self,
  _strike,
  _daily,
) raise @base.QlError {
  @base.ql_fail(
    "CompoundingOvernightIndexedCouponPricer::floorletRate(Rate, bool) not implemented",
  )
}

///|
fn CompoundingOvernightIndexedCouponPricer::compute(
  _self : CompoundingOvernightIndexedCouponPricer,
  coupon : OvernightIndexedCoupon,
  date : @time.Date,
) -> (Double, Double, Double) raise @base.QlError {
  let rate_dates = coupon.interest_dates
  let value_dates = coupon.value_dates
  let fixing_dates = coupon.fixing_dates
  let dc = @indexes.InterestRateIndex::day_counter(coupon.index)
  let shifted = coupon.observation_shift && coupon.floating.fixing_days > 0
  let spread = coupon.floating.spread
  let n = overnight_fixing_count(coupon, date)
  let (today, historical) = overnight_historical_fixings(coupon, n)
  let mut i = 0
  let mut factor = 1.0
  let mut factor_without_spread = 1.0
  let growth = fn(
    fixing : Double,
    i : Int32,
  ) -> (Double, Double) raise @base.QlError {
    let span = if shifted || date >= rate_dates[i + 1] {
      coupon.fixing_dt[i]
    } else {
      dc.year_fraction(rate_dates[i], date)
    }
    let base = 1.0 + fixing * span
    (
      base,
      if coupon.compound_spread_daily {
        base + spread * span
      } else {
        base
      },
    )
  }
  for fixing in historical {
    let (plain, with_spread) = growth(fixing, i)
    factor_without_spread *= plain
    factor *= with_spread
    i += 1
  }
  if i < n {
    let curve = overnight_forward_curve(coupon)
    let reference = @curvebase.TermStructure::reference_date(curve)
    @base.ql_require(
      reference <= value_dates[i] &&
      (
        @curvebase.TermStructure::allows_extrapolation(curve) ||
        value_dates[n] <= @curvebase.TermStructure::max_date(curve)
      ),
      "coupon requires a range wider than is supported by the term structure",
    )
    if coupon.canApplyTelescopicFormula() {
      let first = if i == 0 && !shifted && value_dates[0] < rate_dates[0] {
        1
      } else {
        i
      }
      let end = n.min(value_dates.length() - 1 - coupon.lockout_days)
      let last = if shifted || value_dates[end] <= date { end } else { end - 1 }
      if first < last {
        while i < first {
          let fixing = @curvebase.Index::fixing(coupon.index, fixing_dates[i])
          let (plain, with_spread) = growth(fixing, i)
          factor_without_spread *= plain
          factor *= with_spread
          i += 1
        }
        let ratio = curve.discount(value_dates[first]) /
          curve.discount(value_dates[last])
        factor *= ratio
        factor_without_spread *= ratio
        i = last
      }
    }
    while i < n {
      // Today may lack a historical value. Index::fixing applies its usual settings here.
      let fixing = @curvebase.Index::fixing(coupon.index, fixing_dates[i])
      let (plain, with_spread) = growth(fixing, i)
      factor_without_spread *= plain
      factor *= with_spread
      i += 1
    }
  }
  ignore(today)
  let elapsed = if shifted {
    dc.year_fraction(value_dates[0], value_dates[n])
  } else {
    dc.year_fraction(
      rate_dates[0],
      if date < rate_dates[n] {
        date
      } else {
        rate_dates[n]
      },
    )
  }
  let rate = (factor - 1.0) / elapsed
  let geared = coupon.floating.gearing * rate
  if coupon.compound_spread_daily {
    let effective_spread = rate - (factor_without_spread - 1.0) / elapsed
    (geared, effective_spread, rate - effective_spread)
  } else {
    (geared + spread, spread, rate)
  }
}

///|
fn overnight_fixing_count(
  coupon : OvernightIndexedCoupon,
  date : @time.Date,
) -> Int32 {
  let mut count = 0
  while count < coupon.fixing_dates.length() &&
        coupon.interest_dates[count] < date {
    count += 1
  }
  count
}

///|
fn overnight_historical_fixings(
  coupon : OvernightIndexedCoupon,
  count : Int32,
) -> (@time.Date, Array[Double]) raise @base.QlError {
  let today = @observe.Settings::current()
    .evaluation_date()
    .unwrap_or(@time.Date::todays_date())
  let history = @curvebase.Index::time_series(coupon.index)
  let fixings : Array[Double] = []
  let mut i = 0
  while i < count && coupon.fixing_dates[i] < today {
    let date = coupon.fixing_dates[i]
    let fixing = history.get(date)
    @base.ql_require(
      !@base.is_null(fixing),
      "Missing \{@curvebase.Index::name(coupon.index)} fixing for \{date}",
    )
    fixings.push(fixing)
    i += 1
  }
  if i < count && coupon.fixing_dates[i] == today {
    let fixing = history.get(today)
    if !@base.is_null(fixing) {
      fixings.push(fixing)
    }
  }
  (today, fixings)
}

///|
fn overnight_forward_curve(
  coupon : OvernightIndexedCoupon,
) -> &@yield.YieldTermStructure raise @base.QlError {
  let forwarding = coupon.index.as_ibor_index().forwarding_term_structure()
  @base.ql_require(
    !forwarding.empty(),
    "null term structure set to this instance of \{@curvebase.Index::name(coupon.index)}",
  )
  forwarding.get()
}

///|
pub struct ArithmeticAveragedOvernightIndexedCouponPricer {
  base : OvernightIndexedCouponPricerBase
  mean_reversion : Double
  volatility : Double
  by_approx : Bool
}

///|
pub fn ArithmeticAveragedOvernightIndexedCouponPricer::new(
  mean_reversion~ : Double = 0.03,
  volatility~ : Double = 0.0,
  by_approx~ : Bool = false,
  caplet_volatility? : @observe.Handle[&@optionlet.OptionletVolatilityStructure],
  effective_volatility_input? : Bool,
) -> ArithmeticAveragedOvernightIndexedCouponPricer raise @base.QlError {
  {
    base: OvernightIndexedCouponPricerBase::new(
      volatility?=caplet_volatility,
      effective_volatility_input?,
    ),
    mean_reversion,
    volatility,
    by_approx,
  }
}

///|
pub impl @observe.Observable for ArithmeticAveragedOvernightIndexedCouponPricer with fn node(
  self,
) {
  self.base.node
}

///|
pub impl FloatingRateCouponPricer for ArithmeticAveragedOvernightIndexedCouponPricer with fn as_overnight_pricer(
  self,
) {
  Some(self)
}

///|
pub impl FloatingRateCouponPricer for ArithmeticAveragedOvernightIndexedCouponPricer with fn initialize(
  self,
  coupon,
) raise @base.QlError {
  match as_overnight_indexed_coupon(coupon) {
    Some(value) => self.base.coupon = Some(value)
    None =>
      @base.ql_fail(
        "OvernightIndexedCouponPricer: expected OvernightIndexedCoupon",
      )
  }
}

///|
pub impl FloatingRateCouponPricer for ArithmeticAveragedOvernightIndexedCouponPricer with fn swapletRate(
  self,
) raise @base.QlError {
  let coupon = match self.base.coupon {
    Some(value) => value
    None => @base.ql_fail("pricer not initialized")
  }
  self.average_rate_at(coupon, @core.Coupon::accrual_end_date(coupon))
}

///|
pub impl FloatingRateCouponPricer for ArithmeticAveragedOvernightIndexedCouponPricer with fn swapletPrice(
  _self,
) raise @base.QlError {
  @base.ql_fail("swapletPrice not available")
}

///|
pub impl FloatingRateCouponPricer for ArithmeticAveragedOvernightIndexedCouponPricer with fn capletPrice(
  _self,
  _strike,
) raise @base.QlError {
  @base.ql_fail("capletPrice not available")
}

///|
pub impl FloatingRateCouponPricer for ArithmeticAveragedOvernightIndexedCouponPricer with fn floorletPrice(
  _self,
  _strike,
) raise @base.QlError {
  @base.ql_fail("floorletPrice not available")
}

///|
pub impl FloatingRateCouponPricer for ArithmeticAveragedOvernightIndexedCouponPricer with fn capletRate(
  _self,
  _strike,
) raise @base.QlError {
  @base.ql_fail("capletRate not available")
}

///|
pub impl FloatingRateCouponPricer for ArithmeticAveragedOvernightIndexedCouponPricer with fn floorletRate(
  _self,
  _strike,
) raise @base.QlError {
  @base.ql_fail("floorletRate not available")
}

///|
pub impl OvernightIndexedCouponPricer for ArithmeticAveragedOvernightIndexedCouponPricer with fn overnight_coupon(
  self,
) {
  self.base.coupon
}

///|
pub impl OvernightIndexedCouponPricer for ArithmeticAveragedOvernightIndexedCouponPricer with fn overnight_pricer_base(
  self,
) {
  self.base
}

///|
pub impl OvernightIndexedCouponPricer for ArithmeticAveragedOvernightIndexedCouponPricer with fn averaging_method(
  _self,
) {
  @core.Simple
}

///|
pub impl OvernightIndexedCouponPricer for ArithmeticAveragedOvernightIndexedCouponPricer with fn effectiveVolatilityInput(
  self,
) {
  self.base.effective_volatility_input
}

///|
pub impl OvernightIndexedCouponPricer for ArithmeticAveragedOvernightIndexedCouponPricer with fn setEffectiveVolatilityInput(
  self,
  value,
) {
  self.base.effective_volatility_input = value
}

///|
pub impl OvernightIndexedCouponPricer for ArithmeticAveragedOvernightIndexedCouponPricer with fn capletVolatility(
  self,
) {
  self.base.caplet_volatility
}

///|
pub impl OvernightIndexedCouponPricer for ArithmeticAveragedOvernightIndexedCouponPricer with fn setCapletVolatility(
  self,
  value,
) raise @base.QlError {
  let old_node = @observe.Observable::node(self.base.caplet_volatility)
  let _ = self.base.node.unregister_with(old_node)
  self.base.caplet_volatility = value
  if !value.empty() {
    ignore(self.base.node.register_with(@observe.Observable::node(value)))
  }
  FloatingRateCouponPricer::update(self)
}

///|
pub impl OvernightIndexedCouponPricer for ArithmeticAveragedOvernightIndexedCouponPricer with fn effectiveCapletVolatility(
  self,
) {
  self.base.effective_caplet_volatility
}

///|
pub impl OvernightIndexedCouponPricer for ArithmeticAveragedOvernightIndexedCouponPricer with fn effectiveFloorletVolatility(
  self,
) {
  self.base.effective_floorlet_volatility
}

///|
pub impl OvernightIndexedCouponPricer for ArithmeticAveragedOvernightIndexedCouponPricer with fn averageRate(
  self,
  date,
) raise @base.QlError {
  let coupon = match self.base.coupon {
    Some(value) => value
    None => @base.ql_fail("pricer not initialized")
  }
  self.average_rate_at(coupon, date)
}

///|
pub impl OvernightIndexedCouponPricer for ArithmeticAveragedOvernightIndexedCouponPricer with fn effectiveSpread(
  _self,
) raise @base.QlError {
  @base.ql_fail("effectiveSpread not available for arithmetic averaging")
}

///|
pub impl OvernightIndexedCouponPricer for ArithmeticAveragedOvernightIndexedCouponPricer with fn effectiveIndexFixing(
  _self,
) raise @base.QlError {
  @base.ql_fail("effectiveIndexFixing not available for arithmetic averaging")
}

///|
pub impl OvernightIndexedCouponPricer for ArithmeticAveragedOvernightIndexedCouponPricer with fn caplet_rate_for(
  _self,
  _strike,
  _daily,
) raise @base.QlError {
  @base.ql_fail(
    "ArithmeticAveragedOvernightIndexedCouponPricer::capletRate(Rate, bool) not implemented",
  )
}

///|
pub impl OvernightIndexedCouponPricer for ArithmeticAveragedOvernightIndexedCouponPricer with fn floorlet_rate_for(
  _self,
  _strike,
  _daily,
) raise @base.QlError {
  @base.ql_fail(
    "ArithmeticAveragedOvernightIndexedCouponPricer::floorletRate(Rate, bool) not implemented",
  )
}

///|
fn ArithmeticAveragedOvernightIndexedCouponPricer::average_rate_at(
  self : ArithmeticAveragedOvernightIndexedCouponPricer,
  coupon : OvernightIndexedCoupon,
  date : @time.Date,
) -> Double raise @base.QlError {
  let dates = coupon.interest_dates
  let value_dates = coupon.value_dates
  let fixing_dates = coupon.fixing_dates
  let intervals = coupon.fixing_dt
  let n = overnight_fixing_count(coupon, date)
  let (_, historical) = overnight_historical_fixings(coupon, n)
  let mut accrued = 0.0
  for i, fixing in historical {
    let dt = if date < dates[i + 1] {
      @time.DayCounter::year_fraction(
        @indexes.InterestRateIndex::day_counter(coupon.index),
        dates[i],
        date,
      )
    } else {
      intervals[i]
    }
    accrued += fixing * dt
  }
  let i = historical.length()
  if i < n {
    let curve = overnight_forward_curve(coupon)
    let te = @curvebase.TermStructure::time_from_reference(
      curve,
      value_dates[n],
    )
    let mrs = self.mean_reversion
    let vol = self.volatility
    if self.by_approx {
      let ts = @curvebase.TermStructure::time_from_reference(
        curve,
        value_dates[i],
      )
      let span = te - ts
      let decay = 1.0 - @math.exp(-mrs * span)
      let variance = vol * vol
      let adj1 = variance /
        (4.0 * mrs * mrs * mrs) *
        (1.0 - @math.exp(-2.0 * mrs * ts)) *
        decay *
        decay
      let adj2 = variance /
        (2.0 * mrs * mrs) *
        (
          span -
          decay * decay / mrs -
          (1.0 - @math.exp(-2.0 * mrs * span)) / (2.0 * mrs)
        )
      accrued += @math.ln(
          curve.discount(value_dates[i]) / curve.discount(value_dates[n]),
        ) -
        adj1 -
        adj2
    } else {
      for j = i; j < n; j = j + 1 {
        let fixing = @curvebase.Index::fixing(coupon.index, fixing_dates[j])
        let start = @curvebase.TermStructure::time_from_reference(
          curve,
          value_dates[j],
        )
        let end = @curvebase.TermStructure::time_from_reference(
          curve,
          value_dates[j + 1],
        )
        let end_decay = @math.exp(-mrs * end)
        let adjustment = @math.exp(
          0.5 *
          vol *
          vol /
          (mrs * mrs * mrs) *
          (@math.exp(2.0 * mrs * start) - 1.0) *
          (end_decay - @math.exp(-mrs * te)) *
          (end_decay - @math.exp(-mrs * start)),
        )
        accrued += adjustment * (1.0 + fixing * intervals[j]) - 1.0
      }
    }
  }
  let rate = accrued / @core.Coupon::accrued_period(coupon, date)
  coupon.floating.gearing * rate + coupon.floating.spread
}
