// Ported from QuantLib v1.44 ql/instruments/capfloor.hpp.
// Ported from QuantLib v1.44 ql/instruments/capfloor.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2006, 2014 Ferdinando Ametrano
// Copyright (C) 2006 François du Vignaud
// Copyright (C) 2006, 2007 StatPro Italia srl
// Copyright (C) 2016 Paolo Mazzocchi

///|
#alias(Type)
#derive(Eq)
pub(all) enum CapFloorType {
  Cap
  Floor
  Collar
}

///|
pub impl Show for CapFloorType with fn to_string(self) {
  match self {
    Cap => "Cap"
    Floor => "Floor"
    Collar => "Collar"
  }
}

///|
pub(all) struct CapFloorArguments {
  mut type_ : CapFloorType?
  mut start_dates : Array[@time.Date]
  mut fixing_dates : Array[@time.Date]
  mut end_dates : Array[@time.Date]
  mut accrual_times : Array[Double]
  mut cap_rates : Array[Double]
  mut floor_rates : Array[Double]
  mut forwards : Array[Double]
  mut gearings : Array[Double]
  mut spreads : Array[Double]
  mut nominals : Array[Double]
  mut indexes : Array[&@indexes.InterestRateIndex?]
}

///|
pub fn CapFloorArguments::new() -> CapFloorArguments {
  {
    type_: None,
    start_dates: [],
    fixing_dates: [],
    end_dates: [],
    accrual_times: [],
    cap_rates: [],
    floor_rates: [],
    forwards: [],
    gearings: [],
    spreads: [],
    nominals: [],
    indexes: [],
  }
}

///|
pub fn CapFloorArguments::validate(self : Self) -> Unit raise @base.QlError {
  let n = self.start_dates.length()
  @base.ql_require(
    self.end_dates.length() == n,
    "number of start dates (\{n}) different from that of end dates (\{self.end_dates.length()})",
  )
  @base.ql_require(
    self.accrual_times.length() == n,
    "number of start dates (\{n}) different from that of accrual times (\{self.accrual_times.length()})",
  )
  @base.ql_require(
    self.type_ is Some(Floor) || self.cap_rates.length() == n,
    "number of start dates (\{n}) different from that of cap rates (\{self.cap_rates.length()})",
  )
  @base.ql_require(
    self.type_ is Some(Cap) || self.floor_rates.length() == n,
    "number of start dates (\{n}) different from that of floor rates (\{self.floor_rates.length()})",
  )
  @base.ql_require(
    self.gearings.length() == n,
    "number of start dates (\{n}) different from that of gearings (\{self.gearings.length()})",
  )
  @base.ql_require(
    self.spreads.length() == n,
    "number of start dates (\{n}) different from that of spreads (\{self.spreads.length()})",
  )
  @base.ql_require(
    self.nominals.length() == n,
    "number of start dates (\{n}) different from that of nominals (\{self.nominals.length()})",
  )
  @base.ql_require(
    self.forwards.length() == n,
    "number of start dates (\{n}) different from that of forwards (\{self.forwards.length()})",
  )
}

///|
pub impl @valuation.PricingEngineArguments for CapFloorArguments with fn validate(
  self,
) raise {
  self.validate()
}

///|
pub(open) trait CapFloorEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    CapFloorArguments,
    @valuation.InstrumentResults,
  ]
  fn atm_discount_curve(Self) -> @observe.Handle[&@yield.YieldTermStructure]? = _
}

///|
impl CapFloorEngine with fn atm_discount_curve(_) {
  None
}

///|
let cap_floor_engine_slot : Ref[&CapFloorEngine?] = Ref(None)

///|
/// Publishes a cap/floor engine for the approved cross-package C++ dynamic cast (D0302, K0056).
pub fn publish_cap_floor_engine(engine : &CapFloorEngine) -> Unit {
  cap_floor_engine_slot.val = Some(engine)
}

///|
/// Converts an erased pricing engine to the cap/floor engine family.
pub fn as_cap_floor_engine(
  engine : &@valuation.AbstractPricingEngine,
) -> &CapFloorEngine? {
  cap_floor_engine_slot.val = None
  @valuation.AbstractPricingEngine::publish_self(engine)
  let result = cap_floor_engine_slot.val
  cap_floor_engine_slot.val = None
  result
}

