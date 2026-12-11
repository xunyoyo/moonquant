// Ported from QuantLib v1.44 ql/cashflows/conundrumpricer.hpp.
// Ported from QuantLib v1.44 ql/cashflows/conundrumpricer.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Giorgio Facchinetti
// Copyright (C) 2006 Mario Pucci
// Copyright (C) 2023 Andre Miemiec

///|
#derive(Eq)
pub(all) enum YieldCurveModel {
  Standard
  ExactYield
  ParallelShifts
  NonParallelShifts
}

///|
pub impl Show for YieldCurveModel with fn to_string(self) {
  match self {
    Standard => "Standard"
    ExactYield => "ExactYield"
    ParallelShifts => "ParallelShifts"
    NonParallelShifts => "NonParallelShifts"
  }
}

///|
pub(open) trait VanillaOptionPricer {
  fn call(Self, Double, @valuation.OptionType, Double) -> Double raise @base.QlError
}

///|
pub struct MarketQuotedOptionPricer {
  priv forward_value : Double
  priv expiry_date : @time.Date
  priv swap_tenor : @time.Period
  priv volatility_structure : &@swaption.SwaptionVolatilityStructure
  priv smile : &@volatility.SmileSection
}

///|
pub fn MarketQuotedOptionPricer::new(
  forward_value : Double,
  expiry_date : @time.Date,
  swap_tenor : @time.Period,
  volatility_structure : &@swaption.SwaptionVolatilityStructure,
) -> Self raise @base.QlError {
  let vol_type = @swaption.SwaptionVolatilityStructure::volatility_type(
    volatility_structure,
  )
  @base.ql_require(
    vol_type == @volatility.Normal ||
    (
      vol_type == @volatility.ShiftedLognormal &&
      @qlmath.close_enough(
        @swaption.SwaptionVolatilityStructure::shift_date_tenor(
          volatility_structure, expiry_date, swap_tenor,
        ),
        0.0,
      )
    ),
    "VanillaOptionPricer: a normal or a zero-shift lognormal volatility is required",
  )
  let smile = @swaption.SwaptionVolatilityStructure::smile_section_date_tenor(
    volatility_structure, expiry_date, swap_tenor,
  )
  { forward_value, expiry_date, swap_tenor, volatility_structure, smile, }
}

///|
pub impl VanillaOptionPricer for MarketQuotedOptionPricer with fn call(
  self,
  strike,
  option_type,
  deflator,
) raise @base.QlError {
  let variance = @volatility.SmileSection::variance(self.smile, strike)
  let std_dev = variance.sqrt()
  if @swaption.SwaptionVolatilityStructure::volatility_type(
      self.volatility_structure,
    ) ==
    @volatility.ShiftedLognormal {
    deflator *
    @formulas.black_formula(option_type, strike, self.forward_value, std_dev)
  } else {
    deflator *
    @formulas.bachelier_black_formula(
      option_type,
      strike,
      self.forward_value,
      std_dev,
    )
  }
}

///|
pub(open) trait GFunction {
  fn value(Self, Double) -> Double raise @base.QlError
  fn firstDerivative(Self, Double) -> Double raise @base.QlError
  fn secondDerivative(Self, Double) -> Double raise @base.QlError
}

///|
priv struct GFunctionStandard {
  q : Double
  delta : Double
  swap_length : Double
}

///|
fn GFunctionStandard::new(
  q : Int32,
  delta : Double,
  swap_length : Int32,
) -> Self {
  { q: q.to_double(), delta, swap_length: swap_length.to_double(), }
}

///|
impl GFunction for GFunctionStandard with fn value(self, x) {
  let n = self.swap_length * self.q
  let a = 1.0 + x / self.q
  x / @math.pow(a, self.delta) / (1.0 - 1.0 / @math.pow(a, n))
}

///|
impl GFunction for GFunctionStandard with fn firstDerivative(self, x) {
  let n = self.swap_length * self.q
  let a = 1.0 + x / self.q
  let aa = a - self.delta / self.q * x
  let b = @math.pow(a, n - self.delta - 1.0) / (@math.pow(a, n) - 1.0)
  let sec_num = n * x * @math.pow(a, n - 1.0)
  let sec_den = self.q *
    @math.pow(a, self.delta) *
    @math.pow(@math.pow(a, n) - 1.0, 2.0)
  aa * b - sec_num / sec_den
}

///|
impl GFunction for GFunctionStandard with fn secondDerivative(self, x) {
  let n = self.swap_length * self.q
  let a = 1.0 + x / self.q
  let aa = a - self.delta / self.q * x
  let a1 = (1.0 - self.delta) / self.q
  let b = @math.pow(a, n - self.delta - 1.0) / (@math.pow(a, n) - 1.0)
  let num = (1.0 + self.delta - n) * @math.pow(a, n - self.delta - 2.0) -
    (1.0 + self.delta) * @math.pow(a, 2.0 * n - self.delta - 2.0)
  let den = @math.pow(@math.pow(a, n) - 1.0, 2.0)
  let b1 = num / self.q / den
  let c = x / @math.pow(a, self.delta)
  let c1 = (
      @math.pow(a, self.delta) -
      self.delta / self.q * x * @math.pow(a, self.delta - 1.0)
    ) /
    @math.pow(a, 2.0 * self.delta)
  let d = @math.pow(a, n - 1.0) / den
  let d1 = (
      (n - 1.0) * @math.pow(a, n - 2.0) * (@math.pow(a, n) - 1.0) -
      2.0 * n * @math.pow(a, 2.0 * (n - 1.0))
    ) /
    (self.q * @math.pow(@math.pow(a, n) - 1.0, 3.0))
  a1 * b + aa * b1 - n / self.q * (c1 * d + c * d1)
}

///|
priv struct GFunctionExactYield {
  delta : Double
  accruals : Array[Double]
}

///|
fn GFunctionExactYield::new(
  coupon : &@coupons_swaps.CmsCoupon,
) -> Self raise @base.QlError {
  let swap = @coupons_swaps.SwapIndex::underlying_vanilla_swap(
    @coupons_swaps.CmsCoupon::swapIndex(coupon),
    @coupons_swaps.FloatingRateCoupon::fixingDate(coupon),
  )
  let index = @coupons_swaps.CmsCoupon::swapIndex(coupon)
  let curve = @coupons_swaps.SwapIndex::forwardingTermStructure(index).get()
  let dc = @indexes.InterestRateIndex::day_counter(index)
  let start_time = dc.year_fraction(
    @curvebase.TermStructure::reference_date(curve),
    @swapbase.FixedVsFloatingSwap::fixed_schedule(swap).start_date(),
  )
  let first_time = dc.year_fraction(
    @curvebase.TermStructure::reference_date(curve),
    @swapbase.FixedVsFloatingSwap::fixed_schedule(swap).date(1),
  )
  let payment_time = dc.year_fraction(
    @curvebase.TermStructure::reference_date(curve),
    @observe.Event::date(coupon),
  )
  let delta = (payment_time - start_time) / (first_time - start_time)
  let leg = @swapbase.FixedVsFloatingSwap::fixed_leg(swap)
  let accruals = Array::new(capacity=leg.length())
  for cashflow in leg {
    let coupon = match @core.CashFlow::as_coupon(cashflow) {
      Some(value) => value
      None => @base.ql_fail("GFunctionExactYield: fixed leg coupon expected")
    }
    accruals.push(@core.Coupon::accrual_period(coupon))
  }
  { delta, accruals, }
}

