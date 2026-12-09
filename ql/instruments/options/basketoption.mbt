// Ported from QuantLib v1.44 ql/instruments/basketoption.hpp.
// Ported from QuantLib v1.44 ql/instruments/basketoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Neil Firth
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2007 StatPro Italia srl
// Copyright (C) 2007 Joseph Wang

///|
pub(open) trait BasketPayoff: @valuation.Payoff {
  fn base_payoff(Self) -> &@valuation.Payoff
  fn accumulate(Self, @linear_algebra.QlArray) -> Double raise
  fn evaluate_basket(Self, @linear_algebra.QlArray) -> Double raise = _
}

///|
let basket_payoff_slot : Ref[&BasketPayoff?] = Ref(None)

///|
/// External BasketPayoff implementations must call this from their
/// Payoff::publish_self override to support as_basket_payoff (D0253, K0056).
pub fn publish_basket_payoff(payoff : &BasketPayoff) -> Unit {
  basket_payoff_slot.val = Some(payoff)
}

///|
/// Recovers the basket payoff published by the original Payoff (D0253, K0056).
pub fn as_basket_payoff(payoff : &@valuation.Payoff) -> &BasketPayoff? {
  basket_payoff_slot.val = None
  @valuation.Payoff::publish_self(payoff)
  let result = basket_payoff_slot.val
  basket_payoff_slot.val = None
  result
}

///|
impl BasketPayoff with fn evaluate_basket(self, prices) {
  @valuation.Payoff::evaluate(
    BasketPayoff::base_payoff(self),
    BasketPayoff::accumulate(self, prices),
  )
}

///|
pub struct MinBasketPayoff {
  payoff : &@valuation.Payoff
}

///|
pub fn MinBasketPayoff::new(payoff : &@valuation.Payoff) -> MinBasketPayoff {
  { payoff, }
}

///|
/// Temporary type publication slot for the approved cross-package payoff cast (D0232, K0056).
let min_basket_payoff_slot : Ref[MinBasketPayoff?] = Ref(None)

///|
/// Casts through Payoff::publish_self, clearing the slot before and after dispatch (D0232, K0056).
pub fn as_min_basket_payoff(payoff : &BasketPayoff) -> MinBasketPayoff? {
  min_basket_payoff_slot.val = None
  @valuation.Payoff::publish_self(payoff)
  let result = min_basket_payoff_slot.val
  min_basket_payoff_slot.val = None
  result
}

///|
pub impl BasketPayoff for MinBasketPayoff with fn accumulate(_, prices) {
  @base.ql_require(!prices.is_empty(), "empty basket")
  let mut result = prices[0]
  for index in 1..<prices.length() {
    let price = prices[index]
    if price < result {
      result = price
    }
  }
  result
}

///|
pub struct MaxBasketPayoff {
  payoff : &@valuation.Payoff
}

///|
pub fn MaxBasketPayoff::new(payoff : &@valuation.Payoff) -> MaxBasketPayoff {
  { payoff, }
}

///|
/// Temporary type publication slot for the approved cross-package payoff cast (D0232, K0056).
let max_basket_payoff_slot : Ref[MaxBasketPayoff?] = Ref(None)

///|
/// Casts through Payoff::publish_self, clearing the slot before and after dispatch (D0232, K0056).
pub fn as_max_basket_payoff(payoff : &BasketPayoff) -> MaxBasketPayoff? {
  max_basket_payoff_slot.val = None
  @valuation.Payoff::publish_self(payoff)
  let result = max_basket_payoff_slot.val
  max_basket_payoff_slot.val = None
  result
}

///|
pub impl BasketPayoff for MaxBasketPayoff with fn accumulate(_, prices) {
  @base.ql_require(!prices.is_empty(), "empty basket")
  let mut result = prices[0]
  for index in 1..<prices.length() {
    let price = prices[index]
    if result < price {
      result = price
    }
  }
  result
}

///|
pub struct AverageBasketPayoff {
  payoff : &@valuation.Payoff
  priv weights : @linear_algebra.QlArray
}