///|
fn extend_rates(rates : Array[Double], size : Int32) -> Array[Double] {
  let result = rates.copy()
  while result.length() < size {
    result.push(result[result.length() - 1])
  }
  result
}

///|
pub struct CapFloor {
  priv instrument : @valuation.InstrumentBase
  priv type_ : CapFloorType
  priv floating_leg : Array[&@core.CashFlow]
  priv cap_rates : Array[Double]
  priv floor_rates : Array[Double]
}

///|
pub fn CapFloor::new(
  type_ : CapFloorType,
  floating_leg : Array[&@core.CashFlow],
  cap_rates : Array[Double],
  floor_rates : Array[Double],
) -> Self raise @base.QlError {
  let cap_rates = if type_ == Cap || type_ == Collar {
    @base.ql_require(!cap_rates.is_empty(), "no cap rates given")
    extend_rates(cap_rates, floating_leg.length())
  } else {
    cap_rates.copy()
  }
  let floor_rates = if type_ == Floor || type_ == Collar {
    @base.ql_require(!floor_rates.is_empty(), "no floor rates given")
    extend_rates(floor_rates, floating_leg.length())
  } else {
    floor_rates.copy()
  }
  // InstrumentBase registers its lazy pricing node with the evaluation date.
  let instrument = @valuation.InstrumentBase::new()
  let node = instrument.node()
  for cashflow in floating_leg {
    @observe.Node::register_with(node, @observe.Observable::node(cashflow))
  }
  {
    instrument,
    type_,
    floating_leg: floating_leg.copy(),
    cap_rates,
    floor_rates,
  }
}

///|
pub fn CapFloor::with_strikes(
  type_ : CapFloorType,
  floating_leg : Array[&@core.CashFlow],
  strikes : Array[Double],
) -> Self raise @base.QlError {
  @base.ql_require(!strikes.is_empty(), "no strikes given")
  match type_ {
    Cap => CapFloor::new(Cap, floating_leg, strikes, [])
    Floor => CapFloor::new(Floor, floating_leg, [], strikes)
    Collar => @base.ql_fail("only Cap/Floor types allowed in this constructor")
  }
}

///|
pub fn CapFloor::type_(self : Self) -> CapFloorType {
  self.type_
}

///|
/// Returns a copy of the strike vector, as for the other const-reference accessors (K0033).
pub fn CapFloor::capRates(self : Self) -> Array[Double] {
  self.cap_rates.copy()
}

///|
pub fn CapFloor::floorRates(self : Self) -> Array[Double] {
  self.floor_rates.copy()
}

///|
pub fn CapFloor::floatingLeg(self : Self) -> Array[&@core.CashFlow] {
  self.floating_leg.copy()
}

///|
pub fn CapFloor::isExpired(self : Self) -> Bool raise @base.QlError {
  for i = self.floating_leg.length() - 1; i >= 0; i = i - 1 {
    if !@core.CashFlow::has_occurred(self.floating_leg[i]) {
      return false
    }
  }
  true
}

///|
pub fn CapFloor::startDate(self : Self) -> @time.Date raise @base.QlError {
  @core.CashFlows::startDate(self.floating_leg)
}

///|
pub fn CapFloor::maturityDate(self : Self) -> @time.Date raise @base.QlError {
  @core.CashFlows::maturityDate(self.floating_leg)
}

///|
pub fn CapFloor::lastFloatingRateCoupon(
  self : Self,
) -> &@coupons.FloatingRateCoupon? {
  if self.floating_leg.is_empty() {
    return None
  }
  @coupons.as_floating_rate_coupon(
    self.floating_leg[self.floating_leg.length() - 1],
  )
}

///|
pub fn CapFloor::optionlet(
  self : Self,
  index : Int32,
) -> Self raise @base.QlError {
  @base.ql_require(
    index >= 0 && index < self.floating_leg.length(),
    "\{Show::to_string(@base.ordinal(index + 1))} optionlet does not exist, only \{self.floating_leg.length()}",
  )
  let caps = if self.type_ == Cap || self.type_ == Collar {
    [self.cap_rates[index]]
  } else {
    []
  }
  let floors = if self.type_ == Floor || self.type_ == Collar {
    [self.floor_rates[index]]
  } else {
    []
  }
  CapFloor::new(self.type_, [self.floating_leg[index]], caps, floors)
}

