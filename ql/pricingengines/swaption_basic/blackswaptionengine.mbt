// Ported from QuantLib v1.44 ql/pricingengines/swaption/blackswaptionengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/swaption/blackswaptionengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007, 2008 Ferdinando Ametrano
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2006, 2007 StatPro Italia srl
// Copyright (C) 2006 Cristina Duminuco
// Copyright (C) 2015, 2016, 2017 Peter Caspers
// Copyright (C) 2017 Paul Giltinan
// Copyright (C) 2017 Werner Kuerzinger
// Copyright (C) 2020 Marcin Rybacki

///|
/// Cash-annuity convention for cash-settled swaptions.
#derive(Eq)
pub(all) enum CashAnnuityModel {
  SwapRate
  DiscountCurve
}

///|
/// Shifted-lognormal Black-76 formula specialization.
pub struct Black76Spec(Unit)

///|
pub fn Black76Spec::new() -> Black76Spec {
  Black76Spec(())
}

///|
/// Normal Bachelier formula specialization.
pub struct BachelierSpec(Unit)

///|
pub fn BachelierSpec::new() -> BachelierSpec {
  BachelierSpec(())
}

///|
pub impl SwaptionFormula for Black76Spec with fn value(
  _,
  option_type : @valuation.OptionType,
  strike : Double,
  forward : Double,
  std_dev : Double,
  annuity : Double,
  displacement : Double,
) -> Double raise {
  @formulas.black_formula(
    option_type,
    strike,
    forward,
    std_dev,
    discount=annuity,
    displacement~,
  )
}

///|
pub impl SwaptionFormula for Black76Spec with fn vega(
  _,
  strike : Double,
  forward : Double,
  std_dev : Double,
  exercise_time : Double,
  annuity : Double,
  displacement : Double,
) -> Double raise {
  exercise_time.sqrt() *
  @formulas.black_formula_std_dev_derivative(
    strike,
    forward,
    std_dev,
    discount=annuity,
    displacement~,
  )
}

///|
pub impl SwaptionFormula for Black76Spec with fn delta(
  _,
  option_type : @valuation.OptionType,
  strike : Double,
  forward : Double,
  std_dev : Double,
  annuity : Double,
  displacement : Double,
) -> Double raise {
  @formulas.black_formula_forward_derivative(
    option_type,
    strike,
    forward,
    std_dev,
    discount=annuity,
    displacement~,
  )
}

///|
pub impl SwaptionFormula for BachelierSpec with fn value(
  _,
  option_type : @valuation.OptionType,
  strike : Double,
  forward : Double,
  std_dev : Double,
  annuity : Double,
  _displacement : Double,
) -> Double raise {
  @formulas.bachelier_black_formula(
    option_type,
    strike,
    forward,
    std_dev,
    discount=annuity,
  )
}

///|
pub impl SwaptionFormula for BachelierSpec with fn vega(
  _,
  strike : Double,
  forward : Double,
  std_dev : Double,
  exercise_time : Double,
  annuity : Double,
  _displacement : Double,
) -> Double raise {
  exercise_time.sqrt() *
  @formulas.bachelier_black_formula_std_dev_derivative(
    strike,
    forward,
    std_dev,
    discount=annuity,
  )
}

///|
pub impl SwaptionFormula for BachelierSpec with fn delta(
  _,
  option_type : @valuation.OptionType,
  strike : Double,
  forward : Double,
  std_dev : Double,
  annuity : Double,
  _displacement : Double,
) -> Double raise {
  @formulas.bachelier_black_formula_forward_derivative(
    option_type,
    strike,
    forward,
    std_dev,
    discount=annuity,
  )
}

///|
pub(open) trait SwaptionFormula {
  fn volatility_type(Self) -> @volatility.VolatilityType
  fn value(Self, @valuation.OptionType, Double, Double, Double, Double, Double) -> Double raise
  fn vega(Self, Double, Double, Double, Double, Double, Double) -> Double raise
  fn delta(Self, @valuation.OptionType, Double, Double, Double, Double, Double) -> Double raise
}

///|
pub impl SwaptionFormula for Black76Spec with fn volatility_type(_) {
  @volatility.ShiftedLognormal
}

///|
pub impl SwaptionFormula for BachelierSpec with fn volatility_type(_) {
  @volatility.Normal
}

