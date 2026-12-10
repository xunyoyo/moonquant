// Ported from QuantLib v1.44 ql/instruments/makecms.hpp.
// Ported from QuantLib v1.44 ql/instruments/makecms.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007, 2014 Ferdinando Ametrano

///|
pub struct MakeCms {
  priv swap_tenor : @time.Period
  priv swap_index : &@coupons.SwapIndex
  priv ibor_index : @indexes.IborIndex
  priv mut ibor_spread : Double
  priv mut use_atm_spread : Bool
  priv mut forward_start : @time.Period
  priv cms_spread : Double
  priv cms_gearing : Double
  priv cms_cap : Double
  priv cms_floor : Double
  priv mut effective_date : @time.Date
  priv mut cms_calendar : @time.Calendar
  priv mut floating_calendar : @time.Calendar
  priv mut pay_cms : Bool
  priv mut nominal : Double
  priv mut cms_tenor : @time.Period
  priv mut floating_tenor : @time.Period
  priv mut cms_convention : @time.BusinessDayConvention
  priv mut cms_termination_convention : @time.BusinessDayConvention
  priv mut floating_convention : @time.BusinessDayConvention
  priv mut floating_termination_convention : @time.BusinessDayConvention
  priv mut cms_rule : @time.DateGeneration
  priv mut floating_rule : @time.DateGeneration
  priv mut cms_end_of_month : Bool
  priv mut floating_end_of_month : Bool
  priv mut cms_first_date : @time.Date
  priv mut cms_next_to_last_date : @time.Date
  priv mut floating_first_date : @time.Date
  priv mut floating_next_to_last_date : @time.Date
  priv mut cms_day_count : @time.DayCounter
  priv mut floating_day_count : @time.DayCounter
  priv mut engine : &@swapbase.SwapEngine
  priv mut coupon_pricer : &@coupons.CmsCouponPricer?
}

///|
pub fn MakeCms::new(
  swap_tenor : @time.Period,
  swap_index : &@coupons.SwapIndex,
  ibor_index? : @indexes.IborIndex,
  ibor_spread~ : Double = 0.0,
  forward_start~ : @time.Period = Default::default(),
) -> MakeCms raise @base.QlError {
  let ibor_index = match ibor_index {
    Some(index) => index
    None =>
      match @coupons.SwapIndex::iborIndex(swap_index) {
        Some(index) => index
        None => @base.ql_fail("swap index has no Ibor index")
      }
  }
  let cms_calendar = @indexes.InterestRateIndex::fixing_calendar(swap_index)
  let floating_calendar = @indexes.InterestRateIndex::fixing_calendar(
    ibor_index,
  )
  let engine : &@swapbase.SwapEngine = @swapbase.DiscountingSwapEngine::new(
    discount_curve=@coupons.SwapIndex::forwardingTermStructure(swap_index),
  )
  {
    swap_tenor: swap_tenor.copy(),
    swap_index,
    ibor_index,
    ibor_spread,
    use_atm_spread: false,
    forward_start: forward_start.copy(),
    cms_spread: 0.0,
    cms_gearing: 1.0,
    cms_cap: @base.null(),
    cms_floor: @base.null(),
    effective_date: @base.null(),
    cms_calendar,
    floating_calendar,
    pay_cms: true,
    nominal: 1.0,
    cms_tenor: @time.Period::new(3, @time.Months),
    floating_tenor: @indexes.InterestRateIndex::tenor(ibor_index),
    cms_convention: @time.ModifiedFollowing,
    cms_termination_convention: @time.ModifiedFollowing,
    floating_convention: ibor_index.business_day_convention(),
    floating_termination_convention: ibor_index.business_day_convention(),
    cms_rule: @time.Backward,
    floating_rule: @time.Backward,
    cms_end_of_month: false,
    floating_end_of_month: false,
    cms_first_date: @base.null(),
    cms_next_to_last_date: @base.null(),
    floating_first_date: @base.null(),
    floating_next_to_last_date: @base.null(),
    cms_day_count: @daycounters.Actual360::new().to_day_counter(),
    floating_day_count: @indexes.InterestRateIndex::day_counter(ibor_index),
    engine,
    coupon_pricer: None,
  }
}

///|
pub fn MakeCms::receive_cms(self : MakeCms, flag~ : Bool = true) -> MakeCms {
  self.pay_cms = !flag
  self
}

///|
pub fn MakeCms::with_nominal(self : MakeCms, value : Double) -> MakeCms {
  self.nominal = value
  self
}