///|
pub fn CapFloor::atmRate(
  self : Self,
  discount_curve : &@yield.YieldTermStructure,
) -> Double raise @base.QlError {
  @core.CashFlows::atmRate(
    self.floating_leg,
    discount_curve,
    include_settlement_date_flows=Some(false),
    settlement_date=@curvebase.TermStructure::reference_date(discount_curve),
  )
}

///|
pub fn CapFloor::setupArguments(
  self : Self,
  arguments : CapFloorArguments,
) -> Unit raise @base.QlError {
  let n = self.floating_leg.length()
  arguments.type_ = Some(self.type_)
  arguments.start_dates = Array::make(n, Default::default())
  arguments.fixing_dates = Array::make(n, Default::default())
  arguments.end_dates = Array::make(n, Default::default())
  arguments.accrual_times = Array::make(n, 0.0)
  arguments.forwards = Array::make(n, 0.0)
  arguments.nominals = Array::make(n, 0.0)
  arguments.gearings = Array::make(n, 0.0)
  arguments.spreads = Array::make(n, 0.0)
  arguments.cap_rates = Array::make(n, @base.null())
  arguments.floor_rates = Array::make(n, @base.null())
  arguments.indexes = Array::make(n, None)
  let today = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
  for i in 0..<n {
    let coupon = match @coupons.as_floating_rate_coupon(self.floating_leg[i]) {
      Some(coupon) => coupon
      None => @base.ql_fail("non-FloatingRateCoupon given")
    }
    arguments.start_dates[i] = @core.Coupon::accrual_start_date(coupon)
    arguments.fixing_dates[i] = @coupons.FloatingRateCoupon::fixingDate(coupon)
    arguments.end_dates[i] = @core.Coupon::date(coupon)
    arguments.accrual_times[i] = @core.Coupon::accrual_period(coupon)
    arguments.forwards[i] = if arguments.end_dates[i] >= today {
      @coupons.FloatingRateCoupon::adjustedFixing(coupon)
    } else {
      @base.null()
    }
    arguments.nominals[i] = @core.Coupon::nominal(coupon)
    let spread = @coupons.FloatingRateCoupon::spread(coupon)
    let gearing = @coupons.FloatingRateCoupon::gearing(coupon)
    arguments.gearings[i] = gearing
    arguments.spreads[i] = spread
    if self.type_ == Cap || self.type_ == Collar {
      arguments.cap_rates[i] = (self.cap_rates[i] - spread) / gearing
    }
    if self.type_ == Floor || self.type_ == Collar {
      arguments.floor_rates[i] = (self.floor_rates[i] - spread) / gearing
    }
    arguments.indexes[i] = Some(@coupons.FloatingRateCoupon::index(coupon))
  }
}

///|
pub fn CapFloor::impliedVolatility(
  self : Self,
  price : Double,
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  guess : Double,
  accuracy~ : Double = 1.0e-4,
  max_evaluations~ : UInt32 = 100,
  min_vol~ : Double = 1.0e-7,
  max_vol~ : Double = 4.0,
  type_~ : @volatility.VolatilityType = @volatility.ShiftedLognormal,
  displacement~ : Double = 0.0,
) -> Double raise @base.QlError {
  @base.ql_require(!self.isExpired(), "instrument expired")
  let quote = @quotes.SimpleQuote::new(Some(-1.0))
  let vol_handle = @quotes.quote_handle(quote)
  let engine : &CapFloorEngine = if type_ == @volatility.ShiftedLognormal {
    let value : &CapFloorEngine = BlackCapFloorEngine::with_quote(
      discount_curve,
      vol_handle,
      displacement~,
    )
    value
  } else {
    let value : &CapFloorEngine = BachelierCapFloorEngine::with_quote(
      discount_curve, vol_handle,
    )
    value
  }
  let core = CapFloorEngine::core(engine)
  self.setupArguments(core.get_arguments())
  let helper = ImpliedCapVolHelper::{
    engine,
    quote,
    target: price,
    results: core.get_results(),
    calculated_vol: None,
  }
  let solver = @solvers1d.NewtonSafe::new()
  solver.set_max_evaluations(max_evaluations.reinterpret_as_int())
  @base.ql_wrap(() => {
    solver.solve_with_bracket(helper, accuracy, guess, min_vol, max_vol)
  })
}

///|
priv struct ImpliedCapVolHelper {
  engine : &CapFloorEngine
  quote : @quotes.SimpleQuote
  target : Double
  results : @valuation.InstrumentResults
  mut calculated_vol : Double?
}

