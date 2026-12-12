// Ported from QuantLib v1.44 ql/cashflows/couponpricer.hpp.
// Ported from QuantLib v1.44 ql/cashflows/couponpricer.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2007 Cristina Duminuco
// Copyright (C) 2011 Ferdinando Ametrano

///|
pub(open) trait FloatingRateCouponPricer: @observe.Observable {
  fn swapletPrice(Self) -> Double raise @base.QlError
  fn swapletRate(Self) -> Double raise @base.QlError
  fn capletPrice(Self, Double) -> Double raise @base.QlError
  fn capletRate(Self, Double) -> Double raise @base.QlError
  fn floorletPrice(Self, Double) -> Double raise @base.QlError
  fn floorletRate(Self, Double) -> Double raise @base.QlError
  fn initialize(Self, &FloatingRateCoupon) -> Unit raise @base.QlError
  fn update(Self) -> Unit = _
  fn as_ibor_pricer(Self) -> &IborCouponPricer? = _
  fn as_overnight_pricer(Self) -> &OvernightIndexedCouponPricer? = _
  fn as_cms_pricer(Self) -> &CmsCouponPricer? = _
  fn as_mean_reverting_pricer(Self) -> &MeanRevertingPricer? = _
  fn as_cms_spread_pricer(Self) -> &CmsSpreadCouponPricer? = _
  fn as_range_accrual_pricer(Self) -> &RangeAccrualPricer? = _
  fn as_multiple_resets_pricer(Self) -> &MultipleResetsPricer? = _
}

///|
impl FloatingRateCouponPricer with fn update(self) {
  self.node().touch()
}

///|
impl FloatingRateCouponPricer with fn as_ibor_pricer(_self) {
  None
}

///|
impl FloatingRateCouponPricer with fn as_overnight_pricer(_self) {
  None
}

///|
impl FloatingRateCouponPricer with fn as_cms_pricer(_self) {
  None
}

///|
impl FloatingRateCouponPricer with fn as_mean_reverting_pricer(_self) {
  None
}

///|
impl FloatingRateCouponPricer with fn as_cms_spread_pricer(_self) {
  None
}

///|
impl FloatingRateCouponPricer with fn as_range_accrual_pricer(_self) {
  None
}

///|
impl FloatingRateCouponPricer with fn as_multiple_resets_pricer(_self) {
  None
}

///|
pub(open) trait IborCouponPricer: FloatingRateCouponPricer {
  fn useIndexedCoupon(Self) -> Bool
  fn capletVolatility(Self) -> @observe.Handle[
    &@optionlet.OptionletVolatilityStructure,
  ]
  fn setCapletVolatility(
    Self,
    @observe.Handle[&@optionlet.OptionletVolatilityStructure],
  ) -> Unit raise @base.QlError
  fn initializeCachedData(Self, &IborCoupon) -> Unit raise @base.QlError
}

///|
pub(open) trait CmsCouponPricer: FloatingRateCouponPricer {
  fn swaptionVolatility(Self) -> @observe.Handle[
    &@swaption.SwaptionVolatilityStructure,
  ]
  fn setSwaptionVolatility(
    Self,
    @observe.Handle[&@swaption.SwaptionVolatilityStructure],
  ) -> Unit raise @base.QlError
}

///|
pub(open) trait MeanRevertingPricer {
  fn meanReversion(Self) -> Double
  fn setMeanReversion(Self, @observe.Handle[&@quotes.Quote]) -> Unit raise @base.QlError
}

///|
#derive(Eq)
pub(all) enum TimingAdjustment {
  Black76
  BivariateLognormal
}

///|
pub struct IborCouponPricerBase {
  mut caplet_volatility : @observe.Handle[
    &@optionlet.OptionletVolatilityStructure,
  ]
  use_indexed_coupon : Bool
  mut coupon : &FloatingRateCoupon?
  mut index : &@indexes.InterestRateIndex?
  mut fixing_date : @time.Date
  mut gearing : Double
  mut spread : Double
  mut accrual_period : Double
  mut fixing_value_date : @time.Date
  mut fixing_end_date : @time.Date
  mut fixing_maturity_date : @time.Date
  mut spanning_time : Double
  mut spanning_time_index_maturity : Double
  node : @observe.Node
}

