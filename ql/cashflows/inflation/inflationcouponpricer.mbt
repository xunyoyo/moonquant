// Ported from QuantLib v1.44 ql/cashflows/inflationcouponpricer.hpp.
// Ported from QuantLib v1.44 ql/cashflows/inflationcouponpricer.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Chris Kenyon

///|
/// State shared by inflation coupon pricers.
pub struct InflationCouponPricerBase {
  node : @observe.Node
  mut payment_date : @time.Date
}

///|
pub fn InflationCouponPricerBase::new() -> InflationCouponPricerBase {
  { node: @observe.Node::new(), payment_date: @base.null(), }
}

///|
/// Base contract for inflation coupon pricers.
pub(open) trait InflationCouponPricer: @observe.Observable {
  fn base(Self) -> InflationCouponPricerBase
  fn node(Self) -> @observe.Node = _
  fn swapletPrice(Self) -> Double raise @base.QlError
  fn swapletRate(Self) -> Double raise @base.QlError
  fn capletPrice(Self, Double) -> Double raise @base.QlError
  fn capletRate(Self, Double) -> Double raise @base.QlError
  fn floorletPrice(Self, Double) -> Double raise @base.QlError
  fn floorletRate(Self, Double) -> Double raise @base.QlError
  fn initialize(Self, &InflationCoupon) -> Unit raise @base.QlError
  fn supports_yoy(Self) -> Bool = _
  fn as_cpi_pricer(Self) -> &CPICouponPricerContract? = _
  fn update(Self) -> Unit = _
}

///|
impl InflationCouponPricer with fn update(self) {
  self.base().node.touch()
}

///|
impl InflationCouponPricer with fn node(self) {
  self.base().node
}

///|
impl InflationCouponPricer with fn supports_yoy(_) {
  false
}

///|
impl InflationCouponPricer with fn as_cpi_pricer(_) {
  None
}

///|
pub fn setCouponPricer(
  leg : @core.Leg,
  pricer : &InflationCouponPricer,
) -> Unit raise @base.QlError {
  for cashflow in leg {
    match as_inflation_coupon(cashflow) {
      Some(coupon) => coupon.setPricer(pricer)
      None => ()
    }
  }
}

///|
/// State for YoY optionlet pricers. Protected C++ members are public here so
/// pricer implementations in downstream packages can use them.
pub struct YoYInflationCouponPricerBase {
  pricer : InflationCouponPricerBase
  mut caplet_volatility : @observe.Handle[
    &@volatility.YoYOptionletVolatilitySurface,
  ]
  mut nominal_term_structure : @observe.Handle[&@yield.YieldTermStructure]
  mut coupon : &YoYInflationCoupon?
  mut gearing : Double
  mut spread : Double
  mut discount : Double
}

///|
pub fn YoYInflationCouponPricerBase::new(
  caplet_volatility : @observe.Handle[
    &@volatility.YoYOptionletVolatilitySurface,
  ]?,
  nominal_term_structure : @observe.Handle[&@yield.YieldTermStructure]?,
) -> YoYInflationCouponPricerBase {
  let vol = caplet_volatility.unwrap_or(
    @observe.Handle::new(fn(_ : &@volatility.YoYOptionletVolatilitySurface) {
      @observe.Node::new()
    }),
  )
  let nominal = nominal_term_structure.unwrap_or(
    @observe.Handle::new(fn(_ : &@yield.YieldTermStructure) {
      @observe.Node::new()
    }),
  )
  let pricer = InflationCouponPricerBase::new()
  pricer.node.register_with(@observe.Observable::node(vol)) catch {
    _ => ()
  }
  pricer.node.register_with(@observe.Observable::node(nominal)) catch {
    _ => ()
  }
  {
    pricer,
    caplet_volatility: vol,
    nominal_term_structure: nominal,
    coupon: None,
    gearing: 0.0,
    spread: 0.0,
    discount: @base.null(),
  }
}

///|
pub impl @observe.Observable for YoYInflationCouponPricerBase with fn node(self) {
  self.pricer.node
}

///|
pub impl InflationCouponPricer for YoYInflationCouponPricerBase with fn base(
  self,
) {
  self.pricer
}

///|
pub impl InflationCouponPricer for YoYInflationCouponPricerBase with fn supports_yoy(
  _,
) {
  true
}

///|
pub impl YoYInflationCouponPricer for YoYInflationCouponPricerBase with fn yoy_base(
  self,
) {
  self
}