///|
/// Temporary type publication slot for the approved cross-package payoff cast (D0265, K0056).
let average_basket_payoff_slot : Ref[AverageBasketPayoff?] = Ref(None)

///|
/// Casts through Payoff::publish_self, clearing the slot before and after dispatch (D0265, K0056).
pub fn as_average_basket_payoff(payoff : &BasketPayoff) -> AverageBasketPayoff? {
  average_basket_payoff_slot.val = None
  @valuation.Payoff::publish_self(payoff)
  let result = average_basket_payoff_slot.val
  average_basket_payoff_slot.val = None
  result
}

///|
pub fn AverageBasketPayoff::new(
  payoff : &@valuation.Payoff,
  weights : @linear_algebra.QlArray,
) -> AverageBasketPayoff {
  { payoff, weights: weights.copy(), }
}

///|
pub fn AverageBasketPayoff::equal_weighted(
  payoff : &@valuation.Payoff,
  size : Int32,
) -> AverageBasketPayoff raise @base.QlError {
  {
    payoff,
    weights: @linear_algebra.QlArray::new(size, fill=1.0 / size.to_double()),
  }
}

///|
/// Returns a snapshot of the weights (K0033).
pub fn AverageBasketPayoff::weights(
  self : AverageBasketPayoff,
) -> @linear_algebra.QlArray {
  self.weights.copy()
}

///|
pub impl BasketPayoff for AverageBasketPayoff with fn accumulate(self, prices) {
  @base.ql_require(
    prices.length() >= self.weights.length(),
    "fewer underlyings than weights",
  )
  let mut result = 0.0
  for index in 0..<self.weights.length() {
    result += self.weights[index] * prices[index]
  }
  result
}

///|
pub struct SpreadBasketPayoff {
  payoff : &@valuation.Payoff
}

///|
pub fn SpreadBasketPayoff::new(
  payoff : &@valuation.Payoff,
) -> SpreadBasketPayoff {
  { payoff, }
}

///|
let spread_basket_payoff_slot : Ref[SpreadBasketPayoff?] = Ref(None)

///|
/// Casts through Payoff::publish_self (D0236, K0056).
pub fn as_spread_basket_payoff(payoff : &BasketPayoff) -> SpreadBasketPayoff? {
  spread_basket_payoff_slot.val = None
  @valuation.Payoff::publish_self(payoff)
  let result = spread_basket_payoff_slot.val
  spread_basket_payoff_slot.val = None
  result
}

///|
pub impl @valuation.Payoff for SpreadBasketPayoff with fn publish_self(self) {
  spread_basket_payoff_slot.val = Some(self)
  publish_basket_payoff(self)
}

///|
pub impl BasketPayoff for SpreadBasketPayoff with fn accumulate(_, prices) {
  @base.ql_require(
    prices.length() == 2,
    "payoff is only defined for two underlyings",
  )
  prices[0] - prices[1]
}

///|
pub struct BasketOption {
  option : @instruments.MultiAssetOption
  basket_payoff : &BasketPayoff
}

///|
pub fn BasketOption::new(
  payoff : &BasketPayoff,
  exercise : &@valuation.Exercise,
) -> BasketOption raise @base.QlError {
  {
    option: @instruments.MultiAssetOption::new(payoff, exercise),
    basket_payoff: payoff,
  }
}

///|
pub impl @observe.Observable for BasketOption with fn node(self) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for BasketOption with fn base(self) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for BasketOption with fn is_expired(self) raise {
  @valuation.Instrument::is_expired(self.option)
}

///|
pub impl @valuation.Instrument for BasketOption with fn setup_expired(self) raise {
  @valuation.Instrument::setup_expired(self.option)
}

///|
pub impl @valuation.OptionInstrument for BasketOption with fn option_base(self) {
  @valuation.OptionInstrument::option_base(self.option)
}

///|
pub struct BasketOptionArguments {
  mut payoff : &BasketPayoff?
  mut exercise : &@valuation.Exercise?
}

///|
pub fn BasketOptionArguments::new() -> BasketOptionArguments {
  { payoff: None, exercise: None, }
}

