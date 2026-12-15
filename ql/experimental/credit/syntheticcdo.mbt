// Ported from QuantLib v1.44 ql/experimental/credit/syntheticcdo.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/syntheticcdo.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Roland Lichters

///|
/// Arguments passed to a synthetic CDO pricing engine.
pub(all) struct SyntheticCDOArguments {
  mut basket : Basket?
  mut side : @base.Side?
  mut normalized_leg : Array[&@core.CashFlow]
  mut upfront_rate : Double?
  mut running_rate : Double?
  mut leverage_factor : Double?
  mut day_counter : @time.DayCounter?
  mut payment_convention : @time.BusinessDayConvention?
}

///|
pub fn SyntheticCDOArguments::new() -> Self {
  {
    basket: None,
    side: None,
    normalized_leg: [],
    upfront_rate: None,
    running_rate: None,
    leverage_factor: None,
    day_counter: None,
    payment_convention: None,
  }
}

///|
pub fn SyntheticCDOArguments::validate(self : Self) -> Unit raise @base.QlError {
  @base.ql_require(self.side is Some(_), "side not set")
  @base.ql_require(
    self.basket is Some(basket) && basket.names().length() > 0,
    "no basket given",
  )
  @base.ql_require(
    self.running_rate is Some(value) && !@base.is_null(value),
    "no premium rate given",
  )
  @base.ql_require(
    self.upfront_rate is Some(value) && !@base.is_null(value),
    "no upfront rate given",
  )
  @base.ql_require(
    self.day_counter is Some(counter) && !counter.empty(),
    "no day counter given",
  )
}

///|
pub impl @valuation.PricingEngineArguments for SyntheticCDOArguments with fn validate(
  self,
) raise {
  self.validate()
}

///|
/// Results produced by a synthetic CDO pricing engine.
pub(all) struct SyntheticCDOResults {
  mut instrument_results : @valuation.InstrumentResults
  mut premium_value : Double?
  mut protection_value : Double?
  mut upfront_premium_value : Double?
  mut remaining_notional : Double?
  mut x_min : Double?
  mut x_max : Double?
  mut error : Int32
  mut expected_tranche_loss : Array[Double]
}

///|
pub fn SyntheticCDOResults::new() -> Self {
  {
    instrument_results: @valuation.InstrumentResults::new(),
    premium_value: Some(@base.null()),
    protection_value: Some(@base.null()),
    upfront_premium_value: Some(@base.null()),
    remaining_notional: Some(@base.null()),
    x_min: Some(@base.null()),
    x_max: Some(@base.null()),
    error: 0,
    expected_tranche_loss: [],
  }
}

///|
pub fn SyntheticCDOResults::reset(self : Self) -> Unit {
  @valuation.PricingEngineResults::reset(self.instrument_results)
  self.premium_value = Some(@base.null())
  self.protection_value = Some(@base.null())
  self.upfront_premium_value = Some(@base.null())
  self.remaining_notional = Some(@base.null())
  self.x_min = Some(@base.null())
  self.x_max = Some(@base.null())
  self.error = 0
  self.expected_tranche_loss = []
}

///|
pub impl @valuation.PricingEngineResults for SyntheticCDOResults with fn reset(
  self,
) {
  self.reset()
}

///|
pub impl @valuation.InstrumentEngineResults for SyntheticCDOResults with fn instrument_results(
  self,
) {
  self.instrument_results
}

///|
/// Abstract pricing engine for synthetic CDOs.
pub(open) trait SyntheticCDOEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    SyntheticCDOArguments,
    SyntheticCDOResults,
  ]
}

///|
/// Synthetic collateralized debt obligation tranche.
pub struct SyntheticCDO {
  priv instrument : @valuation.InstrumentBase
  priv basket_ : Basket
  priv side_ : @base.Side
  priv normalized_leg : Array[&@core.CashFlow]
  priv upfront_rate : Double
  priv running_rate : Double
  priv leverage_factor_ : Double
  priv day_counter_ : @time.DayCounter
  priv payment_convention : @time.BusinessDayConvention
  priv mut premium_value_ : Double?
  priv mut protection_value_ : Double?
  priv mut upfront_premium_value : Double?
  priv mut remaining_notional_ : Double?
  priv mut error_ : Int32
  priv mut expected_tranche_loss_ : Array[Double]
}

