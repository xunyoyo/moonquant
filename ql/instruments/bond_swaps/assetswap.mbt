// Ported from QuantLib v1.44 ql/instruments/assetswap.hpp.
// Ported from QuantLib v1.44 ql/instruments/assetswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007 Chiara Fornarola
// Copyright (C) 2007, 2009, 2011 Ferdinando Ametrano
// Copyright (C) 2007, 2009 StatPro Italia srl

///|
/// Engine arguments specific to AssetSwap.
pub(all) struct AssetSwapArguments {
  pub swap_arguments : @swapbase.SwapArguments
  pub mut fixed_reset_dates : Array[@time.Date]
  pub mut fixed_pay_dates : Array[@time.Date]
  pub mut fixed_coupons : Array[Double]
  pub mut floating_accrual_times : Array[Double]
  pub mut floating_reset_dates : Array[@time.Date]
  pub mut floating_fixing_dates : Array[@time.Date]
  pub mut floating_pay_dates : Array[@time.Date]
  pub mut floating_spreads : Array[Double]
}

///|
pub fn AssetSwapArguments::new() -> Self {
  {
    swap_arguments: @swapbase.SwapArguments::new(),
    fixed_reset_dates: [],
    fixed_pay_dates: [],
    fixed_coupons: [],
    floating_accrual_times: [],
    floating_reset_dates: [],
    floating_fixing_dates: [],
    floating_pay_dates: [],
    floating_spreads: [],
  }
}

///|
pub fn AssetSwapArguments::validate(self : Self) -> Unit raise @base.QlError {
  @base.ql_require(
    self.fixed_reset_dates.length() == self.fixed_pay_dates.length(),
    "number of fixed start dates different from number of fixed payment dates",
  )
  @base.ql_require(
    self.fixed_pay_dates.length() == self.fixed_coupons.length(),
    "number of fixed payment dates different from number of fixed coupon amounts",
  )
  @base.ql_require(
    self.floating_reset_dates.length() == self.floating_pay_dates.length(),
    "number of floating start dates different from number of floating payment dates",
  )
  @base.ql_require(
    self.floating_fixing_dates.length() == self.floating_pay_dates.length(),
    "number of floating fixing dates different from number of floating payment dates",
  )
  @base.ql_require(
    self.floating_accrual_times.length() == self.floating_pay_dates.length(),
    "number of floating accrual times different from number of floating payment dates",
  )
  @base.ql_require(
    self.floating_spreads.length() == self.floating_pay_dates.length(),
    "number of floating spreads different from number of floating payment dates",
  )
}

///|
pub impl @valuation.PricingEngineArguments for AssetSwapArguments with fn validate(
  self,
) raise {
  self.validate()
}

///|
pub(all) struct AssetSwapResults {
  pub mut swap_results : @swapbase.SwapResults
  pub mut fair_spread : Double
  pub mut fair_clean_price : Double
  pub mut fair_non_par_repayment : Double
}

///|
pub fn AssetSwapResults::new() -> Self {
  {
    swap_results: @swapbase.SwapResults::new(),
    fair_spread: @base.null(),
    fair_clean_price: @base.null(),
    fair_non_par_repayment: @base.null(),
  }
}

///|
pub fn AssetSwapResults::reset(self : Self) -> Unit {
  self.swap_results.reset()
  self.fair_spread = @base.null()
  self.fair_clean_price = @base.null()
  self.fair_non_par_repayment = @base.null()
}

///|
pub impl @valuation.PricingEngineResults for AssetSwapResults with fn reset(
  self,
) {
  self.reset()
}

///|
pub impl @valuation.InstrumentEngineResults for AssetSwapResults with fn instrument_results(
  self,
) {
  self.swap_results.instrument_results
}

///|
pub(open) trait AssetSwapEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    AssetSwapArguments,
    AssetSwapResults,
  ]
}

///|
/// Binds a specialized engine by its argument and result types (K0035).
pub fn set_asset_swap_pricing_engine(
  swap : AssetSwap,
  engine : &AssetSwapEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    AssetSwapEngine::core(engine),
    arguments => swap.setup_asset_swap_arguments(arguments),
    results => swap.fetch_asset_swap_results(results),
  )
  @valuation.Instrument::set_pricing_engine(swap, Some(binding))
}

