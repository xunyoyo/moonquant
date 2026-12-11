// Ported from QuantLib v1.44 ql/experimental/swaptions/haganirregularswaptionengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/swaptions/haganirregularswaptionengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011, 2012 Andre Miemiec
// Copyright (C) 2011, 2012, 2013, 2023 Andre Miemiec
// Copyright (C) 2012 Samuel Tebege

///|
/// The vanilla-swap basket for Hagan's irregular-swap replication.
pub struct Basket {
  priv swap_ : IrregularSwap
  priv term_structure : @observe.Handle[&@yield.YieldTermStructure]
  priv _volatility_structure : @observe.Handle[
    &@swaption.SwaptionVolatilityStructure,
  ]
  priv target_npv : Double
  priv fair_rates : Array[Double]
  priv annuities : Array[Double]
  priv expiries : Array[@time.Date]
  priv lambda_ : @ref.Ref[Double]
}

///|
fn hagan_fixed_coupon(
  cashflow : &@core.CashFlow,
  message : String,
) -> @core.FixedRateCoupon raise @base.QlError {
  guard @core.as_fixed_rate_coupon(cashflow) is Some(coupon) else {
    @base.ql_fail(message)
  }
  coupon
}

///|
fn hagan_ibor_coupon(
  cashflow : &@core.CashFlow,
  message : String,
) -> @coupons_swaps.IborCouponBase raise @base.QlError {
  guard @coupons_swaps.as_ibor_coupon(cashflow) is Some(coupon) else {
    @base.ql_fail(message)
  }
  coupon
}

///|
fn hagan_copy_fixed_coupon(
  coupon : @core.FixedRateCoupon,
  nominal : Double,
  rate : Double,
) -> @core.FixedRateCoupon raise @base.QlError {
  @core.FixedRateCoupon::new(
    @core.Coupon::date(coupon),
    nominal,
    rate,
    coupon.day_counter(),
    @core.Coupon::accrual_start_date(coupon),
    @core.Coupon::accrual_end_date(coupon),
    reference_period_start=@core.Coupon::reference_period_start(coupon),
    reference_period_end=@core.Coupon::reference_period_end(coupon),
  )
}

///|
fn hagan_copy_ibor_coupon(
  coupon : @coupons_swaps.IborCouponBase,
  nominal : Double,
  gearing : Double,
  spread : Double,
) -> @coupons_swaps.IborCouponBase raise @base.QlError {
  let is_in_arrears = @coupons_swaps.FloatingRateCoupon::isInArrears(coupon)
  let copy = @coupons_swaps.IborCouponBase::new(
    @core.Coupon::date(coupon),
    nominal,
    @core.Coupon::accrual_start_date(coupon),
    @core.Coupon::accrual_end_date(coupon),
    @coupons_swaps.FloatingRateCoupon::fixingDays(coupon),
    @coupons_swaps.IborCoupon::iborIndex(coupon),
    gearing~,
    spread~,
    reference_period_start=@core.Coupon::reference_period_start(coupon),
    reference_period_end=@core.Coupon::reference_period_end(coupon),
    day_counter=@core.Coupon::day_counter(coupon),
    is_in_arrears~,
  )
  if !is_in_arrears {
    @coupons_swaps.FloatingRateCoupon::setPricer(
      copy,
      @coupons_swaps.BlackIborCouponPricer::new(),
    )
  }
  copy
}

