// Ported from QuantLib v1.44 ql/cashflows/lineartsrpricer.hpp.
// Ported from QuantLib v1.44 ql/cashflows/lineartsrpricer.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014, 2016 Peter Caspers

///|
let linear_tsr_default_lower_bound : Double = 0.0001

///|
let linear_tsr_default_upper_bound : Double = 2.0

///|
/// Integration cutoff strategy from LinearTsrPricer::Settings.
#derive(Eq)
pub(all) enum Strategy {
  RateBound
  VegaRatio
  PriceThreshold
  BSStdDevs
}

///|
/// Integration cutoffs for the linear terminal swap rate pricer.
pub(all) struct Settings {
  mut strategy : Strategy
  mut vega_ratio : Double
  mut price_threshold : Double
  mut std_devs : Double
  mut lower_rate_bound : Double
  mut upper_rate_bound : Double
  mut default_bounds : Bool
}

///|
/// Uses the default rate bounds, with the lower bound extended for normal volatility.
pub fn Settings::new() -> Self {
  {
    strategy: RateBound,
    vega_ratio: 0.01,
    price_threshold: 1.0e-8,
    std_devs: 3.0,
    lower_rate_bound: linear_tsr_default_lower_bound,
    upper_rate_bound: linear_tsr_default_upper_bound,
    default_bounds: true,
  }
}

///|
/// Uses explicit rate bounds, including when both arguments take their defaults.
pub fn Settings::withRateBound(
  self : Self,
  lower_rate_bound~ : Double = linear_tsr_default_lower_bound,
  upper_rate_bound~ : Double = linear_tsr_default_upper_bound,
) -> Self {
  self.strategy = RateBound
  self.set_bounds(lower_rate_bound, upper_rate_bound, false)
  self
}

///|
/// Uses a fraction of ATM vega as the cutoff with default rate bounds.
pub fn Settings::withVegaRatio(
  self : Self,
  vega_ratio~ : Double = 0.01,
) -> Self {
  self.strategy = VegaRatio
  self.vega_ratio = vega_ratio
  self.set_bounds(
    linear_tsr_default_lower_bound, linear_tsr_default_upper_bound, true,
  )
  self
}

///|
/// Uses a fraction of ATM vega as the cutoff with explicit rate bounds.
pub fn Settings::withVegaRatioAndBounds(
  self : Self,
  vega_ratio : Double,
  lower_rate_bound : Double,
  upper_rate_bound : Double,
) -> Self {
  self.strategy = VegaRatio
  self.vega_ratio = vega_ratio
  self.set_bounds(lower_rate_bound, upper_rate_bound, false)
  self
}

///|
/// Selects the price threshold strategy with default rate bounds.
pub fn Settings::withPriceThreshold(
  self : Self,
  price_threshold~ : Double = 1.0e-8,
) -> Self {
  self.strategy = PriceThreshold
  self.price_threshold = price_threshold
  self.set_bounds(
    linear_tsr_default_lower_bound, linear_tsr_default_upper_bound, true,
  )
  self
}

///|
/// Selects the price threshold strategy with explicit rate bounds.
pub fn Settings::withPriceThresholdAndBounds(
  self : Self,
  price_threshold : Double,
  lower_rate_bound : Double,
  upper_rate_bound : Double,
) -> Self {
  self.strategy = PriceThreshold
  self.price_threshold = price_threshold
  self.set_bounds(lower_rate_bound, upper_rate_bound, false)
  self
}

///|
/// Uses an ATM volatility interval with default rate bounds.
pub fn Settings::withBSStdDevs(self : Self, std_devs~ : Double = 3.0) -> Self {
  self.strategy = BSStdDevs
  self.std_devs = std_devs
  self.set_bounds(
    linear_tsr_default_lower_bound, linear_tsr_default_upper_bound, true,
  )
  self
}

///|
/// Uses an ATM volatility interval with explicit rate bounds.
pub fn Settings::withBSStdDevsAndBounds(
  self : Self,
  std_devs : Double,
  lower_rate_bound : Double,
  upper_rate_bound : Double,
) -> Self {
  self.strategy = BSStdDevs
  self.std_devs = std_devs
  self.set_bounds(lower_rate_bound, upper_rate_bound, false)
  self
}