///|
pub fn IborCouponPricerBase::new(
  caplet_volatility : @observe.Handle[&@optionlet.OptionletVolatilityStructure],
  use_indexed_coupon? : Bool,
) -> IborCouponPricerBase raise @base.QlError {
  let node = @observe.Node::new()
  if !caplet_volatility.empty() {
    ignore(node.register_with(@observe.Observable::node(caplet_volatility)))
  }
  {
    caplet_volatility,
    use_indexed_coupon: use_indexed_coupon.unwrap_or(!usingAtParCoupons()),
    coupon: None,
    index: None,
    fixing_date: @base.null(),
    gearing: 0.0,
    spread: 0.0,
    accrual_period: 0.0,
    fixing_value_date: @base.null(),
    fixing_end_date: @base.null(),
    fixing_maturity_date: @base.null(),
    spanning_time: 0.0,
    spanning_time_index_maturity: 0.0,
    node,
  }
}

///|
pub impl @observe.Observable for IborCouponPricerBase with fn node(self) {
  self.node
}

///|
pub fn BlackIborCouponPricer::new(
  volatility? : @observe.Handle[&@optionlet.OptionletVolatilityStructure],
  timing_adjustment~ : TimingAdjustment = Black76,
  correlation~ : @observe.Handle[&@quotes.Quote] = @quotes.make_quote_handle(
    1.0,
  ),
  use_indexed_coupon? : Bool,
) -> BlackIborCouponPricer raise @base.QlError {
  let caplet_volatility = match volatility {
    Some(value) => value
    None => @observe.Handle::new(value => @observe.Observable::node(value))
  }
  let base = IborCouponPricerBase::new(caplet_volatility, use_indexed_coupon?)
  base.node.register_with(@observe.Observable::node(correlation))
  { base, timing_adjustment, correlation, discount: @base.null(), }
}

///|
pub struct BlackIborCouponPricer {
  base : IborCouponPricerBase
  timing_adjustment : TimingAdjustment
  correlation : @observe.Handle[&@quotes.Quote]
  mut discount : Double
}

///|
pub impl @observe.Observable for BlackIborCouponPricer with fn node(self) {
  self.base.node
}

///|
pub impl FloatingRateCouponPricer for BlackIborCouponPricer with fn as_ibor_pricer(
  self,
) {
  Some(self)
}

///|
pub impl FloatingRateCouponPricer for BlackIborCouponPricer with fn update(self) {
  self.base.node.touch()
}

///|
pub impl FloatingRateCouponPricer for BlackIborCouponPricer with fn initialize(
  self,
  coupon,
) raise @base.QlError {
  let ibor_coupon = match as_ibor_coupon(coupon) {
    Some(value) => value
    None => @base.ql_fail("IborCouponPricer: expected IborCoupon")
  }
  self.base.coupon = Some(coupon)
  self.base.fixing_date = FloatingRateCoupon::fixingDate(coupon)
  self.base.gearing = FloatingRateCoupon::gearing(coupon)
  self.base.spread = FloatingRateCoupon::spread(coupon)
  self.base.accrual_period = @core.Coupon::accrual_period(coupon)
  self.base.fixing_value_date = IborCoupon::fixingValueDate(ibor_coupon)
  self.base.fixing_end_date = IborCoupon::fixingEndDate(ibor_coupon)
  self.base.fixing_maturity_date = IborCoupon::fixingMaturityDate(ibor_coupon)
  self.base.spanning_time = IborCoupon::spanningTime(ibor_coupon)
  self.base.spanning_time_index_maturity = IborCoupon::spanningTimeIndexMaturity(
    ibor_coupon,
  )
  @base.ql_require(self.base.accrual_period != 0.0, "null accrual period")
  let index = IborCoupon::ibor_coupon_base(ibor_coupon).ibor_index
  self.base.index = Some(index)
  if ibor_coupon.weighted_index is Some(_) {
    self.discount = @base.null()
    return
  }
  let rate_curve = index.forwarding_term_structure()
  if rate_curve.empty() {
    self.discount = @base.null()
  } else {
    let payment_date = @observe.Event::date(coupon)
    let curve = rate_curve.get()
    self.discount = if payment_date >
      @curvebase.TermStructure::reference_date(curve) {
      @yield.YieldTermStructure::discount(curve, payment_date)
    } else {
      1.0
    }
  }
}