///|
/// A bullet bond versus floating-rate swap.
pub struct AssetSwap {
  base : @swapbase.SwapBase
  bond_ : &@bonds.Bond
  bond_clean_price_ : Double
  non_par_repayment_ : Double
  spread_ : Double
  par_swap_ : Bool
  upfront_date_ : @time.Date
  mut fair_spread_ : Double
  mut fair_clean_price_ : Double
  mut fair_non_par_repayment_ : Double
}

///|
pub fn AssetSwap::new(
  pay_bond_coupon : Bool,
  bond : &@bonds.Bond,
  bond_clean_price : Double,
  ibor_index : @indexes.IborIndex,
  spread : Double,
  float_schedule? : @schedules.Schedule,
  floating_day_count? : @time.DayCounter,
  par_swap? : Bool,
  gearing? : Double,
  non_par_repayment? : Double,
  deal_maturity? : @time.Date,
) -> Self raise @base.QlError {
  let overnight_index = @indexes.OvernightIndex::from_ibor_index(ibor_index)
  @base.ql_require(
    overnight_index is None ||
    (float_schedule is Some(schedule) && !schedule.empty()),
    "floating schedule is needed when using an overnight index",
  )
  let schedule = match float_schedule {
    Some(schedule) if !schedule.empty() => schedule
    _ =>
      @schedules.Schedule::new(
        bond.settlement_date(),
        bond.maturity_date(),
        @indexes.InterestRateIndex::tenor(ibor_index),
        @indexes.InterestRateIndex::fixing_calendar(ibor_index),
        ibor_index.business_day_convention(),
        ibor_index.business_day_convention(),
        @time.Backward,
        false,
      )
  }
  let schedule_end = schedule.back()
  let schedule_start = schedule.front()
  let requested_maturity = match deal_maturity {
    Some(date) if !@base.is_null(date) => date
    _ => schedule_end
  }
  @base.ql_require(
    requested_maturity <= schedule_end,
    "deal maturity \{requested_maturity} cannot be later than (adjusted) bond maturity \{schedule_end}",
  )
  @base.ql_require(
    requested_maturity > schedule_start,
    "deal maturity \{requested_maturity} must be later than swap start date \{schedule_start}",
  )
  let final_date = schedule
    .calendar()
    .adjust(requested_maturity, convention=@time.Following)
  let schedule = schedule.until(final_date)
  let upfront_date = schedule.start_date()
  let accrued_amount = @bonds.Bond::accrued_amount(bond, date=upfront_date)
  let dirty_price = bond_clean_price + accrued_amount
  let par_swap = par_swap.unwrap_or(true)
  let starting_notional = @bonds.Bond::notional(bond, date=upfront_date)
  let notional = if par_swap {
    starting_notional
  } else {
    starting_notional * (dirty_price / 100.0)
  }

  let source_flows = bond.cashflows()
  @base.ql_require(!source_flows.is_empty(), "no cashflows from bond")
  let bond_leg : @core.Leg = []
  let last_coupon_index = source_flows.length() - 1
  let mut index = 0
  while index < last_coupon_index &&
        @observe.Event::date(source_flows[index]) <= requested_maturity {
    if !@core.CashFlow::has_occurred(
        source_flows[index],
        ref_date=upfront_date,
        include_ref_date=Some(false),
      ) {
      bond_leg.push(source_flows[index])
    }
    index += 1
  }
  if index < last_coupon_index {
    match @core.CashFlow::as_coupon(source_flows[index]) {
      Some(coupon) => {
        let amount = @core.Coupon::accrued_amount(coupon, requested_maturity)
        bond_leg.push(@core.SimpleCashFlow::new(amount, final_date))
      }
      None => ()
    }
  }
  let repayment = non_par_repayment.unwrap_or(@base.null())
  let final_amount = if @base.is_null(repayment) {
    @core.CashFlow::amount(source_flows[last_coupon_index])
  } else {
    repayment
  }
  bond_leg.push(@core.SimpleCashFlow::new(final_amount, final_date))

  let day_count = floating_day_count.unwrap_or(@time.DayCounter::new())
  let gearing = gearing.unwrap_or(1.0)
  let floating_leg = match overnight_index {
    Some(overnight) =>
      @coupons_swaps.OvernightLeg::new(schedule, overnight)
      .withNotional(notional)
      .withPaymentAdjustment(@time.Following)
      .withGearing(gearing)
      .withSpread(spread)
      .withPaymentDayCounter(day_count)
      .build()
    None =>
      @coupons_swaps.IborLeg::new(schedule, ibor_index)
      .with_notional(notional)
      .with_payment_adjustment(@time.Following)
      .with_gearing(gearing)
      .with_spread(spread)
      .with_payment_day_counter(day_count)
      .build()
  }
  if par_swap {
    floating_leg.insert(
      0,
      @core.SimpleCashFlow::new(
        (dirty_price - 100.0) / 100.0 * notional,
        upfront_date,
      ),
    )
  }
  floating_leg.push(@core.SimpleCashFlow::new(notional, final_date))
  let base = @swapbase.SwapBase::with_legs([bond_leg, floating_leg], [
    pay_bond_coupon,
    !pay_bond_coupon,
  ])
  {
    base,
    bond_: bond,
    bond_clean_price_: bond_clean_price,
    non_par_repayment_: if @base.is_null(repayment) {
      100.0
    } else {
      repayment
    },
    spread_: spread,
    par_swap_: par_swap,
    upfront_date_: upfront_date,
    fair_spread_: @base.null(),
    fair_clean_price_: @base.null(),
    fair_non_par_repayment_: @base.null(),
  }
}

