// Ported from QuantLib v1.44 ql/pricingengines/exotic/analyticcompoundoptionengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/exotic/analyticcompoundoptionengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Dimitri Reiswich

///|
pub struct AnalyticCompoundOptionEngine {
  priv engine : @valuation.GenericEngine[
    @options.CompoundOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
}

///|
pub fn AnalyticCompoundOptionEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> Self raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.CompoundOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  { engine, process, }
}

///|
pub impl @observe.Observable for AnalyticCompoundOptionEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticCompoundOptionEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticCompoundOptionEngine with fn calculate(
  self,
) raise {
  let args = self.engine.get_arguments()
  let mother_payoff = match args.payoff {
    Some(p) => p
    None => @base.ql_fail("no payoff given")
  }
  let daughter_payoff = match args.daughter_payoff {
    Some(p) => p
    None => @base.ql_fail("no daughter payoff given")
  }
  let mother_exercise = match args.exercise {
    Some(e) => e
    None => @base.ql_fail("no exercise given")
  }
  let daughter_exercise = match args.daughter_exercise {
    Some(e) => e
    None => @base.ql_fail("no daughter exercise given")
  }
  let mother = match @instruments.as_plain_vanilla_payoff(mother_payoff) {
    Some(p) => p
    None => @base.ql_fail("non-plain payoff given")
  }
  let daughter = match @instruments.as_plain_vanilla_payoff(daughter_payoff) {
    Some(p) => p
    None => @base.ql_fail("non-plain payoff given")
  }
  let strike_mother = @instruments.StrikedTypePayoff::strike(mother)
  let strike_daughter = @instruments.StrikedTypePayoff::strike(daughter)
  @base.ql_require(strike_daughter > 0.0, "Daughter strike must be positive")
  @base.ql_require(strike_mother > 0.0, "Mother strike must be positive")
  let spot = @quotes.Quote::value(self.process.state_variable().get())
  @base.ql_require(spot > 0.0, "negative or null underlying given")
  let rf = self.process.risk_free_rate().get()
  let div = self.process.dividend_yield().get()
  let vol_curve = self.process.black_volatility().get()
  let mother_date = @valuation.Exercise::last_date(mother_exercise)
  let daughter_date = @valuation.Exercise::last_date(daughter_exercise)
  let t_mother = @processes.StochasticProcess1D::time(self.process, mother_date)
  let t_daughter = @processes.StochasticProcess1D::time(
    self.process,
    daughter_date,
  )
  let t_residual = t_daughter - t_mother
  let dc = @curvebase.TermStructure::day_counter(rf)
  let reference_date = @curvebase.TermStructure::reference_date(rf)
  let help_date = reference_date.add_days(
    @time.days_between(mother_date, daughter_date).to_int(),
  )
  let vol = @equityfx.BlackVolTermStructure::black_vol(
      vol_curve, help_date, strike_daughter,
    ) *
    @processes.StochasticProcess1D::time(self.process, help_date).sqrt()
  let dividend_discount_residual = @yield.YieldTermStructure::discount(
    div, help_date,
  )
  let risk_free_discount_residual = @yield.YieldTermStructure::discount(
    rf, help_date,
  )
  let helper : ImpliedSpotHelper = {
    dividend_discount: dividend_discount_residual,
    risk_free_discount: risk_free_discount_residual,
    std_dev: vol,
    payoff: daughter,
    strike: strike_mother,
  }
  let solver = @solvers1d.Brent::new()
  solver.set_max_evaluations(1000)
  let solved = solver.solve_with_bracket(
    helper,
    1.0e-6,
    strike_daughter,
    1.0e-6,
    strike_daughter * 1000.0,
  )
  let sd_mother = @equityfx.BlackVolTermStructure::black_vol(
      vol_curve, mother_date, strike_mother,
    ) *
    t_mother.sqrt()
  let sd_daughter = @equityfx.BlackVolTermStructure::black_vol(
      vol_curve, daughter_date, strike_daughter,
    ) *
    t_daughter.sqrt()
  let risk_free_discount_mother = @yield.YieldTermStructure::discount_time(
    rf, t_mother,
  )
  let risk_free_discount_daughter = @yield.YieldTermStructure::discount_time(
    rf, t_daughter,
  )
  let dividend_discount_mother = @yield.YieldTermStructure::discount_time(
    div, t_mother,
  )
  let dividend_discount_daughter = @yield.YieldTermStructure::discount_time(
    div, t_daughter,
  )
  let risk_free_discount_residual_time = @yield.YieldTermStructure::discount_time(
    rf, t_residual,
  )
  let dividend_discount_residual_time = @yield.YieldTermStructure::discount_time(
    div, t_residual,
  )
  let type_daughter = option_sign(
    @instruments.TypePayoff::option_type(daughter),
  )
  let type_mother = option_sign(@instruments.TypePayoff::option_type(mother))
  let transformed = @math.ln(
      risk_free_discount_mother *
      solved /
      (spot * dividend_discount_mother) *
      @math.exp(0.5 * sd_mother * sd_mother),
    ) /
    sd_mother
  let forward = spot * dividend_discount_daughter / risk_free_discount_daughter
  let d_plus = @math.ln(forward / strike_daughter) / sd_daughter +
    0.5 * sd_daughter
  let d_minus = d_plus - sd_daughter
  let forward_tau = solved *
    dividend_discount_residual_time /
    risk_free_discount_residual_time
  let sd_tau = @equityfx.BlackVolTermStructure::black_vol(
      vol_curve, daughter_date, strike_daughter,
    ) *
    t_residual.sqrt()
  let d_plus_tau = @math.ln(forward_tau / strike_daughter) / sd_tau +
    0.5 * sd_tau
  let e_value = (transformed * t_daughter.sqrt() + t_mother.sqrt() * d_minus) /
    t_residual.sqrt()
  let correlation = (t_mother / t_daughter).sqrt()
  let normal2 = @integrals.BivariateCumulativeNormalDistributionDr78::new(
    type_mother * correlation,
  )
  let normal = @distributions.CumulativeNormalDistribution::new()
  let pdf = @distributions.NormalDistribution::new()
  let x_minus_sd = transformed - sd_mother
  let n2_xms = normal2.call(
    -type_daughter * type_mother * x_minus_sd,
    type_daughter * d_plus,
  )
  let n2_x = normal2.call(
    -type_daughter * type_mother * transformed,
    type_daughter * d_minus,
  )
  let n_exp = normal.evaluate(-type_daughter * type_mother * e_value)
  let n_x = normal.evaluate(-type_daughter * type_mother * transformed)
  let n_tau = normal.evaluate(type_daughter * d_plus_tau)
  let nd_plus = pdf.evaluate(d_plus)
  let n_xms = pdf.evaluate(x_minus_sd)
  let inv_m = 1.0 / t_mother.sqrt()
  let inv_d = 1.0 / t_daughter.sqrt()
  let value = type_daughter *
    type_mother *
    spot *
    dividend_discount_daughter *
    n2_xms -
    type_daughter *
    type_mother *
    strike_daughter *
    risk_free_discount_daughter *
    n2_x -
    type_mother * strike_mother * risk_free_discount_mother * n_x
  let delta = type_daughter * type_mother * dividend_discount_daughter * n2_xms
  let gamma = dividend_discount_daughter /
    (
      @equityfx.BlackVolTermStructure::black_vol(
        vol_curve, daughter_date, strike_daughter,
      ) *
      spot
    ) *
    (inv_m * n_xms * n_tau + type_mother * inv_d * nd_plus * n_exp)
  let vega = dividend_discount_daughter *
    spot *
    (
      t_mother.sqrt() * n_xms * n_tau +
      type_mother * t_daughter.sqrt() * nd_plus * n_exp
    )
  let r = @yield.YieldTermStructure::zero_rate(
    rf,
    t_daughter,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let q = @yield.YieldTermStructure::zero_rate(
    div,
    t_daughter,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let theta = type_daughter *
    type_mother *
    q *
    spot *
    dividend_discount_daughter *
    n2_xms -
    type_daughter *
    type_mother *
    r *
    strike_daughter *
    risk_free_discount_daughter *
    n2_x -
    type_mother * r * strike_mother * risk_free_discount_mother * n_x -
    0.5 *
    @equityfx.BlackVolTermStructure::black_vol(
      vol_curve, daughter_date, strike_daughter,
    ) *
    spot *
    dividend_discount_daughter *
    (inv_m * n_xms * n_tau + type_mother * inv_d * nd_plus * n_exp)
  let result = self.engine.get_results()
  result.instrument_results.set_values(value~)
  result.greeks.set_delta(Some(delta))
  result.greeks.set_gamma(Some(gamma))
  result.greeks.set_vega(Some(vega))
  result.greeks.set_theta(Some(theta))
  let _ = dc
  let _ = dividend_discount_mother
  let _ = dividend_discount_residual_time
}

///|
fn option_sign(option_type : @valuation.OptionType) -> Double {
  match option_type {
    @valuation.Call => 1.0
    @valuation.Put => -1.0
  }
}

///|
struct ImpliedSpotHelper {
  dividend_discount : Double
  risk_free_discount : Double
  std_dev : Double
  payoff : &@instruments.StrikedTypePayoff
  strike : Double
}

///|
pub impl @solvers1d.SolverFunction for ImpliedSpotHelper with fn value(
  self,
  spot,
) raise {
  let forward = spot * self.dividend_discount / self.risk_free_discount
  @formulas.black_formula(
    @instruments.TypePayoff::option_type(self.payoff),
    @instruments.StrikedTypePayoff::strike(self.payoff),
    forward,
    self.std_dev,
    discount=self.risk_free_discount,
  ) -
  self.strike
}

///|
pub impl @solvers1d.SolverFunction for ImpliedSpotHelper with fn derivative(
  _,
  _,
) {
  None
}

///|
pub impl @options.CompoundOptionEngine for AnalyticCompoundOptionEngine with fn core(
  self,
) {
  self.engine
}
