// Ported from QuantLib v1.44 ql/pricingengines/swaption/basketgeneratingengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/swaption/basketgeneratingengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013 Peter Caspers
// Copyright (C) 2013, 2015 Peter Caspers

///|
#derive(Eq)
pub(all) enum CalibrationBasketType {
  Naive
  MaturityStrikeByDeltaGamma
}

///|
/// State shared by basket-generating engines. QuantLib exposes the constructors
/// to derived classes (K0016).
pub struct BasketGeneratingEngineBase {
  priv model : @observe.Handle[&@gaussian.Gaussian1dModel]
  priv oas : @observe.Handle[&@quotes.Quote]
  priv discount_curve : @observe.Handle[&@yield.YieldTermStructure]
}

///|
pub fn BasketGeneratingEngineBase::new(
  model : &@gaussian.Gaussian1dModel,
  oas : @observe.Handle[&@quotes.Quote],
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  let handle = @observe.Handle::new(model => @observe.Observable::node(model))
  handle.link_to(Some(model))
  BasketGeneratingEngineBase::with_handle(handle, oas, discount_curve)
}

///|
pub fn BasketGeneratingEngineBase::with_handle(
  model : @observe.Handle[&@gaussian.Gaussian1dModel],
  oas : @observe.Handle[&@quotes.Quote],
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
) -> Self {
  { model, oas, discount_curve, }
}

///|
/// Engines that can generate a swaption calibration basket. The underlying
/// methods correspond to the protected QuantLib hooks.
pub(open) trait BasketGeneratingEngine {
  fn basket_generating_engine_base(Self) -> BasketGeneratingEngineBase
  fn underlying_npv(Self, @time.Date, Double) -> Double raise
  fn underlying_type(Self) -> @swapbase.SwapType raise
  fn underlying_last_date(Self) -> @time.Date raise
  // Initial nominal, maturity in years, and rate.
  fn initial_guess(Self, @time.Date) -> @linear_algebra.QlArray raise
}

///|
let basket_generating_engine_slot : Ref[&BasketGeneratingEngine?] = Ref(None)

///|
/// Recovers a basket-generating engine published by an abstract pricing engine.
/// This follows the cross-package conversion pattern approved by D0406 and K0056.
pub fn as_basket_generating_engine(
  engine : &@valuation.AbstractPricingEngine,
) -> &BasketGeneratingEngine? {
  basket_generating_engine_slot.val = None
  @valuation.AbstractPricingEngine::publish_self(engine)
  let result = basket_generating_engine_slot.val
  basket_generating_engine_slot.val = None
  result
}

///|
/// Publishes an engine that also implements BasketGeneratingEngine (D0406, K0056).
pub fn publish_basket_generating_engine(
  engine : &BasketGeneratingEngine,
) -> Unit {
  basket_generating_engine_slot.val = Some(engine)
}

///|
fn bound_basket_generating_engine(
  instrument : &@valuation.Instrument,
) -> &BasketGeneratingEngine raise @base.QlError {
  guard @valuation.Instrument::pricing_engine(instrument)
    is Some(pricing_engine) &&
    as_basket_generating_engine(pricing_engine) is Some(basket_engine) else {
    @base.ql_fail("engine is not a basket generating engine")
  }
  basket_engine
}