///|
pub impl YoYInflationCouponPricer for YoYInflationCouponPricerBase with fn optionletPriceImp(
  _,
  _,
  _,
  _,
  _,
) raise @base.QlError {
  @base.ql_fail("you must implement this to get a vol-dependent price")
}

///|
pub impl InflationCouponPricer for YoYInflationCouponPricerBase with fn swapletPrice(
  self,
) raise @base.QlError {
  YoYInflationCouponPricer::swapletPrice(self)
}

///|
pub impl InflationCouponPricer for YoYInflationCouponPricerBase with fn swapletRate(
  self,
) raise @base.QlError {
  YoYInflationCouponPricer::swapletRate(self)
}

///|
pub impl InflationCouponPricer for YoYInflationCouponPricerBase with fn capletPrice(
  self,
  strike,
) raise @base.QlError {
  YoYInflationCouponPricer::capletPrice(self, strike)
}

///|
pub impl InflationCouponPricer for YoYInflationCouponPricerBase with fn capletRate(
  self,
  strike,
) raise @base.QlError {
  YoYInflationCouponPricer::capletRate(self, strike)
}

///|
pub impl InflationCouponPricer for YoYInflationCouponPricerBase with fn floorletPrice(
  self,
  strike,
) raise @base.QlError {
  YoYInflationCouponPricer::floorletPrice(self, strike)
}

///|
pub impl InflationCouponPricer for YoYInflationCouponPricerBase with fn floorletRate(
  self,
  strike,
) raise @base.QlError {
  YoYInflationCouponPricer::floorletRate(self, strike)
}

///|
pub impl InflationCouponPricer for YoYInflationCouponPricerBase with fn initialize(
  self,
  coupon,
) raise @base.QlError {
  YoYInflationCouponPricer::initialize(self, coupon)
}

///|
pub(open) trait YoYInflationCouponPricer: InflationCouponPricer {
  fn yoy_base(Self) -> YoYInflationCouponPricerBase
  fn swapletPrice(Self) -> Double raise @base.QlError = _
  fn swapletRate(Self) -> Double raise @base.QlError = _
  fn capletPrice(Self, Double) -> Double raise @base.QlError = _
  fn capletRate(Self, Double) -> Double raise @base.QlError = _
  fn floorletPrice(Self, Double) -> Double raise @base.QlError = _
  fn floorletRate(Self, Double) -> Double raise @base.QlError = _
  fn initialize(Self, &InflationCoupon) -> Unit raise @base.QlError = _
  fn supports_yoy(Self) -> Bool = _
  fn optionletPriceImp(Self, @valuation.OptionType, Double, Double, Double) -> Double raise @base.QlError
  fn optionletPrice(Self, @valuation.OptionType, Double) -> Double raise @base.QlError = _
  fn optionletRate(Self, @valuation.OptionType, Double) -> Double raise @base.QlError = _
  fn adjustedFixing(Self, fixing? : Double) -> Double raise @base.QlError = _
  fn capletVolatility(Self) -> @observe.Handle[
    &@volatility.YoYOptionletVolatilitySurface,
  ] = _
  fn nominalTermStructure(Self) -> @observe.Handle[&@yield.YieldTermStructure] = _
  fn setCapletVolatility(
    Self,
    @observe.Handle[&@volatility.YoYOptionletVolatilitySurface],
  ) -> Unit raise @base.QlError = _
}

///|
impl YoYInflationCouponPricer with fn supports_yoy(_) {
  true
}

///|

///|
impl YoYInflationCouponPricer with fn capletVolatility(self) {
  self.yoy_base().caplet_volatility
}

///|
impl YoYInflationCouponPricer with fn nominalTermStructure(self) {
  self.yoy_base().nominal_term_structure
}

///|
impl YoYInflationCouponPricer with fn setCapletVolatility(self, volatility) raise @base.QlError {
  @base.ql_require(!volatility.empty(), "empty capletVol handle")
  let state = self.yoy_base()
  ignore(
    state.pricer.node.unregister_with(
      @observe.Observable::node(state.caplet_volatility),
    ),
  )
  state.caplet_volatility = volatility
  state.pricer.node.register_with(@observe.Observable::node(volatility))
}

///|
impl YoYInflationCouponPricer with fn adjustedFixing(self, fixing?) raise @base.QlError {
  match fixing {
    Some(value) if !@base.is_null(value) => value
    _ =>
      match self.yoy_base().coupon {
        Some(coupon) => InflationCoupon::indexFixing(coupon)
        None => @base.ql_fail("YoY inflation coupon pricer not initialized")
      }
  }
}

