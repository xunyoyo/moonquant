// Ported from QuantLib v1.44 ql/pricingengines/swaption/jamshidianswaptionengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/swaption/jamshidianswaptionengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2013 Peter Caspers

///|
/// Jamshidian decomposition engine for European swaptions under one-factor affine models.
pub struct JamshidianSwaptionEngine {
  priv base : @framework.GenericModelEngine[
    &@shortrate.OneFactorAffineModel,
    @rates_options.SwaptionArguments,
    @rates_options.SwaptionResults,
  ]
  priv term_structure : @observe.Handle[&@yield.YieldTermStructure]
}

///|
/// Creates the engine and observes the optional fallback yield curve.
pub fn JamshidianSwaptionEngine::new(
  model : &@shortrate.OneFactorAffineModel,
  term_structure? : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  let term_structure = term_structure.unwrap_or(
    @observe.Handle::new(curve => @observe.Observable::node(curve)),
  )
  let base = @framework.GenericModelEngine::from_model(
    @rates_options.SwaptionArguments::new(),
    @rates_options.SwaptionResults::new(),
    model,
  )
  @observe.Node::register_with(
    @observe.Observable::node(base),
    @observe.Observable::node(term_structure),
  )
  { base, term_structure, }
}

///|
/// Precomputed bond-price ratios used to find the short rate at exercise.
priv struct RStarFinder {
  strike : Double
  discount_ratios : Array[Double]
  rate_coefficients : Array[Double]
  amounts : Array[Double]
}

///|
fn RStarFinder::new(
  model : &@shortrate.OneFactorAffineModel,
  nominal : Double,
  maturity : Double,
  value_time : Double,
  fixed_pay_times : Array[Double],
  amounts : Array[Double],
) -> RStarFinder raise @base.QlError {
  let value_discount_0 = jamshidian_discount_bond_rate(
    model, maturity, value_time, 0.0,
  )
  let value_discount_1 = jamshidian_discount_bond_rate(
    model, maturity, value_time, 1.0,
  )
  let discount_ratios = Array::make(fixed_pay_times.length(), 0.0)
  let rate_coefficients = Array::make(fixed_pay_times.length(), 0.0)
  for index in 0..<fixed_pay_times.length() {
    let discount_0 = jamshidian_discount_bond_rate(
      model,
      maturity,
      fixed_pay_times[index],
      0.0,
    )
    let discount_1 = jamshidian_discount_bond_rate(
      model,
      maturity,
      fixed_pay_times[index],
      1.0,
    )
    let ratio = discount_0 / value_discount_0
    discount_ratios[index] = ratio
    rate_coefficients[index] = @core_math.ln(
      discount_1 / value_discount_1 / ratio,
    )
  }
  { strike: nominal, discount_ratios, rate_coefficients, amounts, }
}

///|
fn jamshidian_discount_bond_rate(
  model : &@shortrate.OneFactorAffineModel,
  maturity : Double,
  bond_maturity : Double,
  rate : Double,
) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise {
    @shortrate.OneFactorAffineModel::affine_discount_bond_rate(
      model, maturity, bond_maturity, rate,
    )
  })
}

///|
fn RStarFinder::discount_bond_ratio(
  self : RStarFinder,
  index : Int32,
  rate : Double,
) -> Double {
  self.discount_ratios[index] *
  @core_math.exp(self.rate_coefficients[index] * rate)
}

///|
impl @solvers1d.SolverFunction for RStarFinder with fn value(self, rate) raise {
  let mut value = self.strike
  for index in 0..<self.discount_ratios.length() {
    value -= self.amounts[index] * self.discount_bond_ratio(index, rate)
  }
  value
}

///|
impl @solvers1d.SolverFunction for RStarFinder with fn derivative(_, _) {
  None
}

