// Ported from QuantLib v1.44 ql/experimental/coupons/quantocouponpricer.hpp.
// Ported from QuantLib v1.44 ql/experimental/coupons/quantocouponpricer.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Toyin Akin

///|
/// Ibor coupon pricer with an FX quanto adjustment to the fixing.
pub struct BlackIborQuantoCouponPricer {
  priv base : @coupons_swaps.BlackIborCouponPricer
  priv fx_rate_black_volatility : @observe.Handle[
    &@equityfx.BlackVolTermStructure,
  ]
  priv underlying_fx_correlation : @observe.Handle[&@quotes.Quote]
}

///|
pub fn BlackIborQuantoCouponPricer::new(
  fx_rate_black_volatility : @observe.Handle[&@equityfx.BlackVolTermStructure],
  underlying_fx_correlation : @observe.Handle[&@quotes.Quote],
  caplet_volatility : @observe.Handle[&@optionlet.OptionletVolatilityStructure],
) -> BlackIborQuantoCouponPricer raise @base.QlError {
  let base = @coupons_swaps.BlackIborCouponPricer::new(
    volatility=caplet_volatility,
  )
  let node = @observe.Observable::node(base)
  if !fx_rate_black_volatility.empty() {
    ignore(
      node.register_with(@observe.Observable::node(fx_rate_black_volatility)),
    )
  }
  if !underlying_fx_correlation.empty() {
    ignore(
      node.register_with(@observe.Observable::node(underlying_fx_correlation)),
    )
  }
  { base, fx_rate_black_volatility, underlying_fx_correlation, }
}

///|
/// Applies the quanto correction before the inherited timing adjustment.
pub fn BlackIborQuantoCouponPricer::adjustedFixing(
  self : BlackIborQuantoCouponPricer,
  fixing~ : Double = @base.null(),
) -> Double raise @base.QlError {
  let coupon = match self.base.base.coupon {
    Some(value) => value
    None => @base.ql_fail("pricer not initialized")
  }
  let fixing = if @base.is_null(fixing) {
    @coupons_swaps.FloatingRateCoupon::indexFixing(coupon)
  } else {
    fixing
  }
  let fixing_date = @coupons_swaps.FloatingRateCoupon::fixingDate(coupon)
  let caplet_volatility = self.base.base.caplet_volatility
  @base.ql_require(!caplet_volatility.empty(), "missing optionlet volatility")
  let caplet_volatility = caplet_volatility.get()
  let reference_date = @curvebase.TermStructure::reference_date(
    caplet_volatility,
  )
  if fixing_date > reference_date {
    let time = @curvebase.TermStructure::time_from_reference(
      caplet_volatility, fixing_date,
    )
    @base.ql_require(
      !self.fx_rate_black_volatility.empty(),
      "missing FX rate volatility",
    )
    @base.ql_require(
      !self.underlying_fx_correlation.empty(),
      "missing FX correlation",
    )
    let fx_volatility = @equityfx.BlackVolTermStructure::black_vol(
      self.fx_rate_black_volatility.get(),
      fixing_date,
      fixing,
      extrapolate=true,
    )
    let rate_volatility = @optionlet.OptionletVolatilityStructure::volatility_date(
      caplet_volatility,
      fixing_date,
      fixing,
      extrapolate=true,
    )
    let correlation = @quotes.Quote::value(self.underlying_fx_correlation.get())
    if @optionlet.OptionletVolatilityStructure::volatility_type(
        caplet_volatility,
      ) ==
      @volatility.ShiftedLognormal {
      let adjustment = @core_math.exp(
        rate_volatility * fx_volatility * correlation * time,
      )
      let shift = @optionlet.OptionletVolatilityStructure::displacement(
        caplet_volatility,
      )
      self.base.adjustedFixing(fixing=(fixing + shift) * adjustment - shift)
    } else {
      let adjustment = rate_volatility * fx_volatility * correlation * time
      self.base.adjustedFixing(fixing=fixing + adjustment)
    }
  } else {
    self.base.adjustedFixing(fixing~)
  }
}

///|
pub impl @observe.Observable for BlackIborQuantoCouponPricer with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for BlackIborQuantoCouponPricer with fn swapletPrice(
  self,
) raise @base.QlError {
  @coupons_swaps.FloatingRateCouponPricer::swapletPrice(self.base)
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for BlackIborQuantoCouponPricer with fn swapletRate(
  self,
) raise @base.QlError {
  @coupons_swaps.FloatingRateCouponPricer::swapletRate(self.base)
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for BlackIborQuantoCouponPricer with fn capletPrice(
  self,
  strike,
) raise @base.QlError {
  @coupons_swaps.FloatingRateCouponPricer::capletPrice(self.base, strike)
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for BlackIborQuantoCouponPricer with fn capletRate(
  self,
  strike,
) raise @base.QlError {
  @coupons_swaps.FloatingRateCouponPricer::capletRate(self.base, strike)
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for BlackIborQuantoCouponPricer with fn floorletPrice(
  self,
  strike,
) raise @base.QlError {
  @coupons_swaps.FloatingRateCouponPricer::floorletPrice(self.base, strike)
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for BlackIborQuantoCouponPricer with fn floorletRate(
  self,
  strike,
) raise @base.QlError {
  @coupons_swaps.FloatingRateCouponPricer::floorletRate(self.base, strike)
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for BlackIborQuantoCouponPricer with fn initialize(
  self,
  coupon,
) raise @base.QlError {
  @coupons_swaps.FloatingRateCouponPricer::initialize(self.base, coupon)
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for BlackIborQuantoCouponPricer with fn as_ibor_pricer(
  self,
) {
  Some(self)
}

///|
pub impl @coupons_swaps.IborCouponPricer for BlackIborQuantoCouponPricer with fn useIndexedCoupon(
  self,
) {
  @coupons_swaps.IborCouponPricer::useIndexedCoupon(self.base)
}

///|
pub impl @coupons_swaps.IborCouponPricer for BlackIborQuantoCouponPricer with fn capletVolatility(
  self,
) {
  @coupons_swaps.IborCouponPricer::capletVolatility(self.base)
}

///|
pub impl @coupons_swaps.IborCouponPricer for BlackIborQuantoCouponPricer with fn setCapletVolatility(
  self,
  volatility,
) raise @base.QlError {
  @coupons_swaps.IborCouponPricer::setCapletVolatility(self.base, volatility)
}

///|
pub impl @coupons_swaps.IborCouponPricer for BlackIborQuantoCouponPricer with fn initializeCachedData(
  self,
  coupon,
) raise @base.QlError {
  @coupons_swaps.IborCouponPricer::initializeCachedData(self.base, coupon)
}