///|
/// Builds one calibration helper for each exercise date after the evaluation
/// date. The calibration engine must use curves consistent with the index and
/// the volatility surface.
pub fn &BasketGeneratingEngine::calibration_basket(
  self : &BasketGeneratingEngine,
  exercise : &@valuation.Exercise,
  standard_swap_base : &@coupons_swaps.SwapIndex,
  swaption_volatility : &@swaption.SwaptionVolatilityStructure,
  basket_type~ : CalibrationBasketType = MaturityStrikeByDeltaGamma,
) -> Array[&@models.BlackCalibrationHelper] raise {
  @base.ql_require(
    !standard_swap_base.forwardingTermStructure().empty(),
    "standard swap base forwarding term structure must not be empty.",
  )
  @base.ql_require(
    !standard_swap_base.exogenousDiscount() ||
    !standard_swap_base.discountingTermStructure().empty(),
    "standard swap base discounting term structure must not be empty.",
  )

  let result : Array[&@models.BlackCalibrationHelper] = []
  let today = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
  let dates = exercise.dates()
  let first_alive = first_date_after(dates.to_owned(), today)
  // QuantLib basketgeneratingengine.cpp:58 casts the exercise once (K0053).
  let rebated_exercise = exercise.as_rebated_exercise()
  for index in first_alive..<dates.length() {
    let expiry = exercise.date_at(index)
    let (rebate, rebate_date) = match rebated_exercise {
      Some(rebated) =>
        (rebated.rebate(index), rebated.rebate_payment_date(index))
      None => (0.0, expiry)
    }
    let helper = match basket_type {
      Naive =>
        self.naive_basket_helper(
          expiry, standard_swap_base, swaption_volatility,
        )
      MaturityStrikeByDeltaGamma =>
        self.matched_basket_helper(
          expiry, standard_swap_base, swaption_volatility, rebate, rebate_date,
        )
    }
    result.push(helper)
  }
  result
}

///|
fn basket_ibor_index(
  index : &@coupons_swaps.SwapIndex,
) -> @indexes.IborIndex raise @base.QlError {
  match index.iborIndex() {
    Some(ibor) => ibor
    None =>
      match index.overnightIndex() {
        Some(overnight) => overnight.as_ibor_index()
        None => @base.ql_fail("standard swap base must have an Ibor index.")
      }
  }
}

///|
fn basket_helper_curve(
  index : &@coupons_swaps.SwapIndex,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  if index.exogenousDiscount() {
    index.discountingTermStructure()
  } else {
    index.forwardingTermStructure()
  }
}

///|
fn &BasketGeneratingEngine::naive_basket_helper(
  self : &BasketGeneratingEngine,
  expiry : @time.Date,
  index : &@coupons_swaps.SwapIndex,
  volatility : &@swaption.SwaptionVolatilityStructure,
) -> @calibrationhelpers.SwaptionHelper raise {
  let day_counter = @curvebase.TermStructure::day_counter(volatility)
  let start_date = @indexes.InterestRateIndex::value_date(index, expiry)
  let swap_length = day_counter.year_fraction(
    start_date,
    self.underlying_last_date(),
  )
  let months = swap_length * 12.0
  // std::lround rounds ties away from zero.
  let rounded_months = (months.abs() + 0.5).floor().to_int()
  let tenor = @time.Period::new(
    if months < 0.0 {
      -rounded_months
    } else {
      rounded_months
    },
    @time.Months,
  )
  let smile = volatility.smile_section_date_tenor(
    expiry,
    tenor,
    extrapolate=true,
  )
  let atm = smile.atm_level()
  let atm_vol = smile.volatility(if @base.is_null(atm) { 0.03 } else { atm })
  let shift = smile.shift()
  let end_date = self.underlying_last_date()
  let ibor = basket_ibor_index(index)
  @calibrationhelpers.SwaptionHelper::with_dates(
    expiry,
    end_date,
    @quotes.make_quote_handle(atm_vol),
    ibor,
    index.fixedLegTenor(),
    @indexes.InterestRateIndex::day_counter(index),
    @indexes.InterestRateIndex::day_counter(ibor),
    basket_helper_curve(index),
    volatility_type=volatility.volatility_type(),
    shift~,
  )
}

///|
priv struct BasketMatchHelper {
  swap_type : @swapbase.SwapType
  model : &@gaussian.Gaussian1dModel
  index : &@coupons_swaps.SwapIndex
  expiry : @time.Date
  max_maturity : Double
  npv : Double
  delta : Double
  gamma : Double
  h : Double
}

