// Ported from QuantLib v1.44 ql/cashflows/cpicouponpricer.hpp.
// Ported from QuantLib v1.44 ql/cashflows/cpicouponpricer.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009, 2011 Chris Kenyon
// Copyright (C) 2022 Quaternion Risk Management Ltd

///|
/// State corresponding to CPICouponPricer's protected C++ data members.
pub struct CPICouponPricerBase {
  pricer : InflationCouponPricerBase
  mut caplet_volatility : @observe.Handle[&@volatility.CPIVolatilitySurface]
  mut nominal_term_structure : @observe.Handle[&@yield.YieldTermStructure]
  mut coupon : CPICoupon?
  mut gearing : Double
  mut discount : Double
}

///|
/// Base pricer for capped and floored CPI coupons.
/// The optionlet implementation is protected in C++ for derived pricers.
pub struct CPICouponPricer {
  state : CPICouponPricerBase
}

///|
pub fn CPICouponPricer::new(
  nominal_term_structure? : @observe.Handle[&@yield.YieldTermStructure],
) -> CPICouponPricer {
  CPICouponPricer::make(None, nominal_term_structure)
}

///|
pub fn CPICouponPricer::with_volatility(
  caplet_volatility : @observe.Handle[&@volatility.CPIVolatilitySurface],
  nominal_term_structure? : @observe.Handle[&@yield.YieldTermStructure],
) -> CPICouponPricer {
  CPICouponPricer::make(Some(caplet_volatility), nominal_term_structure)
}

///|
fn CPICouponPricer::make(
  caplet_volatility : @observe.Handle[&@volatility.CPIVolatilitySurface]?,
  nominal_term_structure : @observe.Handle[&@yield.YieldTermStructure]?,
) -> CPICouponPricer {
  let vol = caplet_volatility.unwrap_or(
    @observe.Handle::new(fn(_ : &@volatility.CPIVolatilitySurface) {
      @observe.Node::new()
    }),
  )
  let nominal = nominal_term_structure.unwrap_or(
    @observe.Handle::new(fn(_ : &@yield.YieldTermStructure) {
      @observe.Node::new()
    }),
  )
  let pricer = InflationCouponPricerBase::new()
  ignore(
    pricer.node.register_with(@observe.Observable::node(vol)) catch {
      _ => ()
    },
  )
  ignore(
    pricer.node.register_with(@observe.Observable::node(nominal)) catch {
      _ => ()
    },
  )
  {
    state: {
      pricer,
      caplet_volatility: vol,
      nominal_term_structure: nominal,
      coupon: None,
      gearing: 0.0,
      discount: @base.null(),
    },
  }
}

///|
pub(open) trait CPICouponPricerContract: InflationCouponPricer {
  fn cpi_base(Self) -> CPICouponPricerBase
  fn capletVolatility(Self) -> @observe.Handle[
    &@volatility.CPIVolatilitySurface,
  ]
  fn nominalTermStructure(Self) -> @observe.Handle[&@yield.YieldTermStructure]
  fn setCapletVolatility(
    Self,
    @observe.Handle[&@volatility.CPIVolatilitySurface],
  ) -> Unit raise @base.QlError
  fn accruedRate(Self, @time.Date) -> Double raise @base.QlError = _
  fn swapletPrice(Self) -> Double raise @base.QlError = _
  fn swapletRate(Self) -> Double raise @base.QlError = _
  fn capletPrice(Self, Double) -> Double raise @base.QlError = _
  fn capletRate(Self, Double) -> Double raise @base.QlError = _
  fn floorletPrice(Self, Double) -> Double raise @base.QlError = _
  fn floorletRate(Self, Double) -> Double raise @base.QlError = _
  // C++ protected methods retained for derived CPI pricers.
  fn optionletPrice(Self, @valuation.OptionType, Double) -> Double raise @base.QlError = _
  fn optionletRate(Self, @valuation.OptionType, Double) -> Double raise @base.QlError = _
  fn optionletPriceImp(Self, @valuation.OptionType, Double, Double, Double) -> Double raise @base.QlError = _
}

///|
pub fn as_cpi_coupon_pricer(
  pricer : &InflationCouponPricer,
) -> &CPICouponPricerContract? {
  pricer.as_cpi_pricer()
}

///|
pub impl @observe.Observable for CPICouponPricer with fn node(self) {
  self.state.pricer.node
}

///|
pub impl InflationCouponPricer for CPICouponPricer with fn base(self) {
  self.state.pricer
}

///|
pub impl InflationCouponPricer for CPICouponPricer with fn supports_yoy(_) {
  false
}

///|
pub impl CPICouponPricerContract for CPICouponPricer with fn cpi_base(self) {
  self.state
}

///|
pub impl InflationCouponPricer for CPICouponPricer with fn as_cpi_pricer(self) {
  Some(self)
}

///|
pub impl CPICouponPricerContract for CPICouponPricer with fn capletVolatility(
  self,
) {
  self.state.caplet_volatility
}

///|
pub impl CPICouponPricerContract for CPICouponPricer with fn nominalTermStructure(
  self,
) {
  self.state.nominal_term_structure
}

///|
pub impl CPICouponPricerContract for CPICouponPricer with fn setCapletVolatility(
  self,
  volatility,
) raise @base.QlError {
  @base.ql_require(!volatility.empty(), "empty capletVol handle")
  let state = self.state
  ignore(
    state.pricer.node.unregister_with(
      @observe.Observable::node(state.caplet_volatility),
    ),
  )
  state.caplet_volatility = volatility
  state.pricer.node.register_with(@observe.Observable::node(volatility))
}

