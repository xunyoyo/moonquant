// Ported from QuantLib v1.44 ql/instruments/inflationcapfloor.hpp.
// Ported from QuantLib v1.44 ql/instruments/inflationcapfloor.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Chris Kenyon

///|
#alias(Type)
#derive(Eq)
pub(all) enum YoYInflationCapFloorType {
  Cap
  Floor
  Collar
}

///|
pub impl Show for YoYInflationCapFloorType with fn to_string(self) {
  match self {
    Cap => "YoYInflationCap"
    Floor => "YoYInflationFloor"
    Collar => "YoYInflationCollar"
  }
}

///|
pub struct YoYInflationCapFloor {
  priv instrument : @valuation.InstrumentBase
  priv type_ : YoYInflationCapFloorType
  priv yoy_leg : Array[&@core.CashFlow]
  priv cap_rates : Array[Double]
  priv floor_rates : Array[Double]
}

///|
fn extend_rates(
  rates : Array[Double],
  leg_size : Int32,
) -> Array[Double] raise @base.QlError {
  @base.ql_require(!rates.is_empty(), "no cap/floor rates given")
  let result = rates.copy()
  while result.length() < leg_size {
    result.push(result[result.length() - 1])
  }
  result
}

///|
pub fn YoYInflationCapFloor::new(
  type_ : YoYInflationCapFloorType,
  yoy_leg : Array[&@core.CashFlow],
  cap_rates : Array[Double],
  floor_rates : Array[Double],
) -> Self raise @base.QlError {
  let cap_rates = if type_ == Cap || type_ == Collar {
    extend_rates(cap_rates, yoy_leg.length())
  } else {
    cap_rates
  }
  let floor_rates = if type_ == Floor || type_ == Collar {
    extend_rates(floor_rates, yoy_leg.length())
  } else {
    floor_rates
  }
  let instrument = @valuation.InstrumentBase::new()
  @observe.Node::register_with(instrument.node(), @observe.Settings::node())
  for cashflow in yoy_leg {
    @observe.Node::register_with(
      instrument.node(),
      @observe.Observable::node(cashflow),
    )
  }
  { instrument, type_, yoy_leg: yoy_leg.copy(), cap_rates, floor_rates, }
}

///|
pub fn YoYInflationCapFloor::with_strikes(
  type_ : YoYInflationCapFloorType,
  yoy_leg : Array[&@core.CashFlow],
  strikes : Array[Double],
) -> Self raise @base.QlError {
  @base.ql_require(!strikes.is_empty(), "no strikes given")
  match type_ {
    Cap => YoYInflationCapFloor::new(type_, yoy_leg, strikes, [])
    Floor => YoYInflationCapFloor::new(type_, yoy_leg, [], strikes)
    Collar => @base.ql_fail("only Cap/Floor types allowed in this constructor")
  }
}

///|
pub fn YoYInflationCapFloor::type_(self : Self) -> YoYInflationCapFloorType {
  self.type_
}

///|
pub fn YoYInflationCapFloor::capRates(self : Self) -> Array[Double] {
  self.cap_rates.copy()
}

///|
pub fn YoYInflationCapFloor::floorRates(self : Self) -> Array[Double] {
  self.floor_rates.copy()
}

///|
pub fn YoYInflationCapFloor::yoyLeg(self : Self) -> Array[&@core.CashFlow] {
  self.yoy_leg.copy()
}

///|
pub fn YoYInflationCapFloor::isExpired(self : Self) -> Bool raise @base.QlError {
  for index = self.yoy_leg.length() - 1; index >= 0; index = index - 1 {
    if !@core.CashFlow::has_occurred(self.yoy_leg[index]) {
      return false
    }
  }
  true
}

///|
pub fn YoYInflationCapFloor::startDate(
  self : Self,
) -> @time.Date raise @base.QlError {
  @core.CashFlows::startDate(self.yoy_leg)
}

///|
pub fn YoYInflationCapFloor::maturityDate(
  self : Self,
) -> @time.Date raise @base.QlError {
  @core.CashFlows::maturityDate(self.yoy_leg)
}

///|
pub fn YoYInflationCapFloor::lastYoYInflationCoupon(
  self : Self,
) -> &@inflation.YoYInflationCoupon? {
  if self.yoy_leg.is_empty() {
    return None
  }
  match
    @inflation.as_inflation_coupon(self.yoy_leg[self.yoy_leg.length() - 1]) {
    Some(coupon) => @inflation.InflationCoupon::as_yoy_coupon(coupon)
    None => None
  }
}