///|
impl YoYInflationCouponPricer with fn initialize(self, coupon) raise @base.QlError {
  let state = self.yoy_base()
  state.coupon = InflationCoupon::as_yoy_coupon(coupon)
  guard state.coupon is Some(yoy_coupon) else {
    return @base.ql_require(false, "year-on-year inflation coupon needed")
  }
  state.gearing = YoYInflationCoupon::gearing(yoy_coupon)
  state.spread = YoYInflationCoupon::spread(yoy_coupon)
  state.pricer.payment_date = @observe.Event::date(yoy_coupon)
  if state.nominal_term_structure.empty() {
    state.discount = @base.null()
  } else {
    let curve = state.nominal_term_structure.get()
    let payment_date = state.pricer.payment_date
    state.discount = if payment_date >
      @curvebase.TermStructure::reference_date(curve) {
      @yield.YieldTermStructure::discount(curve, payment_date)
    } else {
      1.0
    }
  }
}

///|
impl YoYInflationCouponPricer with fn swapletRate(self) raise @base.QlError {
  let state = self.yoy_base()
  state.gearing * self.adjustedFixing() + state.spread
}

///|
impl YoYInflationCouponPricer with fn swapletPrice(self) raise @base.QlError {
  let state = self.yoy_base()
  @base.ql_require(
    !@base.is_null(state.discount),
    "no nominal term structure provided",
  )
  let coupon = match state.coupon {
    Some(value) => value
    None => @base.ql_fail("YoY inflation coupon pricer not initialized")
  }
  YoYInflationCouponPricer::swapletRate(self) *
  @core.Coupon::accrual_period(coupon) *
  state.discount
}

///|
impl YoYInflationCouponPricer with fn optionletRate(
  self,
  option_type,
  effective_strike,
) raise @base.QlError {
  let state = self.yoy_base()
  let coupon = match state.coupon {
    Some(value) => value
    None => @base.ql_fail("YoY inflation coupon pricer not initialized")
  }
  let fixing_date = InflationCoupon::fixingDate(coupon)
  let volatility = self.capletVolatility()
  let vol = volatility.get()
  if fixing_date <= vol.base_date() {
    let fixing = InflationCoupon::indexFixing(coupon)
    match option_type {
      @valuation.Call =>
        if fixing > effective_strike {
          fixing - effective_strike
        } else {
          0.0
        }
      @valuation.Put =>
        if effective_strike > fixing {
          effective_strike - fixing
        } else {
          0.0
        }
    }
  } else {
    @base.ql_require(!volatility.empty(), "missing optionlet volatility")
    let std_dev = vol
      .total_variance(
        fixing_date,
        effective_strike,
        obs_lag=@time.Period::new(0, @time.Days),
      )
      .sqrt()
    self.optionletPriceImp(
      option_type,
      effective_strike,
      self.adjustedFixing(),
      std_dev,
    )
  }
}

///|
impl YoYInflationCouponPricer with fn optionletPrice(
  self,
  option_type,
  effective_strike,
) raise @base.QlError {
  let state = self.yoy_base()
  @base.ql_require(
    !@base.is_null(state.discount),
    "no nominal term structure provided",
  )
  let coupon = match state.coupon {
    Some(value) => value
    None => @base.ql_fail("YoY inflation coupon pricer not initialized")
  }
  self.optionletRate(option_type, effective_strike) *
  @core.Coupon::accrual_period(coupon) *
  state.discount
}

///|
impl YoYInflationCouponPricer with fn capletRate(self, effective_cap) raise @base.QlError {
  self.yoy_base().gearing * self.optionletRate(@valuation.Call, effective_cap)
}

///|
impl YoYInflationCouponPricer with fn floorletRate(self, effective_floor) raise @base.QlError {
  self.yoy_base().gearing * self.optionletRate(@valuation.Put, effective_floor)
}

///|
impl YoYInflationCouponPricer with fn capletPrice(self, effective_cap) raise @base.QlError {
  self.yoy_base().gearing * self.optionletPrice(@valuation.Call, effective_cap)
}

///|
impl YoYInflationCouponPricer with fn floorletPrice(self, effective_floor) raise @base.QlError {
  self.yoy_base().gearing * self.optionletPrice(@valuation.Put, effective_floor)
}

///|
/// Black-formula pricer for capped and floored YoY coupons.
pub struct BlackYoYInflationCouponPricer {
  base : YoYInflationCouponPricerBase
}