///|
fn BasketMatchHelper::swap_npv(
  self : Self,
  swap : @coupons_swaps.VanillaSwap,
  fixed_rate : Double,
  nominal : Double,
  y : Double,
  direction : Double,
) -> Double raise {
  let mut npv = 0.0
  for cashflow in @swapbase.FixedVsFloatingSwap::fixed_leg(swap) {
    let coupon = match @core.as_fixed_rate_coupon(cashflow) {
      Some(coupon) => coupon
      None => @base.ql_fail("expected fixed-rate coupon in standard swap")
    }
    npv -= fixed_rate *
      @core.Coupon::accrual_period(coupon) *
      nominal *
      self.model.zerobond_date(
        @core.Coupon::date(coupon),
        reference_date=self.expiry,
        y~,
        yts=self.index.discountingTermStructure(),
      )
  }
  for cashflow in @swapbase.FixedVsFloatingSwap::floating_leg(swap) {
    let coupon = match @coupons_swaps.as_ibor_coupon(cashflow) {
      Some(coupon) => coupon
      None => @base.ql_fail("expected Ibor coupon in standard swap")
    }
    npv += self.model.forward_rate(
        @coupons_swaps.IborCoupon::fixingDate(coupon),
        reference_date=self.expiry,
        y~,
        ibor_index=@coupons_swaps.IborCoupon::iborIndex(coupon),
      ) *
      @core.Coupon::accrual_period(coupon) *
      nominal *
      self.model.zerobond_date(
        @core.Coupon::date(coupon),
        reference_date=self.expiry,
        y~,
        yts=self.index.discountingTermStructure(),
      )
  }
  direction * npv
}

///|
fn basket_period(
  years : Int32,
  months : Int32,
) -> @time.Period raise @base.QlError {
  @time.Period::new(years, @time.Years).add_checked(
    @time.Period::new(months, @time.Months),
  )
}

///|
impl @optimization.CostFunction for BasketMatchHelper with fn values(self, v) raise {
  let nominal = v[0].abs()
  let swap_sign = self.swap_type.to_int().to_double()
  let direction = if v[0] < 0.0 { -swap_sign } else { swap_sign }
  let maturity = if self.max_maturity < v[1].abs() {
    self.max_maturity
  } else {
    v[1].abs()
  }
  let fixed_rate = v[2]
  let years = maturity.floor().to_int()
  let fractional_months = (maturity - years.to_double()) * 12.0
  let whole_months = fractional_months.floor().to_int()
  let (months, alpha) = if years == 0 && whole_months == 0 {
    (1, 1.0)
  } else {
    (whole_months, 1.0 - (fractional_months - whole_months.to_double()))
  }
  let lower_period = basket_period(years, months)
  let upper_period = lower_period.add_checked(
    @time.Period::new(1, @time.Months),
  )
  let lower_index = self.index.clone_with_tenor(lower_period)
  let upper_index = self.index.clone_with_tenor(upper_period)
  let lower_swap = lower_index.underlying_vanilla_swap(self.expiry)
  let upper_swap = upper_index.underlying_vanilla_swap(self.expiry)
  let interpolated_npv = fn(y) raise {
    alpha * self.swap_npv(lower_swap, fixed_rate, nominal, y, direction) +
    (1.0 - alpha) * self.swap_npv(upper_swap, fixed_rate, nominal, y, direction)
  }
  let h = self.h
  let npv_down = interpolated_npv(-h)
  let npv = interpolated_npv(0.0)
  let npv_up = interpolated_npv(h)
  let delta = (npv_up - npv_down) / (2.0 * h)
  let gamma = (npv_up - 2.0 * npv + npv_down) / (h * h)
  @linear_algebra.QlArray::from_buffer([
    (npv - self.npv) / self.delta,
    (delta - self.delta) / self.delta,
    (gamma - self.gamma) / self.gamma,
  ])
}