///|
pub fn YoYInflationCapFloor::optionlet(
  self : Self,
  index : Int32,
) -> Self raise @base.QlError {
  @base.ql_require(
    index >= 0 && index < self.yoy_leg.length(),
    "optionlet does not exist, only {self.yoy_leg.length()}",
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
  YoYInflationCapFloor::new(self.type_, [self.yoy_leg[index]], caps, floors)
}

///|
pub fn YoYInflationCapFloor::atmRate(
  self : Self,
  discount_curve : &@yield.YieldTermStructure,
) -> Double raise @base.QlError {
  @core.CashFlows::atmRate(
    self.yoy_leg,
    discount_curve,
    include_settlement_date_flows=Some(false),
    settlement_date=@curvebase.TermStructure::reference_date(discount_curve),
  )
}

///|
pub fn YoYInflationCapFloor::impliedVolatility(
  _self : Self,
  _price : Double,
  _yoy_curve : @observe.Handle[&@inflation_index.YoYInflationTermStructure],
  _guess : Double,
  accuracy~ : Double = 1.0e-4,
  max_evaluations~ : UInt32 = 100,
  min_vol~ : Double = 1.0e-7,
  max_vol~ : Double = 4.0,
) -> Double raise @base.QlError {
  @base.ql_fail("not implemented yet")
}

///|
pub(all) struct YoYInflationCapFloorArguments {
  mut type_ : YoYInflationCapFloorType?
  mut index : @inflation_index.YoYInflationIndex?
  mut observation_lag : @time.Period?
  mut start_dates : Array[@time.Date]
  mut fixing_dates : Array[@time.Date]
  mut pay_dates : Array[@time.Date]
  mut accrual_times : Array[Double]
  mut cap_rates : Array[Double]
  mut floor_rates : Array[Double]
  mut gearings : Array[Double]
  mut spreads : Array[Double]
  mut nominals : Array[Double]
}

///|
pub fn YoYInflationCapFloorArguments::new() -> Self {
  {
    type_: None,
    index: None,
    observation_lag: None,
    start_dates: [],
    fixing_dates: [],
    pay_dates: [],
    accrual_times: [],
    cap_rates: [],
    floor_rates: [],
    gearings: [],
    spreads: [],
    nominals: [],
  }
}

///|
pub impl @valuation.PricingEngineArguments for YoYInflationCapFloorArguments with fn validate(
  self,
) raise {
  let n = self.start_dates.length()
  @base.ql_require(
    self.pay_dates.length() == n,
    "number of start dates different from that of pay dates",
  )
  @base.ql_require(
    self.accrual_times.length() == n,
    "number of start dates different from that of accrual times",
  )
  @base.ql_require(
    self.type_ is Some(Floor) || self.cap_rates.length() == n,
    "number of start dates different from that of cap rates",
  )
  @base.ql_require(
    self.type_ is Some(Cap) || self.floor_rates.length() == n,
    "number of start dates different from that of floor rates",
  )
  @base.ql_require(
    self.gearings.length() == n,
    "number of start dates different from that of gearings",
  )
  @base.ql_require(
    self.spreads.length() == n,
    "number of start dates different from that of spreads",
  )
  @base.ql_require(
    self.nominals.length() == n,
    "number of start dates different from that of nominals",
  )
}

///|
pub(open) trait YoYInflationCapFloorEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    YoYInflationCapFloorArguments,
    @valuation.InstrumentResults,
  ]
}