///|
fn ImpliedCapVolHelper::calculate(
  self : Self,
  volatility : Double,
) -> Unit raise {
  if self.calculated_vol != Some(volatility) {
    self.calculated_vol = None
    self.quote.set_value(volatility)
    @valuation.AbstractPricingEngine::calculate(self.engine)
    self.calculated_vol = Some(volatility)
  }
}

///|
impl @solvers1d.SolverFunction for ImpliedCapVolHelper with fn value(
  self,
  volatility,
) raise {
  self.calculate(volatility)
  guard self.results.value is Some(value) else {
    @base.ql_fail("NPV not provided")
  }
  value - self.target
}

///|
impl @solvers1d.SolverFunction for ImpliedCapVolHelper with fn derivative(
  self,
  volatility,
) raise {
  self.calculate(volatility)
  guard self.results.additional_results.get("vega")
    is Some(@valuation.Real(vega)) else {
    @base.ql_fail("vega not provided")
  }
  Some(vega)
}

///|
pub impl @observe.Observable for CapFloor with fn node(self) {
  self.instrument.node()
}

///|
pub impl @valuation.Instrument for CapFloor with fn base(self) {
  self.instrument
}

///|
pub impl @valuation.Instrument for CapFloor with fn is_expired(self) raise {
  self.isExpired()
}

///|
pub impl @valuation.Instrument for CapFloor with fn setup_expired(self) {
  self.instrument.set_results(
    @valuation.InstrumentResults::new(value=0.0, error_estimate=0.0),
  )
}

///|
pub fn CapFloor::deepUpdate(self : Self) -> Unit {
  for cashflow in self.floating_leg {
    @observe.LazyObjectBehavior::deep_update(cashflow)
  }
  @valuation.Instrument::update(self)
}

///|
pub impl @valuation.Instrument for CapFloor with fn deep_update(self) {
  self.deepUpdate()
}

///|
/// The engine's argument and result types are checked through the family trait (K0035).
pub fn CapFloor::set_pricing_engine(
  self : Self,
  engine : &CapFloorEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    CapFloorEngine::core(engine),
    arguments => self.setupArguments(arguments),
    fn(_results) {  },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}

///|
pub struct Cap {
  base : CapFloor
}

///|
pub fn Cap::new(
  floating_leg : Array[&@core.CashFlow],
  exercise_rates : Array[Double],
) -> Self raise @base.QlError {
  { base: CapFloor::new(Cap, floating_leg, exercise_rates, []), }
}

///|
pub fn Cap::set_pricing_engine(
  self : Self,
  engine : &CapFloorEngine,
) -> Unit raise @base.QlError {
  self.base.set_pricing_engine(engine)
}

///|
/// Returns the shared instrument state for inherited cap/floor operations.
pub fn Cap::instrument(self : Self) -> CapFloor {
  self.base
}

///|
pub fn Cap::type_(self : Self) -> CapFloorType {
  self.base.type_()
}

///|
pub fn Cap::isExpired(self : Self) -> Bool raise @base.QlError {
  self.base.isExpired()
}

///|
pub fn Cap::deepUpdate(self : Self) -> Unit {
  self.base.deepUpdate()
}

///|
pub fn Cap::startDate(self : Self) -> @time.Date raise @base.QlError {
  self.base.startDate()
}

///|
pub fn Cap::maturityDate(self : Self) -> @time.Date raise @base.QlError {
  self.base.maturityDate()
}

///|
pub fn Cap::lastFloatingRateCoupon(
  self : Self,
) -> &@coupons.FloatingRateCoupon? {
  self.base.lastFloatingRateCoupon()
}

///|
pub fn Cap::setupArguments(
  self : Self,
  arguments : CapFloorArguments,
) -> Unit raise @base.QlError {
  self.base.setupArguments(arguments)
}

///|
pub fn Cap::capRates(self : Self) -> Array[Double] {
  self.base.capRates()
}

///|
pub fn Cap::floorRates(self : Self) -> Array[Double] {
  self.base.floorRates()
}

///|
pub fn Cap::floatingLeg(self : Self) -> Array[&@core.CashFlow] {
  self.base.floatingLeg()
}

///|
pub fn Cap::optionlet(
  self : Self,
  index : Int32,
) -> CapFloor raise @base.QlError {
  self.base.optionlet(index)
}