///|
pub impl InflationCouponPricer for CPICouponPricer with fn initialize(
  self,
  coupon,
) raise @base.QlError {
  let state = self.state
  state.coupon = as_cpi_coupon(coupon)
  let cpi_coupon = match state.coupon {
    Some(value) => value
    None => @base.ql_fail("CPI coupon needed")
  }
  state.gearing = cpi_coupon.fixedRate()
  state.pricer.payment_date = @observe.Event::date(cpi_coupon)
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
impl CPICouponPricerContract with fn swapletRate(self) raise @base.QlError {
  let state = self.cpi_base()
  let coupon = match state.coupon {
    Some(value) => value
    None => @base.ql_fail("CPI coupon pricer not initialized")
  }
  self.accruedRate(@core.Coupon::accrual_end_date(coupon))
}

///|
impl CPICouponPricerContract with fn swapletPrice(self) raise @base.QlError {
  let state = self.cpi_base()
  @base.ql_require(
    !@base.is_null(state.discount),
    "no nominal term structure provided",
  )
  let coupon = match state.coupon {
    Some(value) => value
    None => @base.ql_fail("CPI coupon pricer not initialized")
  }
  CPICouponPricerContract::swapletRate(self) *
  @core.Coupon::accrual_period(coupon) *
  state.discount
}

///|
impl CPICouponPricerContract with fn accruedRate(self, settlement_date) raise @base.QlError {
  let state = self.cpi_base()
  let coupon = match state.coupon {
    Some(value) => value
    None => @base.ql_fail("CPI coupon pricer not initialized")
  }
  state.gearing * coupon.indexRatio(settlement_date)
}

///|
impl CPICouponPricerContract with fn capletRate(self, effective_cap) raise @base.QlError {
  self.cpi_base().gearing * self.optionletRate(@valuation.Call, effective_cap)
}

///|
impl CPICouponPricerContract with fn floorletRate(self, effective_floor) raise @base.QlError {
  self.cpi_base().gearing * self.optionletRate(@valuation.Put, effective_floor)
}

///|
impl CPICouponPricerContract with fn capletPrice(self, effective_cap) raise @base.QlError {
  self.cpi_base().gearing * self.optionletPrice(@valuation.Call, effective_cap)
}

///|
impl CPICouponPricerContract with fn floorletPrice(self, effective_floor) raise @base.QlError {
  self.cpi_base().gearing * self.optionletPrice(@valuation.Put, effective_floor)
}

///|
impl CPICouponPricerContract with fn optionletPrice(
  self,
  option_type,
  effective_strike,
) raise @base.QlError {
  let state = self.cpi_base()
  @base.ql_require(
    !@base.is_null(state.discount),
    "no nominal term structure provided",
  )
  let coupon = match state.coupon {
    Some(value) => value
    None => @base.ql_fail("CPI coupon pricer not initialized")
  }
  self.optionletRate(option_type, effective_strike) *
  @core.Coupon::accrual_period(coupon) *
  state.discount
}

///|
impl CPICouponPricerContract with fn optionletRate(
  self,
  option_type,
  effective_strike,
) raise @base.QlError {
  let state = self.cpi_base()
  let coupon = match state.coupon {
    Some(value) => value
    None => @base.ql_fail("CPI coupon pricer not initialized")
  }
  let fixing_date = InflationCoupon::fixingDate(coupon)
  let evaluation_date = @observe.Settings::current()
    .evaluation_date()
    .unwrap_or(@time.Date::todays_date())
  if fixing_date <= evaluation_date {
    let fixing = coupon.indexFixing()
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
    let volatility = self.capletVolatility()
    @base.ql_require(!volatility.empty(), "missing optionlet volatility")
    let vol = volatility.get()
    let std_dev = @volatility.CPIVolatilitySurface::total_variance(
      vol, fixing_date, effective_strike,
    ).sqrt()
    self.optionletPriceImp(
      option_type,
      effective_strike,
      coupon.indexRatio(@core.Coupon::accrual_end_date(coupon)),
      std_dev,
    )
  }
}

///|
impl CPICouponPricerContract with fn optionletPriceImp(_, _, _, _, _) raise @base.QlError {
  @base.ql_fail("you must implement this to get a vol-dependent price")
}

///|
pub impl InflationCouponPricer for CPICouponPricer with fn swapletPrice(self) raise @base.QlError {
  CPICouponPricerContract::swapletPrice(self)
}

///|
pub impl InflationCouponPricer for CPICouponPricer with fn swapletRate(self) raise @base.QlError {
  CPICouponPricerContract::swapletRate(self)
}

///|
pub impl InflationCouponPricer for CPICouponPricer with fn capletPrice(
  self,
  strike,
) raise @base.QlError {
  CPICouponPricerContract::capletPrice(self, strike)
}

///|
pub impl InflationCouponPricer for CPICouponPricer with fn capletRate(
  self,
  strike,
) raise @base.QlError {
  CPICouponPricerContract::capletRate(self, strike)
}

///|
pub impl InflationCouponPricer for CPICouponPricer with fn floorletPrice(
  self,
  strike,
) raise @base.QlError {
  CPICouponPricerContract::floorletPrice(self, strike)
}

///|
pub impl InflationCouponPricer for CPICouponPricer with fn floorletRate(
  self,
  strike,
) raise @base.QlError {
  CPICouponPricerContract::floorletRate(self, strike)
}