///|
pub fn YoYInflationCapFloor::setupArguments(
  self : Self,
  arguments : YoYInflationCapFloorArguments,
) -> Unit raise @base.QlError {
  let n = self.yoy_leg.length()
  arguments.type_ = Some(self.type_)
  arguments.start_dates = Array::make(n, Default::default())
  arguments.fixing_dates = Array::make(n, Default::default())
  arguments.pay_dates = Array::make(n, Default::default())
  arguments.accrual_times = Array::make(n, 0.0)
  arguments.nominals = Array::make(n, 0.0)
  arguments.gearings = Array::make(n, 0.0)
  arguments.cap_rates = Array::make(n, @base.null())
  arguments.floor_rates = Array::make(n, @base.null())
  arguments.spreads = Array::make(n, 0.0)
  for i in 0..<n {
    let cashflow = self.yoy_leg[i]
    let coupon = match @inflation.as_inflation_coupon(cashflow) {
      Some(value) => value
      None => @base.ql_fail("non-YoYInflationCoupon given")
    }
    let yoy_coupon = match @inflation.InflationCoupon::as_yoy_coupon(coupon) {
      Some(value) => value
      None => @base.ql_fail("non-YoYInflationCoupon given")
    }
    arguments.start_dates[i] = @core.Coupon::accrual_start_date(yoy_coupon)
    arguments.fixing_dates[i] = @inflation.InflationCoupon::fixingDate(coupon)
    arguments.pay_dates[i] = @core.Coupon::date(yoy_coupon)
    arguments.accrual_times[i] = @core.Coupon::accrual_period(yoy_coupon)
    arguments.nominals[i] = @core.Coupon::nominal(yoy_coupon)
    let spread = @inflation.YoYInflationCoupon::spread(yoy_coupon)
    let gearing = @inflation.YoYInflationCoupon::gearing(yoy_coupon)
    arguments.gearings[i] = gearing
    arguments.spreads[i] = spread
    if self.type_ == Cap || self.type_ == Collar {
      arguments.cap_rates[i] = (self.cap_rates[i] - spread) / gearing
    }
    if self.type_ == Floor || self.type_ == Collar {
      arguments.floor_rates[i] = (self.floor_rates[i] - spread) / gearing
    }
    arguments.index = Some(@inflation.YoYInflationCoupon::yoyIndex(yoy_coupon))
    arguments.observation_lag = Some(
      @inflation.InflationCoupon::observationLag(coupon),
    )
  }
}

///|
pub impl @observe.Observable for YoYInflationCapFloor with fn node(self) {
  @valuation.InstrumentBase::node(self.instrument)
}

///|
pub impl @valuation.Instrument for YoYInflationCapFloor with fn base(self) {
  self.instrument
}

///|
pub impl @valuation.Instrument for YoYInflationCapFloor with fn is_expired(self) raise {
  self.isExpired()
}

///|
pub impl @valuation.Instrument for YoYInflationCapFloor with fn setup_expired(
  self,
) {
  @valuation.InstrumentBase::set_results(
    self.instrument,
    @valuation.InstrumentResults::new(value=0.0, error_estimate=0.0),
  )
}

///|

///|
pub fn YoYInflationCapFloor::set_pricing_engine(
  self : Self,
  engine : &YoYInflationCapFloorEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    YoYInflationCapFloorEngine::core(engine),
    fn(arguments) raise { self.setupArguments(arguments) },
    fn(_results) {  },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}

///|
pub struct YoYInflationCap {
  base : YoYInflationCapFloor
}

///|
pub fn YoYInflationCap::instrument(self : Self) -> YoYInflationCapFloor {
  self.base
}

///|
pub fn YoYInflationCap::isExpired(self : Self) -> Bool raise @base.QlError {
  self.base.isExpired()
}

///|
pub fn YoYInflationCap::setupArguments(
  self : Self,
  arguments : YoYInflationCapFloorArguments,
) -> Unit raise @base.QlError {
  self.base.setupArguments(arguments)
}

///|
pub impl @observe.Observable for YoYInflationCap with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @valuation.Instrument for YoYInflationCap with fn base(self) {
  self.base.instrument
}

///|
pub impl @valuation.Instrument for YoYInflationCap with fn is_expired(self) raise {
  self.base.isExpired()
}

///|
pub impl @valuation.Instrument for YoYInflationCap with fn setup_expired(self) {
  @valuation.Instrument::setup_expired(self.base)
}

///|
pub fn YoYInflationCap::set_pricing_engine(
  self : Self,
  engine : &YoYInflationCapFloorEngine,
) -> Unit raise @base.QlError {
  self.base.set_pricing_engine(engine)
}

///|
pub fn YoYInflationCap::type_(self : Self) -> YoYInflationCapFloorType {
  self.base.type_()
}

///|
pub fn YoYInflationCap::capRates(self : Self) -> Array[Double] {
  self.base.capRates()
}

///|
pub fn YoYInflationCap::floorRates(self : Self) -> Array[Double] {
  self.base.floorRates()
}

///|
pub fn YoYInflationCap::yoyLeg(self : Self) -> Array[&@core.CashFlow] {
  self.base.yoyLeg()
}

///|
pub fn YoYInflationCap::startDate(
  self : Self,
) -> @time.Date raise @base.QlError {
  self.base.startDate()
}