///|
fn Settings::set_bounds(
  self : Self,
  lower : Double,
  upper : Double,
  default_bounds : Bool,
) -> Unit {
  self.lower_rate_bound = lower
  self.upper_rate_bound = upper
  self.default_bounds = default_bounds
}

///|
priv struct LinearTsrModel {
  swap_rate : Double
  annuity : Double
  smile : &@volatility.SmileSection
  lower_bound : Double
  upper_bound : Double
  a : Double
  b : Double
}

///|
priv struct LinearTsrCoupon {
  index : &@coupons_swaps.SwapIndex
  fixing_date : @time.Date
  gearing : Double
  spread : Double
  accrual : Double
  discount : Double
  discount_ratio : Double
  spread_leg_value : Double
  model : LinearTsrModel?
}

///|
/// Prices CMS coupons by static replication in a linear terminal swap rate model.
pub struct LinearTsrPricer {
  priv mut swaption_volatility : @observe.Handle[
    &@swaption.SwaptionVolatilityStructure,
  ]
  priv mut mean_reversion : @observe.Handle[&@quotes.Quote]
  priv coupon_discount_curve : @observe.Handle[&@yield.YieldTermStructure]
  priv settings : Settings
  priv vol_day_counter : @time.DayCounter
  priv integrator : &@integrals.Integrator
  priv node : @observe.Node
  priv mut coupon : LinearTsrCoupon?
}

///|
/// The integrator defaults to non-adaptive Gauss-Kronrod with 1e-10
/// absolute and relative accuracy. Settings are copied at construction.
pub fn LinearTsrPricer::new(
  swaption_volatility : @observe.Handle[&@swaption.SwaptionVolatilityStructure],
  mean_reversion : @observe.Handle[&@quotes.Quote],
  coupon_discount_curve~ : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  ),
  settings~ : Settings = Settings::new(),
  integrator? : &@integrals.Integrator,
) -> Self raise @base.QlError {
  let vol_day_counter = @curvebase.TermStructure::day_counter(
    swaption_volatility.get(),
  )
  let node = @observe.Node::new()
  node.register_with(@observe.Observable::node(swaption_volatility))
  if !coupon_discount_curve.empty() {
    node.register_with(@observe.Observable::node(coupon_discount_curve))
  }
  // QuantLib registers the mean reversion handle through setMeanReversion.
  let integrator : &@integrals.Integrator = match integrator {
    Some(integrator) => integrator
    None => @integrals.GaussKronrodNonAdaptive::new(1.0e-10, 5000, 1.0e-10)
  }
  {
    swaption_volatility,
    mean_reversion,
    coupon_discount_curve,
    settings: {
      strategy: settings.strategy,
      vega_ratio: settings.vega_ratio,
      price_threshold: settings.price_threshold,
      std_devs: settings.std_devs,
      lower_rate_bound: settings.lower_rate_bound,
      upper_rate_bound: settings.upper_rate_bound,
      default_bounds: settings.default_bounds,
    },
    vol_day_counter,
    integrator,
    node,
    coupon: None,
  }
}

///|
pub impl @observe.Observable for LinearTsrPricer with fn node(self) {
  self.node
}

///|
pub impl @coupons_swaps.CmsCouponPricer for LinearTsrPricer with fn swaptionVolatility(
  self,
) {
  self.swaption_volatility
}

///|
pub impl @coupons_swaps.CmsCouponPricer for LinearTsrPricer with fn setSwaptionVolatility(
  self,
  volatility,
) {
  let previous = @observe.Observable::node(self.swaption_volatility)
  let replacement = @observe.Observable::node(volatility)
  self.node.register_with(replacement)
  if !physical_equal(previous, replacement) {
    ignore(self.node.unregister_with(previous))
  }
  self.swaption_volatility = volatility
  self.node.touch()
}