///|
pub impl @observe.Observable for AssetSwap with fn node(self) {
  self.base.instrument().node()
}

///|
pub impl @valuation.Instrument for AssetSwap with fn base(self) {
  self.base.instrument()
}

///|
pub impl @valuation.Instrument for AssetSwap with fn is_expired(self) raise {
  @swapbase.Swap::swap_is_expired(self)
}

///|
pub impl @valuation.Instrument for AssetSwap with fn setup_expired(self) {
  self.base.setup_expired()
  self.fair_spread_ = @base.null()
  self.fair_clean_price_ = @base.null()
  self.fair_non_par_repayment_ = @base.null()
}

///|
pub impl @valuation.Instrument for AssetSwap with fn deep_update(self) {
  self.base.deep_update(self)
}

///|
pub impl @swapbase.Swap for AssetSwap with fn swap_base(self) {
  self.base
}

///|
pub impl @swapbase.Swap for AssetSwap with fn setup_arguments(self, arguments) raise {
  @swapbase.Swap::setup_arguments(self.base, arguments)
}

///|
pub impl @swapbase.Swap for AssetSwap with fn fetch_results(self, results) raise {
  self.base.fetch_base_results(results)
  self.fair_spread_ = @base.null()
  self.fair_clean_price_ = @base.null()
  self.fair_non_par_repayment_ = @base.null()
}

///|
pub fn AssetSwap::fetch_asset_swap_results(
  self : Self,
  results : AssetSwapResults,
) -> Unit raise {
  self.base.fetch_base_results(results.swap_results)
  self.fair_spread_ = results.fair_spread
  self.fair_clean_price_ = results.fair_clean_price
  self.fair_non_par_repayment_ = results.fair_non_par_repayment
}

///|
/// Populates the extended argument family. The C++ implementation dereferences
/// failed coupon casts for appended SimpleCashFlows. D0317 maps this undefined
/// null-pointer access to QlError with zero-based leg and cash flow indices.
pub fn AssetSwap::setup_asset_swap_arguments(
  self : Self,
  arguments : AssetSwapArguments,
) -> Unit raise {
  @swapbase.Swap::setup_arguments(self, arguments.swap_arguments)
  let fixed_leg = self.bond_leg()
  arguments.fixed_reset_dates = []
  arguments.fixed_pay_dates = []
  arguments.fixed_coupons = []
  for index in 0..<fixed_leg.length() {
    let coupon = match @core.as_fixed_rate_coupon(fixed_leg[index]) {
      Some(coupon) => coupon
      None =>
        @base.ql_fail(
          "AssetSwap leg 0 cash flow \{index} is not a FixedRateCoupon",
        )
    }
    let coupon_trait : &@core.Coupon = coupon
    arguments.fixed_pay_dates.push(@observe.Event::date(coupon))
    arguments.fixed_reset_dates.push(
      @core.Coupon::accrual_start_date(coupon_trait),
    )
    arguments.fixed_coupons.push(@core.CashFlow::amount(coupon))
  }
  let floating_leg = self.floating_leg()
  arguments.floating_reset_dates = []
  arguments.floating_pay_dates = []
  arguments.floating_fixing_dates = []
  arguments.floating_accrual_times = []
  arguments.floating_spreads = []
  for index in 0..<floating_leg.length() {
    let coupon = match
      @coupons_swaps.as_floating_rate_coupon(floating_leg[index]) {
      Some(coupon) => coupon
      None =>
        @base.ql_fail(
          "AssetSwap leg 1 cash flow \{index} is not a FloatingRateCoupon",
        )
    }
    let coupon_trait : &@core.Coupon = coupon
    arguments.floating_reset_dates.push(
      @core.Coupon::accrual_start_date(coupon_trait),
    )
    arguments.floating_pay_dates.push(@observe.Event::date(coupon))
    arguments.floating_fixing_dates.push(
      @coupons_swaps.FloatingRateCoupon::fixingDate(coupon),
    )
    arguments.floating_accrual_times.push(
      @core.Coupon::accrual_period(coupon_trait),
    )
    arguments.floating_spreads.push(
      @coupons_swaps.FloatingRateCoupon::spread(coupon),
    )
  }
}