///|
pub fn YoYInflationCap::maturityDate(
  self : Self,
) -> @time.Date raise @base.QlError {
  self.base.maturityDate()
}

///|
pub fn YoYInflationCap::lastYoYInflationCoupon(
  self : Self,
) -> &@inflation.YoYInflationCoupon? {
  self.base.lastYoYInflationCoupon()
}

///|
pub fn YoYInflationCap::optionlet(
  self : Self,
  index : Int32,
) -> YoYInflationCapFloor raise @base.QlError {
  self.base.optionlet(index)
}

///|
pub fn YoYInflationCap::atmRate(
  self : Self,
  curve : &@yield.YieldTermStructure,
) -> Double raise @base.QlError {
  self.base.atmRate(curve)
}

///|
pub fn YoYInflationCap::impliedVolatility(
  self : Self,
  price : Double,
  yoy_curve : @observe.Handle[&@inflation_index.YoYInflationTermStructure],
  guess : Double,
  accuracy~ : Double = 1.0e-4,
  max_evaluations~ : UInt32 = 100,
  min_vol~ : Double = 1.0e-7,
  max_vol~ : Double = 4.0,
) -> Double raise @base.QlError {
  self.base.impliedVolatility(
    price,
    yoy_curve,
    guess,
    accuracy~,
    max_evaluations~,
    min_vol~,
    max_vol~,
  )
}

///|

///|
pub fn YoYInflationCap::new(
  yoy_leg : Array[&@core.CashFlow],
  exercise_rates : Array[Double],
) -> Self raise @base.QlError {
  { base: YoYInflationCapFloor::new(Cap, yoy_leg, exercise_rates, []), }
}

///|
pub struct YoYInflationFloor {
  base : YoYInflationCapFloor
}

///|
pub fn YoYInflationFloor::instrument(self : Self) -> YoYInflationCapFloor {
  self.base
}

///|
pub fn YoYInflationFloor::isExpired(self : Self) -> Bool raise @base.QlError {
  self.base.isExpired()
}

///|
pub fn YoYInflationFloor::setupArguments(
  self : Self,
  arguments : YoYInflationCapFloorArguments,
) -> Unit raise @base.QlError {
  self.base.setupArguments(arguments)
}

///|
pub impl @observe.Observable for YoYInflationFloor with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @valuation.Instrument for YoYInflationFloor with fn base(self) {
  self.base.instrument
}

///|
pub impl @valuation.Instrument for YoYInflationFloor with fn is_expired(self) raise {
  self.base.isExpired()
}

///|
pub impl @valuation.Instrument for YoYInflationFloor with fn setup_expired(self) {
  @valuation.Instrument::setup_expired(self.base)
}

///|
pub fn YoYInflationFloor::set_pricing_engine(
  self : Self,
  engine : &YoYInflationCapFloorEngine,
) -> Unit raise @base.QlError {
  self.base.set_pricing_engine(engine)
}

///|
pub fn YoYInflationFloor::type_(self : Self) -> YoYInflationCapFloorType {
  self.base.type_()
}

///|
pub fn YoYInflationFloor::capRates(self : Self) -> Array[Double] {
  self.base.capRates()
}

///|
pub fn YoYInflationFloor::floorRates(self : Self) -> Array[Double] {
  self.base.floorRates()
}

///|
pub fn YoYInflationFloor::yoyLeg(self : Self) -> Array[&@core.CashFlow] {
  self.base.yoyLeg()
}

///|
pub fn YoYInflationFloor::startDate(
  self : Self,
) -> @time.Date raise @base.QlError {
  self.base.startDate()
}

///|
pub fn YoYInflationFloor::maturityDate(
  self : Self,
) -> @time.Date raise @base.QlError {
  self.base.maturityDate()
}

///|
pub fn YoYInflationFloor::lastYoYInflationCoupon(
  self : Self,
) -> &@inflation.YoYInflationCoupon? {
  self.base.lastYoYInflationCoupon()
}

///|
pub fn YoYInflationFloor::optionlet(
  self : Self,
  index : Int32,
) -> YoYInflationCapFloor raise @base.QlError {
  self.base.optionlet(index)
}

///|
pub fn YoYInflationFloor::atmRate(
  self : Self,
  curve : &@yield.YieldTermStructure,
) -> Double raise @base.QlError {
  self.base.atmRate(curve)
}