///|
/// Reads the current quote and propagates invalid-handle or invalid-quote errors.
pub fn LinearTsrPricer::meanReversion_checked(
  self : Self,
) -> Double raise @base.QlError {
  @base.ql_wrap(() => @quotes.Quote::value(self.mean_reversion.get()))
}

///|
pub impl @coupons_swaps.MeanRevertingPricer for LinearTsrPricer with fn meanReversion(
  self,
) {
  // The quote dereference in lineartsrpricer.cpp:373 can fail. The
  // non-raising trait slot delegates to the checked getter (K0059).
  self.meanReversion_checked() catch {
    error => abort(error.message())
  }
}

///|
pub impl @coupons_swaps.MeanRevertingPricer for LinearTsrPricer with fn setMeanReversion(
  self,
  mean_reversion,
) {
  let previous = @observe.Observable::node(self.mean_reversion)
  let replacement = @observe.Observable::node(mean_reversion)
  self.node.register_with(replacement)
  if !physical_equal(previous, replacement) {
    ignore(self.node.unregister_with(previous))
  }
  self.mean_reversion = mean_reversion
  self.node.touch()
}

///|
fn LinearTsrPricer::gsr_g(
  self : Self,
  fixing_date : @time.Date,
  date : @time.Date,
) -> Double raise @base.QlError {
  let year_fraction = self.vol_day_counter.year_fraction(fixing_date, date)
  let mean_reversion = self.meanReversion_checked()
  if mean_reversion.abs() < 1.0e-4 {
    year_fraction
  } else {
    (1.0 - @math.exp(-mean_reversion * year_fraction)) / mean_reversion
  }
}