///|
fn &BasketGeneratingEngine::matched_basket_helper(
  self : &BasketGeneratingEngine,
  expiry : @time.Date,
  index : &@coupons_swaps.SwapIndex,
  volatility : &@swaption.SwaptionVolatilityStructure,
  rebate : Double,
  rebate_date : @time.Date,
) -> @calibrationhelpers.SwaptionHelper raise {
  let base = self.basket_generating_engine_base()
  let h = 0.0001
  let spread_discount = if base.oas.empty() {
    1.0
  } else {
    let spread = @quotes.Quote::value(base.oas.get())
    let curve = @models.TermStructureConsistentModel::term_structure(
      base.model.get(),
    ).get()
    let day_counter = @curvebase.TermStructure::day_counter(curve)
    @math.exp(-spread * day_counter.year_fraction(expiry, rebate_date))
  }
  let value = fn(y) raise {
    let underlying = self.underlying_npv(expiry, y)
    let discount = base.model
      .get()
      .zerobond_date(
        rebate_date,
        reference_date=expiry,
        y~,
        yts=base.discount_curve,
      )
    underlying + rebate * discount * spread_discount
  }
  let npv_down = value(-h)
  let npv = value(0.0)
  let npv_up = value(h)
  let delta = (npv_up - npv_down) / (2.0 * h)
  let gamma = (npv_up - 2.0 * npv + npv_down) / (h * h)
  @base.ql_require(
    npv * npv + delta * delta + gamma * gamma > 0.0,
    "(npv,delta,gamma) must have a positive norm",
  )

  let day_counter = @curvebase.TermStructure::day_counter(volatility)
  let max_maturity = day_counter.year_fraction(
    expiry,
    @time.Date::max_date().sub_days(365),
  )
  let swap_type = self.underlying_type()
  let matcher : BasketMatchHelper = {
    swap_type,
    model: base.model.get(),
    index,
    expiry,
    max_maturity,
    npv,
    delta,
    gamma,
    h,
  }
  let initial = self.initial_guess(expiry)
  @base.ql_require(
    initial.length() == 3,
    "initial guess must have size 3 (but is \{initial.length()})",
  )
  let criteria = @optimization.EndCriteria::new(
    1000, 200, 1.0e-8, 1.0e-8, 1.0e-8,
  )
  let problem = @optimization.Problem::new(
    matcher,
    @optimization.NoConstraint::new(),
    initial_value=initial,
  )
  let result = @optimization.LevenbergMarquardt::new().minimize(
    problem, criteria,
  )
  match result {
    None | Unknown | MaxIterations =>
      @base.ql_fail("optimizer returns error (\{result})")
    _ => ()
  }
  let solution = problem.current_value()
  let maturity = solution[1].abs()
  let years = maturity.floor().to_int()
  let months = ((maturity - years.to_double()) * 12.0 + 0.5).floor().to_int()
  let tenor = basket_period(
    years,
    if years == 0 && months == 0 {
      1
    } else {
      months
    },
  )
  let smile = volatility.smile_section_date_tenor(
    expiry,
    tenor,
    extrapolate=true,
  )
  let shift = smile.shift()
  // QuantLib floors the signed solution nominal before taking its absolute value.
  let strike = if solution[2] < 0.00001 - shift {
    0.00001 - shift
  } else {
    solution[2]
  }
  let nominal = if solution[0] < 0.000001 { 0.000001 } else { solution[0] }
  let vol = smile.volatility(strike)
  let ibor = basket_ibor_index(index)
  @calibrationhelpers.SwaptionHelper::with_exercise_date(
    expiry,
    tenor,
    @quotes.make_quote_handle(vol),
    ibor,
    index.fixedLegTenor(),
    @indexes.InterestRateIndex::day_counter(index),
    @indexes.InterestRateIndex::day_counter(ibor),
    basket_helper_curve(index),
    strike~,
    nominal=nominal.abs(),
    volatility_type=volatility.volatility_type(),
    shift~,
  )
}
