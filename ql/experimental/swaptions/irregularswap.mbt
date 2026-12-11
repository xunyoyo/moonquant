// Ported from QuantLib v1.44 ql/experimental/swaptions/irregularswap.hpp.
// Ported from QuantLib v1.44 ql/experimental/swaptions/irregularswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2007 StatPro Italia srl
// Copyright (C) 2006, 2008 Ferdinando Ametrano
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2010 Andre Miemiec

///|
/// Pricing-engine arguments for an irregular fixed versus floating swap.
pub(all) struct IrregularSwapArguments {
  mut legs : Array[@core.Leg]
  mut payer : Array[Double]
  mut type_ : @swapbase.SwapType
  mut fixed_reset_dates : Array[@time.Date]
  mut fixed_pay_dates : Array[@time.Date]
  mut fixed_coupons : Array[Double]
  mut fixed_nominals : Array[Double]
  mut floating_reset_dates : Array[@time.Date]
  mut floating_fixing_dates : Array[@time.Date]
  mut floating_pay_dates : Array[@time.Date]
  mut floating_accrual_times : Array[Double]
  mut floating_nominals : Array[Double]
  mut floating_spreads : Array[Double]
  mut floating_coupons : Array[Double]
}

///|
pub fn IrregularSwapArguments::new() -> Self {
  {
    legs: [],
    payer: [],
    type_: @swapbase.Receiver,
    fixed_reset_dates: [],
    fixed_pay_dates: [],
    fixed_coupons: [],
    fixed_nominals: [],
    floating_reset_dates: [],
    floating_fixing_dates: [],
    floating_pay_dates: [],
    floating_accrual_times: [],
    floating_nominals: [],
    floating_spreads: [],
    floating_coupons: [],
  }
}

///|
pub impl @valuation.PricingEngineArguments for IrregularSwapArguments with fn validate(
  self,
) raise {
  let swap_arguments = @swapbase.SwapArguments::new()
  swap_arguments.legs = self.legs
  swap_arguments.payer = self.payer
  @valuation.PricingEngineArguments::validate(swap_arguments)
  @base.ql_require(
    self.fixed_reset_dates.length() == self.fixed_pay_dates.length(),
    "number of fixed start dates different from number of fixed payment dates",
  )
  @base.ql_require(
    self.fixed_pay_dates.length() == self.fixed_coupons.length(),
    "number of fixed payment dates different from number of fixed coupon amounts",
  )
  let floating_count = self.floating_pay_dates.length()
  @base.ql_require(
    self.floating_reset_dates.length() == floating_count,
    "number of floating start dates different from number of floating payment dates",
  )
  @base.ql_require(
    self.floating_fixing_dates.length() == floating_count,
    "number of floating fixing dates different from number of floating payment dates",
  )
  @base.ql_require(
    self.floating_accrual_times.length() == floating_count,
    "number of floating accrual Times different from number of floating payment dates",
  )
  @base.ql_require(
    self.floating_spreads.length() == floating_count,
    "number of floating spreads different from number of floating payment dates",
  )
  @base.ql_require(
    self.floating_coupons.length() == floating_count,
    "number of floating payment dates different from number of floating coupon amounts",
  )
}

///|
/// Results returned by an irregular-swap pricing engine.
pub(all) struct IrregularSwapResults {
  mut swap_results : @swapbase.SwapResults
  mut fair_rate : Double
  mut fair_spread : Double
}

///|
pub fn IrregularSwapResults::new() -> Self {
  {
    swap_results: @swapbase.SwapResults::new(),
    fair_rate: @base.null(),
    fair_spread: @base.null(),
  }
}

///|
pub fn IrregularSwapResults::reset(self : Self) -> Unit {
  self.swap_results.reset()
  self.fair_rate = @base.null()
  self.fair_spread = @base.null()
}

///|
pub impl @valuation.PricingEngineResults for IrregularSwapResults with fn reset(
  self,
) {
  self.reset()
}

