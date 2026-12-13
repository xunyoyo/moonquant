// Ported from QuantLib v1.44 ql/pricingengines/swaption/gaussian1djamshidianswaptionengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/swaption/gaussian1djamshidianswaptionengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2013 Peter Caspers
// Copyright (C) 2026 Kyrylo Protsenko

///|
/// Jamshidian decomposition engine for European swaptions under a Gaussian 1D model.
pub struct Gaussian1dJamshidianSwaptionEngine {
  priv base : @framework.GenericModelEngine[
    &@gaussian.Gaussian1dModel,
    @rates_options.SwaptionArguments,
    @rates_options.SwaptionResults,
  ]
}

///|
/// Creates an engine that observes the model and uses its term structure.
pub fn Gaussian1dJamshidianSwaptionEngine::new(
  model : &@gaussian.Gaussian1dModel,
) -> Self raise @base.QlError {
  let base = @framework.GenericModelEngine::from_model(
    @rates_options.SwaptionArguments::new(),
    @rates_options.SwaptionResults::new(),
    model,
  )
  { base, }
}

///|
pub impl @observe.Observable for Gaussian1dJamshidianSwaptionEngine with fn node(
  self,
) {
  @observe.Observable::node(self.base)
}

///|
pub impl @rates_options.SwaptionEngine for Gaussian1dJamshidianSwaptionEngine with fn core(
  self,
) {
  self.base.engine()
}

///|
pub impl @valuation.AbstractPricingEngine for Gaussian1dJamshidianSwaptionEngine with fn reset(
  self,
) {
  self.base.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for Gaussian1dJamshidianSwaptionEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for Gaussian1dJamshidianSwaptionEngine with fn publish_self(
  self,
) {
  @rates_options.publish_swaption_engine(self)
}

///|
priv struct Gaussian1dRStarFinder {
  model : &@gaussian.Gaussian1dModel
  par_nominal : Double
  exercise_date : @time.Date
  value_date : @time.Date
  pay_dates : Array[@time.Date]
  amounts : Array[Double]
  start_index : Int32
}

///|
fn Gaussian1dRStarFinder::bond_ratio(
  self : Self,
  index : Int32,
  y : Double,
) -> Double raise {
  self.model.zerobond_date(
    self.pay_dates[index],
    reference_date=self.exercise_date,
    y~,
  ) /
  self.model.zerobond_date(
    self.value_date,
    reference_date=self.exercise_date,
    y~,
  )
}

///|
impl @solvers1d.SolverFunction for Gaussian1dRStarFinder with fn value(self, y) raise {
  let mut value = self.par_nominal
  for index in self.start_index..<self.pay_dates.length() {
    value -= self.amounts[index] * self.bond_ratio(index, y)
  }
  value
}

///|
impl @solvers1d.SolverFunction for Gaussian1dRStarFinder with fn derivative(
  _,
  _,
) {
  None
}

///|
/// Prices the swaption as a sum of zero-coupon bond options.
pub fn Gaussian1dJamshidianSwaptionEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.base.get_arguments()
  let results = self.base.get_results()
  let settlement_method = match arguments.settlement_method {
    Some(settlement) => settlement
    None => @base.ql_fail("settlement method not set")
  }
  @base.ql_require(
    settlement_method != @rates_options.ParYieldCurve,
    "cash settled (ParYieldCurve) swaptions not priced with Gaussian1dJamshidianSwaptionEngine",
  )
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("exercise not set")
  }
  @base.ql_require(
    @valuation.Exercise::type_(exercise) == @valuation.European,
    "cannot use the Jamshidian decomposition on exotic swaptions",
  )
  let swap = match arguments.swap {
    Some(swap) => swap
    None => @base.ql_fail("swap not set")
  }
  let spread = @swapbase.FixedVsFloatingSwap::spread(swap)
  @base.ql_require(spread == 0.0, "non zero spread (\{spread}) not allowed")
  @base.ql_require(
    arguments.nominal != @base.null(),
    "non-constant nominals are not supported yet",
  )
  let model = self.base.model().get()
  let curve = @models.TermStructureConsistentModel::term_structure(model).get()
  // QuantLib queries both curve properties before selecting the coupons.
  let _ = @curvebase.TermStructure::reference_date(curve)
  let _ = @curvebase.TermStructure::day_counter(curve)

  let exercise_date = @valuation.Exercise::date_at(exercise, 0)
  let start_index = first_date_after(
    arguments.fixed_reset_dates,
    exercise_date.sub_days(1),
  )
  // Guard the date and coupon accesses that are unchecked in QuantLib.
  let value_date = match arguments.fixed_reset_dates.get(start_index) {
    Some(date) => date
    None => @base.ql_fail("no fixed reset date on or after exercise")
  }
  @base.ql_require(
    arguments.fixed_pay_dates.length() == arguments.fixed_coupons.length(),
    "number of fixed payment dates differs from number of fixed coupons",
  )
  let amounts = arguments.fixed_coupons.copy()
  let pay_dates = arguments.fixed_pay_dates.copy()
  let floating_dates = @swapbase.FixedVsFloatingSwap::floating_schedule(swap).dates()
  let floating_accrual_end = match floating_dates.last() {
    Some(date) => date
    None => @base.ql_fail("empty floating schedule")
  }
  amounts.push(arguments.nominal)
  pay_dates.push(floating_accrual_end)

  let mut par_nominal = arguments.nominal
  let df_value = @yield.YieldTermStructure::discount(curve, value_date)
  let floating_periods = @cmp.minimum(
    floating_dates.length() - 1,
    arguments.floating_pay_dates.length(),
  )
  for index in 0..<floating_periods {
    let accrual_start = floating_dates[index]
    if accrual_start < value_date {
      continue
    }
    let accrual_end = floating_dates[index + 1]
    let pay_date = arguments.floating_pay_dates[index]
    if pay_date > accrual_end {
      let df_start = @yield.YieldTermStructure::discount(curve, accrual_start)
      let df_end = @yield.YieldTermStructure::discount(curve, accrual_end)
      let df_pay = @yield.YieldTermStructure::discount(curve, pay_date)
      // Freeze the payment-delay adjustment at time zero and fold it into
      // the initial notional at the value date.
      par_nominal -= arguments.nominal *
        (df_start - df_end) *
        (1.0 - df_pay / df_end) /
        df_value
    }
  }

  let finder : Gaussian1dRStarFinder = {
    model,
    par_nominal,
    exercise_date,
    value_date,
    pay_dates,
    amounts,
    start_index,
  }
  let solver = @solvers1d.Brent::new()
  solver.set_max_evaluations(10000)
  solver.set_lower_bound(-8.0)
  solver.set_upper_bound(8.0)
  let y_star = solver.solve_with_bracket(finder, 1.0e-8, 0.0, -8.0, 8.0)

  let option_type = match arguments.swap_type {
    @swapbase.Payer => @valuation.Put
    @swapbase.Receiver => @valuation.Call
  }
  let mut value = 0.0
  for index in start_index..<amounts.length() {
    let strike = finder.bond_ratio(index, y_star)
    let option_value = model.zerobond_option(
      option_type,
      exercise_date,
      value_date,
      pay_dates[index],
      strike,
    )
    value += amounts[index] * option_value
  }
  results.set_values(
    value~,
    error_estimate?=results.error_estimate,
    valuation_date?=results.valuation_date,
  )
}