///|
impl GFunction for GFunctionExactYield with fn value(self, x) {
  let mut product = 1.0
  for accrual in self.accruals {
    product *= 1.0 / (1.0 + accrual * x)
  }
  x * @math.pow(1.0 + self.accruals[0] * x, -self.delta) / (1.0 - product)
}

///|
impl GFunction for GFunctionExactYield with fn firstDerivative(self, x) {
  let mut c = -1.0
  let mut der_c = 0.0
  let b = self.accruals.map(accrual => 1.0 / (1.0 + accrual * x))
  for i in 0..<self.accruals.length() {
    c *= b[i]
    der_c += self.accruals[i] * b[i]
  }
  c = 1.0 / (c + 1.0)
  der_c *= c - c * c
  -self.delta * self.accruals[0] * @math.pow(b[0], self.delta + 1.0) * x * c +
  @math.pow(b[0], self.delta) * c +
  @math.pow(b[0], self.delta) * x * der_c
}

///|
impl GFunction for GFunctionExactYield with fn secondDerivative(self, x) {
  let mut c = -1.0
  let mut sum = 0.0
  let mut sum_square = 0.0
  let b = self.accruals.map(accrual => 1.0 / (1.0 + accrual * x))
  for i in 0..<self.accruals.length() {
    c *= b[i]
    let v = self.accruals[i] * b[i]
    sum += v
    sum_square += v * v
  }
  c = 1.0 / (c + 1.0)
  let der_c = sum * (c - c * c)
  (
    -self.delta * self.accruals[0] * @math.pow(b[0], self.delta + 1.0) * c +
    @math.pow(b[0], self.delta) * der_c
  ) *
  (-self.delta * self.accruals[0] * b[0] * x + 1.0 + x * (1.0 - c) * sum) +
  @math.pow(b[0], self.delta) *
  c *
  (
    self.delta * @math.pow(self.accruals[0] * b[0], 2.0) * x -
    self.delta * self.accruals[0] * b[0] -
    x * der_c * sum +
    (1.0 - c) * sum -
    x * (1.0 - c) * sum_square
  )
}

///|
priv struct GFunctionWithShifts {
  swap_start_time : Double
  shaped_payment_time : Double
  shaped_swap_payment_times : Array[Double]
  accruals : Array[Double]
  swap_payment_discounts : Array[Double]
  discount_at_start : Double
  discount_ratio : Double
  swap_rate_value : Double
  mean_reversion : @observe.Handle[&@quotes.Quote]
  mut calibrated_shift : Double
  mut tmp_swap_rate : Double
  mut calibration_swap_rate : Double
  mut calibration_derivative : Double
}

///|
fn GFunctionWithShifts::new(
  coupon : &@coupons_swaps.CmsCoupon,
  mean_reversion : @observe.Handle[&@quotes.Quote],
) -> Self raise @base.QlError {
  let index = @coupons_swaps.CmsCoupon::swapIndex(coupon)
  let swap = @coupons_swaps.SwapIndex::underlying_vanilla_swap(
    index,
    @coupons_swaps.FloatingRateCoupon::fixingDate(coupon),
  )
  let swap_rate_value = @base.ql_wrap(() => {
    @swapbase.FixedVsFloatingSwap::fair_rate(swap)
  })
  let schedule = @swapbase.FixedVsFloatingSwap::fixed_schedule(swap)
  let rate_curve = @coupons_swaps.SwapIndex::forwardingTermStructure(index).get()
  let day_counter = @indexes.InterestRateIndex::day_counter(index)
  let swap_start_time = day_counter.year_fraction(
    @curvebase.TermStructure::reference_date(rate_curve),
    schedule.start_date(),
  )
  let discount_at_start = @yield.YieldTermStructure::discount(
    rate_curve,
    schedule.start_date(),
  )
  let payment_time = day_counter.year_fraction(
    @curvebase.TermStructure::reference_date(rate_curve),
    @observe.Event::date(coupon),
  )
  let shaped_payment_time = GFunctionWithShifts::shape_time(
    payment_time,
    swap_start_time,
    @quotes.Quote::value(mean_reversion.get()),
  )
  let leg = @swapbase.FixedVsFloatingSwap::fixed_leg(swap)
  let accruals = Array::new(capacity=leg.length())
  let shaped_times = Array::new(capacity=leg.length())
  let discounts = Array::new(capacity=leg.length())
  for cashflow in leg {
    let coupon = match @core.CashFlow::as_coupon(cashflow) {
      Some(value) => value
      None => @base.ql_fail("GFunctionWithShifts: fixed leg coupon expected")
    }
    let payment_date = @observe.Event::date(cashflow)
    let payment_time = day_counter.year_fraction(
      @curvebase.TermStructure::reference_date(rate_curve),
      payment_date,
    )
    accruals.push(@core.Coupon::accrual_period(coupon))
    shaped_times.push(
      GFunctionWithShifts::shape_time(
        payment_time,
        swap_start_time,
        @quotes.Quote::value(mean_reversion.get()),
      ),
    )
    discounts.push(
      @yield.YieldTermStructure::discount(rate_curve, payment_date),
    )
  }
  let discount_ratio = discounts[discounts.length() - 1] / discount_at_start
  {
    swap_start_time,
    shaped_payment_time,
    shaped_swap_payment_times: shaped_times,
    accruals,
    swap_payment_discounts: discounts,
    discount_at_start,
    discount_ratio,
    swap_rate_value,
    mean_reversion,
    calibrated_shift: 0.03,
    tmp_swap_rate: 10000000.0,
    calibration_swap_rate: swap_rate_value,
    calibration_derivative: 0.0,
  }
}

///|
fn GFunctionWithShifts::shape_time(
  time : Double,
  start_time : Double,
  mean_reversion : Double,
) -> Double {
  let x = time - start_time
  if mean_reversion > 0.0 {
    (1.0 - @math.exp(-mean_reversion * x)) / mean_reversion
  } else {
    x
  }
}