///|
pub impl @valuation.InstrumentEngineResults for IrregularSwapResults with fn instrument_results(
  self,
) {
  self.swap_results.instrument_results
}

///|
/// A swap whose two legs are already-constructed cash-flow arrays.
pub struct IrregularSwap {
  swap_base : @swapbase.SwapBase
  type_ : @swapbase.SwapType
  mut fair_rate : Double
  mut fair_spread : Double
}

///|
pub fn IrregularSwap::new(
  type_ : @swapbase.SwapType,
  fixed_leg : @core.Leg,
  floating_leg : @core.Leg,
) -> Self raise @base.QlError {
  let (fixed_payer, floating_payer) = match type_ {
    @swapbase.Payer => (true, false)
    @swapbase.Receiver => (false, true)
  }
  {
    swap_base: @swapbase.SwapBase::with_legs([fixed_leg, floating_leg], [
      fixed_payer, floating_payer,
    ]),
    type_,
    fair_rate: @base.null(),
    fair_spread: @base.null(),
  }
}

///|
pub fn IrregularSwap::type_(self : Self) -> @swapbase.SwapType {
  self.type_
}

///|
pub fn IrregularSwap::fixed_leg(self : Self) -> @core.Leg {
  self.swap_base.legs[0].copy()
}

///|
pub fn IrregularSwap::floating_leg(self : Self) -> @core.Leg {
  self.swap_base.legs[1].copy()
}

///|
pub fn IrregularSwap::fixed_leg_bps(self : Self) -> Double raise {
  @swapbase.Swap::leg_bps(self, 0)
}

///|
pub fn IrregularSwap::fixed_leg_npv(self : Self) -> Double raise {
  @swapbase.Swap::leg_npv(self, 0)
}

///|
pub fn IrregularSwap::floating_leg_bps(self : Self) -> Double raise {
  @swapbase.Swap::leg_bps(self, 1)
}

///|
pub fn IrregularSwap::floating_leg_npv(self : Self) -> Double raise {
  @swapbase.Swap::leg_npv(self, 1)
}

///|
pub fn IrregularSwap::fair_rate(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  @base.ql_require(!@base.is_null(self.fair_rate), "result not available")
  self.fair_rate
}

///|
pub fn IrregularSwap::fair_spread(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  @base.ql_require(!@base.is_null(self.fair_spread), "result not available")
  self.fair_spread
}

///|
pub fn IrregularSwap::setup_arguments(
  self : Self,
  arguments : IrregularSwapArguments,
) -> Unit raise {
  let base = self.swap_base
  arguments.legs = base.legs.map(leg => leg.copy())
  arguments.payer = base.payer.copy()
  arguments.type_ = self.type_

  let fixed_leg = self.fixed_leg()
  let fixed_count = fixed_leg.length()
  arguments.fixed_reset_dates = Array::make(fixed_count, Default::default())
  arguments.fixed_pay_dates = Array::make(fixed_count, Default::default())
  arguments.fixed_nominals = Array::make(fixed_count, 0.0)
  arguments.fixed_coupons = Array::make(fixed_count, 0.0)
  for index = 0; index < fixed_count; index = index + 1 {
    let coupon = match @core.CashFlow::as_coupon(fixed_leg[index]) {
      Some(coupon) => coupon
      None => @base.ql_fail("fixed leg cash flow is not a coupon")
    }
    arguments.fixed_pay_dates[index] = @core.Coupon::date(coupon)
    arguments.fixed_reset_dates[index] = @core.Coupon::accrual_start_date(
      coupon,
    )
    arguments.fixed_coupons[index] = @core.CashFlow::amount(fixed_leg[index])
    arguments.fixed_nominals[index] = @core.Coupon::nominal(coupon)
  }

  let floating_leg = self.floating_leg()
  let floating_count = floating_leg.length()
  arguments.floating_reset_dates = Array::make(
    floating_count,
    Default::default(),
  )
  arguments.floating_fixing_dates = Array::make(
    floating_count,
    Default::default(),
  )
  arguments.floating_pay_dates = Array::make(floating_count, Default::default())
  arguments.floating_accrual_times = Array::make(floating_count, 0.0)
  arguments.floating_spreads = Array::make(floating_count, 0.0)
  arguments.floating_nominals = Array::make(floating_count, 0.0)
  arguments.floating_coupons = Array::make(floating_count, 0.0)
  for index = 0; index < floating_count; index = index + 1 {
    let cashflow = floating_leg[index]
    let coupon = match @coupons_swaps.as_ibor_coupon(cashflow) {
      Some(coupon) => coupon
      None => @base.ql_fail("floating leg cash flow is not an Ibor coupon")
    }
    arguments.floating_reset_dates[index] = @core.Coupon::accrual_start_date(
      coupon,
    )
    arguments.floating_pay_dates[index] = @core.Coupon::date(coupon)
    arguments.floating_fixing_dates[index] = @coupons_swaps.IborCoupon::fixingDate(
      coupon,
    )
    arguments.floating_accrual_times[index] = @core.Coupon::accrual_period(
      coupon,
    )
    arguments.floating_spreads[index] = @coupons_swaps.FloatingRateCoupon::spread(
      coupon,
    )
    arguments.floating_nominals[index] = @core.Coupon::nominal(coupon)
    arguments.floating_coupons[index] = @core.CashFlow::amount(cashflow) catch {
      _ => @base.null()
    }
  }
}