///|
/// Attaches discounting to the input swap and snapshots the replication inputs.
pub fn Basket::new(
  swap : IrregularSwap,
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  volatility_structure : @observe.Handle[&@swaption.SwaptionVolatilityStructure],
) -> Self raise {
  let engine = @swapbase.DiscountingSwapEngine::new(
    discount_curve=term_structure,
  )
  @swapbase.set_swap_pricing_engine(swap, engine)
  let target_npv = @valuation.Instrument::npv(swap)
  let fixed_leg = swap.fixed_leg()
  let floating_leg = swap.floating_leg()
  let fixed_cashflows : @core.Leg = []
  let fair_rates = []
  let annuities = []
  let expiries = []
  for cashflow in fixed_leg {
    let coupon = hagan_fixed_coupon(
      cashflow, "dynamic cast of fixed leg coupon failed.",
    )
    let expiry = @core.Coupon::date(coupon)
    expiries.push(expiry)
    fixed_cashflows.push(hagan_copy_fixed_coupon(coupon, 1.0, coupon.rate()))
    let annuity = 10000.0 *
      @core.CashFlows::bps(
        fixed_cashflows,
        term_structure.get(),
        include_settlement_date_flows=Some(true),
      )
    annuities.push(annuity)

    let floating_cashflows : @core.Leg = []
    for cashflow in floating_leg {
      let coupon = hagan_ibor_coupon(
        cashflow, "dynamic cast of float leg coupon failed.",
      )
      if @core.Coupon::date(coupon) <= expiry {
        floating_cashflows.push(
          hagan_copy_ibor_coupon(
            coupon,
            1.0,
            1.0,
            @coupons_swaps.FloatingRateCoupon::spread(coupon),
          ),
        )
      }
    }
    let floating_npv = @core.CashFlows::npv(
      floating_cashflows,
      term_structure.get(),
      include_settlement_date_flows=Some(true),
    )
    fair_rates.push(floating_npv / annuity)
  }
  {
    swap_: swap,
    term_structure,
    _volatility_structure: volatility_structure,
    target_npv,
    fair_rates,
    annuities,
    expiries,
    lambda_: @ref.Ref(0.0),
  }
}

///|
/// Stores the shift and solves the replication equations by SVD.
pub fn Basket::compute(
  self : Self,
  lambda~ : Double = 0.0,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.lambda_.val = lambda
  let fixed_leg = self.swap_.fixed_leg()
  let n = fixed_leg.length()
  let matrix = @linear_algebra.Matrix::new(n, n, fill=0.0)
  let rhs = @linear_algebra.QlArray::new(n)
  let coupons = []
  for row, cashflow in fixed_leg {
    let coupon = hagan_fixed_coupon(
      cashflow, "Cast to fixed rate coupon failed.",
    )
    coupons.push(coupon)
    let accrual = @core.Coupon::accrual_period(coupon)
    for column in row..<n {
      matrix[(row, column)] = (self.fair_rates[column] + lambda) * accrual
    }
    matrix[(row, row)] += 1.0
  }
  for row, coupon in coupons {
    let nominal = @core.Coupon::nominal(coupon)
    let repayment = if row < n - 1 {
      nominal - @core.Coupon::nominal(coupons[row + 1])
    } else {
      nominal
    }
    rhs[row] = nominal * coupon.rate() * @core.Coupon::accrual_period(coupon) +
      repayment
  }
  @linear_algebra.SVD::new(matrix).solveFor(rhs)
}

///|
/// Evaluates the NPV defect at the supplied shift.
pub fn Basket::call(self : Self, lambda : Double) -> Double raise @base.QlError {
  let weights = self.compute(lambda~)
  let swap_sign = self.swap_.type_().to_int().to_double()
  let mut defect = -self.target_npv
  for i in 0..<weights.length() {
    defect -= swap_sign * lambda * weights[i] * self.annuities[i]
  }
  defect
}

///|
pub impl @solvers1d.SolverFunction for Basket with fn value(self, lambda) raise {
  self.call(lambda)
}

///|
pub impl @solvers1d.SolverFunction for Basket with fn derivative(_, _) raise {
  None
}