///|
fn GFunctionWithShifts::calibration_of_shift(
  self : GFunctionWithShifts,
  swap_rate : Double,
) -> Double raise @base.QlError {
  if swap_rate != self.tmp_swap_rate {
    let last = self.accruals.length() - 1
    let mut n = 0.0
    let mut d = 0.0
    for i in 0..<self.accruals.length() {
      n += self.accruals[i] * self.swap_payment_discounts[i]
      d += self.accruals[i] *
        self.swap_payment_discounts[i] *
        self.shaped_swap_payment_times[i]
    }
    n *= swap_rate
    d *= swap_rate
    n += self.accruals[last] * self.swap_payment_discounts[last] -
      self.discount_at_start
    d += self.accruals[last] *
      self.swap_payment_discounts[last] *
      self.shaped_swap_payment_times[last]
    self.calibration_swap_rate = swap_rate
    let solver = @solvers1d.Newton::new()
    solver.set_max_evaluations(1000)
    self.calibrated_shift = @base.ql_wrap(() => {
      @solvers1d.Newton::solve_with_bracket(
        solver,
        self,
        1.0e-14,
        (n / d).max(-19.8).min(19.8),
        -20.0,
        20.0,
      )
    })
    self.tmp_swap_rate = swap_rate
  }
  self.calibrated_shift
}

///|
impl @solvers1d.SolverFunction for GFunctionWithShifts with fn value(self, x) raise {
  let mut result = 0.0
  let mut derivative = 0.0
  for i in 0..<self.accruals.length() {
    let term = self.accruals[i] *
      self.swap_payment_discounts[i] *
      @math.exp(-self.shaped_swap_payment_times[i] * x)
    result += term
    derivative -= self.shaped_swap_payment_times[i] * term
  }
  result *= self.calibration_swap_rate
  derivative *= self.calibration_swap_rate
  let last = self.accruals.length() - 1
  let last_term = self.swap_payment_discounts[last] *
    @math.exp(-self.shaped_swap_payment_times[last] * x)
  result += last_term - self.discount_at_start
  derivative -= self.shaped_swap_payment_times[last] * last_term
  self.calibration_derivative = derivative
  result
}

///|
impl @solvers1d.SolverFunction for GFunctionWithShifts with fn derivative(
  self,
  _x,
) raise {
  Some(self.calibration_derivative)
}

///|
fn GFunctionWithShifts::function_z(
  self : GFunctionWithShifts,
  x : Double,
) -> Double {
  let last = self.shaped_swap_payment_times.length() - 1
  @math.exp(-self.shaped_payment_time * x) /
  (
    1.0 -
    self.discount_ratio * @math.exp(-self.shaped_swap_payment_times[last] * x)
  )
}

///|
impl GFunction for GFunctionWithShifts with fn value(self, swap_rate) raise @base.QlError {
  let shift = GFunctionWithShifts::calibration_of_shift(self, swap_rate)
  swap_rate * GFunctionWithShifts::function_z(self, shift)
}

///|
fn GFunctionWithShifts::der_rs_der_x(
  self : GFunctionWithShifts,
  x : Double,
) -> Double raise @base.QlError {
  let last = self.accruals.length() - 1
  let mut denominator_root = 0.0
  let mut derivative_root = 0.0
  for i in 0..<self.accruals.length() {
    let term = self.accruals[i] *
      self.swap_payment_discounts[i] *
      @math.exp(-self.shaped_swap_payment_times[i] * x)
    denominator_root += term
    derivative_root -= self.shaped_swap_payment_times[i] * term
  }
  let denominator = denominator_root * denominator_root
  let last_discount = self.swap_payment_discounts[last] *
    @math.exp(-self.shaped_swap_payment_times[last] * x)
  let numerator = self.shaped_swap_payment_times[last] *
    last_discount *
    denominator_root -
    (self.discount_at_start - last_discount) * derivative_root
  @base.ql_require(
    denominator != 0.0,
    "GFunctionWithShifts::derRs_derX: denominator == 0",
  )
  numerator / denominator
}

///|
fn GFunctionWithShifts::der2_rs_der_x2(
  self : GFunctionWithShifts,
  x : Double,
) -> Double raise @base.QlError {
  let last = self.accruals.length() - 1
  let mut den = 0.0
  let mut der_den = 0.0
  let mut der2_den = 0.0
  for i in 0..<self.accruals.length() {
    let time = self.shaped_swap_payment_times[i]
    let term = self.accruals[i] *
      self.swap_payment_discounts[i] *
      @math.exp(-time * x)
    den += term
    der_den -= time * term
    der2_den += time * time * term
  }
  let last_time = self.shaped_swap_payment_times[last]
  let last_discount = self.swap_payment_discounts[last] *
    @math.exp(-last_time * x)
  let num_der_rs = last_time * last_discount * den -
    (self.discount_at_start - last_discount) * der_den
  let der_num_der_rs = -last_time * last_time * last_discount * den +
    last_time * last_discount * der_den -
    last_time * last_discount * der_den -
    (self.discount_at_start - last_discount) * der2_den
  let numerator = der_num_der_rs * den * den - num_der_rs * 2.0 * den * der_den
  let denominator = @math.pow(den, 4.0)
  @base.ql_require(
    denominator != 0.0,
    "GFunctionWithShifts::der2Rs_derX2: denominator == 0",
  )
  numerator / denominator
}

///|
fn GFunctionWithShifts::der_z_der_x(
  self : GFunctionWithShifts,
  x : Double,
) -> Double raise @base.QlError {
  let last = self.shaped_swap_payment_times.length() - 1
  let last_time = self.shaped_swap_payment_times[last]
  let den = 1.0 - self.discount_ratio * @math.exp(-last_time * x)
  let numerator = -self.shaped_payment_time *
    @math.exp(-self.shaped_payment_time * x) *
    den -
    last_time * @math.exp(-self.shaped_payment_time * x) * (1.0 - den)
  @base.ql_require(
    den != 0.0,
    "GFunctionWithShifts::derZ_derX: denominator == 0",
  )
  numerator / (den * den)
}

///|
fn GFunctionWithShifts::der2_z_der_x2(
  self : GFunctionWithShifts,
  x : Double,
) -> Double raise @base.QlError {
  let last = self.shaped_swap_payment_times.length() - 1
  let last_time = self.shaped_swap_payment_times[last]
  let exponential = @math.exp(-last_time * x)
  let den = 1.0 - self.discount_ratio * exponential
  let der_den = last_time * self.discount_ratio * exponential
  let numerator = -self.shaped_payment_time *
    @math.exp(-self.shaped_payment_time * x) *
    den -
    last_time * @math.exp(-self.shaped_payment_time * x) * (1.0 - den)
  let der_numerator = -self.shaped_payment_time *
    @math.exp(-self.shaped_payment_time * x) *
    (
      -self.shaped_payment_time +
      (
        self.shaped_payment_time * self.discount_ratio -
        last_time * self.discount_ratio
      ) *
      exponential
    ) -
    last_time *
    @math.exp(-self.shaped_payment_time * x) *
    (
      self.shaped_payment_time * self.discount_ratio -
      last_time * self.discount_ratio
    ) *
    exponential
  let result = der_numerator * den * den - numerator * 2.0 * den * der_den
  @base.ql_require(
    den != 0.0,
    "GFunctionWithShifts::der2Z_derX2: denominator == 0",
  )
  result / @math.pow(den, 4.0)
}

///|
impl GFunction for GFunctionWithShifts with fn firstDerivative(self, swap_rate) raise @base.QlError {
  let shift = GFunctionWithShifts::calibration_of_shift(self, swap_rate)
  GFunctionWithShifts::function_z(self, shift) +
  swap_rate *
  GFunctionWithShifts::der_z_der_x(self, shift) /
  GFunctionWithShifts::der_rs_der_x(self, shift)
}