///|
/// Common implementation state for Black-style swaption pricing.
pub struct BlackStyleSwaptionEngine {
  priv core : @valuation.GenericEngine[
    @rates_options.SwaptionArguments,
    @valuation.InstrumentResults,
  ]
  priv discount_curve : @observe.Handle[&@yield.YieldTermStructure]
  priv volatility : @observe.Handle[&@swaption.SwaptionVolatilityStructure]
  priv annuity_model : CashAnnuityModel
  priv spec : &SwaptionFormula
}

///|
pub fn BlackStyleSwaptionEngine::termStructure(
  self : BlackStyleSwaptionEngine,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.discount_curve
}

///|
pub fn BlackStyleSwaptionEngine::volatility(
  self : BlackStyleSwaptionEngine,
) -> @observe.Handle[&@swaption.SwaptionVolatilityStructure] {
  self.volatility
}

///|
pub fn BlackStyleSwaptionEngine::calculate(
  self : BlackStyleSwaptionEngine,
) -> Unit raise {
  let arguments = self.core.get_arguments()
  let results = self.core.get_results()
  let exercise = match arguments.exercise {
    Some(value) => value
    None => @base.ql_fail("exercise not set")
  }
  @base.ql_require(
    exercise.type_() == @valuation.ExerciseType::European,
    "not a European option",
  )
  let swap = match arguments.swap {
    Some(value) => value
    None => @base.ql_fail("swap not set")
  }
  let exercise_date = exercise.date(0)
  let fixed_leg = swap.fixed_leg()
  guard fixed_leg is [first, ..] && first.as_coupon() is Some(first_coupon) else {
    @base.ql_fail("fixed leg does not start with a coupon")
  }
  let start_date = first_coupon.accrual_start_date()
  @base.ql_require(
    start_date >= exercise_date,
    "swap start (\{start_date}) before exercise date (\{exercise_date}) not supported in Black swaption engine",
  )
  let mut strike = swap.fixed_rate()
  let swap_engine = @swapbase.DiscountingSwapEngine::new(
    discount_curve=self.discount_curve,
    include_settlement_date_flows=false,
  )
  {
    @observe.ObservableSettings::disable_updates()
    defer @observe.ObservableSettings::enable_updates()
    @swapbase.set_swap_pricing_engine(swap, swap_engine)
  }
  let valuation_date = @valuation.Instrument::valuation_date(swap)
  results.set_values(valuation_date~)
  let mut atm_forward = swap.fair_rate()
  let spread = @swapbase.FixedVsFloatingSwap::spread(swap)
  let spread_correction = if spread != 0.0 {
    spread *
    (@swapbase.FixedVsFloatingSwap::floating_leg_bps(swap) /
    @swapbase.FixedVsFloatingSwap::fixed_leg_bps(swap)).abs()
  } else {
    0.0
  }
  strike -= spread_correction
  atm_forward -= spread_correction
  results.additional_results["spreadCorrection"] = Real(spread_correction)
  results.additional_results["strike"] = Real(strike)
  results.additional_results["atmForward"] = Real(atm_forward)

  let annuity = if arguments.settlement_type ==
    @rates_options.SettlementType::Physical ||
    arguments.settlement_method == Some(@rates_options.CollateralizedCashPrice) {
    @swapbase.FixedVsFloatingSwap::fixed_leg_bps(swap).abs() / 1.0e-4
  } else if arguments.settlement_type == @rates_options.SettlementType::Cash &&
    arguments.settlement_method == Some(@rates_options.ParYieldCurve) {
    let discount_date = if self.annuity_model == CashAnnuityModel::DiscountCurve {
      start_date
    } else {
      valuation_date
    }
    let schedule = @swapbase.FixedVsFloatingSwap::fixed_schedule(swap)
    let frequency = if schedule.has_tenor() {
      schedule.tenor().frequency()
    } else {
      @time.Annual
    }
    let day_counter = first_coupon.day_counter()
    let rate = @curvebase.InterestRate::from_rate(
      atm_forward,
      day_counter,
      @curvebase.Compounding::Compounded,
      frequency,
    )
    let cash_bps = @core.CashFlows::bps_at_yield(
      fixed_leg,
      rate,
      include_settlement_date_flows=Some(false),
      settlement_date=discount_date,
    )
    (cash_bps / 1.0e-4).abs() *
    self.discount_curve.get().discount(discount_date)
  } else {
    @base.ql_fail("invalid (settlement type, settlement method) pair")
  }
  results.additional_results["annuity"] = Real(annuity)

  let floating_dates = @swapbase.FixedVsFloatingSwap::floating_schedule(swap).dates()
  @base.ql_require(!floating_dates.is_empty(), "floating schedule is empty")
  let volatility = self.volatility.get()
  let mut swap_length = @swaption.SwaptionVolatilityStructure::swap_length_dates(
    volatility,
    floating_dates[0],
    floating_dates[floating_dates.length() - 1],
  )
  if swap_length < 1.0 / 12.0 {
    swap_length = 1.0 / 12.0
  }
  results.additional_results["swapLength"] = Real(swap_length)
  let variance = @swaption.SwaptionVolatilityStructure::black_variance_date_length(
    volatility, exercise_date, swap_length, strike,
  )
  let displacement = if @swaption.SwaptionVolatilityStructure::volatility_type(
      volatility,
    ) ==
    @volatility.VolatilityType::ShiftedLognormal {
    @swaption.SwaptionVolatilityStructure::shift_date_length(
      volatility, exercise_date, swap_length,
    )
  } else {
    0.0
  }
  let std_dev = variance.sqrt()
  results.additional_results["stdDev"] = Real(std_dev)
  let option_type = if @swapbase.FixedVsFloatingSwap::type_(swap) ==
    @swapbase.SwapType::Payer {
    @valuation.OptionType::Call
  } else {
    @valuation.OptionType::Put
  }
  let value = self.spec.value(
    option_type, strike, atm_forward, std_dev, annuity, displacement,
  )
  results.set_values(value~, valuation_date~)
  let exercise_time = @curvebase.TermStructure::time_from_reference(
    volatility, exercise_date,
  )
  let vega = self.spec.vega(
    strike, atm_forward, std_dev, exercise_time, annuity, displacement,
  )
  results.additional_results["vega"] = Real(vega)
  let delta = self.spec.delta(
    option_type, strike, atm_forward, std_dev, annuity, displacement,
  )
  results.additional_results["delta"] = Real(delta)
  results.additional_results["timeToExpiry"] = Real(exercise_time)
  results.additional_results["impliedVolatility"] = Real(
    std_dev / exercise_time.sqrt(),
  )
  results.additional_results["forwardPrice"] = Real(
    value / self.discount_curve.get().discount(exercise_date),
  )
}