///|
pub fn BlackIborCouponPricer::optionletRate(
  self : BlackIborCouponPricer,
  option_type : @valuation.OptionType,
  effective_strike : Double,
) -> Double raise @base.QlError {
  let coupon = match self.base.coupon {
    Some(value) => value
    None => @base.ql_fail("pricer not initialized")
  }
  let fixing_date = self.base.fixing_date
  let evaluation_date = @observe.Settings::current()
    .evaluation_date()
    .unwrap_or(@time.Date::todays_date())
  if fixing_date <= evaluation_date {
    let fixing = FloatingRateCoupon::indexFixing(coupon)
    match option_type {
      @valuation.OptionType::Call =>
        if fixing > effective_strike {
          fixing - effective_strike
        } else {
          0.0
        }
      @valuation.OptionType::Put =>
        if effective_strike > fixing {
          effective_strike - fixing
        } else {
          0.0
        }
    }
  } else {
    let volatility_handle = self.base.caplet_volatility
    @base.ql_require(!volatility_handle.empty(), "missing optionlet volatility")
    let volatility = volatility_handle.get()
    let variance = @optionlet.OptionletVolatilityStructure::black_variance_date(
      volatility, fixing_date, effective_strike,
    )
    let standard_deviation = variance.sqrt()
    let forward = self.adjustedFixing()
    if @optionlet.OptionletVolatilityStructure::volatility_type(volatility) ==
      @volatility.VolatilityType::ShiftedLognormal {
      @formulas.black_formula(
        option_type,
        effective_strike,
        forward,
        standard_deviation,
        discount=1.0,
        displacement=@optionlet.OptionletVolatilityStructure::displacement(
          volatility,
        ),
      )
    } else {
      @formulas.bachelier_black_formula(
        option_type,
        effective_strike,
        forward,
        standard_deviation,
        discount=1.0,
      )
    }
  }
}

///|
pub fn BlackIborCouponPricer::adjustedFixing(
  self : BlackIborCouponPricer,
  fixing~ : Double = @base.null(),
) -> Double raise @base.QlError {
  let coupon = match self.base.coupon {
    Some(value) => value
    None => @base.ql_fail("pricer not initialized")
  }
  let fixing = if @base.is_null(fixing) {
    FloatingRateCoupon::indexFixing(coupon)
  } else {
    fixing
  }
  if !FloatingRateCoupon::isInArrears(coupon) &&
    self.timing_adjustment == Black76 {
    fixing
  } else if @observe.Event::date(coupon) == self.base.fixing_maturity_date {
    fixing
  } else {
    let volatility_handle = self.base.caplet_volatility
    @base.ql_require(!volatility_handle.empty(), "missing optionlet volatility")
    let volatility = volatility_handle.get()
    let reference_date = @curvebase.TermStructure::reference_date(volatility)
    if self.base.fixing_date <= reference_date {
      fixing
    } else {
      let variance = @optionlet.OptionletVolatilityStructure::black_variance_date(
        volatility,
        self.base.fixing_date,
        fixing,
      )
      let time = self.base.spanning_time_index_maturity
      let shifted_lognormal = @optionlet.OptionletVolatilityStructure::volatility_type(
          volatility,
        ) ==
        @volatility.VolatilityType::ShiftedLognormal
      let shift = @optionlet.OptionletVolatilityStructure::displacement(
        volatility,
      )
      let mut adjustment = if shifted_lognormal {
        let shifted_fixing = fixing + shift
        shifted_fixing *
        shifted_fixing *
        variance *
        time /
        (1.0 + fixing * time)
      } else {
        variance * time / (1.0 + fixing * time)
      }
      if self.timing_adjustment == BivariateLognormal {
        @base.ql_require(!self.correlation.empty(), "no correlation given")
        let payment_date = @observe.Event::date(coupon)
        let maturity = self.base.fixing_maturity_date
        let after_maturity = payment_date >= maturity
        let start = if after_maturity {
          maturity
        } else {
          self.base.fixing_value_date
        }
        let index = match as_ibor_coupon(coupon) {
          Some(ibor) => IborCoupon::iborIndex(ibor)
          None => @base.ql_fail("IborCouponPricer: expected IborCoupon")
        }
        let day_counter = @indexes.InterestRateIndex::day_counter(index)
        let second_time = day_counter.year_fraction(start, payment_date)
        if after_maturity {
          adjustment = 0.0
        }
        if second_time > 0.0 {
          let curve = index.forwarding_term_structure().get()
          let second_fixing = (
              curve.discount(start) / curve.discount(payment_date) - 1.0
            ) /
            second_time
          let correlation = self.correlation.get().value()
          let covariance = correlation * second_time * variance
          let denominator = 1.0 + second_fixing * second_time
          adjustment -= if shifted_lognormal {
            covariance *
            (fixing + shift) *
            (second_fixing + shift) /
            denominator
          } else {
            covariance / denominator
          }
        }
      }
      fixing + adjustment
    }
  }
}