///|
impl GFunction for GFunctionWithShifts with fn secondDerivative(self, swap_rate) raise @base.QlError {
  let shift = GFunctionWithShifts::calibration_of_shift(self, swap_rate)
  let der_rs = GFunctionWithShifts::der_rs_der_x(self, shift)
  2.0 * GFunctionWithShifts::der_z_der_x(self, shift) / der_rs +
  swap_rate *
  GFunctionWithShifts::der2_z_der_x2(self, shift) /
  (der_rs * der_rs) -
  swap_rate *
  GFunctionWithShifts::der_z_der_x(self, shift) *
  GFunctionWithShifts::der2_rs_der_x2(self, shift) /
  (der_rs * der_rs * der_rs)
}

///|
pub struct GFunctionFactory {}

///|
pub fn GFunctionFactory::newGFunctionStandard(
  q : Int32,
  delta : Double,
  swap_length : Int32,
) -> &GFunction {
  GFunctionStandard::new(q, delta, swap_length)
}

///|
pub fn GFunctionFactory::newGFunctionExactYield(
  coupon : &@coupons_swaps.CmsCoupon,
) -> &GFunction raise @base.QlError {
  GFunctionExactYield::new(coupon)
}

///|
pub fn GFunctionFactory::newGFunctionWithShifts(
  coupon : &@coupons_swaps.CmsCoupon,
  mean_reversion : @observe.Handle[&@quotes.Quote],
) -> &GFunction raise @base.QlError {
  GFunctionWithShifts::new(coupon, mean_reversion)
}

///|
pub(open) trait Function {
  fn call(Self, Double) -> Double raise @base.QlError
}

///|
pub struct ConundrumIntegrand {
  vanilla_option_pricer : &VanillaOptionPricer
  forward_value : Double
  annuity : Double
  fixing_date : @time.Date
  payment_date : @time.Date
  mut strike : Double
  option_type : @valuation.OptionType
  g_function : &GFunction
}

///|
pub fn ConundrumIntegrand::new(
  vanilla_option_pricer : &VanillaOptionPricer,
  _rate_curve : &@yield.YieldTermStructure,
  g_function : &GFunction,
  fixing_date : @time.Date,
  payment_date : @time.Date,
  annuity : Double,
  forward_value : Double,
  strike : Double,
  option_type : @valuation.OptionType,
) -> Self {
  {
    vanilla_option_pricer,
    forward_value,
    annuity,
    fixing_date,
    payment_date,
    strike,
    option_type,
    g_function,
  }
}

///|
pub fn ConundrumIntegrand::functionF(
  self : Self,
  x : Double,
) -> Double raise @base.QlError {
  let gx = GFunction::value(self.g_function, x)
  let gr = GFunction::value(self.g_function, self.forward_value)
  (x - self.strike) * (gx / gr - 1.0)
}

///|
pub fn ConundrumIntegrand::firstDerivativeOfF(
  self : Self,
  x : Double,
) -> Double raise @base.QlError {
  let gx = GFunction::value(self.g_function, x)
  let gr = GFunction::value(self.g_function, self.forward_value)
  let g1 = GFunction::firstDerivative(self.g_function, x)
  gx / gr - 1.0 + g1 / gr * (x - self.strike)
}

///|
pub fn ConundrumIntegrand::secondDerivativeOfF(
  self : Self,
  x : Double,
) -> Double raise @base.QlError {
  let gr = GFunction::value(self.g_function, self.forward_value)
  let g1 = GFunction::firstDerivative(self.g_function, x)
  let g2 = GFunction::secondDerivative(self.g_function, x)
  2.0 * g1 / gr + (x - self.strike) * g2 / gr
}

///|
pub fn ConundrumIntegrand::strike(self : Self) -> Double {
  self.strike
}

///|
pub fn ConundrumIntegrand::annuity(self : Self) -> Double {
  self.annuity
}

///|
pub fn ConundrumIntegrand::fixingDate(self : Self) -> @time.Date {
  self.fixing_date
}

///|
pub fn ConundrumIntegrand::setStrike(self : Self, strike : Double) -> Unit {
  self.strike = strike
}

///|
pub impl Function for ConundrumIntegrand with fn call(self, x) raise @base.QlError {
  let option = VanillaOptionPricer::call(
    self.vanilla_option_pricer,
    x,
    self.option_type,
    self.annuity,
  )
  option * ConundrumIntegrand::secondDerivativeOfF(self, x)
}

///|
pub struct HaganPricerBase {
  mut swaption_volatility : @observe.Handle[
    &@swaption.SwaptionVolatilityStructure,
  ]
  model_of_yield_curve : YieldCurveModel
  mut coupon : @coupons_swaps.CmsCouponBase?
  mut rate_curve : &@yield.YieldTermStructure?
  mut g_function : &GFunction?
  mut coupon_date : @time.Date
  mut fixing_date : @time.Date
  mut swap_rate_value : Double
  mut discount : Double
  mut annuity : Double
  mut gearing : Double
  mut spread : Double
  mut spread_leg_value : Double
  mut cutoff_for_caplet : Double
  mut cutoff_for_floorlet : Double
  mut mean_reversion : @observe.Handle[&@quotes.Quote]
  mut swap_tenor : @time.Period
  mut vanilla_option_pricer : &VanillaOptionPricer?
  node : @observe.Node
}

///|
pub fn HaganPricerBase::new(
  swaption_volatility : @observe.Handle[&@swaption.SwaptionVolatilityStructure],
  model_of_yield_curve : YieldCurveModel,
  mean_reversion : @observe.Handle[&@quotes.Quote],
) -> Self raise @base.QlError {
  let node = @observe.Node::new()
  node.register_with(@observe.Observable::node(swaption_volatility))
  node.register_with(@observe.Observable::node(mean_reversion))
  {
    swaption_volatility,
    model_of_yield_curve,
    coupon: None,
    rate_curve: None,
    g_function: None,
    coupon_date: @base.null(),
    fixing_date: @base.null(),
    swap_rate_value: @base.null(),
    discount: @base.null(),
    annuity: @base.null(),
    gearing: @base.null(),
    spread: @base.null(),
    spread_leg_value: @base.null(),
    cutoff_for_caplet: 2.0,
    cutoff_for_floorlet: 0.0,
    mean_reversion,
    swap_tenor: @time.Period::new(0, @time.Days),
    vanilla_option_pricer: None,
    node,
  }
}

///|
pub(open) trait HaganPricer: @coupons_swaps.CmsCouponPricer + @coupons_swaps.MeanRevertingPricer {
  fn hagan_base(Self) -> HaganPricerBase
  fn optionletPrice(Self, @valuation.OptionType, Double) -> Double raise @base.QlError
}

///|
pub fn HaganPricerBase::meanReversion_checked(
  self : Self,
) -> Double raise @base.QlError {
  @quotes.Quote::value(self.mean_reversion.get())
}

