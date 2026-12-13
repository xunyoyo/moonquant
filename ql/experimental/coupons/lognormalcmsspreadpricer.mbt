// Ported from QuantLib v1.44 ql/experimental/coupons/lognormalcmsspreadpricer.hpp.
// Ported from QuantLib v1.44 ql/experimental/coupons/lognormalcmsspreadpricer.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014, 2015, 2018 Peter Caspers

///|
pub struct LognormalCmsSpreadPricer {
  priv base : @coupons_swaps.CmsSpreadCouponPricerBase
  priv cms_pricer : &@coupons_swaps.CmsCouponPricer
  priv mut discount_curve : @observe.Handle[&@yield.YieldTermStructure]
  priv integrator : @integrals.GaussHermiteIntegration
  priv cnd : @distributions.CumulativeNormalDistribution
  priv mut coupon : @coupons_swaps.CmsSpreadCoupon?
  priv mut today : @time.Date
  priv mut fixing_date : @time.Date
  priv mut payment_date : @time.Date
  priv mut fixing_time : Double
  priv mut gearing : Double
  priv mut spread : Double
  priv mut spread_leg_value : Double
  priv mut discount : Double
  priv mut swap_rate1 : Double
  priv mut swap_rate2 : Double
  priv mut gearing1 : Double
  priv mut gearing2 : Double
  priv mut adjusted_rate1 : Double
  priv mut adjusted_rate2 : Double
  priv mut vol1 : Double
  priv mut vol2 : Double
  priv mut mu1 : Double
  priv mut mu2 : Double
  priv mut rho : Double
  priv inherited_volatility_type : Bool
  priv volatility_type : @volatility.VolatilityType
  priv mut shift1 : Double
  priv mut shift2 : Double
  priv mut phi : Double
  priv mut a : Double
  priv mut b : Double
  priv mut s1 : Double
  priv mut s2 : Double
  priv mut m1 : Double
  priv mut m2 : Double
  priv mut v1 : Double
  priv mut v2 : Double
  priv mut strike : Double
}

///|
pub fn LognormalCmsSpreadPricer::new(
  cms_pricer : &@coupons_swaps.CmsCouponPricer,
  correlation : @observe.Handle[&@quotes.Quote],
  coupon_discount_curve? : @observe.Handle[&@yield.YieldTermStructure],
  integration_points? : Int32,
  volatility_type? : @volatility.VolatilityType,
  shift1? : Double,
  shift2? : Double,
) -> Self raise @base.QlError {
  let integration_points = integration_points.unwrap_or(16)
  @base.ql_require(
    integration_points >= 4,
    "at least 4 integration points should be used ({integration_points})",
  )
  let integrator = @integrals.GaussHermiteIntegration::new(integration_points)
  let cnd = @distributions.CumulativeNormalDistribution::new()
  let inherited_volatility_type = volatility_type is None
  if inherited_volatility_type {
    @base.ql_require(
      shift1.unwrap_or(@base.null()) == @base.null() &&
      shift2.unwrap_or(@base.null()) == @base.null(),
      "if volatility type is inherited, no shifts should be specified",
    )
  }
  let model_type = match volatility_type {
    Some(value) => value
    None => cms_pricer.swaptionVolatility().get().volatility_type()
  }
  let shift1 = shift1.unwrap_or(@base.null())
  let shift2 = shift2.unwrap_or(@base.null())
  let base = @coupons_swaps.CmsSpreadCouponPricerBase::new(correlation~)
  @observe.Observable::node(base).register_with(
    @observe.Observable::node(cms_pricer),
  )
  let discount_curve = coupon_discount_curve.unwrap_or(
    @observe.Handle::new(value => @observe.Observable::node(value)),
  )
  if !discount_curve.empty() {
    @observe.Observable::node(base).register_with(
      @observe.Observable::node(discount_curve),
    )
  }
  {
    base,
    cms_pricer,
    discount_curve,
    integrator,
    cnd,
    coupon: None,
    today: @time.Date::min_date(),
    fixing_date: @time.Date::min_date(),
    payment_date: @time.Date::min_date(),
    fixing_time: 0.0,
    gearing: 0.0,
    spread: 0.0,
    spread_leg_value: 0.0,
    discount: 1.0,
    swap_rate1: 0.0,
    swap_rate2: 0.0,
    gearing1: 0.0,
    gearing2: 0.0,
    adjusted_rate1: 0.0,
    adjusted_rate2: 0.0,
    vol1: 0.0,
    vol2: 0.0,
    mu1: 0.0,
    mu2: 0.0,
    rho: 0.0,
    inherited_volatility_type,
    volatility_type: model_type,
    shift1: if @base.is_null(shift1) {
      0.0
    } else {
      shift1
    },
    shift2: if @base.is_null(shift2) {
      0.0
    } else {
      shift2
    },
    phi: 0.0,
    a: 0.0,
    b: 0.0,
    s1: 0.0,
    s2: 0.0,
    m1: 0.0,
    m2: 0.0,
    v1: 0.0,
    v2: 0.0,
    strike: 0.0,
  }
}