///|
/// Builds a unit-notional vanilla swap with the annuity-transformed strike.
pub fn Basket::component(
  self : Self,
  i : Int32,
) -> @coupons_swaps.VanillaSwap raise {
  // D0317: the C++ implementation indexes these arrays without bounds checks.
  guard self.swap_.floating_leg().get(0) is Some(cashflow) else {
    @base.ql_fail("Basket::component: empty floating leg")
  }
  let coupon = hagan_ibor_coupon(
    cashflow, "dynamic cast of float leg coupon failed. Can't find index.",
  )
  guard self.expiries.get(i) is Some(expiry) else {
    @base.ql_fail("Basket::component: index \{i} out of range")
  }
  let builder = @coupons_swaps.MakeVanillaSwap::new(
      @time.Period::new(1, Years),
      @coupons_swaps.IborCoupon::iborIndex(coupon),
    )
    .with_type(self.swap_.type_())
    .with_effective_date(@swapbase.Swap::start_date(self.swap_))
    .with_termination_date(expiry)
    .with_rule(Backward)
    .with_discounting_term_structure(self.term_structure)
  let vanilla = builder.build()
  let standard_annuity = 10000.0 *
    @core.CashFlows::bps(
      @swapbase.FixedVsFloatingSwap::fixed_leg(vanilla),
      self.term_structure.get(),
      include_settlement_date_flows=Some(true),
    )
  let transformed_rate = (self.fair_rates[i] + self.lambda_.val) *
    self.annuities[i] /
    standard_annuity
  builder
  .with_fixed_rate(transformed_rate)
  .with_discounting_term_structure(self.term_structure)
  .build()
}

///|
pub fn Basket::weights(
  self : Self,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.compute(lambda=self.lambda_.val)
}

///|
/// Returns the shared mutable shift, corresponding to the C++ reference.
pub fn Basket::lambda(self : Self) -> @ref.Ref[Double] {
  self.lambda_
}

///|
pub fn Basket::swap(self : Self) -> IrregularSwap {
  self.swap_
}

///|
/// Prices an irregular swaption by replication with vanilla swaptions.
pub struct HaganIrregularSwaptionEngine {
  priv core : @valuation.GenericEngine[
    IrregularSwaptionArguments,
    IrregularSwaptionResults,
  ]
  priv term_structure : @observe.Handle[&@yield.YieldTermStructure]
  priv volatility_structure : @observe.Handle[
    &@swaption.SwaptionVolatilityStructure,
  ]
}

///|
pub fn HaganIrregularSwaptionEngine::new(
  volatility_structure : @observe.Handle[&@swaption.SwaptionVolatilityStructure],
  term_structure~ : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  ),
) -> Self raise @base.QlError {
  let core = @valuation.GenericEngine::new(
    IrregularSwaptionArguments::new(),
    IrregularSwaptionResults::new(),
  )
  let node = @observe.Observable::node(core)
  node.register_with(@observe.Observable::node(term_structure))
  node.register_with(@observe.Observable::node(volatility_structure))
  { core, term_structure, volatility_structure, }
}

///|
fn hagan_remove_spread(
  swap : IrregularSwap,
  curve : &@yield.YieldTermStructure,
) -> IrregularSwap raise @base.QlError {
  let fixed_leg = swap.fixed_leg()
  let fixed_bps = @core.CashFlows::bps(
    fixed_leg,
    curve,
    include_settlement_date_flows=Some(true),
  )
  let floating_leg = swap.floating_leg()
  let floating_npv = @core.CashFlows::npv(
    floating_leg,
    curve,
    include_settlement_date_flows=Some(true),
  )
  let floating_bps = @core.CashFlows::bps(
    floating_leg,
    curve,
    include_settlement_date_flows=Some(true),
  )
  let floating_cashflows : @core.Leg = []
  for cashflow in floating_leg {
    let coupon = hagan_ibor_coupon(
      cashflow, "dynamic cast of float leg coupon failed.",
    )
    floating_cashflows.push(
      hagan_copy_ibor_coupon(
        coupon,
        @core.Coupon::nominal(coupon),
        @coupons_swaps.FloatingRateCoupon::gearing(coupon),
        0.0,
      ),
    )
  }
  let spread_npv = floating_npv -
    @core.CashFlows::npv(
      floating_cashflows,
      curve,
      include_settlement_date_flows=Some(true),
    )
  let average_spread = spread_npv / floating_bps / 10000.0
  let coupon_adjustment = average_spread * floating_bps / fixed_bps
  let fixed_cashflows : @core.Leg = []
  for cashflow in fixed_leg {
    let coupon = hagan_fixed_coupon(
      cashflow, "dynamic cast of fixed leg coupon failed.",
    )
    fixed_cashflows.push(
      hagan_copy_fixed_coupon(
        coupon,
        @core.Coupon::nominal(coupon),
        coupon.rate() - coupon_adjustment,
      ),
    )
  }
  IrregularSwap::new(swap.type_(), fixed_cashflows, floating_cashflows)
}