///|
fn make_black_style_engine(
  spec : &SwaptionFormula,
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  volatility : @observe.Handle[&@swaption.SwaptionVolatilityStructure],
  annuity_model : CashAnnuityModel,
  observe_volatility : Bool,
) -> BlackStyleSwaptionEngine raise @base.QlError {
  let core = @valuation.GenericEngine::new(
    @rates_options.SwaptionArguments::new(),
    @valuation.InstrumentResults::new(),
  )
  core.node.register_with(@observe.Observable::node(discount_curve))
  if observe_volatility {
    core.node.register_with(@observe.Observable::node(volatility))
  }
  { core, discount_curve, volatility, annuity_model, spec, }
}

///|
fn swaption_volatility_handle(
  value : &@swaption.SwaptionVolatilityStructure,
) -> @observe.Handle[&@swaption.SwaptionVolatilityStructure] raise @base.QlError {
  let handle = @observe.Handle::new(fn(
    curve : &@swaption.SwaptionVolatilityStructure,
  ) {
    @observe.Observable::node(curve)
  })
  handle.link_to(Some(value))
  handle
}

///|
/// Black-76 swaption engine.
pub struct BlackSwaptionEngine {
  priv engine : BlackStyleSwaptionEngine
}

///|
/// Bachelier swaption engine.
pub struct BachelierSwaptionEngine {
  priv engine : BlackStyleSwaptionEngine
}

///|
pub fn BlackSwaptionEngine::termStructure(
  self : BlackSwaptionEngine,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.engine.termStructure()
}

///|
pub fn BlackSwaptionEngine::volatility(
  self : BlackSwaptionEngine,
) -> @observe.Handle[&@swaption.SwaptionVolatilityStructure] {
  self.engine.volatility()
}

///|
pub fn BachelierSwaptionEngine::termStructure(
  self : BachelierSwaptionEngine,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.engine.termStructure()
}

