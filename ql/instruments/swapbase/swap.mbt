// Ported from QuantLib v1.44 ql/instruments/swap.hpp.
// Ported from QuantLib v1.44 ql/instruments/swap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2006, 2011 Ferdinando Ametrano
// Copyright (C) 2007, 2008 StatPro Italia srl
// Copyright (C) 2003, 2004, 2005, 2007, 2008 StatPro Italia srl

///|
/// QuantLib Swap::Type values.
#alias(Type)
#derive(Eq)
pub(all) enum SwapType {
  Receiver
  Payer
}

///|
pub fn SwapType::to_int(self : Self) -> Int32 {
  match self {
    Receiver => -1
    Payer => 1
  }
}

///|
pub impl Show for SwapType with fn output(self, logger) {
  logger.write_string(
    match self {
      Receiver => "Receiver"
      Payer => "Payer"
    },
  )
}

///|
/// State corresponding to the protected members of the C++ Swap base.
pub(all) struct SwapBase {
  priv instrument : @valuation.InstrumentBase
  mut legs : Array[@core.Leg]
  mut payer : Array[Double]
  mut leg_npv : Array[Double?]
  mut leg_bps : Array[Double?]
  mut start_discounts : Array[Double?]
  mut end_discounts : Array[Double?]
  mut npv_date_discount : Double?
}

///|
fn zero_results(size : Int32) -> Array[Double?] {
  Array::make(size, Some(0.0))
}

///|
fn copy_legs(legs : Array[@core.Leg]) -> Array[@core.Leg] {
  legs.map(leg => leg.copy())
}

///|
fn register_legs(
  instrument : @valuation.InstrumentBase,
  legs : Array[@core.Leg],
) -> Unit raise @base.QlError {
  let instrument_node = @valuation.InstrumentBase::node(instrument)
  for leg in legs {
    for cashflow in leg {
      @observe.Node::register_with(
        instrument_node,
        @observe.Observable::node(cashflow),
      )
    }
  }
}

///|
/// Constructs a swap from the two cash-flow legs.
pub fn SwapBase::new(
  first_leg : @core.Leg,
  second_leg : @core.Leg,
) -> Self raise @base.QlError {
  SwapBase::with_legs([first_leg, second_leg], [true, false])
}

///|
/// Constructs a multi-leg swap. A true flag means the leg is paid.
pub fn SwapBase::with_legs(
  legs : Array[@core.Leg],
  payer : Array[Bool],
) -> Self raise @base.QlError {
  @base.ql_require(
    payer.length() == legs.length(),
    "size mismatch between payer (\{payer.length()}) and legs (\{legs.length()})",
  )
  let legs = copy_legs(legs)
  let payer = payer.map(pays => if pays { -1.0 } else { 1.0 })
  let instrument = @valuation.InstrumentBase::new()
  register_legs(instrument, legs)
  {
    instrument,
    legs,
    payer,
    leg_npv: zero_results(legs.length()),
    leg_bps: zero_results(legs.length()),
    start_discounts: zero_results(legs.length()),
    end_discounts: zero_results(legs.length()),
    npv_date_discount: Some(0.0),
  }
}

///|
/// Protected C++ constructor for derived swaps that build their own legs.
pub fn SwapBase::with_number_of_legs(
  number_of_legs : Int32,
) -> Self raise @base.QlError {
  @base.ql_require(number_of_legs >= 0, "negative number of legs")
  let instrument = @valuation.InstrumentBase::new()
  {
    instrument,
    legs: Array::makei(number_of_legs, _ => []),
    payer: Array::make(number_of_legs, 0.0),
    leg_npv: zero_results(number_of_legs),
    leg_bps: zero_results(number_of_legs),
    start_discounts: zero_results(number_of_legs),
    end_discounts: zero_results(number_of_legs),
    npv_date_discount: Some(0.0),
  }
}

///|
/// Returns the common Instrument state.
pub fn SwapBase::instrument(self : Self) -> @valuation.InstrumentBase {
  self.instrument
}

///|
/// Open behavior shared by a standalone SwapBase and derived swaps.
/// Derived types delegate Instrument::is_expired, Instrument::setup_expired
/// and Instrument::deep_update to the corresponding SwapBase methods (K0055).
pub(open) trait Swap: @valuation.Instrument {
  fn swap_base(Self) -> SwapBase
  /// Implement Instrument::is_expired by delegating to this Swap hook (K0055).
  fn swap_is_expired(Self) -> Bool raise = _
  /// Implement Instrument::setup_expired by delegating to this Swap hook (K0055).
  fn setup_swap_expired(Self) -> Unit = _
  /// Implement Instrument::deep_update by delegating to this Swap hook (K0055).
  fn deep_update_swap(Self) -> Unit = _
  fn number_of_legs(Self) -> Int32 = _
  fn legs(Self) -> Array[@core.Leg] = _
  fn start_date(Self) -> @time.Date raise = _
  fn maturity_date(Self) -> @time.Date raise = _
  fn leg_bps(Self, Int32) -> Double raise = _
  fn leg_npv(Self, Int32) -> Double raise = _
  fn start_discounts(Self, Int32) -> Double raise = _
  fn end_discounts(Self, Int32) -> Double raise = _
  fn npv_date_discount(Self) -> Double raise = _
  fn leg(Self, Int32) -> @core.Leg raise = _
  fn payer(Self, Int32) -> Bool raise = _
  fn setup_arguments(Self, SwapArguments) -> Unit raise = _
  fn fetch_results(Self, SwapResults) -> Unit raise = _
}