///|
pub impl FloatingRateCouponPricer for BlackIborCouponPricer with fn swapletPrice(
  self,
) raise @base.QlError {
  @base.ql_require(!@base.is_null(self.discount), "no forecast curve provided")
  FloatingRateCouponPricer::swapletRate(self) *
  self.base.accrual_period *
  self.discount
}

///|
pub impl FloatingRateCouponPricer for BlackIborCouponPricer with fn swapletRate(
  self,
) raise @base.QlError {
  self.base.gearing * self.adjustedFixing() + self.base.spread
}

///|
pub impl FloatingRateCouponPricer for BlackIborCouponPricer with fn capletPrice(
  self,
  cap,
) raise @base.QlError {
  @base.ql_require(!@base.is_null(self.discount), "no forecast curve provided")
  FloatingRateCouponPricer::capletRate(self, cap) *
  self.base.accrual_period *
  self.discount
}

///|
pub impl FloatingRateCouponPricer for BlackIborCouponPricer with fn capletRate(
  self,
  cap,
) raise @base.QlError {
  self.base.gearing * self.optionletRate(@valuation.OptionType::Call, cap)
}

///|
pub impl FloatingRateCouponPricer for BlackIborCouponPricer with fn floorletPrice(
  self,
  floor,
) raise @base.QlError {
  @base.ql_require(!@base.is_null(self.discount), "no forecast curve provided")
  FloatingRateCouponPricer::floorletRate(self, floor) *
  self.base.accrual_period *
  self.discount
}

///|
pub impl FloatingRateCouponPricer for BlackIborCouponPricer with fn floorletRate(
  self,
  floor,
) raise @base.QlError {
  self.base.gearing * self.optionletRate(@valuation.OptionType::Put, floor)
}

///|
pub impl IborCouponPricer for BlackIborCouponPricer with fn useIndexedCoupon(
  self,
) {
  self.base.use_indexed_coupon
}

///|
pub impl IborCouponPricer for BlackIborCouponPricer with fn capletVolatility(
  self,
) {
  self.base.caplet_volatility
}

///|
pub impl IborCouponPricer for BlackIborCouponPricer with fn setCapletVolatility(
  self,
  volatility,
) raise @base.QlError {
  if !self.base.caplet_volatility.empty() {
    ignore(
      self.base.node.unregister_with(
        @observe.Observable::node(self.base.caplet_volatility),
      ),
    )
  }
  self.base.caplet_volatility = volatility
  if !volatility.empty() {
    ignore(self.base.node.register_with(@observe.Observable::node(volatility)))
  }
  self.base.node.touch()
}

///|
pub impl IborCouponPricer for BlackIborCouponPricer with fn initializeCachedData(
  self,
  coupon,
) raise @base.QlError {
  let state = coupon.ibor_coupon_base()
  if state.cached_data_initialized {
    return
  }
  let index = coupon.iborIndex()
  let calendar = @curvebase.Index::fixing_calendar(index)
  let index_fixing_days = @indexes.InterestRateIndex::fixing_days(index)
  state.fixing_value_date = calendar.advance(
    state.fixing_date,
    index_fixing_days,
    @time.Days,
  )
  state.fixing_maturity_date = match state.weighted_index {
    Some(weighted) =>
      @indexes.InterestRateIndex::maturity_date(
        weighted,
        state.fixing_value_date,
      )
    None => index.maturity_date(state.fixing_value_date)
  }
  state.fixing_end_date = if self.base.use_indexed_coupon ||
    FloatingRateCoupon::isInArrears(coupon) {
    state.fixing_maturity_date
  } else {
    let next_fixing = calendar.advance(
      @core.Coupon::accrual_end_date(coupon),
      -FloatingRateCoupon::fixingDays(coupon),
      @time.Days,
    )
    let end = calendar.advance(next_fixing, index_fixing_days, @time.Days)
    let minimum_end = state.fixing_value_date.add_days(1)
    if end > minimum_end {
      end
    } else {
      minimum_end
    }
  }
  let day_counter = @indexes.InterestRateIndex::day_counter(index)
  state.spanning_time = day_counter.year_fraction(
    state.fixing_value_date,
    state.fixing_end_date,
  )
  @base.ql_require(
    state.spanning_time > 0.0,
    "cannot calculate forward rate between " +
    Show::to_string(state.fixing_value_date) +
    " and " +
    Show::to_string(state.fixing_end_date) +
    ": non positive time (" +
    state.spanning_time.to_string() +
    ") using " +
    day_counter.name() +
    " daycounter",
  )
  state.spanning_time_index_maturity = day_counter.year_fraction(
    state.fixing_value_date,
    state.fixing_maturity_date,
  )
  state.cached_data_initialized = true
}