///|
pub fn BachelierSwaptionEngine::volatility(
  self : BachelierSwaptionEngine,
) -> @observe.Handle[&@swaption.SwaptionVolatilityStructure] {
  self.engine.volatility()
}

///|
pub fn BlackSwaptionEngine::calculate(self : BlackSwaptionEngine) -> Unit raise {
  self.engine.calculate()
}

///|
pub fn BachelierSwaptionEngine::calculate(
  self : BachelierSwaptionEngine,
) -> Unit raise {
  self.engine.calculate()
}

///|
pub fn BlackStyleSwaptionEngine::new(
  spec : &SwaptionFormula,
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  volatility : @observe.Handle[&@swaption.SwaptionVolatilityStructure],
  annuity_model~ : CashAnnuityModel = DiscountCurve,
) -> Self raise @base.QlError {
  make_black_style_engine(spec, discount_curve, volatility, annuity_model, true)
}

///|
pub fn BlackSwaptionEngine::new(
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  volatility : @observe.Handle[&@swaption.SwaptionVolatilityStructure],
  annuity_model~ : CashAnnuityModel = DiscountCurve,
) -> Self raise @base.QlError {
  let spec = Black76Spec::new()
  @base.ql_require(
    volatility.get().volatility_type() == spec.volatility_type(),
    "BlackSwaptionEngine requires (shifted) lognormal input volatility",
  )
  {
    engine: BlackStyleSwaptionEngine::new(
      spec,
      discount_curve,
      volatility,
      annuity_model~,
    ),
  }
}

///|
pub fn BachelierSwaptionEngine::new(
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  volatility : @observe.Handle[&@swaption.SwaptionVolatilityStructure],
  annuity_model~ : CashAnnuityModel = DiscountCurve,
) -> Self raise @base.QlError {
  let spec = BachelierSpec::new()
  @base.ql_require(
    volatility.get().volatility_type() == spec.volatility_type(),
    "BachelierSwaptionEngine requires normal input volatility",
  )
  {
    engine: BlackStyleSwaptionEngine::new(
      spec,
      discount_curve,
      volatility,
      annuity_model~,
    ),
  }
}

///|
pub fn BlackStyleSwaptionEngine::with_constant_vol(
  spec : &SwaptionFormula,
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  volatility : Double,
  day_counter~ : @time.DayCounter = @daycounters.Actual365Fixed::new().to_day_counter(),
  displacement~ : Double = 0.0,
  annuity_model~ : CashAnnuityModel = DiscountCurve,
) -> Self raise @base.QlError {
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let surface = @swaption.ConstantSwaptionVolatility::with_settlement_days(
    0,
    calendar,
    Following,
    volatility,
    day_counter,
    volatility_type=spec.volatility_type(),
    shift=displacement,
  )
  make_black_style_engine(
    spec,
    discount_curve,
    swaption_volatility_handle(surface),
    annuity_model,
    false,
  )
}

///|
pub fn BlackSwaptionEngine::with_constant_vol(
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  volatility : Double,
  day_counter~ : @time.DayCounter = @daycounters.Actual365Fixed::new().to_day_counter(),
  displacement~ : Double = 0.0,
  annuity_model~ : CashAnnuityModel = DiscountCurve,
) -> Self raise @base.QlError {
  let spec = Black76Spec::new()
  {
    engine: BlackStyleSwaptionEngine::with_constant_vol(
      spec,
      discount_curve,
      volatility,
      day_counter~,
      displacement~,
      annuity_model~,
    ),
  }
}

///|
// 照 v1.44 实际参数绑定：cpp:58-68 把 model 当 displacement 传给基类，不是笔误。
fn bachelier_displacement(model : CashAnnuityModel) -> Double {
  match model {
    SwapRate => 0.0
    DiscountCurve => 1.0
  }
}

///|
pub fn BachelierSwaptionEngine::with_constant_vol(
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  volatility : Double,
  day_counter~ : @time.DayCounter = @daycounters.Actual365Fixed::new().to_day_counter(),
  annuity_model~ : CashAnnuityModel = DiscountCurve,
) -> Self raise @base.QlError {
  let spec = BachelierSpec::new()
  {
    engine: BlackStyleSwaptionEngine::with_constant_vol(
      spec,
      discount_curve,
      volatility,
      day_counter~,
      displacement=bachelier_displacement(annuity_model),
    ),
  }
}