///|
fn require_index(
  index : Int32,
  count : Int32,
  leg_label~ : String = "leg #",
) -> Unit raise @base.QlError {
  @base.ql_require(
    index >= 0 && index < count,
    "\{leg_label}\{index} doesn't exist!",
  )
}

///|
fn require_result(result : Double?) -> Double raise @base.QlError {
  @base.ql_require(
    result is Some(value) && !@base.is_null(value),
    "result not available",
  )
  result.unwrap()
}

///|
pub impl Swap for SwapBase with fn swap_base(self) {
  self
}

///|
pub impl @valuation.Instrument for SwapBase with fn base(self) {
  self.instrument
}

///|
pub impl @observe.Observable for SwapBase with fn node(self) {
  self.instrument.node()
}

///|
pub impl @valuation.Instrument for SwapBase with fn is_expired(self) raise {
  Swap::swap_is_expired(self)
}

///|
pub fn SwapBase::is_expired(self : Self) -> Bool raise @base.QlError {
  for leg in self.legs {
    for cashflow in leg {
      if !@core.CashFlow::has_occurred(cashflow) {
        return false
      }
    }
  }
  true
}

///|
impl Swap with fn swap_is_expired(self) raise {
  self.swap_base().is_expired()
}

///|
pub impl @valuation.Instrument for SwapBase with fn setup_expired(self) {
  Swap::setup_swap_expired(self)
}

///|
/// Protected C++ expiry setup for use by derived swaps.
pub fn SwapBase::setup_expired(self : Self) -> Unit {
  self.instrument.set_results(
    @valuation.InstrumentResults::new(value=0.0, error_estimate=0.0),
  )
  self.leg_bps.fill(Some(0.0))
  self.leg_npv.fill(Some(0.0))
  self.start_discounts.fill(Some(0.0))
  self.end_discounts.fill(Some(0.0))
  self.npv_date_discount = Some(0.0)
}

///|
impl Swap with fn setup_swap_expired(self) {
  self.swap_base().setup_expired()
}

///|
pub impl @valuation.Instrument for SwapBase with fn deep_update(self) {
  Swap::deep_update_swap(self)
}

///|
/// D0241: dispatches each cash flow's Observer::deepUpdate before updating the swap.
pub fn SwapBase::deep_update(
  self : Self,
  swap : &@valuation.Instrument,
) -> Unit {
  for leg in self.legs {
    for cashflow in leg {
      @observe.LazyObjectBehavior::deep_update(cashflow)
    }
  }
  @valuation.Instrument::update(swap)
}

///|
impl Swap with fn deep_update_swap(self) {
  self.swap_base().deep_update(self)
}

///|
impl Swap with fn number_of_legs(self) {
  self.swap_base().legs.length()
}

///|
impl Swap with fn legs(self) {
  // Snapshot of both vector levels for the C++ const reference (K0033).
  copy_legs(self.swap_base().legs)
}

///|
impl Swap with fn start_date(self) raise {
  let legs = self.swap_base().legs
  @base.ql_require(legs.length() > 0, "no legs given")
  let mut date = @core.CashFlows::startDate(legs[0])
  for index in 1..<legs.length() {
    let leg_date = @core.CashFlows::startDate(legs[index])
    if leg_date < date {
      date = leg_date
    }
  }
  date
}

///|
impl Swap with fn maturity_date(self) raise {
  let legs = self.swap_base().legs
  @base.ql_require(legs.length() > 0, "no legs given")
  let mut date = @core.CashFlows::maturityDate(legs[0])
  for index in 1..<legs.length() {
    let leg_date = @core.CashFlows::maturityDate(legs[index])
    if leg_date > date {
      date = leg_date
    }
  }
  date
}

///|
impl Swap with fn leg_bps(self, index) raise {
  let base = self.swap_base()
  require_index(index, base.legs.length(), leg_label="leg# ")
  @valuation.Instrument::calculate(self)
  require_result(base.leg_bps[index])
}

///|
impl Swap with fn leg_npv(self, index) raise {
  let base = self.swap_base()
  require_index(index, base.legs.length())
  @valuation.Instrument::calculate(self)
  require_result(base.leg_npv[index])
}