///|
pub fn setCouponPricer(
  leg : @core.Leg,
  pricer : &FloatingRateCouponPricer,
) -> Unit raise @base.QlError {
  for cashflow in leg {
    set_cashflow_pricer(cashflow, pricer)
  }
}

///|
pub fn setCouponPricers(
  leg : @core.Leg,
  pricers : ArrayView[&FloatingRateCouponPricer],
) -> Unit raise @base.QlError {
  @base.ql_require(!leg.is_empty(), "no cashflows")
  @base.ql_require(!pricers.is_empty(), "no pricers")
  @base.ql_require(
    leg.length() >= pricers.length(),
    "mismatch between leg size (\{leg.length()}) and number of pricers (\{pricers.length()})",
  )
  for i, cashflow in leg {
    set_cashflow_pricer(cashflow, pricers[i.min(pricers.length() - 1)])
  }
}

///|
/// Try the given pricers in order for each cash flow.
pub fn setCouponPricersFirstMatching(
  leg : @core.Leg,
  first : &FloatingRateCouponPricer,
  second : &FloatingRateCouponPricer,
  third? : &FloatingRateCouponPricer,
  fourth? : &FloatingRateCouponPricer,
) -> Unit {
  let pricers = [first, second]
  if third is Some(pricer) {
    pricers.push(pricer)
  }
  if fourth is Some(pricer) {
    pricers.push(pricer)
  }
  for cashflow in leg {
    for pricer in pricers {
      let assigned = try {
        set_cashflow_pricer(cashflow, pricer)
        true
      } catch {
        _ => false
      }
      if assigned {
        break
      }
    }
  }
}

///|
fn require_pricer_compatibility(
  cashflow : &@core.CashFlow,
  pricer : &FloatingRateCouponPricer,
) -> Unit raise @base.QlError {
  let (compatible, coupon_type) = if as_ibor_coupon(cashflow) is Some(_) {
    (pricer.as_ibor_pricer() is Some(_), "Ibor coupon")
  } else if as_cms_coupon(cashflow) is Some(_) {
    (pricer.as_cms_pricer() is Some(_), "CMS coupon")
  } else if as_cms_spread_coupon(cashflow) is Some(_) {
    (pricer.as_cms_spread_pricer() is Some(_), "CMS spread coupon")
  } else {
    return
  }
  @base.ql_require(compatible, "pricer not compatible with \{coupon_type}")
}

///|
fn set_cashflow_pricer(
  cashflow : &@core.CashFlow,
  pricer : &FloatingRateCouponPricer,
) -> Unit raise @base.QlError {
  guard as_floating_rate_coupon(cashflow) is Some(coupon) else { return }
  if as_overnight_indexed_coupon(cashflow) is Some(overnight) {
    let averaging = overnight.averagingMethod()
    @base.ql_require(
      pricer.as_overnight_pricer() is Some(overnight_pricer) &&
      overnight_pricer.averaging_method() == averaging,
      if averaging == @core.Compound {
        "pricer not compatible with overnight indexed coupon"
      } else {
        "pricer not compatible with arithmetic averaged overnight indexed coupon"
      },
    )
    FloatingRateCoupon::setPricer(coupon, pricer)
    FloatingRateCoupon::setPricer(overnight, pricer)
    return
  }
  if as_range_accrual_coupon(cashflow) is Some(_) {
    @base.ql_require(
      pricer.as_range_accrual_pricer() is Some(_),
      "pricer not compatible with range-accrual coupon",
    )
  } else if as_multiple_resets_coupon(cashflow) is Some(_) {
    @base.ql_require(
      pricer.as_multiple_resets_pricer() is Some(_),
      "pricer not compatible with multiple-resets coupon",
    )
  } else if coupon.capped_floored_underlying() is Some(underlying) {
    require_pricer_compatibility(underlying, pricer)
  } else if coupon.digital_pricer_underlying() is Some(underlying) {
    require_pricer_compatibility(underlying, pricer)
  } else {
    require_pricer_compatibility(cashflow, pricer)
  }
  FloatingRateCoupon::setPricer(coupon, pricer)
}