///|
pub fn SyntheticCDO::new(
  basket : Basket,
  side : @base.Side,
  schedule : @schedules.Schedule,
  upfront_rate : Double,
  running_rate : Double,
  day_counter : @time.DayCounter,
  payment_convention : @time.BusinessDayConvention,
  notional? : Double,
) -> Self raise @base.QlError {
  @base.ql_require(basket.names().length() > 0, "basket is empty")
  @base.ql_require(
    basket.refDate() <= @schedules.Schedule::start_date(schedule),
    "Basket did not exist before contract start.",
  )
  let leverage_factor = match notional {
    Some(value) => value / basket.trancheNotional()
    None => 1.0
  }
  let normalized_leg = @core.FixedRateLeg::new(schedule)
    .with_notional(basket.trancheNotional() * leverage_factor)
    .with_coupon_rate(running_rate, day_counter)
    .with_payment_adjustment(payment_convention)
    .build()
  let instrument = @valuation.InstrumentBase::new()
  instrument.node().register_with(@observe.Observable::node(basket))
  for name in basket.names() {
    let issuer = basket.pool().get(name)
    let key = basket.pool().defaultKey(name)
    let probability = issuer.defaultProbability(key)
    instrument.node().register_with(@observe.Observable::node(probability))
  }
  {
    instrument,
    basket_: basket,
    side_: side,
    normalized_leg,
    upfront_rate,
    running_rate,
    leverage_factor_: leverage_factor,
    day_counter_: day_counter,
    payment_convention,
    premium_value_: None,
    protection_value_: None,
    upfront_premium_value: None,
    remaining_notional_: None,
    error_: 0,
    expected_tranche_loss_: [],
  }
}

///|
pub fn SyntheticCDO::basket(self : Self) -> Basket {
  self.basket_
}

///|
pub fn SyntheticCDO::leverageFactor(self : Self) -> Double {
  self.leverage_factor_
}

///|
pub fn SyntheticCDO::maturity(self : Self) -> @time.Date raise @base.QlError {
  @base.ql_require(self.normalized_leg.length() > 0, "premium leg is empty")
  let coupon = @core.CashFlow::as_coupon(
    self.normalized_leg[self.normalized_leg.length() - 1],
  ).unwrap()
  @core.Coupon::accrual_end_date(coupon)
}

///|
pub fn SyntheticCDO::isExpired(self : Self) -> Bool raise @base.QlError {
  @base.ql_require(self.normalized_leg.length() > 0, "premium leg is empty")
  @observe.Event::has_occurred(
    self.normalized_leg[self.normalized_leg.length() - 1],
  )
}

///|
pub fn SyntheticCDO::premiumValue(self : Self) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  self.premium_value_.unwrap()
}

///|
pub fn SyntheticCDO::protectionValue(self : Self) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  self.protection_value_.unwrap()
}

///|
pub fn SyntheticCDO::premiumLegNPV(self : Self) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  let premium = self.premium_value_.unwrap()
  match self.side_ {
    @base.Buyer => premium
    @base.Seller => -premium
  }
}

///|
pub fn SyntheticCDO::protectionLegNPV(
  self : Self,
) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  let protection = self.protection_value_.unwrap()
  match self.side_ {
    @base.Buyer => -protection
    @base.Seller => protection
  }
}

///|
pub fn SyntheticCDO::fairPremium(self : Self) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  let premium = self.premium_value_.unwrap()
  @base.ql_require(
    premium != 0.0,
    "Attempted divide by zero while calculating syntheticCDO premium.",
  )
  self.running_rate *
  (self.protection_value_.unwrap() - self.upfront_premium_value.unwrap()) /
  premium
}

///|
pub fn SyntheticCDO::fairUpfrontPremium(
  self : Self,
) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  (self.protection_value_.unwrap() - self.premium_value_.unwrap()) /
  self.remaining_notional_.unwrap()
}

///|
pub fn SyntheticCDO::remainingNotional(
  self : Self,
) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  self.remaining_notional_.unwrap()
}