///|
pub fn BlackYoYInflationCouponPricer::new(
  volatility? : @observe.Handle[&@volatility.YoYOptionletVolatilitySurface],
  nominal_term_structure? : @observe.Handle[&@yield.YieldTermStructure],
) -> BlackYoYInflationCouponPricer {
  {
    base: YoYInflationCouponPricerBase::new(volatility, nominal_term_structure),
  }
}

///|
pub impl @observe.Observable for BlackYoYInflationCouponPricer with fn node(
  self,
) {
  self.base.pricer.node
}

///|
pub impl InflationCouponPricer for BlackYoYInflationCouponPricer with fn base(
  self,
) {
  self.base.pricer
}

///|
pub impl InflationCouponPricer for BlackYoYInflationCouponPricer with fn supports_yoy(
  _,
) {
  true
}

///|
pub impl InflationCouponPricer for BlackYoYInflationCouponPricer with fn swapletPrice(
  self,
) raise @base.QlError {
  YoYInflationCouponPricer::swapletPrice(self)
}

///|
pub impl InflationCouponPricer for BlackYoYInflationCouponPricer with fn swapletRate(
  self,
) raise @base.QlError {
  YoYInflationCouponPricer::swapletRate(self)
}

///|
pub impl InflationCouponPricer for BlackYoYInflationCouponPricer with fn capletPrice(
  self,
  strike,
) raise @base.QlError {
  YoYInflationCouponPricer::capletPrice(self, strike)
}

///|
pub impl InflationCouponPricer for BlackYoYInflationCouponPricer with fn capletRate(
  self,
  strike,
) raise @base.QlError {
  YoYInflationCouponPricer::capletRate(self, strike)
}

///|
pub impl InflationCouponPricer for BlackYoYInflationCouponPricer with fn floorletPrice(
  self,
  strike,
) raise @base.QlError {
  YoYInflationCouponPricer::floorletPrice(self, strike)
}

///|
pub impl InflationCouponPricer for BlackYoYInflationCouponPricer with fn floorletRate(
  self,
  strike,
) raise @base.QlError {
  YoYInflationCouponPricer::floorletRate(self, strike)
}

///|
pub impl InflationCouponPricer for BlackYoYInflationCouponPricer with fn initialize(
  self,
  coupon,
) raise @base.QlError {
  YoYInflationCouponPricer::initialize(self, coupon)
}

///|
pub impl YoYInflationCouponPricer for BlackYoYInflationCouponPricer with fn yoy_base(
  self,
) {
  self.base
}

///|
pub impl YoYInflationCouponPricer for BlackYoYInflationCouponPricer with fn optionletPriceImp(
  _,
  option_type,
  strike,
  forward,
  std_dev,
) raise @base.QlError {
  @formulas.black_formula(option_type, strike, forward, std_dev)
}

///|
/// Unit-displaced Black pricer for capped and floored YoY coupons.
pub struct UnitDisplacedBlackYoYInflationCouponPricer {
  base : YoYInflationCouponPricerBase
}

///|
pub fn UnitDisplacedBlackYoYInflationCouponPricer::new(
  volatility? : @observe.Handle[&@volatility.YoYOptionletVolatilitySurface],
  nominal_term_structure? : @observe.Handle[&@yield.YieldTermStructure],
) -> UnitDisplacedBlackYoYInflationCouponPricer {
  {
    base: YoYInflationCouponPricerBase::new(volatility, nominal_term_structure),
  }
}

///|
pub impl @observe.Observable for UnitDisplacedBlackYoYInflationCouponPricer with fn node(
  self,
) {
  self.base.pricer.node
}

///|
pub impl InflationCouponPricer for UnitDisplacedBlackYoYInflationCouponPricer with fn base(
  self,
) {
  self.base.pricer
}

///|
pub impl InflationCouponPricer for UnitDisplacedBlackYoYInflationCouponPricer with fn supports_yoy(
  _,
) {
  true
}

///|
pub impl InflationCouponPricer for UnitDisplacedBlackYoYInflationCouponPricer with fn swapletPrice(
  self,
) raise @base.QlError {
  YoYInflationCouponPricer::swapletPrice(self)
}

///|
pub impl InflationCouponPricer for UnitDisplacedBlackYoYInflationCouponPricer with fn swapletRate(
  self,
) raise @base.QlError {
  YoYInflationCouponPricer::swapletRate(self)
}

///|
pub impl InflationCouponPricer for UnitDisplacedBlackYoYInflationCouponPricer with fn capletPrice(
  self,
  strike,
) raise @base.QlError {
  YoYInflationCouponPricer::capletPrice(self, strike)
}