///|
pub fn AssetSwap::bond(self : Self) -> &@bonds.Bond {
  self.bond_
}

///|
pub fn AssetSwap::bond_leg(self : Self) -> @core.Leg {
  self.base.legs[0].copy()
}

///|
pub fn AssetSwap::floating_leg(self : Self) -> @core.Leg {
  self.base.legs[1].copy()
}

///|
pub fn AssetSwap::clean_price(self : Self) -> Double {
  self.bond_clean_price_
}

///|
pub fn AssetSwap::non_par_repayment(self : Self) -> Double {
  self.non_par_repayment_
}

///|
pub fn AssetSwap::spread(self : Self) -> Double {
  self.spread_
}

///|
pub fn AssetSwap::par_swap(self : Self) -> Bool {
  self.par_swap_
}

///|
pub fn AssetSwap::pay_bond_coupon(self : Self) -> Bool {
  self.base.payer[0] == -1.0
}

///|
pub fn AssetSwap::floating_leg_bps(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  @base.ql_require(
    self.base.leg_bps[1] is Some(_),
    "floating-leg BPS not available",
  )
  self.base.leg_bps[1].unwrap_or(@base.null())
}

///|
pub fn AssetSwap::floating_leg_npv(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  @base.ql_require(
    self.base.leg_npv[1] is Some(_),
    "floating-leg NPV not available",
  )
  self.base.leg_npv[1].unwrap_or(@base.null())
}

///|
pub fn AssetSwap::fair_spread(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  if !@base.is_null(self.fair_spread_) {
    return self.fair_spread_
  }
  guard self.base.leg_bps[1] is Some(bps) else {
    @base.ql_fail("fair spread not available")
  }
  self.fair_spread_ = self.spread_ -
    @valuation.Instrument::npv(self) / bps * 1.0e-4
  self.fair_spread_
}

///|
pub fn AssetSwap::fair_clean_price(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  if !@base.is_null(self.fair_clean_price_) {
    return self.fair_clean_price_
  }
  @base.ql_require(
    self.base.start_discounts[1] is Some(_),
    "fair clean price not available for seasoned deal",
  )
  let start_discount = self.base.start_discounts[1].unwrap_or(@base.null())
  let notional = @bonds.Bond::notional(self.bond_, date=self.upfront_date_)
  self.fair_clean_price_ = if self.par_swap_ {
    self.bond_clean_price_ -
    self.base.payer[1] *
    @valuation.Instrument::npv(self) *
    self.base.npv_date_discount.unwrap_or(@base.null()) /
    start_discount /
    (notional / 100.0)
  } else {
    let accrued = @bonds.Bond::accrued_amount(
      self.bond_,
      date=self.upfront_date_,
    )
    let dirty = self.bond_clean_price_ + accrued
    let fair_dirty = -self.base.leg_npv[0].unwrap_or(@base.null()) /
      self.base.leg_npv[1].unwrap_or(@base.null()) *
      dirty
    fair_dirty - accrued
  }
  self.fair_clean_price_
}

///|
pub fn AssetSwap::fair_non_par_repayment(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  if !@base.is_null(self.fair_non_par_repayment_) {
    return self.fair_non_par_repayment_
  }
  @base.ql_require(
    self.base.end_discounts[1] is Some(_),
    "fair non par repayment not available for expired leg",
  )
  let end_discount = self.base.end_discounts[1].unwrap_or(@base.null())
  let notional = @bonds.Bond::notional(self.bond_, date=self.upfront_date_)
  self.fair_non_par_repayment_ = self.non_par_repayment_ -
    self.base.payer[0] *
    @valuation.Instrument::npv(self) *
    self.base.npv_date_discount.unwrap_or(@base.null()) /
    end_discount /
    (notional / 100.0)
  self.fair_non_par_repayment_
}