///|
pub fn SyntheticCDO::implicitCorrelation(
  self : Self,
  recoveries : Array[Double],
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  target_npv~ : Double = 0.0,
  accuracy~ : Double = 1.0e-3,
) -> Double raise @base.QlError {
  let correlation = @quotes.SimpleQuote::new(Some(0.0))
  let correlation_handle = @quotes.quote_handle(correlation)
  let model = GaussianLHPLossModel::with_correlation_quote(
    correlation_handle,
    recoveries[:],
  )
  self.basket_.setLossModel(Some(model))
  let engine = MidPointCDOEngine::new(discount_curve)
  let arguments = @valuation.GenericEngine::get_arguments(engine.core)
  self.setupArguments(arguments)
  let results = @valuation.GenericEngine::get_results(engine.core)
  @base.ql_wrap(fn() raise {
    @observe.LazyObjectBehavior::recalculate(self.basket_)
  })
  @observe.LazyObjectBehavior::freeze(self.basket_)
  let mut lower = @base.QL_EPSILON
  let mut upper = 1.0 - @base.QL_EPSILON
  let mut f_lower = evaluate_cdo_correlation(
    correlation, engine, results, lower, target_npv,
  )
  let mut f_upper = evaluate_cdo_correlation(
    correlation, engine, results, upper, target_npv,
  )
  if f_lower == 0.0 {
    @observe.LazyObjectBehavior::unfreeze(self.basket_)
    return lower
  }
  if f_upper == 0.0 {
    @observe.LazyObjectBehavior::unfreeze(self.basket_)
    return upper
  }
  @base.ql_require(f_lower * f_upper < 0.0, "root not bracketed")
  let mut iteration = 0
  let mut answer = if f_lower == 0.0 { lower } else { upper }
  while iteration < 100 && upper - lower > accuracy {
    let middle = lower + (upper - lower) / 2.0
    let f_middle = evaluate_cdo_correlation(
      correlation, engine, results, middle, target_npv,
    )
    answer = middle
    if f_middle == 0.0 {
      lower = middle
      upper = middle
    } else if f_lower * f_middle < 0.0 {
      upper = middle
      f_upper = f_middle
    } else {
      lower = middle
      f_lower = f_middle
    }
    iteration += 1
  }
  ignore(f_upper)
  @observe.LazyObjectBehavior::unfreeze(self.basket_)
  answer
}

///|
fn evaluate_cdo_correlation(
  correlation : @quotes.SimpleQuote,
  engine : MidPointCDOEngine,
  results : SyntheticCDOResults,
  value : Double,
  target_npv : Double,
) -> Double raise @base.QlError {
  correlation.set_value(value)
  @base.ql_wrap(fn() raise {
    @valuation.AbstractPricingEngine::calculate(engine)
  })
  match results.instrument_results.value {
    Some(npv) => npv - target_npv
    None => @base.ql_fail("NPV not available")
  }
}

///|
pub fn SyntheticCDO::error(self : Self) -> Int32 raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  self.error_
}

///|
pub fn SyntheticCDO::expectedTrancheLoss(
  self : Self,
) -> Array[Double] raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  self.expected_tranche_loss_.copy()
}

///|
pub fn SyntheticCDO::setupArguments(
  self : Self,
  arguments : SyntheticCDOArguments,
) -> Unit {
  arguments.basket = Some(self.basket_)
  arguments.side = Some(self.side_)
  arguments.normalized_leg = self.normalized_leg.copy()
  arguments.upfront_rate = Some(self.upfront_rate)
  arguments.running_rate = Some(self.running_rate)
  arguments.leverage_factor = Some(self.leverage_factor_)
  arguments.day_counter = Some(self.day_counter_)
  arguments.payment_convention = Some(self.payment_convention)
}

///|
pub fn SyntheticCDO::fetchResults(
  self : Self,
  results : SyntheticCDOResults,
) -> Unit {
  self.instrument.set_results(results.instrument_results)
  self.premium_value_ = results.premium_value
  self.protection_value_ = results.protection_value
  self.upfront_premium_value = results.upfront_premium_value
  self.remaining_notional_ = results.remaining_notional
  self.error_ = results.error
  self.expected_tranche_loss_ = results.expected_tranche_loss.copy()
}

///|
pub fn SyntheticCDO::set_pricing_engine(
  self : Self,
  engine : &SyntheticCDOEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    SyntheticCDOEngine::core(engine),
    arguments => self.setupArguments(arguments),
    results => self.fetchResults(results),
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}

///|
pub impl @observe.Observable for SyntheticCDO with fn node(self) {
  self.instrument.node()
}

///|
pub impl @valuation.Instrument for SyntheticCDO with fn base(self) {
  self.instrument
}

///|
pub impl @valuation.Instrument for SyntheticCDO with fn is_expired(self) raise {
  self.isExpired()
}

///|
pub impl @valuation.Instrument for SyntheticCDO with fn setup_expired(self) raise {
  self.instrument.set_results(
    @valuation.InstrumentResults::new(value=0.0, error_estimate=0.0),
  )
  self.premium_value_ = Some(0.0)
  self.protection_value_ = Some(0.0)
  self.upfront_premium_value = Some(0.0)
  self.remaining_notional_ = Some(1.0)
  self.expected_tranche_loss_ = []
}