///|
pub impl @valuation.PricingEngineArguments for BasketOptionArguments with fn validate(
  self,
) {
  @base.ql_require(self.payoff is Some(_), "no payoff given")
  @base.ql_require(self.exercise is Some(_), "no exercise given")
}

///|
pub fn BasketOption::setup_arguments(
  self : BasketOption,
  arguments : BasketOptionArguments,
) -> Unit {
  arguments.payoff = Some(self.basket_payoff)
  arguments.exercise = Some(@valuation.OptionInstrument::exercise(self.option))
}

///|
/// Keeps the basket payoff available to engines that price a vector of assets (K0035).
pub(open) trait BasketOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    BasketOptionArguments,
    @instruments.MultiAssetOptionResults,
  ]
}

///|
pub fn BasketOption::set_pricing_engine(
  self : BasketOption,
  engine : &BasketOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    BasketOptionEngine::core(engine),
    fn(arguments) { self.setup_arguments(arguments) },
    fn(results) {
      @instruments.MultiAssetOption::fetch_results(self.option, results)
    },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}

///|
pub impl BasketPayoff for MinBasketPayoff with fn base_payoff(self) {
  self.payoff
}

///|
pub impl @valuation.Payoff for MinBasketPayoff with fn name(self) {
  @valuation.Payoff::name(self.payoff)
}

///|
pub impl @valuation.Payoff for MinBasketPayoff with fn description(self) {
  @valuation.Payoff::description(self.payoff)
}

///|
pub impl @valuation.Payoff for MinBasketPayoff with fn evaluate(self, price) {
  @valuation.Payoff::evaluate(self.payoff, price)
}

///|
pub impl @valuation.Payoff for MinBasketPayoff with fn publish_self(self) {
  min_basket_payoff_slot.val = Some(self)
  publish_basket_payoff(self)
}

///|
pub impl BasketPayoff for MaxBasketPayoff with fn base_payoff(self) {
  self.payoff
}

///|
pub impl @valuation.Payoff for MaxBasketPayoff with fn name(self) {
  @valuation.Payoff::name(self.payoff)
}

///|
pub impl @valuation.Payoff for MaxBasketPayoff with fn description(self) {
  @valuation.Payoff::description(self.payoff)
}

///|
pub impl @valuation.Payoff for MaxBasketPayoff with fn evaluate(self, price) {
  @valuation.Payoff::evaluate(self.payoff, price)
}

///|
pub impl @valuation.Payoff for MaxBasketPayoff with fn publish_self(self) {
  max_basket_payoff_slot.val = Some(self)
  publish_basket_payoff(self)
}

///|
pub impl @valuation.Payoff for AverageBasketPayoff with fn publish_self(self) {
  // Publish the concrete and base views (D0265, K0056).
  average_basket_payoff_slot.val = Some(self)
  publish_basket_payoff(self)
}

///|
pub impl BasketPayoff for AverageBasketPayoff with fn base_payoff(self) {
  self.payoff
}

///|
pub impl @valuation.Payoff for AverageBasketPayoff with fn name(self) {
  @valuation.Payoff::name(self.payoff)
}

///|
pub impl @valuation.Payoff for AverageBasketPayoff with fn description(self) {
  @valuation.Payoff::description(self.payoff)
}

///|
pub impl @valuation.Payoff for AverageBasketPayoff with fn evaluate(self, price) {
  @valuation.Payoff::evaluate(self.payoff, price)
}

///|
pub impl BasketPayoff for SpreadBasketPayoff with fn base_payoff(self) {
  self.payoff
}

///|
pub impl @valuation.Payoff for SpreadBasketPayoff with fn name(self) {
  @valuation.Payoff::name(self.payoff)
}

///|
pub impl @valuation.Payoff for SpreadBasketPayoff with fn description(self) {
  @valuation.Payoff::description(self.payoff)
}

///|
pub impl @valuation.Payoff for SpreadBasketPayoff with fn evaluate(self, price) {
  @valuation.Payoff::evaluate(self.payoff, price)
}