///|
pub impl InflationCouponPricer for UnitDisplacedBlackYoYInflationCouponPricer with fn capletRate(
  self,
  strike,
) raise @base.QlError {
  YoYInflationCouponPricer::capletRate(self, strike)
}

///|
pub impl InflationCouponPricer for UnitDisplacedBlackYoYInflationCouponPricer with fn floorletPrice(
  self,
  strike,
) raise @base.QlError {
  YoYInflationCouponPricer::floorletPrice(self, strike)
}

///|
pub impl InflationCouponPricer for UnitDisplacedBlackYoYInflationCouponPricer with fn floorletRate(
  self,
  strike,
) raise @base.QlError {
  YoYInflationCouponPricer::floorletRate(self, strike)
}

///|
pub impl InflationCouponPricer for UnitDisplacedBlackYoYInflationCouponPricer with fn initialize(
  self,
  coupon,
) raise @base.QlError {
  YoYInflationCouponPricer::initialize(self, coupon)
}

///|
pub impl YoYInflationCouponPricer for UnitDisplacedBlackYoYInflationCouponPricer with fn yoy_base(
  self,
) {
  self.base
}

///|
pub impl YoYInflationCouponPricer for UnitDisplacedBlackYoYInflationCouponPricer with fn optionletPriceImp(
  _,
  option_type,
  strike,
  forward,
  std_dev,
) raise @base.QlError {
  @formulas.black_formula(option_type, strike + 1.0, forward + 1.0, std_dev)
}

///|
/// Bachelier pricer for capped and floored YoY coupons.
pub struct BachelierYoYInflationCouponPricer {
  base : YoYInflationCouponPricerBase
}

///|
pub fn BachelierYoYInflationCouponPricer::new(
  volatility? : @observe.Handle[&@volatility.YoYOptionletVolatilitySurface],
  nominal_term_structure? : @observe.Handle[&@yield.YieldTermStructure],
) -> BachelierYoYInflationCouponPricer {
  {
    base: YoYInflationCouponPricerBase::new(volatility, nominal_term_structure),
  }
}

///|
pub impl @observe.Observable for BachelierYoYInflationCouponPricer with fn node(
  self,
) {
  self.base.pricer.node
}

///|
pub impl InflationCouponPricer for BachelierYoYInflationCouponPricer with fn base(
  self,
) {
  self.base.pricer
}

///|
pub impl InflationCouponPricer for BachelierYoYInflationCouponPricer with fn supports_yoy(
  _,
) {
  true
}

///|
pub impl InflationCouponPricer for BachelierYoYInflationCouponPricer with fn swapletPrice(
  self,
) raise @base.QlError {
  YoYInflationCouponPricer::swapletPrice(self)
}

///|
pub impl InflationCouponPricer for BachelierYoYInflationCouponPricer with fn swapletRate(
  self,
) raise @base.QlError {
  YoYInflationCouponPricer::swapletRate(self)
}

///|
pub impl InflationCouponPricer for BachelierYoYInflationCouponPricer with fn capletPrice(
  self,
  strike,
) raise @base.QlError {
  YoYInflationCouponPricer::capletPrice(self, strike)
}

///|
pub impl InflationCouponPricer for BachelierYoYInflationCouponPricer with fn capletRate(
  self,
  strike,
) raise @base.QlError {
  YoYInflationCouponPricer::capletRate(self, strike)
}

///|
pub impl InflationCouponPricer for BachelierYoYInflationCouponPricer with fn floorletPrice(
  self,
  strike,
) raise @base.QlError {
  YoYInflationCouponPricer::floorletPrice(self, strike)
}

///|
pub impl InflationCouponPricer for BachelierYoYInflationCouponPricer with fn floorletRate(
  self,
  strike,
) raise @base.QlError {
  YoYInflationCouponPricer::floorletRate(self, strike)
}

///|
pub impl InflationCouponPricer for BachelierYoYInflationCouponPricer with fn initialize(
  self,
  coupon,
) raise @base.QlError {
  YoYInflationCouponPricer::initialize(self, coupon)
}

///|
pub impl YoYInflationCouponPricer for BachelierYoYInflationCouponPricer with fn yoy_base(
  self,
) {
  self.base
}

///|
pub impl YoYInflationCouponPricer for BachelierYoYInflationCouponPricer with fn optionletPriceImp(
  _,
  option_type,
  strike,
  forward,
  std_dev,
) raise @base.QlError {
  @formulas.bachelier_black_formula(option_type, strike, forward, std_dev)
}