///|
pub impl @observe.Observable for LognormalCmsSpreadPricer with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @coupons_swaps.CmsSpreadCouponPricer for LognormalCmsSpreadPricer with fn cms_spread_pricer_base(
  self,
) {
  self.base
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for LognormalCmsSpreadPricer with fn as_cms_spread_pricer(
  self,
) {
  Some(self)
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for LognormalCmsSpreadPricer with fn initialize(
  self,
  coupon,
) raise @base.QlError {
  let spread_coupon = match @coupons_swaps.as_cms_spread_coupon(coupon) {
    Some(value) => value
    None => @base.ql_fail("CMS spread coupon needed")
  }
  self.coupon = None
  self.gearing = @coupons_swaps.FloatingRateCoupon::gearing(spread_coupon)
  self.spread = @coupons_swaps.FloatingRateCoupon::spread(spread_coupon)
  self.fixing_date = @coupons_swaps.FloatingRateCoupon::fixingDate(
    spread_coupon,
  )
  self.payment_date = @core.Coupon::date(spread_coupon)
  self.today = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @base.ql_fail("evaluation date not set")
  }
  let spread_index = spread_coupon.swap_spread_index()
  let first_index = spread_index.swapIndex1()
  if self.discount_curve.empty() {
    self.discount_curve = if first_index.exogenousDiscount() {
      first_index.discountingTermStructure()
    } else {
      first_index.forwardingTermStructure()
    }
  }
  let curve = self.discount_curve.get()
  self.discount = if self.payment_date >
    @curvebase.TermStructure::reference_date(curve) {
    curve.discount(self.payment_date)
  } else {
    1.0
  }
  self.spread_leg_value = self.spread *
    @core.Coupon::accrual_period(spread_coupon) *
    self.discount
  self.gearing1 = spread_index.gearing1()
  self.gearing2 = spread_index.gearing2()
  @base.ql_require(
    self.gearing1 > 0.0 && self.gearing2 < 0.0,
    "gearing1 (\{self.gearing1}) should be positive while gearing2 (\{self.gearing2}) should be negative",
  )
  let coupon_base = @core.Coupon::coupon_base(spread_coupon)
  let coupon_day_counter = @core.Coupon::day_counter(spread_coupon)
  let fixing_days = @coupons_swaps.FloatingRateCoupon::fixingDays(spread_coupon)
  let is_in_arrears = @coupons_swaps.FloatingRateCoupon::isInArrears(
    spread_coupon,
  )
  let cms_coupon1 = @coupons_swaps.CmsCouponBase::new(
    coupon_base.payment_date,
    coupon_base.nominal,
    coupon_base.accrual_start_date,
    coupon_base.accrual_end_date,
    fixing_days,
    first_index,
    reference_period_start=coupon_base.reference_period_start,
    reference_period_end=coupon_base.reference_period_end,
    day_counter=coupon_day_counter,
    is_in_arrears~,
  )
  let cms_coupon2 = @coupons_swaps.CmsCouponBase::new(
    coupon_base.payment_date,
    coupon_base.nominal,
    coupon_base.accrual_start_date,
    coupon_base.accrual_end_date,
    fixing_days,
    spread_index.swapIndex2(),
    reference_period_start=coupon_base.reference_period_start,
    reference_period_end=coupon_base.reference_period_end,
    day_counter=coupon_day_counter,
    is_in_arrears~,
  )
  @coupons_swaps.FloatingRateCoupon::setPricer(cms_coupon1, self.cms_pricer)
  @coupons_swaps.FloatingRateCoupon::setPricer(cms_coupon2, self.cms_pricer)
  let coupon1 : &@coupons_swaps.FloatingRateCoupon = cms_coupon1
  let coupon2 : &@coupons_swaps.FloatingRateCoupon = cms_coupon2
  let tenor1 = @indexes.InterestRateIndex::tenor(first_index)
  let tenor2 = @indexes.InterestRateIndex::tenor(spread_index.swapIndex2())
  if self.fixing_date > self.today {
    let swvol = self.cms_pricer.swaptionVolatility().get()
    self.fixing_time = @curvebase.TermStructure::time_from_reference(
      swvol,
      self.fixing_date,
    )
    self.swap_rate1 = @coupons_swaps.FloatingRateCoupon::indexFixing(coupon1)
    self.swap_rate2 = @coupons_swaps.FloatingRateCoupon::indexFixing(coupon2)
    self.adjusted_rate1 = @coupons_swaps.FloatingRateCoupon::adjustedFixing(
      coupon1,
    )
    self.adjusted_rate2 = @coupons_swaps.FloatingRateCoupon::adjustedFixing(
      coupon2,
    )
    if self.inherited_volatility_type &&
      self.volatility_type == @volatility.ShiftedLognormal {
      self.shift1 = @swaption.SwaptionVolatilityStructure::shift_date_tenor(
        swvol,
        self.fixing_date,
        tenor1,
      )
      self.shift2 = @swaption.SwaptionVolatilityStructure::shift_date_tenor(
        swvol,
        self.fixing_date,
        tenor2,
      )
    }
    match @swaption_cube.as_swaption_volatility_cube(swvol) {
      Some(cube) => {
        let smile1 = @swaption.SwaptionVolatilityStructure::smile_section_date_tenor(
          cube,
          self.fixing_date,
          tenor1,
        )
        self.vol1 = @volatility.SmileSection::volatility_as(
          smile1,
          self.swap_rate1,
          self.volatility_type,
          shift=self.shift1,
        )
        let smile2 = @swaption.SwaptionVolatilityStructure::smile_section_date_tenor(
          cube,
          self.fixing_date,
          tenor2,
        )
        self.vol2 = @volatility.SmileSection::volatility_as(
          smile2,
          self.swap_rate2,
          self.volatility_type,
          shift=self.shift2,
        )
      }
      None => {
        @base.ql_require(
          self.inherited_volatility_type,
          "if only an atm surface is given, the volatility type must be inherited",
        )
        self.vol1 = @swaption.SwaptionVolatilityStructure::volatility_date_tenor(
          swvol,
          self.fixing_date,
          tenor1,
          self.swap_rate1,
        )
        self.vol2 = @swaption.SwaptionVolatilityStructure::volatility_date_tenor(
          swvol,
          self.fixing_date,
          tenor2,
          self.swap_rate2,
        )
      }
    }
    if self.volatility_type == @volatility.ShiftedLognormal {
      self.mu1 = 1.0 /
        self.fixing_time *
        @core_math.ln(
          (self.adjusted_rate1 + self.shift1) / (self.swap_rate1 + self.shift1),
        )
      self.mu2 = 1.0 /
        self.fixing_time *
        @core_math.ln(
          (self.adjusted_rate2 + self.shift2) / (self.swap_rate2 + self.shift2),
        )
    }
    let correlation = @coupons_swaps.CmsSpreadCouponPricer::correlation(self)
      .get()
      .value()
    self.rho = if correlation > 0.9999 {
      0.9999
    } else if correlation < -0.9999 {
      -0.9999
    } else {
      correlation
    }
  } else {
    self.adjusted_rate1 = @coupons_swaps.FloatingRateCoupon::indexFixing(
      coupon1,
    )
    self.adjusted_rate2 = @coupons_swaps.FloatingRateCoupon::indexFixing(
      coupon2,
    )
  }
  self.coupon = Some(spread_coupon)
}

///|
fn LognormalCmsSpreadPricer::integrand(self : Self, x : Double) -> Double {
  let v = 1.4142135623730951 * x
  let h = self.strike -
    self.b *
    self.s2 *
    @core_math.exp(
      (self.m2 - 0.5 * self.v2 * self.v2) * self.fixing_time +
      self.v2 * self.fixing_time.sqrt() * v,
    )
  let phi1 = self.cnd.evaluate(
    self.phi *
    (
      @core_math.ln(self.a * self.s1 / h) +
      (self.m1 + (0.5 - self.rho * self.rho) * self.v1 * self.v1) *
      self.fixing_time +
      self.rho * self.v1 * self.fixing_time.sqrt() * v
    ) /
    (self.v1 * (self.fixing_time * (1.0 - self.rho * self.rho)).sqrt()),
  )
  let phi2 = self.cnd.evaluate(
    self.phi *
    (
      @core_math.ln(self.a * self.s1 / h) +
      (self.m1 - 0.5 * self.v1 * self.v1) * self.fixing_time +
      self.rho * self.v1 * self.fixing_time.sqrt() * v
    ) /
    (self.v1 * (self.fixing_time * (1.0 - self.rho * self.rho)).sqrt()),
  )
  let value = self.a *
    self.phi *
    self.s1 *
    @core_math.exp(
      self.m1 * self.fixing_time -
      0.5 * self.rho * self.rho * self.v1 * self.v1 * self.fixing_time +
      self.rho * self.v1 * self.fixing_time.sqrt() * v,
    ) *
    phi1 -
    self.phi * h * phi2
  @core_math.exp(-x * x) * value
}

///|
fn LognormalCmsSpreadPricer::optionlet_price(
  self : Self,
  call_option : Bool,
  strike : Double,
) -> Double raise @base.QlError {
  self.phi = if call_option { 1.0 } else { -1.0 }
  let mut result = 0.0
  if self.volatility_type == @volatility.ShiftedLognormal {
    if strike >= 0.0 {
      self.a = self.gearing1
      self.b = self.gearing2
      self.s1 = self.swap_rate1 + self.shift1
      self.s2 = self.swap_rate2 + self.shift2
      self.m1 = self.mu1
      self.m2 = self.mu2
      self.v1 = self.vol1
      self.v2 = self.vol2
      self.strike = strike +
        self.gearing1 * self.shift1 +
        self.gearing2 * self.shift2
    } else {
      // v1.44 optionletPrice uses shift1 for swapRate2 and shift2 for swapRate1.
      self.a = -self.gearing2
      self.b = -self.gearing1
      self.s1 = self.swap_rate2 + self.shift1
      self.s2 = self.swap_rate1 + self.shift2
      self.m1 = self.mu2
      self.m2 = self.mu1
      self.v1 = self.vol2
      self.v2 = self.vol1
      self.strike = -strike -
        self.gearing1 * self.shift1 -
        self.gearing2 * self.shift2
      result = self.phi *
        (
          self.gearing1 * self.adjusted_rate1 +
          self.gearing2 * self.adjusted_rate2 -
          strike
        )
    }
    result += 1.0 /
      1.772453850905516 *
      @base.ql_wrap(() => {
        @integrals.QuadratureRule::call(self.integrator, x => self.integrand(x))
      })
  } else {
    let forward = self.gearing1 * self.adjusted_rate1 +
      self.gearing2 * self.adjusted_rate2
    let stddev = (self.fixing_time *
    (
      self.gearing1 * self.gearing1 * self.vol1 * self.vol1 +
      self.gearing2 * self.gearing2 * self.vol2 * self.vol2 +
      2.0 * self.gearing1 * self.gearing2 * self.rho * self.vol1 * self.vol2
    )).sqrt()
    result = @formulas.bachelier_black_formula(
      if call_option {
        @valuation.Call
      } else {
        @valuation.Put
      },
      strike,
      forward,
      stddev,
    )
  }
  let coupon = match self.coupon {
    Some(value) => value
    None => @base.ql_fail("coupon not initialized")
  }
  result * self.discount * @core.Coupon::accrual_period(coupon)
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for LognormalCmsSpreadPricer with fn swapletPrice(
  self,
) raise @base.QlError {
  let coupon = match self.coupon {
    Some(value) => value
    None => @base.ql_fail("coupon not initialized")
  }
  self.gearing *
  @core.Coupon::accrual_period(coupon) *
  self.discount *
  (self.gearing1 * self.adjusted_rate1 + self.gearing2 * self.adjusted_rate2) +
  self.spread_leg_value
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for LognormalCmsSpreadPricer with fn swapletRate(
  self,
) raise @base.QlError {
  @coupons_swaps.FloatingRateCouponPricer::swapletPrice(self) /
  (
    @core.Coupon::accrual_period(
      match self.coupon {
        Some(value) => value
        None => @base.ql_fail("coupon not initialized")
      },
    ) *
    self.discount
  )
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for LognormalCmsSpreadPricer with fn capletPrice(
  self,
  effective_cap,
) raise @base.QlError {
  if self.fixing_date <= self.today {
    let coupon = match self.coupon {
      Some(value) => value
      None => @base.ql_fail("coupon not initialized")
    }
    self.gearing *
    (@indexes.InterestRateIndex::fixing(
      @coupons_swaps.FloatingRateCoupon::index(coupon),
      self.fixing_date,
    ) -
    effective_cap).max(0.0) *
    @core.Coupon::accrual_period(coupon) *
    self.discount
  } else {
    self.gearing * self.optionlet_price(true, effective_cap)
  }
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for LognormalCmsSpreadPricer with fn capletRate(
  self,
  effective_cap,
) raise @base.QlError {
  @coupons_swaps.FloatingRateCouponPricer::capletPrice(self, effective_cap) /
  (
    @core.Coupon::accrual_period(
      match self.coupon {
        Some(value) => value
        None => @base.ql_fail("coupon not initialized")
      },
    ) *
    self.discount
  )
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for LognormalCmsSpreadPricer with fn floorletPrice(
  self,
  effective_floor,
) raise @base.QlError {
  if self.fixing_date <= self.today {
    let coupon = match self.coupon {
      Some(value) => value
      None => @base.ql_fail("coupon not initialized")
    }
    self.gearing *
    (effective_floor -
    @indexes.InterestRateIndex::fixing(
      @coupons_swaps.FloatingRateCoupon::index(coupon),
      self.fixing_date,
    )).max(0.0) *
    @core.Coupon::accrual_period(coupon) *
    self.discount
  } else {
    self.gearing * self.optionlet_price(false, effective_floor)
  }
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for LognormalCmsSpreadPricer with fn floorletRate(
  self,
  effective_floor,
) raise @base.QlError {
  @coupons_swaps.FloatingRateCouponPricer::floorletPrice(self, effective_floor) /
  (
    @core.Coupon::accrual_period(
      match self.coupon {
        Some(value) => value
        None => @base.ql_fail("coupon not initialized")
      },
    ) *
    self.discount
  )
}