///|
pub fn MakeCms::with_ibor_spread(self : MakeCms, value : Double) -> MakeCms {
  self.ibor_spread = value
  self
}

///|
pub fn MakeCms::with_forward_start(
  self : MakeCms,
  value : @time.Period,
) -> MakeCms {
  self.forward_start = value.copy()
  self
}

///|
pub fn MakeCms::with_effective_date(
  self : MakeCms,
  value : @time.Date,
) -> MakeCms {
  self.effective_date = value
  self
}

///|
pub fn MakeCms::with_cms_leg_tenor(
  self : MakeCms,
  value : @time.Period,
) -> MakeCms {
  self.cms_tenor = value.copy()
  self
}

///|
pub fn MakeCms::with_cms_leg_calendar(
  self : MakeCms,
  value : @time.Calendar,
) -> MakeCms {
  self.cms_calendar = value
  self
}

///|
pub fn MakeCms::with_cms_leg_convention(
  self : MakeCms,
  value : @time.BusinessDayConvention,
) -> MakeCms {
  self.cms_convention = value
  self
}

///|
pub fn MakeCms::with_cms_leg_termination_date_convention(
  self : MakeCms,
  value : @time.BusinessDayConvention,
) -> MakeCms {
  self.cms_termination_convention = value
  self
}

///|
pub fn MakeCms::with_cms_leg_rule(
  self : MakeCms,
  value : @time.DateGeneration,
) -> MakeCms {
  self.cms_rule = value
  self
}

///|
pub fn MakeCms::with_cms_leg_end_of_month(
  self : MakeCms,
  value~ : Bool = true,
) -> MakeCms {
  self.cms_end_of_month = value
  self
}

///|
pub fn MakeCms::with_cms_leg_first_date(
  self : MakeCms,
  value : @time.Date,
) -> MakeCms {
  self.cms_first_date = value
  self
}

///|
pub fn MakeCms::with_cms_leg_next_to_last_date(
  self : MakeCms,
  value : @time.Date,
) -> MakeCms {
  self.cms_next_to_last_date = value
  self
}

///|
pub fn MakeCms::with_cms_leg_day_count(
  self : MakeCms,
  value : @time.DayCounter,
) -> MakeCms {
  self.cms_day_count = value
  self
}

///|
pub fn MakeCms::with_floating_leg_tenor(
  self : MakeCms,
  value : @time.Period,
) -> MakeCms {
  self.floating_tenor = value.copy()
  self
}

///|
pub fn MakeCms::with_floating_leg_calendar(
  self : MakeCms,
  value : @time.Calendar,
) -> MakeCms {
  self.floating_calendar = value
  self
}

///|
pub fn MakeCms::with_floating_leg_convention(
  self : MakeCms,
  value : @time.BusinessDayConvention,
) -> MakeCms {
  self.floating_convention = value
  self
}

///|
pub fn MakeCms::with_floating_leg_termination_date_convention(
  self : MakeCms,
  value : @time.BusinessDayConvention,
) -> MakeCms {
  self.floating_termination_convention = value
  self
}

///|
pub fn MakeCms::with_floating_leg_rule(
  self : MakeCms,
  value : @time.DateGeneration,
) -> MakeCms {
  self.floating_rule = value
  self
}

///|
pub fn MakeCms::with_floating_leg_end_of_month(
  self : MakeCms,
  value~ : Bool = true,
) -> MakeCms {
  self.floating_end_of_month = value
  self
}

///|
pub fn MakeCms::with_floating_leg_first_date(
  self : MakeCms,
  value : @time.Date,
) -> MakeCms {
  self.floating_first_date = value
  self
}

///|
pub fn MakeCms::with_floating_leg_next_to_last_date(
  self : MakeCms,
  value : @time.Date,
) -> MakeCms {
  self.floating_next_to_last_date = value
  self
}

///|
pub fn MakeCms::with_floating_leg_day_count(
  self : MakeCms,
  value : @time.DayCounter,
) -> MakeCms {
  self.floating_day_count = value
  self
}

///|
pub fn MakeCms::with_atm_spread(
  self : MakeCms,
  value~ : Bool = true,
) -> MakeCms {
  self.use_atm_spread = value
  self
}

///|
pub fn MakeCms::with_discounting_term_structure(
  self : MakeCms,
  curve : @observe.Handle[&@yield.YieldTermStructure],
) -> MakeCms raise @base.QlError {
  self.engine = @swapbase.DiscountingSwapEngine::new(discount_curve=curve)
  self
}