///|
fn LinearTsrPricer::build_model(
  self : Self,
  index : &@coupons_swaps.SwapIndex,
  discount_curve : &@yield.YieldTermStructure,
  fixing_date : @time.Date,
  payment_date : @time.Date,
) -> LinearTsrModel raise @base.QlError {
  let swap_tenor = @indexes.InterestRateIndex::tenor(index)
  // The dynamic cast in lineartsrpricer.cpp:149 uses the typed index view (K0053).
  let swap : &@swapbase.FixedVsFloatingSwap = match
    @coupons_swaps.SwapIndex::as_overnight_indexed_swap_index(index) {
    Some(overnight) =>
      @base.ql_wrap(() => overnight.underlying_overnight_swap(fixing_date))
      as &@swapbase.FixedVsFloatingSwap
    None =>
      @coupons_swaps.SwapIndex::underlying_vanilla_swap(index, fixing_date)
      as &@swapbase.FixedVsFloatingSwap
  }
  // Errors from the swap's pricing engine are narrowed at the trait boundary (K0057).
  let swap_rate = @base.ql_wrap(() => {
    @swapbase.FixedVsFloatingSwap::fair_rate(swap)
  })
  let annuity = 1.0e4 *
    @base.ql_wrap(() => @swapbase.FixedVsFloatingSwap::fixed_leg_bps(swap)).abs()
  let fixed_leg = @swapbase.FixedVsFloatingSwap::fixed_leg(swap)
  let section = @swaption.SwaptionVolatilityStructure::smile_section_date_tenor(
    self.swaption_volatility.get(),
    fixing_date,
    swap_tenor,
  )
  let lower = self.settings.lower_rate_bound
  let upper = self.settings.upper_rate_bound
  let (lower_bound, upper_bound) = match
    @volatility.SmileSection::volatility_type(section) {
    Normal =>
      (
        if self.settings.default_bounds {
          lower.min(-upper)
        } else {
          lower
        },
        upper,
      )
    ShiftedLognormal => {
      let shift = @volatility.SmileSection::shift(section)
      (lower - shift, upper - shift)
    }
  }
  let atm = @volatility.SmileSection::atm_level(section)
  // MoonBit FlatSmileSection uses QL_MAX_REAL for the omitted ATM level.
  let smile : &@volatility.SmileSection = if @base.is_null(atm) ||
    atm == @base.QL_MAX_REAL {
    @volatility.AtmSmileSection::new(section, atm=swap_rate)
    as &@volatility.SmileSection
  } else {
    section
  }

  let mut gx = 0.0
  let mut gy = 0.0
  for flow in fixed_leg {
    let coupon = match @core.CashFlow::as_coupon(flow) {
      Some(coupon) => coupon
      None => @base.ql_fail("fixed swap leg must contain coupons")
    }
    let accrual = @core.Coupon::accrual_period(coupon)
    let date = @observe.Event::date(coupon)
    let pv = accrual * @yield.YieldTermStructure::discount(discount_curve, date)
    gx += pv * self.gsr_g(fixing_date, date)
    gy += pv
  }
  let gamma = gx / gy
  let last_date = match fixed_leg.last() {
    Some(flow) => @observe.Event::date(flow)
    None => @base.ql_fail("fixed swap leg is empty")
  }
  let a = @yield.YieldTermStructure::discount(discount_curve, payment_date) *
    (gamma - self.gsr_g(fixing_date, payment_date)) /
    (
      @yield.YieldTermStructure::discount(discount_curve, last_date) *
      self.gsr_g(fixing_date, last_date) +
      swap_rate * gy * gamma
    )
  let b = @yield.YieldTermStructure::discount(discount_curve, payment_date) / gy -
    a * swap_rate
  { swap_rate, annuity, smile, lower_bound, upper_bound, a, b, }
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for LinearTsrPricer with fn initialize(
  self,
  floating_coupon,
) {
  self.coupon = None
  let coupon = match @coupons_swaps.as_cms_coupon(floating_coupon) {
    Some(coupon) => coupon
    None => @base.ql_fail("CMS coupon needed")
  }
  let gearing = @coupons_swaps.FloatingRateCoupon::gearing(coupon)
  let spread = @coupons_swaps.FloatingRateCoupon::spread(coupon)
  let fixing_date = @coupons_swaps.FloatingRateCoupon::fixingDate(coupon)
  let payment_date = @observe.Event::date(coupon)
  let index = @coupons_swaps.CmsCoupon::swapIndex(coupon)
  let forward_curve = @coupons_swaps.SwapIndex::forwardingTermStructure(index)
  let discount_curve = if @coupons_swaps.SwapIndex::exogenousDiscount(index) {
    @coupons_swaps.SwapIndex::discountingTermStructure(index).get()
  } else {
    forward_curve.get()
  }
  let today = @observe.Settings::current()
    .evaluation_date()
    .unwrap_or(@time.Date::todays_date())
  let coupon_discount = if self.coupon_discount_curve.empty() {
    1.0
  } else {
    linear_tsr_payment_discount(self.coupon_discount_curve.get(), payment_date)
  }
  let discount = linear_tsr_payment_discount(discount_curve, payment_date)
  let discount_ratio = coupon_discount / discount
  let accrual = @core.Coupon::accrual_period(coupon)
  let spread_leg_value = spread * accrual * discount * discount_ratio
  let model = if fixing_date > today {
    Some(self.build_model(index, discount_curve, fixing_date, payment_date))
  } else {
    None
  }
  self.coupon = Some({
    index,
    fixing_date,
    gearing,
    spread,
    accrual,
    discount,
    discount_ratio,
    spread_leg_value,
    model,
  })
}

///|
fn linear_tsr_payment_discount(
  curve : &@yield.YieldTermStructure,
  date : @time.Date,
) -> Double raise @base.QlError {
  if date > @curvebase.TermStructure::reference_date(curve) {
    @yield.YieldTermStructure::discount(curve, date)
  } else {
    1.0
  }
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for LinearTsrPricer with fn as_cms_pricer(
  self,
) {
  Some(self)
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for LinearTsrPricer with fn as_mean_reverting_pricer(
  self,
) {
  Some(self)
}

///|
fn LinearTsrPricer::initialized_coupon(
  self : Self,
) -> LinearTsrCoupon raise @base.QlError {
  match self.coupon {
    Some(coupon) => coupon
    None => @base.ql_fail("pricer not initialized")
  }
}

///|
fn LinearTsrCoupon::payment_factor(self : Self) -> Double {
  self.accrual * self.discount * self.discount_ratio
}

///|
priv struct LinearTsrStrikeObjective {
  residual : (Double) -> Double raise
}

///|
impl @solvers1d.SolverFunction for LinearTsrStrikeObjective with fn value(
  self,
  strike,
) {
  (self.residual)(strike)
}

///|
impl @solvers1d.SolverFunction for LinearTsrStrikeObjective with fn derivative(
  _,
  _,
) {
  None
}

///|
fn LinearTsrModel::strike_from_cutoff(
  self : Self,
  settings : Settings,
  option_type : @volatility.OptionType,
  reference_strike : Double,
) -> Double raise @base.QlError {
  let (a, b, lower, upper, fallback) = match option_type {
    Call => {
      let end = @volatility.SmileSection::max_strike(self.smile).min(
        self.upper_bound,
      )
      (self.swap_rate, end, reference_strike, end, end)
    }
    Put => {
      let end = @volatility.SmileSection::min_strike(self.smile).max(
        self.lower_bound,
      )
      (end, self.swap_rate, end, reference_strike, end)
    }
  }
  let (objective, guess) = if settings.strategy == VegaRatio {
    let target = @volatility.SmileSection::vega(self.smile, self.swap_rate) *
      settings.vega_ratio
    let objective = {
      residual: strike => {
        @volatility.SmileSection::vega(self.smile, strike) - target
      },
    }
    (objective, (a + b) / 2.0)
  } else {
    // QuantLib v1.44 passes vegaRatio_ to strikeFromPrice in optionletPrice.
    let objective = {
      residual: strike => {
        @volatility.SmileSection::option_price(self.smile, strike, option_type~) -
        settings.vega_ratio
      },
    }
    (objective, self.swap_rate)
  }
  let strike = @solvers1d.Brent::new().solve_with_bracket(
    objective, 1.0e-5, guess, a, b,
  ) catch {
    _ => fallback
  }
  strike.max(lower).min(upper)
}

///|
fn LinearTsrModel::integration_bounds(
  self : Self,
  settings : Settings,
  option_type : @volatility.OptionType,
  strike : Double,
) -> (Double, Double) raise @base.QlError {
  match settings.strategy {
    RateBound =>
      match option_type {
        Call => (strike, self.upper_bound)
        Put => (self.lower_bound, strike)
      }
    VegaRatio | PriceThreshold => {
      let bound = self.strike_from_cutoff(settings, option_type, strike)
      match option_type {
        Call => (strike, bound.min(self.upper_bound))
        Put => (bound.max(self.lower_bound), strike)
      }
    }
    BSStdDevs => {
      let atm = @volatility.SmileSection::atm_level(self.smile)
      let atm_vol = @volatility.SmileSection::volatility(self.smile, atm)
      let shift = @volatility.SmileSection::shift(self.smile)
      let exercise_time = @volatility.SmileSection::exercise_time(self.smile)
      let (lower, upper) = match
        @volatility.SmileSection::volatility_type(self.smile) {
        ShiftedLognormal => {
          let drift = 0.5 * atm_vol * atm_vol * exercise_time
          let upper = (atm + shift) *
            @math.exp(settings.std_devs * atm_vol - drift) -
            shift
          let lower = (atm + shift) *
            @math.exp(-settings.std_devs * atm_vol - drift) -
            shift
          (lower, upper)
        }
        Normal => {
          let width = settings.std_devs * atm_vol * exercise_time.sqrt()
          (atm - width, atm + width)
        }
      }
      // The shifted-lognormal branch above and the clamp each subtract the shift in v1.44.
      (
        (lower - shift).max(self.lower_bound),
        (upper - shift).min(self.upper_bound),
      )
    }
  }
}

///|
fn LinearTsrModel::otm_option_price(
  self : Self,
  strike : Double,
) -> Double raise @base.QlError {
  let option_type = if strike < self.swap_rate {
    @volatility.Put
  } else {
    @volatility.Call
  }
  @volatility.SmileSection::option_price(self.smile, strike, option_type~)
}

///|
fn LinearTsrPricer::optionlet_price(
  self : Self,
  coupon : LinearTsrCoupon,
  model : LinearTsrModel,
  option_type : @volatility.OptionType,
  strike : Double,
) -> Double raise @base.QlError {
  let omega = match option_type {
    Call => if strike >= model.upper_bound { return 0.0 } else { 1.0 }
    Put => if strike <= model.lower_bound { return 0.0 } else { -1.0 }
  }
  let (lower, upper) = model.integration_bounds(
    self.settings,
    option_type,
    strike,
  )
  let integrand : (Double) -> Double raise = strike => {
    2.0 * model.a * model.otm_option_price(strike)
  }
  let mut result = 0.0
  if upper > lower {
    let put_end = upper.min(model.swap_rate)
    if put_end > lower {
      result += @base.ql_wrap(() => {
        @integrals.Integrator::call(self.integrator, integrand, lower, put_end)
      })
    }
    let call_start = lower.max(model.swap_rate)
    if upper > call_start {
      result += @base.ql_wrap(() => {
        @integrals.Integrator::call(
          self.integrator,
          integrand,
          call_start,
          upper,
        )
      })
    }
    result *= omega
  }
  let s1 = (omega * (model.swap_rate - strike)).max(0.0) *
    (model.a * model.swap_rate + model.b)
  let s2 = (model.a * strike + model.b) * model.otm_option_price(strike)
  result += s1 + s2
  model.annuity * result * coupon.discount_ratio * coupon.accrual
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for LinearTsrPricer with fn swapletPrice(
  self,
) {
  let coupon = self.initialized_coupon()
  match coupon.model {
    Some(model) => {
      let caplet = self.optionlet_price(
        coupon,
        model,
        @volatility.Call,
        model.swap_rate,
      )
      let floorlet = self.optionlet_price(
        coupon,
        model,
        @volatility.Put,
        model.swap_rate,
      )
      coupon.gearing *
      (
        coupon.accrual *
        coupon.discount *
        model.swap_rate *
        coupon.discount_ratio +
        caplet -
        floorlet
      ) +
      coupon.spread_leg_value
    }
    None => {
      let fixing = @indexes.InterestRateIndex::fixing(
        coupon.index,
        coupon.fixing_date,
      )
      (coupon.gearing * fixing + coupon.spread) * coupon.payment_factor()
    }
  }
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for LinearTsrPricer with fn swapletRate(
  self,
) {
  @coupons_swaps.FloatingRateCouponPricer::swapletPrice(self) /
  self.initialized_coupon().payment_factor()
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for LinearTsrPricer with fn capletPrice(
  self,
  strike,
) {
  let coupon = self.initialized_coupon()
  match coupon.model {
    Some(model) =>
      coupon.gearing *
      self.optionlet_price(coupon, model, @volatility.Call, strike)
    None => {
      let fixing = @indexes.InterestRateIndex::fixing(
        coupon.index,
        coupon.fixing_date,
      )
      coupon.gearing * (fixing - strike).max(0.0) * coupon.payment_factor()
    }
  }
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for LinearTsrPricer with fn capletRate(
  self,
  strike,
) {
  @coupons_swaps.FloatingRateCouponPricer::capletPrice(self, strike) /
  self.initialized_coupon().payment_factor()
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for LinearTsrPricer with fn floorletPrice(
  self,
  strike,
) {
  let coupon = self.initialized_coupon()
  match coupon.model {
    Some(model) =>
      coupon.gearing *
      self.optionlet_price(coupon, model, @volatility.Put, strike)
    None => {
      let fixing = @indexes.InterestRateIndex::fixing(
        coupon.index,
        coupon.fixing_date,
      )
      coupon.gearing * (strike - fixing).max(0.0) * coupon.payment_factor()
    }
  }
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for LinearTsrPricer with fn floorletRate(
  self,
  strike,
) {
  @coupons_swaps.FloatingRateCouponPricer::floorletPrice(self, strike) /
  self.initialized_coupon().payment_factor()
}