///|
pub fn JamshidianSwaptionEngine::calculate(
  self : Self,
) -> Unit raise @base.QlError {
  let arguments = self.base.get_arguments()
  let results = self.base.get_results()

  let settlement_method = match arguments.settlement_method {
    Some(settlement) => settlement
    None => @base.ql_fail("settlement method not set")
  }
  @base.ql_require(
    settlement_method != @rates_options.ParYieldCurve,
    "cash settled (ParYieldCurve) swaptions not priced with JamshidianSwaptionEngine",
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
  @base.ql_require(
    spread == 0.0,
    "non zero spread (" + spread.to_string() + ") not allowed",
  )
  @base.ql_require(
    arguments.nominal != @base.null(),
    "non-constant nominals are not supported yet",
  )
  let model_handle = self.base.model()
  @base.ql_require(!model_handle.empty(), "no model specified")
  let model = model_handle.get()

  let (reference_date, day_counter) = match
    @models.ShortRateModel::as_term_structure_consistent_model(model) {
    Some(ts_model) => {
      let curve = @models.TermStructureConsistentModel::term_structure(ts_model).get()
      (
        @curvebase.TermStructure::reference_date(curve),
        @curvebase.TermStructure::day_counter(curve),
      )
    }
    None => {
      let curve = self.term_structure.get()
      (
        @curvebase.TermStructure::reference_date(curve),
        @curvebase.TermStructure::day_counter(curve),
      )
    }
  }

  let maturity = day_counter.year_fraction(
    reference_date,
    @valuation.Exercise::date(exercise, 0),
  )
  let value_time = day_counter.year_fraction(
    reference_date,
    arguments.fixed_reset_dates[0],
  )
  let fixed_pay_times = Array::make(arguments.fixed_pay_dates.length(), 0.0)
  for index in 0..<fixed_pay_times.length() {
    fixed_pay_times[index] = day_counter.year_fraction(
      reference_date,
      arguments.fixed_pay_dates[index],
    )
  }
  let amounts = arguments.fixed_coupons.copy()
  let last_index = amounts.length() - 1
  amounts[last_index] = amounts[last_index] + arguments.nominal

  let finder = RStarFinder::new(
    model,
    arguments.nominal,
    maturity,
    value_time,
    fixed_pay_times,
    amounts,
  )
  let solver = @solvers1d.Brent::new()
  solver.set_max_evaluations(10000)
  solver.set_lower_bound(-10.0)
  solver.set_upper_bound(10.0)
  let r_star = @base.ql_wrap(fn() raise {
    solver.solve_with_bracket(finder, 1.0e-8, 0.05, -10.0, 10.0)
  })

  let option_type = match arguments.swap_type {
    @swapbase.Payer => @valuation.Put
    @swapbase.Receiver => @valuation.Call
  }
  let mut value = 0.0
  for index in 0..<arguments.fixed_coupons.length() {
    let fixed_pay_time = day_counter.year_fraction(
      reference_date,
      arguments.fixed_pay_dates[index],
    )
    let strike = finder.discount_bond_ratio(index, r_star)
    let option_value = @base.ql_wrap(fn() raise {
      @models.AffineModel::discount_bond_option_with_start(
        model, option_type, strike, maturity, value_time, fixed_pay_time,
      )
    })
    value += amounts[index] * option_value
  }
  results.set_values(value~)
}

///|
pub impl @observe.Observable for JamshidianSwaptionEngine with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @rates_options.SwaptionEngine for JamshidianSwaptionEngine with fn core(
  self,
) {
  self.base.engine()
}

///|
pub impl @valuation.AbstractPricingEngine for JamshidianSwaptionEngine with fn publish_self(
  self,
) {
  @rates_options.publish_swaption_engine(self)
}

///|
pub impl @valuation.AbstractPricingEngine for JamshidianSwaptionEngine with fn reset(
  self,
) {
  self.base.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for JamshidianSwaptionEngine with fn calculate(
  self,
) raise {
  JamshidianSwaptionEngine::calculate(self)
}