///|
pub fn Cap::atmRate(
  self : Self,
  curve : &@yield.YieldTermStructure,
) -> Double raise @base.QlError {
  self.base.atmRate(curve)
}

///|
pub fn Cap::impliedVolatility(
  self : Self,
  price : Double,
  curve : @observe.Handle[&@yield.YieldTermStructure],
  guess : Double,
  accuracy~ : Double = 1.0e-4,
  max_evaluations~ : UInt32 = 100,
  min_vol~ : Double = 1.0e-7,
  max_vol~ : Double = 4.0,
  type_~ : @volatility.VolatilityType = @volatility.ShiftedLognormal,
  displacement~ : Double = 0.0,
) -> Double raise @base.QlError {
  self.base.impliedVolatility(
    price,
    curve,
    guess,
    accuracy~,
    max_evaluations~,
    min_vol~,
    max_vol~,
    type_~,
    displacement~,
  )
}

///|
pub impl @observe.Observable for Cap with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @valuation.Instrument for Cap with fn base(self) {
  @valuation.Instrument::base(self.base)
}

///|
pub impl @valuation.Instrument for Cap with fn is_expired(self) raise {
  self.isExpired()
}

///|
pub impl @valuation.Instrument for Cap with fn setup_expired(self) {
  @valuation.Instrument::setup_expired(self.base)
}

///|
pub impl @valuation.Instrument for Cap with fn deep_update(self) {
  self.deepUpdate()
}

///|
pub struct Floor {
  base : CapFloor
}

///|
pub fn Floor::new(
  floating_leg : Array[&@core.CashFlow],
  exercise_rates : Array[Double],
) -> Self raise @base.QlError {
  { base: CapFloor::new(Floor, floating_leg, [], exercise_rates), }
}

///|
pub fn Floor::set_pricing_engine(
  self : Self,
  engine : &CapFloorEngine,
) -> Unit raise @base.QlError {
  self.base.set_pricing_engine(engine)
}

///|
/// Returns the shared instrument state for inherited cap/floor operations.
pub fn Floor::instrument(self : Self) -> CapFloor {
  self.base
}

///|
pub fn Floor::type_(self : Self) -> CapFloorType {
  self.base.type_()
}

///|
pub fn Floor::isExpired(self : Self) -> Bool raise @base.QlError {
  self.base.isExpired()
}

///|
pub fn Floor::deepUpdate(self : Self) -> Unit {
  self.base.deepUpdate()
}

///|
pub fn Floor::startDate(self : Self) -> @time.Date raise @base.QlError {
  self.base.startDate()
}

///|
pub fn Floor::maturityDate(self : Self) -> @time.Date raise @base.QlError {
  self.base.maturityDate()
}

///|
pub fn Floor::lastFloatingRateCoupon(
  self : Self,
) -> &@coupons.FloatingRateCoupon? {
  self.base.lastFloatingRateCoupon()
}

///|
pub fn Floor::setupArguments(
  self : Self,
  arguments : CapFloorArguments,
) -> Unit raise @base.QlError {
  self.base.setupArguments(arguments)
}

///|
pub fn Floor::capRates(self : Self) -> Array[Double] {
  self.base.capRates()
}

///|
pub fn Floor::floorRates(self : Self) -> Array[Double] {
  self.base.floorRates()
}

///|
pub fn Floor::floatingLeg(self : Self) -> Array[&@core.CashFlow] {
  self.base.floatingLeg()
}

///|
pub fn Floor::optionlet(
  self : Self,
  index : Int32,
) -> CapFloor raise @base.QlError {
  self.base.optionlet(index)
}

///|
pub fn Floor::atmRate(
  self : Self,
  curve : &@yield.YieldTermStructure,
) -> Double raise @base.QlError {
  self.base.atmRate(curve)
}

///|
pub fn Floor::impliedVolatility(
  self : Self,
  price : Double,
  curve : @observe.Handle[&@yield.YieldTermStructure],
  guess : Double,
  accuracy~ : Double = 1.0e-4,
  max_evaluations~ : UInt32 = 100,
  min_vol~ : Double = 1.0e-7,
  max_vol~ : Double = 4.0,
  type_~ : @volatility.VolatilityType = @volatility.ShiftedLognormal,
  displacement~ : Double = 0.0,
) -> Double raise @base.QlError {
  self.base.impliedVolatility(
    price,
    curve,
    guess,
    accuracy~,
    max_evaluations~,
    min_vol~,
    max_vol~,
    type_~,
    displacement~,
  )
}