///|
pub impl @coupons_swaps.MeanRevertingPricer for HaganPricerBase with fn meanReversion(
  self,
) {
  HaganPricerBase::meanReversion_checked(self) catch {
    error => abort(error.message())
  }
}

///|
pub impl @coupons_swaps.MeanRevertingPricer for HaganPricerBase with fn setMeanReversion(
  self,
  mean_reversion,
) raise @base.QlError {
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
fn HaganPricerBase::swaption_volatility(
  self : Self,
) -> @observe.Handle[&@swaption.SwaptionVolatilityStructure] {
  self.swaption_volatility
}

///|
fn HaganPricerBase::set_swaption_volatility(
  self : Self,
  volatility : @observe.Handle[&@swaption.SwaptionVolatilityStructure],
) -> Unit raise @base.QlError {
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
pub fn HaganPricerBase::initialize(
  self : Self,
  floating_coupon : &@coupons_swaps.FloatingRateCoupon,
) -> Unit raise @base.QlError {
  let coupon = match @coupons_swaps.as_cms_coupon(floating_coupon) {
    Some(value) => value
    None => @base.ql_fail("CMS coupon needed")
  }
  self.coupon = Some(coupon)
  self.gearing = @coupons_swaps.FloatingRateCoupon::gearing(coupon)
  self.spread = @coupons_swaps.FloatingRateCoupon::spread(coupon)
  let accrual = @core.Coupon::accrual_period(coupon)
  @base.ql_require(accrual != 0.0, "null accrual period")
  self.fixing_date = @coupons_swaps.FloatingRateCoupon::fixingDate(coupon)
  self.coupon_date = @observe.Event::date(coupon)
  let swap_index = @coupons_swaps.CmsCoupon::swapIndex(coupon)
  let discount_curve = @coupons_swaps.SwapIndex::discountingTermStructure(
    swap_index,
  )
  let rate_curve = if discount_curve.empty() {
    @coupons_swaps.SwapIndex::forwardingTermStructure(swap_index).get()
  } else {
    discount_curve.get()
  }
  self.rate_curve = Some(rate_curve)
  let today = @observe.Settings::current()
    .evaluation_date()
    .unwrap_or(@time.Date::todays_date())
  self.discount = if self.coupon_date > today {
    @yield.YieldTermStructure::discount(rate_curve, self.coupon_date)
  } else {
    1.0
  }
  self.spread_leg_value = self.spread * accrual * self.discount
  if self.fixing_date > today {
    self.swap_tenor = @indexes.InterestRateIndex::tenor(swap_index)
    let swap = @coupons_swaps.SwapIndex::underlying_vanilla_swap(
      swap_index,
      self.fixing_date,
    )
    self.swap_rate_value = @base.ql_wrap(() => {
      @swapbase.FixedVsFloatingSwap::fair_rate(swap)
    })
    self.annuity = @base.ql_wrap(() => {
        @swapbase.FixedVsFloatingSwap::fixed_leg_bps(swap)
      }).abs() /
      1.0e-4
    let q = @time.Period::frequency(
      @coupons_swaps.SwapIndex::fixedLegTenor(swap_index),
    ).to_int()
    let schedule = @swapbase.FixedVsFloatingSwap::fixed_schedule(swap)
    let dc = @indexes.InterestRateIndex::day_counter(swap_index)
    let start = dc.year_fraction(
      @curvebase.TermStructure::reference_date(rate_curve),
      @base.ql_wrap(() => @swapbase.Swap::start_date(swap)),
    )
    let first = dc.year_fraction(
      @curvebase.TermStructure::reference_date(rate_curve),
      schedule.date(1),
    )
    let payment = dc.year_fraction(
      @curvebase.TermStructure::reference_date(rate_curve),
      self.coupon_date,
    )
    let delta = (payment - start) / (first - start)
    self.g_function = Some(
      match self.model_of_yield_curve {
        Standard =>
          GFunctionFactory::newGFunctionStandard(
            q,
            delta,
            @time.Period::length(self.swap_tenor),
          )
        ExactYield => GFunctionFactory::newGFunctionExactYield(coupon)
        ParallelShifts => {
          let mean_reversion = @quotes.make_quote_handle(0.0)
          GFunctionFactory::newGFunctionWithShifts(coupon, mean_reversion)
        }
        NonParallelShifts =>
          GFunctionFactory::newGFunctionWithShifts(coupon, self.mean_reversion)
      },
    )
    let volatility = HaganPricerBase::swaption_volatility(self).get()
    self.vanilla_option_pricer = Some(
      MarketQuotedOptionPricer::new(
        self.swap_rate_value,
        self.fixing_date,
        self.swap_tenor,
        volatility,
      ),
    )
  }
}

///|
fn hagan_caplet_price(
  base : HaganPricerBase,
  optionlet_price : (@valuation.OptionType, Double) -> Double raise @base.QlError,
  effective_cap : Double,
) -> Double raise @base.QlError {
  let coupon = match base.coupon {
    Some(value) => value
    None => @base.ql_fail("pricer not initialized")
  }
  let today = @observe.Settings::current()
    .evaluation_date()
    .unwrap_or(@time.Date::todays_date())
  if base.fixing_date <= today {
    let fixing = @indexes.InterestRateIndex::fixing(
      @coupons_swaps.CmsCoupon::swapIndex(coupon),
      base.fixing_date,
    )
    base.gearing *
    (fixing - effective_cap).max(0.0) *
    (@core.Coupon::accrual_period(coupon) * base.discount)
  } else {
    let vol = HaganPricerBase::swaption_volatility(base).get()
    let price = if @swaption.SwaptionVolatilityStructure::volatility_type(vol) ==
      @volatility.ShiftedLognormal {
      if effective_cap < base.cutoff_for_caplet {
        optionlet_price(@valuation.Call, effective_cap.max(1.0e-10))
      } else {
        0.0
      }
    } else {
      optionlet_price(@valuation.Call, effective_cap)
    }
    base.gearing * price
  }
}

///|
fn hagan_floorlet_price(
  base : HaganPricerBase,
  optionlet_price : (@valuation.OptionType, Double) -> Double raise @base.QlError,
  effective_floor : Double,
) -> Double raise @base.QlError {
  let coupon = match base.coupon {
    Some(value) => value
    None => @base.ql_fail("pricer not initialized")
  }
  let today = @observe.Settings::current()
    .evaluation_date()
    .unwrap_or(@time.Date::todays_date())
  if base.fixing_date <= today {
    let fixing = @indexes.InterestRateIndex::fixing(
      @coupons_swaps.CmsCoupon::swapIndex(coupon),
      base.fixing_date,
    )
    base.gearing *
    (effective_floor - fixing).max(0.0) *
    (@core.Coupon::accrual_period(coupon) * base.discount)
  } else {
    let vol = HaganPricerBase::swaption_volatility(base).get()
    let price = if @swaption.SwaptionVolatilityStructure::volatility_type(vol) ==
      @volatility.ShiftedLognormal {
      if effective_floor > base.cutoff_for_floorlet {
        optionlet_price(@valuation.Put, effective_floor.max(1.0e-10))
      } else {
        0.0
      }
    } else {
      optionlet_price(@valuation.Put, effective_floor)
    }
    base.gearing * price
  }
}

///|
fn hagan_caplet_rate(
  base : HaganPricerBase,
  optionlet_price : (@valuation.OptionType, Double) -> Double raise @base.QlError,
  strike : Double,
) -> Double raise @base.QlError {
  let coupon = match base.coupon {
    Some(value) => value
    None => @base.ql_fail("pricer not initialized")
  }
  hagan_caplet_price(base, optionlet_price, strike) /
  (@core.Coupon::accrual_period(coupon) * base.discount)
}

///|
fn hagan_floorlet_rate(
  base : HaganPricerBase,
  optionlet_price : (@valuation.OptionType, Double) -> Double raise @base.QlError,
  strike : Double,
) -> Double raise @base.QlError {
  let coupon = match base.coupon {
    Some(value) => value
    None => @base.ql_fail("pricer not initialized")
  }
  hagan_floorlet_price(base, optionlet_price, strike) /
  (@core.Coupon::accrual_period(coupon) * base.discount)
}

///|
pub struct AnalyticHaganPricer {
  base : HaganPricerBase
}

///|
pub fn AnalyticHaganPricer::new(
  swaption_volatility : @observe.Handle[&@swaption.SwaptionVolatilityStructure],
  model : YieldCurveModel,
  mean_reversion : @observe.Handle[&@quotes.Quote],
) -> Self raise @base.QlError {
  { base: HaganPricerBase::new(swaption_volatility, model, mean_reversion), }
}

///|
pub impl @observe.Observable for AnalyticHaganPricer with fn node(self) {
  self.base.node
}

///|
pub impl @coupons_swaps.CmsCouponPricer for AnalyticHaganPricer with fn swaptionVolatility(
  self,
) {
  HaganPricerBase::swaption_volatility(self.base)
}

///|
pub impl @coupons_swaps.CmsCouponPricer for AnalyticHaganPricer with fn setSwaptionVolatility(
  self,
  volatility,
) raise @base.QlError {
  HaganPricerBase::set_swaption_volatility(self.base, volatility)
}

///|
pub impl @coupons_swaps.MeanRevertingPricer for AnalyticHaganPricer with fn meanReversion(
  self,
) {
  @coupons_swaps.MeanRevertingPricer::meanReversion(self.base)
}

///|
pub impl @coupons_swaps.MeanRevertingPricer for AnalyticHaganPricer with fn setMeanReversion(
  self,
  mean_reversion,
) raise @base.QlError {
  @coupons_swaps.MeanRevertingPricer::setMeanReversion(
    self.base,
    mean_reversion,
  )
}

///|
pub impl HaganPricer for AnalyticHaganPricer with fn hagan_base(self) {
  self.base
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for AnalyticHaganPricer with fn initialize(
  self,
  coupon,
) raise @base.QlError {
  HaganPricerBase::initialize(self.base, coupon)
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for AnalyticHaganPricer with fn as_cms_pricer(
  self,
) {
  Some(self)
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for AnalyticHaganPricer with fn as_mean_reverting_pricer(
  self,
) {
  Some(self)
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for AnalyticHaganPricer with fn swapletRate(
  self,
) raise @base.QlError {
  let coupon = match self.base.coupon {
    Some(value) => value
    None => @base.ql_fail("pricer not initialized")
  }
  @coupons_swaps.FloatingRateCouponPricer::swapletPrice(self) /
  (@core.Coupon::accrual_period(coupon) * self.base.discount)
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for AnalyticHaganPricer with fn capletPrice(
  self,
  strike,
) raise @base.QlError {
  hagan_caplet_price(
    self.base,
    (option_type, value) => {
      HaganPricer::optionletPrice(self, option_type, value)
    },
    strike,
  )
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for AnalyticHaganPricer with fn capletRate(
  self,
  strike,
) raise @base.QlError {
  hagan_caplet_rate(
    self.base,
    (option_type, value) => {
      HaganPricer::optionletPrice(self, option_type, value)
    },
    strike,
  )
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for AnalyticHaganPricer with fn floorletPrice(
  self,
  strike,
) raise @base.QlError {
  hagan_floorlet_price(
    self.base,
    (option_type, value) => {
      HaganPricer::optionletPrice(self, option_type, value)
    },
    strike,
  )
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for AnalyticHaganPricer with fn floorletRate(
  self,
  strike,
) raise @base.QlError {
  hagan_floorlet_rate(
    self.base,
    (option_type, value) => {
      HaganPricer::optionletPrice(self, option_type, value)
    },
    strike,
  )
}

///|
pub impl HaganPricer for AnalyticHaganPricer with fn optionletPrice(
  self,
  option_type,
  strike,
) raise @base.QlError {
  let variance = @swaption.SwaptionVolatilityStructure::black_variance_date_tenor(
    @coupons_swaps.CmsCouponPricer::swaptionVolatility(self).get(),
    self.base.fixing_date,
    self.base.swap_tenor,
    self.base.swap_rate_value,
  )
  let g = match self.base.g_function {
    Some(value) => value
    None => @base.ql_fail("pricer not initialized")
  }
  let derivative = GFunction::firstDerivative(g, self.base.swap_rate_value)
  let option_pricer = match self.base.vanilla_option_pricer {
    Some(value) => value
    None => @base.ql_fail("pricer not initialized")
  }
  let annuity = self.base.annuity
  let mut price = self.base.discount /
    annuity *
    VanillaOptionPricer::call(option_pricer, strike, option_type, annuity)
  let sign = match option_type {
    @valuation.Call => 1.0
    @valuation.Put => -1.0
  }
  let vol = @coupons_swaps.CmsCouponPricer::swaptionVolatility(self).get()
  if @swaption.SwaptionVolatilityStructure::volatility_type(vol) ==
    @volatility.ShiftedLognormal {
    let root_variance = variance.sqrt()
    let ln_ratio = @math.ln(self.base.swap_rate_value / strike)
    let d32 = (ln_ratio + 1.5 * variance) / root_variance
    let d12 = (ln_ratio + 0.5 * variance) / root_variance
    let dminus12 = (ln_ratio - 0.5 * variance) / root_variance
    let normal = @distributions.CumulativeNormalDistribution::new()
    let n32 = normal.evaluate(sign * d32)
    let n12 = normal.evaluate(sign * d12)
    let nminus12 = normal.evaluate(sign * dminus12)
    price += sign *
      derivative *
      annuity *
      self.base.swap_rate_value *
      (
        self.base.swap_rate_value * @math.exp(variance) * n32 -
        (self.base.swap_rate_value + strike) * n12 +
        strike * nminus12
      )
  } else {
    let d = (self.base.swap_rate_value - strike) / variance.sqrt()
    let n = @distributions.CumulativeNormalDistribution::new().evaluate(
      sign * d,
    )
    price += sign * derivative * annuity * variance * n
  }
  let coupon = match self.base.coupon {
    Some(value) => value
    None => @base.ql_fail("pricer not initialized")
  }
  price * @core.Coupon::accrual_period(coupon)
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for AnalyticHaganPricer with fn swapletPrice(
  self,
) raise @base.QlError {
  let coupon = match self.base.coupon {
    Some(value) => value
    None => @base.ql_fail("pricer not initialized")
  }
  let today = @observe.Settings::current()
    .evaluation_date()
    .unwrap_or(@time.Date::todays_date())
  if self.base.fixing_date <= today {
    let fixing = @indexes.InterestRateIndex::fixing(
      @coupons_swaps.CmsCoupon::swapIndex(coupon),
      self.base.fixing_date,
    )
    (self.base.gearing * fixing + self.base.spread) *
    (@core.Coupon::accrual_period(coupon) * self.base.discount)
  } else {
    let variance = @swaption.SwaptionVolatilityStructure::black_variance_date_tenor(
      @coupons_swaps.CmsCouponPricer::swaptionVolatility(self).get(),
      self.base.fixing_date,
      self.base.swap_tenor,
      self.base.swap_rate_value,
    )
    let g = match self.base.g_function {
      Some(value) => value
      None => @base.ql_fail("pricer not initialized")
    }
    let derivative = GFunction::firstDerivative(g, self.base.swap_rate_value)
    let vol = @coupons_swaps.CmsCouponPricer::swaptionVolatility(self).get()
    let convexity = if @swaption.SwaptionVolatilityStructure::volatility_type(
        vol,
      ) ==
      @volatility.ShiftedLognormal {
      derivative *
      self.base.annuity *
      self.base.swap_rate_value *
      self.base.swap_rate_value *
      (@math.exp(variance) - 1.0)
    } else {
      derivative * self.base.annuity * variance
    }
    let price = self.base.discount * self.base.swap_rate_value + convexity
    (self.base.gearing * price + self.base.spread * self.base.discount) *
    @core.Coupon::accrual_period(coupon)
  }
}

///|
pub struct NumericHaganPricer {
  base : HaganPricerBase
  mut lower_limit : Double
  mut std_deviations_for_lower_limit : Double
  mut upper_limit : Double
  mut std_deviations_for_upper_limit : Double
  precision : Double
  hard_upper_limit : Double
}

///|
pub fn NumericHaganPricer::new(
  swaption_volatility : @observe.Handle[&@swaption.SwaptionVolatilityStructure],
  model : YieldCurveModel,
  mean_reversion : @observe.Handle[&@quotes.Quote],
  lower_limit~ : Double = 0.0,
  upper_limit~ : Double = 1.0,
  precision~ : Double = 1.0e-6,
  hard_upper_limit~ : Double = @base.QL_MAX_REAL,
) -> Self raise @base.QlError {
  {
    base: HaganPricerBase::new(swaption_volatility, model, mean_reversion),
    lower_limit,
    std_deviations_for_lower_limit: 0.0,
    upper_limit,
    std_deviations_for_upper_limit: 0.0,
    precision,
    hard_upper_limit,
  }
}

///|
pub fn NumericHaganPricer::upperLimit(self : Self) -> Double {
  self.upper_limit
}

///|
pub fn NumericHaganPricer::lowerLimit(self : Self) -> Double {
  self.lower_limit
}

///|
pub fn NumericHaganPricer::stdDeviations(self : Self) -> Double {
  self.std_deviations_for_upper_limit
}

///|
pub impl @observe.Observable for NumericHaganPricer with fn node(self) {
  self.base.node
}

///|
pub impl @coupons_swaps.CmsCouponPricer for NumericHaganPricer with fn swaptionVolatility(
  self,
) {
  HaganPricerBase::swaption_volatility(self.base)
}

///|
pub impl @coupons_swaps.CmsCouponPricer for NumericHaganPricer with fn setSwaptionVolatility(
  self,
  volatility,
) raise @base.QlError {
  HaganPricerBase::set_swaption_volatility(self.base, volatility)
}

///|
pub impl @coupons_swaps.MeanRevertingPricer for NumericHaganPricer with fn meanReversion(
  self,
) {
  @coupons_swaps.MeanRevertingPricer::meanReversion(self.base)
}

///|
pub impl @coupons_swaps.MeanRevertingPricer for NumericHaganPricer with fn setMeanReversion(
  self,
  mean_reversion,
) raise @base.QlError {
  @coupons_swaps.MeanRevertingPricer::setMeanReversion(
    self.base,
    mean_reversion,
  )
}

///|
pub impl HaganPricer for NumericHaganPricer with fn hagan_base(self) {
  self.base
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for NumericHaganPricer with fn initialize(
  self,
  coupon,
) raise @base.QlError {
  HaganPricerBase::initialize(self.base, coupon)
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for NumericHaganPricer with fn as_cms_pricer(
  self,
) {
  Some(self)
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for NumericHaganPricer with fn as_mean_reverting_pricer(
  self,
) {
  Some(self)
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for NumericHaganPricer with fn swapletRate(
  self,
) raise @base.QlError {
  let coupon = match self.base.coupon {
    Some(value) => value
    None => @base.ql_fail("pricer not initialized")
  }
  @coupons_swaps.FloatingRateCouponPricer::swapletPrice(self) /
  (@core.Coupon::accrual_period(coupon) * self.base.discount)
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for NumericHaganPricer with fn capletPrice(
  self,
  strike,
) raise @base.QlError {
  hagan_caplet_price(
    self.base,
    (option_type, value) => {
      HaganPricer::optionletPrice(self, option_type, value)
    },
    strike,
  )
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for NumericHaganPricer with fn capletRate(
  self,
  strike,
) raise @base.QlError {
  hagan_caplet_rate(
    self.base,
    (option_type, value) => {
      HaganPricer::optionletPrice(self, option_type, value)
    },
    strike,
  )
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for NumericHaganPricer with fn floorletPrice(
  self,
  strike,
) raise @base.QlError {
  hagan_floorlet_price(
    self.base,
    (option_type, value) => {
      HaganPricer::optionletPrice(self, option_type, value)
    },
    strike,
  )
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for NumericHaganPricer with fn floorletRate(
  self,
  strike,
) raise @base.QlError {
  hagan_floorlet_rate(
    self.base,
    (option_type, value) => {
      HaganPricer::optionletPrice(self, option_type, value)
    },
    strike,
  )
}

///|
pub impl HaganPricer for NumericHaganPricer with fn optionletPrice(
  self,
  option_type,
  strike,
) raise @base.QlError {
  let option_pricer = match self.base.vanilla_option_pricer {
    Some(value) => value
    None => @base.ql_fail("pricer not initialized")
  }
  let rate_curve = match self.base.rate_curve {
    Some(value) => value
    None => @base.ql_fail("pricer not initialized")
  }
  let g_function = match self.base.g_function {
    Some(value) => value
    None => @base.ql_fail("pricer not initialized")
  }
  let integrand = ConundrumIntegrand::new(
    option_pricer,
    rate_curve,
    g_function,
    self.base.fixing_date,
    self.base.coupon_date,
    self.base.annuity,
    self.base.swap_rate_value,
    strike,
    option_type,
  )
  self.std_deviations_for_upper_limit = 8.0
  self.std_deviations_for_lower_limit = 8.0
  let integral = match option_type {
    @valuation.Call => {
      self.upper_limit = NumericHaganPricer::resetUpperLimit(
        self,
        self.std_deviations_for_upper_limit,
      )
      NumericHaganPricer::integrate(self, strike, self.upper_limit, integrand)
    }
    @valuation.Put => {
      self.lower_limit = NumericHaganPricer::resetLowerLimit(
        self,
        self.std_deviations_for_lower_limit,
      )
      NumericHaganPricer::integrate(
        self,
        strike.min(self.lower_limit),
        strike,
        integrand,
      )
    }
  }
  let derivative = ConundrumIntegrand::firstDerivativeOfF(integrand, strike)
  let swaption_price = VanillaOptionPricer::call(
    option_pricer,
    strike,
    option_type,
    self.base.annuity,
  )
  let sign = match option_type {
    @valuation.Call => 1.0
    @valuation.Put => -1.0
  }
  let coupon = match self.base.coupon {
    Some(value) => value
    None => @base.ql_fail("pricer not initialized")
  }
  @core.Coupon::accrual_period(coupon) *
  (self.base.discount / self.base.annuity) *
  ((1.0 + derivative) * swaption_price + sign * integral)
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for NumericHaganPricer with fn swapletPrice(
  self,
) raise @base.QlError {
  let coupon = match self.base.coupon {
    Some(value) => value
    None => @base.ql_fail("pricer not initialized")
  }
  let today = @observe.Settings::current()
    .evaluation_date()
    .unwrap_or(@time.Date::todays_date())
  if self.base.fixing_date <= today {
    let fixing = @indexes.InterestRateIndex::fixing(
      @coupons_swaps.CmsCoupon::swapIndex(coupon),
      self.base.fixing_date,
    )
    (self.base.gearing * fixing + self.base.spread) *
    (@core.Coupon::accrual_period(coupon) * self.base.discount)
  } else {
    let caplet = HaganPricer::optionletPrice(
      self,
      @valuation.Call,
      self.base.swap_rate_value,
    )
    let floorlet = HaganPricer::optionletPrice(
      self,
      @valuation.Put,
      self.base.swap_rate_value,
    )
    self.base.gearing *
    (
      @core.Coupon::accrual_period(coupon) *
      self.base.discount *
      self.base.swap_rate_value +
      caplet -
      floorlet
    ) +
    self.base.spread_leg_value
  }
}

///|
pub fn NumericHaganPricer::resetUpperLimit(
  self : Self,
  std_deviations : Double,
) -> Double raise @base.QlError {
  let variance = @swaption.SwaptionVolatilityStructure::black_variance_date_tenor(
    @coupons_swaps.CmsCouponPricer::swaptionVolatility(self).get(),
    self.base.fixing_date,
    self.base.swap_tenor,
    self.base.swap_rate_value,
  )
  if @swaption.SwaptionVolatilityStructure::volatility_type(
      @coupons_swaps.CmsCouponPricer::swaptionVolatility(self).get(),
    ) ==
    @volatility.ShiftedLognormal {
    self.base.swap_rate_value * @math.exp(std_deviations * variance.sqrt())
  } else {
    self.base.swap_rate_value + std_deviations * variance.sqrt()
  }
}

///|
pub fn NumericHaganPricer::resetLowerLimit(
  self : Self,
  std_deviations : Double,
) -> Double raise @base.QlError {
  let variance = @swaption.SwaptionVolatilityStructure::black_variance_date_tenor(
    @coupons_swaps.CmsCouponPricer::swaptionVolatility(self).get(),
    self.base.fixing_date,
    self.base.swap_tenor,
    self.base.swap_rate_value,
  )
  if @swaption.SwaptionVolatilityStructure::volatility_type(
      @coupons_swaps.CmsCouponPricer::swaptionVolatility(self).get(),
    ) ==
    @volatility.ShiftedLognormal {
    self.lower_limit
  } else {
    self.base.swap_rate_value - std_deviations * variance.sqrt()
  }
}

///|
pub fn NumericHaganPricer::integrate(
  self : Self,
  a : Double,
  b : Double,
  integrand : ConundrumIntegrand,
) -> Double raise @base.QlError {
  if a > 0.0 {
    let mut upper = 2.0 * a
    while Function::call(integrand, upper) > self.precision {
      upper *= 2.0
    }
    if b > a {
      upper = upper.min(b)
    }
    upper = upper.max(a).min(self.hard_upper_limit)
    let integrator = @integrals.GaussKronrodNonAdaptive::new(
      self.precision,
      1000000,
      1.0,
    )
    if upper > 2.0 * a {
      @base.ql_wrap(() => {
        @integrals.Integrator::call(
          integrator,
          x => {
            let width = upper - a
            let temp = width * x * x
            let y = a + x * temp
            Function::call(integrand, y) * 3.0 * temp
          },
          0.0,
          1.0,
        )
      })
    } else {
      @base.ql_wrap(() => {
        @integrals.Integrator::call(
          integrator,
          x => Function::call(integrand, x),
          a,
          upper,
        )
      })
    }
  } else {
    let end = b.max(a).min(self.hard_upper_limit)
    let vol = @coupons_swaps.CmsCouponPricer::swaptionVolatility(self).get()
    if @swaption.SwaptionVolatilityStructure::volatility_type(vol) ==
      @volatility.ShiftedLognormal {
      let integrator = @integrals.GaussKronrodAdaptive::new(
        self.precision,
        max_function_evaluations=100000,
      )
      @base.ql_wrap(() => {
        @integrals.Integrator::call(
          integrator,
          x => Function::call(integrand, x),
          a,
          end,
        )
      })
    } else {
      let integrator = @integrals.GaussKronrodNonAdaptive::new(
        self.precision,
        100000,
        1.0,
      )
      @base.ql_wrap(() => {
        @integrals.Integrator::call(
          integrator,
          x => Function::call(integrand, x),
          a,
          end,
        )
      })
    }
  }
}

///|
pub fn NumericHaganPricer::refineIntegration(
  self : Self,
  integral_value : Double,
  integrand : ConundrumIntegrand,
) -> Double raise @base.QlError {
  let mut integral = integral_value
  let mut percent_diff = 1000.0
  while percent_diff.abs() < 0.0001 {
    self.std_deviations_for_upper_limit += 1.0
    let lower = self.upper_limit
    self.upper_limit = NumericHaganPricer::resetUpperLimit(
      self,
      self.std_deviations_for_upper_limit,
    )
    let diff = NumericHaganPricer::integrate(
      self,
      lower,
      self.upper_limit,
      integrand,
    )
    percent_diff = diff / integral
    integral += diff
  }
  integral
}