///|
impl Swap with fn start_discounts(self, index) raise {
  let base = self.swap_base()
  require_index(index, base.legs.length())
  @valuation.Instrument::calculate(self)
  require_result(base.start_discounts[index])
}

///|
impl Swap with fn end_discounts(self, index) raise {
  let base = self.swap_base()
  require_index(index, base.legs.length())
  @valuation.Instrument::calculate(self)
  require_result(base.end_discounts[index])
}

///|
impl Swap with fn npv_date_discount(self) raise {
  @valuation.Instrument::calculate(self)
  require_result(self.swap_base().npv_date_discount)
}

///|
impl Swap with fn leg(self, index) raise {
  let legs = self.swap_base().legs
  require_index(index, legs.length())
  // Snapshot of the C++ const leg reference (K0033).
  legs[index].copy()
}

///|
impl Swap with fn payer(self, index) raise {
  let base = self.swap_base()
  require_index(index, base.legs.length())
  base.payer[index] < 0.0
}

///|
/// C++ Swap::arguments passed to a pricing engine.
pub(all) struct SwapArguments {
  mut legs : Array[@core.Leg]
  mut payer : Array[Double]
}

///|
pub fn SwapArguments::new() -> Self {
  { legs: [], payer: [], }
}

///|
pub impl @valuation.PricingEngineArguments for SwapArguments with fn validate(
  self,
) raise {
  @base.ql_require(
    self.legs.length() == self.payer.length(),
    "number of legs and multipliers differ",
  )
}

///|
/// C++ Swap::results returned by a pricing engine.
pub(all) struct SwapResults {
  instrument_results : @valuation.InstrumentResults
  mut leg_npv : Array[Double]
  mut leg_bps : Array[Double]
  mut start_discounts : Array[Double]
  mut end_discounts : Array[Double]
  mut npv_date_discount : Double?
}

///|
pub fn SwapResults::new() -> Self {
  {
    instrument_results: @valuation.InstrumentResults::new(),
    leg_npv: [],
    leg_bps: [],
    start_discounts: [],
    end_discounts: [],
    npv_date_discount: None,
  }
}

///|
pub fn SwapResults::reset(self : Self) -> Unit {
  @valuation.PricingEngineResults::reset(self.instrument_results)
  self.leg_npv = []
  self.leg_bps = []
  self.start_discounts = []
  self.end_discounts = []
  self.npv_date_discount = None
}

///|
pub impl @valuation.PricingEngineResults for SwapResults with fn reset(self) {
  self.reset()
}

///|
pub impl @valuation.InstrumentEngineResults for SwapResults with fn instrument_results(
  self,
) {
  self.instrument_results
}

///|
fn values_or_null(
  values : Array[Double],
  size : Int32,
  name : String,
) -> Array[Double?] raise @base.QlError {
  if values.length() == 0 {
    Array::make(size, None)
  } else {
    @base.ql_require(
      values.length() == size,
      "wrong number of leg \{name} returned",
    )
    values.map(value => if @base.is_null(value) { None } else { Some(value) })
  }
}

///|
impl Swap with fn setup_arguments(self, arguments) {
  let base = self.swap_base()
  arguments.legs = copy_legs(base.legs)
  arguments.payer = base.payer.copy()
}

///|
impl Swap with fn fetch_results(self, results) raise {
  self.swap_base().fetch_base_results(results)
}

///|
/// Copies the base results for derived implementations of Swap::fetch_results.
pub fn SwapBase::fetch_base_results(
  self : SwapBase,
  results : SwapResults,
) -> Unit raise {
  @valuation.InstrumentBase::set_results(
    self.instrument,
    results.instrument_results,
  )
  self.leg_npv = values_or_null(results.leg_npv, self.leg_npv.length(), "NPV")
  self.leg_bps = values_or_null(results.leg_bps, self.leg_bps.length(), "BPS")
  self.start_discounts = values_or_null(
    results.start_discounts,
    self.start_discounts.length(),
    "start discounts",
  )
  self.end_discounts = values_or_null(
    results.end_discounts,
    self.end_discounts.length(),
    "end discounts",
  )
  self.npv_date_discount = results.npv_date_discount
}

///|
/// C++ Swap::engine typed argument and result family.
pub(open) trait SwapEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[SwapArguments, SwapResults]
}

///|
/// Attaches a Swap pricing engine to an implementation of Swap.
pub fn set_swap_pricing_engine(
  swap : &Swap,
  engine : &SwapEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    SwapEngine::core(engine),
    fn(arguments) raise { Swap::setup_arguments(swap, arguments) },
    results => Swap::fetch_results(swap, results),
  )
  @valuation.Instrument::set_pricing_engine(swap, Some(binding))
}