///|
pub fn BlackStyleSwaptionEngine::with_quote(
  spec : &SwaptionFormula,
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  volatility : @observe.Handle[&@quotes.Quote],
  day_counter~ : @time.DayCounter = @daycounters.Actual365Fixed::new().to_day_counter(),
  displacement~ : Double = 0.0,
  annuity_model~ : CashAnnuityModel = DiscountCurve,
) -> Self raise @base.QlError {
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let surface = @swaption.ConstantSwaptionVolatility::with_settlement_days_quote(
    0,
    calendar,
    Following,
    volatility,
    day_counter,
    volatility_type=spec.volatility_type(),
    shift=displacement,
  )
  make_black_style_engine(
    spec,
    discount_curve,
    swaption_volatility_handle(surface),
    annuity_model,
    true,
  )
}

///|
pub fn BlackSwaptionEngine::with_quote(
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  volatility : @observe.Handle[&@quotes.Quote],
  day_counter~ : @time.DayCounter = @daycounters.Actual365Fixed::new().to_day_counter(),
  displacement~ : Double = 0.0,
  annuity_model~ : CashAnnuityModel = DiscountCurve,
) -> Self raise @base.QlError {
  let spec = Black76Spec::new()
  {
    engine: BlackStyleSwaptionEngine::with_quote(
      spec,
      discount_curve,
      volatility,
      day_counter~,
      displacement~,
      annuity_model~,
    ),
  }
}

///|
pub fn BachelierSwaptionEngine::with_quote(
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  volatility : @observe.Handle[&@quotes.Quote],
  day_counter~ : @time.DayCounter = @daycounters.Actual365Fixed::new().to_day_counter(),
  annuity_model~ : CashAnnuityModel = DiscountCurve,
) -> Self raise @base.QlError {
  let spec = BachelierSpec::new()
  {
    engine: BlackStyleSwaptionEngine::with_quote(
      spec,
      discount_curve,
      volatility,
      day_counter~,
      displacement=bachelier_displacement(annuity_model),
    ),
  }
}

///|
pub impl @observe.Observable for BlackSwaptionEngine with fn node(self) {
  @observe.Observable::node(self.engine.core)
}

///|
pub impl @observe.Observable for BachelierSwaptionEngine with fn node(self) {
  @observe.Observable::node(self.engine.core)
}

///|
pub impl @valuation.AbstractPricingEngine for BlackSwaptionEngine with fn reset(
  self,
) {
  self.engine.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for BlackSwaptionEngine with fn calculate(
  self,
) raise {
  self.engine.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for BlackSwaptionEngine with fn publish_self(
  self,
) {
  @rates_options.publish_swaption_engine(self)
}

///|
pub impl @valuation.AbstractPricingEngine for BachelierSwaptionEngine with fn reset(
  self,
) {
  self.engine.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for BachelierSwaptionEngine with fn calculate(
  self,
) raise {
  self.engine.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for BachelierSwaptionEngine with fn publish_self(
  self,
) {
  @rates_options.publish_swaption_engine(self)
}

///|
pub impl SwaptionEngine for BlackSwaptionEngine with fn core(self) {
  self.engine.core
}

///|
pub impl SwaptionEngine for BachelierSwaptionEngine with fn core(self) {
  self.engine.core
}

///|
pub impl @rates_options.SwaptionEngine for BlackSwaptionEngine with fn core(
  self,
) {
  self.engine.core
}

///|
pub impl @rates_options.SwaptionEngine for BachelierSwaptionEngine with fn core(
  self,
) {
  self.engine.core
}

///|
pub impl @observe.Observable for BlackStyleSwaptionEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for BlackStyleSwaptionEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for BlackStyleSwaptionEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for BlackStyleSwaptionEngine with fn publish_self(
  self,
) {
  @rates_options.publish_swaption_engine(self)
}

///|
pub impl SwaptionEngine for BlackStyleSwaptionEngine with fn core(self) {
  self.core
}

///|
pub impl @rates_options.SwaptionEngine for BlackStyleSwaptionEngine with fn core(
  self,
) {
  self.core
}

///|
pub extend Black76Spec with SwaptionFormula::{
  value,
  vega,
  delta,
  volatility_type,
}

///|
pub extend BachelierSpec with SwaptionFormula::{
  value,
  vega,
  delta,
  volatility_type,
}