///|
pub fn IrregularSwap::fetch_results(
  self : Self,
  results : IrregularSwapResults,
) -> Unit raise {
  self.swap_base.fetch_base_results(results.swap_results)
  self.fair_rate = results.fair_rate
  self.fair_spread = results.fair_spread
  if @base.is_null(self.fair_rate) &&
    self.swap_base.leg_bps[0] is Some(value) &&
    !@base.is_null(value) {
    self.fair_rate = 0.0
  }
  if @base.is_null(self.fair_spread) &&
    self.swap_base.leg_bps[1] is Some(value) &&
    !@base.is_null(value) {
    self.fair_spread = 0.0
  }
}

///|
pub impl @swapbase.Swap for IrregularSwap with fn swap_base(self) {
  self.swap_base
}

///|
pub impl @observe.Observable for IrregularSwap with fn node(self) {
  self.swap_base.instrument().node()
}

///|
pub impl @valuation.Instrument for IrregularSwap with fn base(self) {
  self.swap_base.instrument()
}

///|
pub impl @valuation.Instrument for IrregularSwap with fn is_expired(self) raise {
  self.swap_base.is_expired()
}

///|
pub impl @valuation.Instrument for IrregularSwap with fn setup_expired(self) {
  self.swap_base.setup_expired()
  self.fair_rate = @base.null()
  self.fair_spread = @base.null()
}

///|
pub impl @valuation.Instrument for IrregularSwap with fn deep_update(self) {
  self.swap_base.deep_update(self)
}

///|
pub impl @swapbase.Swap for IrregularSwap with fn legs(self) {
  self.swap_base.legs.map(leg => leg.copy())
}

///|
pub impl @swapbase.Swap for IrregularSwap with fn setup_arguments(
  self,
  arguments,
) raise {
  @swapbase.Swap::setup_arguments(self.swap_base, arguments)
}

///|
pub impl @swapbase.Swap for IrregularSwap with fn fetch_results(self, results) raise {
  @swapbase.Swap::fetch_results(self.swap_base, results)
}

///|
pub fn IrregularSwap::set_pricing_engine(
  self : Self,
  engine : &IrregularSwapEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    IrregularSwapEngine::core(engine),
    fn(arguments) raise { self.setup_arguments(arguments) },
    fn(results) raise { self.fetch_results(results) },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}

///|
/// Typed pricing-engine family for irregular swaps.
pub(open) trait IrregularSwapEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    IrregularSwapArguments,
    IrregularSwapResults,
  ]
}