///|
pub fn YoYInflationFloor::impliedVolatility(
  self : Self,
  price : Double,
  yoy_curve : @observe.Handle[&@inflation_index.YoYInflationTermStructure],
  guess : Double,
  accuracy~ : Double = 1.0e-4,
  max_evaluations~ : UInt32 = 100,
  min_vol~ : Double = 1.0e-7,
  max_vol~ : Double = 4.0,
) -> Double raise @base.QlError {
  self.base.impliedVolatility(
    price,
    yoy_curve,
    guess,
    accuracy~,
    max_evaluations~,
    min_vol~,
    max_vol~,
  )
}

///|

///|
pub fn YoYInflationFloor::new(
  yoy_leg : Array[&@core.CashFlow],
  exercise_rates : Array[Double],
) -> Self raise @base.QlError {
  { base: YoYInflationCapFloor::new(Floor, yoy_leg, [], exercise_rates), }
}

///|
pub struct YoYInflationCollar {
  base : YoYInflationCapFloor
}

///|
pub fn YoYInflationCollar::instrument(self : Self) -> YoYInflationCapFloor {
  self.base
}

///|
pub fn YoYInflationCollar::isExpired(self : Self) -> Bool raise @base.QlError {
  self.base.isExpired()
}

///|
pub fn YoYInflationCollar::setupArguments(
  self : Self,
  arguments : YoYInflationCapFloorArguments,
) -> Unit raise @base.QlError {
  self.base.setupArguments(arguments)
}

///|
pub impl @observe.Observable for YoYInflationCollar with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @valuation.Instrument for YoYInflationCollar with fn base(self) {
  self.base.instrument
}

///|
pub impl @valuation.Instrument for YoYInflationCollar with fn is_expired(self) raise {
  self.base.isExpired()
}

///|
pub impl @valuation.Instrument for YoYInflationCollar with fn setup_expired(
  self,
) {
  @valuation.Instrument::setup_expired(self.base)
}

///|
pub fn YoYInflationCollar::set_pricing_engine(
  self : Self,
  engine : &YoYInflationCapFloorEngine,
) -> Unit raise @base.QlError {
  self.base.set_pricing_engine(engine)
}

///|
pub fn YoYInflationCollar::type_(self : Self) -> YoYInflationCapFloorType {
  self.base.type_()
}

///|
pub fn YoYInflationCollar::capRates(self : Self) -> Array[Double] {
  self.base.capRates()
}

///|
pub fn YoYInflationCollar::floorRates(self : Self) -> Array[Double] {
  self.base.floorRates()
}

///|
pub fn YoYInflationCollar::yoyLeg(self : Self) -> Array[&@core.CashFlow] {
  self.base.yoyLeg()
}

///|
pub fn YoYInflationCollar::startDate(
  self : Self,
) -> @time.Date raise @base.QlError {
  self.base.startDate()
}

///|
pub fn YoYInflationCollar::maturityDate(
  self : Self,
) -> @time.Date raise @base.QlError {
  self.base.maturityDate()
}

///|
pub fn YoYInflationCollar::lastYoYInflationCoupon(
  self : Self,
) -> &@inflation.YoYInflationCoupon? {
  self.base.lastYoYInflationCoupon()
}

///|
pub fn YoYInflationCollar::optionlet(
  self : Self,
  index : Int32,
) -> YoYInflationCapFloor raise @base.QlError {
  self.base.optionlet(index)
}

///|
pub fn YoYInflationCollar::atmRate(
  self : Self,
  curve : &@yield.YieldTermStructure,
) -> Double raise @base.QlError {
  self.base.atmRate(curve)
}

///|
pub fn YoYInflationCollar::impliedVolatility(
  self : Self,
  price : Double,
  yoy_curve : @observe.Handle[&@inflation_index.YoYInflationTermStructure],
  guess : Double,
  accuracy~ : Double = 1.0e-4,
  max_evaluations~ : UInt32 = 100,
  min_vol~ : Double = 1.0e-7,
  max_vol~ : Double = 4.0,
) -> Double raise @base.QlError {
  self.base.impliedVolatility(
    price,
    yoy_curve,
    guess,
    accuracy~,
    max_evaluations~,
    min_vol~,
    max_vol~,
  )
}

///|

///|
pub fn YoYInflationCollar::new(
  yoy_leg : Array[&@core.CashFlow],
  cap_rates : Array[Double],
  floor_rates : Array[Double],
) -> Self raise @base.QlError {
  { base: YoYInflationCapFloor::new(Collar, yoy_leg, cap_rates, floor_rates), }
}