///|
pub fn HaganIrregularSwaptionEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.core.get_arguments()
  // D0317: the C++ implementation dereferences the exercise and swap pointers.
  guard arguments.exercise is Some(exercise) else {
    @base.ql_fail("HaganIrregularSwaptionEngine::calculate: exercise not set")
  }
  @base.ql_require(exercise.type_() == European, "swaption must be european")
  guard arguments.swap is Some(swap) else {
    @base.ql_fail(
      "HaganIrregularSwaptionEngine::calculate: irregular swap not set",
    )
  }

  let spread_free_swap = hagan_remove_spread(swap, self.term_structure.get())
  let basket = Basket::new(
    spread_free_swap,
    self.term_structure,
    self.volatility_structure,
  )
  let solver = @solvers1d.Bisection::new()
  let min_lambda = -0.5
  let max_lambda = 0.5
  solver.set_max_evaluations(10000)
  solver.set_lower_bound(min_lambda)
  solver.set_upper_bound(max_lambda)
  // Each solver evaluation stores the shift in the basket.
  ignore(
    solver.solve_with_bracket(basket, 1.0e-8, 0.01, min_lambda, max_lambda),
  )
  let value = self.hk_price(basket, exercise)
  let results = self.core.get_results()
  results.set_values(
    value~,
    error_estimate?=results.error_estimate,
    valuation_date?=results.valuation_date,
  )
}

///|
/// Computes the Hunt–Kennedy price as a weighted sum of vanilla swaptions.
pub fn HaganIrregularSwaptionEngine::hk_price(
  self : Self,
  basket : Basket,
  exercise : &@valuation.Exercise,
) -> Double raise {
  @base.ql_require(
    self.volatility_structure.get().volatility_type() == @volatility.Normal,
    "swaptionEngine: only normal volatility implemented.",
  )
  let engine = @swaption_basic.BachelierSwaptionEngine::new(
    self.term_structure,
    self.volatility_structure,
  )
  let weights = basket.weights()
  let mut npv = 0.0
  for i in 0..<weights.length() {
    let swaption = @rates_options.Swaption::new(basket.component(i), exercise)
    swaption.set_pricing_engine(engine)
    npv += weights[i] * @valuation.Instrument::npv(swaption)
  }
  npv
}

///|
/// QuantLib v1.44 declares LGMPrice in the header without a definition.
pub fn HaganIrregularSwaptionEngine::lgm_price(
  _self : Self,
  _basket : Basket,
  _exercise : &@valuation.Exercise,
) -> Double raise @base.QlError {
  @base.ql_fail(
    "HaganIrregularSwaptionEngine::LGMPrice is not implemented in QuantLib v1.44",
  )
}

///|
pub impl @observe.Observable for HaganIrregularSwaptionEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for HaganIrregularSwaptionEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for HaganIrregularSwaptionEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl IrregularSwaptionEngine for HaganIrregularSwaptionEngine with fn core(
  self,
) {
  self.core
}