///|
pub impl @observe.Observable for Floor with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @valuation.Instrument for Floor with fn base(self) {
  @valuation.Instrument::base(self.base)
}

///|
pub impl @valuation.Instrument for Floor with fn is_expired(self) raise {
  self.isExpired()
}

///|
pub impl @valuation.Instrument for Floor with fn setup_expired(self) {
  @valuation.Instrument::setup_expired(self.base)
}

///|
pub impl @valuation.Instrument for Floor with fn deep_update(self) {
  self.deepUpdate()
}

///|
pub struct Collar {
  base : CapFloor
}

///|
pub fn Collar::new(
  floating_leg : Array[&@core.CashFlow],
  cap_rates : Array[Double],
  floor_rates : Array[Double],
) -> Self raise @base.QlError {
  { base: CapFloor::new(Collar, floating_leg, cap_rates, floor_rates), }
}

///|
pub fn Collar::set_pricing_engine(
  self : Self,
  engine : &CapFloorEngine,
) -> Unit raise @base.QlError {
  self.base.set_pricing_engine(engine)
}

///|
/// Returns the shared instrument state for inherited cap/floor operations.
pub fn Collar::instrument(self : Self) -> CapFloor {
  self.base
}

///|
pub fn Collar::type_(self : Self) -> CapFloorType {
  self.base.type_()
}

///|
pub fn Collar::isExpired(self : Self) -> Bool raise @base.QlError {
  self.base.isExpired()
}

///|
pub fn Collar::deepUpdate(self : Self) -> Unit {
  self.base.deepUpdate()
}

///|
pub fn Collar::startDate(self : Self) -> @time.Date raise @base.QlError {
  self.base.startDate()
}

///|
pub fn Collar::maturityDate(self : Self) -> @time.Date raise @base.QlError {
  self.base.maturityDate()
}

///|
pub fn Collar::lastFloatingRateCoupon(
  self : Self,
) -> &@coupons.FloatingRateCoupon? {
  self.base.lastFloatingRateCoupon()
}

///|
pub fn Collar::setupArguments(
  self : Self,
  arguments : CapFloorArguments,
) -> Unit raise @base.QlError {
  self.base.setupArguments(arguments)
}

///|
pub fn Collar::capRates(self : Self) -> Array[Double] {
  self.base.capRates()
}

///|
pub fn Collar::floorRates(self : Self) -> Array[Double] {
  self.base.floorRates()
}

///|
pub fn Collar::floatingLeg(self : Self) -> Array[&@core.CashFlow] {
  self.base.floatingLeg()
}

///|
pub fn Collar::optionlet(
  self : Self,
  index : Int32,
) -> CapFloor raise @base.QlError {
  self.base.optionlet(index)
}

///|
pub fn Collar::atmRate(
  self : Self,
  curve : &@yield.YieldTermStructure,
) -> Double raise @base.QlError {
  self.base.atmRate(curve)
}

///|
pub fn Collar::impliedVolatility(
  self : Self,
  price : Double,
  curve : @observe.Handle[&@yield.YieldTermStructure],
  guess : Double,
  accuracy~ : Double = 1.0e-4,
  max_evaluations~ : UInt32 = 100,
  min_vol~ : Double = 1.0e-7,
  max_vol~ : Double = 4.0,
  type_~ : @volatility.VolatilityType = @volatility.ShiftedLognormal,
  displacement~ : Double = 0.0,
) -> Double raise @base.QlError {
  self.base.impliedVolatility(
    price,
    curve,
    guess,
    accuracy~,
    max_evaluations~,
    min_vol~,
    max_vol~,
    type_~,
    displacement~,
  )
}

///|
pub impl @observe.Observable for Collar with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @valuation.Instrument for Collar with fn base(self) {
  @valuation.Instrument::base(self.base)
}

///|
pub impl @valuation.Instrument for Collar with fn is_expired(self) raise {
  self.isExpired()
}

///|
pub impl @valuation.Instrument for Collar with fn setup_expired(self) {
  @valuation.Instrument::setup_expired(self.base)
}

///|
pub impl @valuation.Instrument for Collar with fn deep_update(self) {
  self.deepUpdate()
}