///|
pub fn MakeCms::with_cms_coupon_pricer(
  self : MakeCms,
  pricer : &@coupons.CmsCouponPricer?,
) -> MakeCms {
  self.coupon_pricer = pricer
  self
}

///|
pub fn MakeCms::build(self : MakeCms) -> Swap raise @base.QlError {
  let start_date = if !@base.is_null(self.effective_date) {
    self.effective_date
  } else {
    let reference_date = match @observe.Settings::current().evaluation_date() {
      Some(date) => date
      None => @time.Date::todays_date()
    }
    let reference_date = self.floating_calendar.adjust(reference_date)
    let spot_date = self.floating_calendar.advance(
      reference_date,
      @indexes.InterestRateIndex::fixing_days(self.ibor_index),
      @time.Days,
    )
    spot_date.add_period(self.forward_start)
  }
  let termination_date = start_date.add_period(self.swap_tenor)
  let cms_schedule = @schedules.Schedule::new(
    start_date,
    termination_date,
    self.cms_tenor,
    self.cms_calendar,
    self.cms_convention,
    self.cms_termination_convention,
    self.cms_rule,
    self.cms_end_of_month,
    first_date=self.cms_first_date,
    next_to_last_date=self.cms_next_to_last_date,
  )
  let floating_schedule = @schedules.Schedule::new(
    start_date,
    termination_date,
    self.floating_tenor,
    self.floating_calendar,
    self.floating_convention,
    self.floating_termination_convention,
    self.floating_rule,
    self.floating_end_of_month,
    first_date=self.floating_first_date,
    next_to_last_date=self.floating_next_to_last_date,
  )
  let cms_leg = @coupons.CmsLeg::new(cms_schedule, self.swap_index)
    .with_notional(self.nominal)
    .with_payment_day_counter(self.cms_day_count)
    .with_payment_adjustment(self.cms_convention)
    .with_fixing_days([@indexes.InterestRateIndex::fixing_days(self.swap_index)])
    .with_gearings([self.cms_gearing])
    .with_spreads([self.cms_spread])
    .with_caps([self.cms_cap])
    .with_floors([self.cms_floor])
    .build()
  match self.coupon_pricer {
    Some(pricer) => @coupons.setCouponPricer(cms_leg, pricer)
    None => ()
  }
  let used_spread = if self.use_atm_spread {
    @base.ql_require(
      !self.ibor_index.forwarding_term_structure().empty(),
      "null term structure set to this instance of " +
      @indexes.InterestRateIndex::name(self.ibor_index),
    )
    @base.ql_require(
      !@coupons.SwapIndex::forwardingTermStructure(self.swap_index).empty(),
      "null term structure set to this instance of " +
      @indexes.InterestRateIndex::name(self.swap_index),
    )
    @base.ql_require(
      self.coupon_pricer is Some(_),
      "no CmsCouponPricer set (yet)",
    )
    let temporary_floating_leg = @coupons.IborLeg::new(
        floating_schedule,
        self.ibor_index,
      )
      .with_notional(self.nominal)
      .with_payment_day_counter(self.floating_day_count)
      .with_payment_adjustment(self.floating_convention)
      .with_fixing_days(
        @indexes.InterestRateIndex::fixing_days(self.ibor_index),
      )
      .build()
    let temporary_swap = @swapbase.SwapBase::new(
      cms_leg, temporary_floating_leg,
    )
    @swapbase.set_swap_pricing_engine(temporary_swap, self.engine)
    @base.ql_wrap(fn() raise {
      let npv = @swapbase.Swap::leg_npv(temporary_swap, 0) +
        @swapbase.Swap::leg_npv(temporary_swap, 1)
      -npv / @swapbase.Swap::leg_bps(temporary_swap, 1) * 1.0e-4
    })
  } else {
    @base.ql_require(!@base.is_null(self.ibor_spread), "null spread set")
    self.ibor_spread
  }
  let floating_leg = @coupons.IborLeg::new(floating_schedule, self.ibor_index)
    .with_notional(self.nominal)
    .with_payment_day_counter(self.floating_day_count)
    .with_payment_adjustment(self.floating_convention)
    .with_fixing_days(@indexes.InterestRateIndex::fixing_days(self.ibor_index))
    .with_spread(used_spread)
    .build()
  let (first_leg, second_leg) = if self.pay_cms {
    (cms_leg, floating_leg)
  } else {
    (floating_leg, cms_leg)
  }
  let swap = @swapbase.SwapBase::new(first_leg, second_leg)
  @swapbase.set_swap_pricing_engine(swap, self.engine)
  swap
}

///|
pub type Swap = @swapbase.SwapBase
