// Ported from QuantLib v1.44 ql/pricingengines/vanilla/fdcevvanillaengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/fdcevvanillaengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Klaus Spanderen

///|
fn fd_cev_boundary_value(
  f0 : Double,
  alpha : Double,
  beta : Double,
  option_type : @valuation.OptionType,
  strike : Double,
  maturity : Double,
) -> Double raise {
  let scale = alpha * (1.0 - beta)
  let x0 = @core_math.pow(f0, 2.0 * (1.0 - beta)) / (scale * scale)
  let k_tilde = @core_math.pow(strike, 2.0 * (1.0 - beta)) / (scale * scale)
  let delta = (1.0 - 2.0 * beta) / (1.0 - beta)
  let cdf = fn(df : Double, ncp : Double, x : Double) raise {
    @distributions.NonCentralCumulativeChiSquareDistribution::new(df, ncp).evaluate(
      x,
    )
  }
  if delta < 2.0 {
    match option_type {
      Call =>
        f0 * (1.0 - cdf(4.0 - delta, x0 / maturity, k_tilde / maturity)) -
        strike * cdf(2.0 - delta, k_tilde / maturity, x0 / maturity)
      Put =>
        -f0 * cdf(4.0 - delta, x0 / maturity, k_tilde / maturity) +
        strike * (1.0 - cdf(2.0 - delta, k_tilde / maturity, x0 / maturity))
    }
  } else {
    let gamma = @distributions.CumulativeGammaDistribution::new(
      0.5 * delta - 1.0,
    ).evaluate(x0 / (2.0 * maturity))
    match option_type {
      Call =>
        f0 * (gamma - cdf(delta - 2.0, k_tilde / maturity, x0 / maturity)) -
        strike * cdf(delta, x0 / maturity, k_tilde / maturity)
      Put =>
        -f0 * cdf(delta - 2.0, k_tilde / maturity, x0 / maturity) +
        strike * (1.0 - cdf(delta, x0 / maturity, k_tilde / maturity))
    }
  }
}

///|
/// Finite-difference pricing engine for vanilla options under the CEV model.
pub struct FdCEVVanillaEngine {
  priv engine : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv f0 : Double
  priv alpha : Double
  priv beta : Double
  priv discount_curve : @observe.Handle[&@yield.YieldTermStructure]
  priv t_grid : Int32
  priv x_grid : Int32
  priv damping_steps : Int32
  priv scaling_factor : Double
  priv eps : Double
  priv scheme_desc : @solvers.FdmSchemeDesc
}

///|
pub fn FdCEVVanillaEngine::new(
  f0 : Double,
  alpha : Double,
  beta : Double,
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  t_grid~ : Int32 = 50,
  x_grid~ : Int32 = 400,
  damping_steps~ : Int32 = 0,
  scaling_factor~ : Double = 1.0,
  eps~ : Double = 0.0001,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::douglas(),
) -> FdCEVVanillaEngine raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(discount_curve),
  )
  {
    engine,
    f0,
    alpha,
    beta,
    discount_curve,
    t_grid,
    x_grid,
    damping_steps,
    scaling_factor,
    eps,
    scheme_desc,
  }
}

///|
pub fn FdCEVVanillaEngine::calculate(self : FdCEVVanillaEngine) -> Unit raise {
  let arguments = self.engine.get_arguments()
  let results = self.engine.get_results()
  guard arguments.payoff is Some(raw_payoff) &&
    @instruments.as_striked_type_payoff(raw_payoff) is Some(payoff) else {
    @base.ql_fail("non-striked payoff given")
  }
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("option arguments have no exercise")
  }
  let curve = self.discount_curve.get()
  let day_counter = @curvebase.TermStructure::day_counter(curve)
  let reference_date = @curvebase.TermStructure::reference_date(curve)
  let maturity_date = @valuation.Exercise::last_date(exercise)
  let maturity = @time.DayCounter::year_fraction(
    day_counter, reference_date, maturity_date,
  )
  let strike = @instruments.StrikedTypePayoff::strike(payoff)
  let cev_mesher : &@grid.Fdm1dMesher = @models.FdmCEV1dMesher::new(
    self.x_grid,
    self.f0,
    self.alpha,
    self.beta,
    maturity,
    eps=self.eps,
    scale_factor=self.scaling_factor,
    c_point=(strike, 0.1),
  )
  let locations = @grid.Fdm1dMesher::locations(cev_mesher)
  let lower_bound = locations[0]
  let upper_bound = locations[locations.length() - 1]
  let mesher : &@grid.FdmMesher = @grid.FdmMesherComposite::one(cev_mesher)
  let calculator : &@models.FdmInnerValueCalculator = @models.FdmCellAveragingInnerValue::new(
    payoff, mesher, 0,
  )
  let conditions = @models.FdmStepConditionComposite::vanillaComposite(
    [],
    exercise,
    mesher,
    calculator,
    reference_date,
    day_counter,
  )
  let upper_value = fn(t : Double) raise {
    let time_to_expiry = (maturity - t).max(1.0 / 365.0)
    @yield.YieldTermStructure::discount_time(curve, maturity) /
    @yield.YieldTermStructure::discount_time(curve, t) *
    fd_cev_boundary_value(
      upper_bound,
      self.alpha,
      self.beta,
      @instruments.TypePayoff::option_type(payoff),
      strike,
      time_to_expiry,
    )
  }
  let upper_boundary : &@grid.FdmBoundaryCondition = @grid.FdmTimeDepDirichletBoundary::new(
    mesher,
    upper_value,
    0,
    @legacy.Upper,
  )
  let boundaries : @grid.FdmBoundaryConditionSet = [upper_boundary]
  let delta = (1.0 - 2.0 * self.beta) / (1.0 - self.beta)
  if delta < 2.0 {
    boundaries.push(
      @grid.FdmDiscountDirichletBoundary::new(
        mesher,
        curve,
        maturity,
        @valuation.Payoff::evaluate(payoff, lower_bound),
        0,
        @legacy.Lower,
      ),
    )
  }
  let solver_desc = @models.FdmSolverDesc::new(
    mesher,
    boundaries,
    conditions,
    calculator,
    maturity,
    self.t_grid,
    self.damping_steps,
  )
  let op : &@grid.FdmLinearOpComposite = @models.FdmCEVOp::new(
    mesher,
    curve,
    self.f0,
    self.alpha,
    self.beta,
    0,
  )
  let solver = @solvers.Fdm1DimSolver::new(solver_desc, self.scheme_desc, op)
  results.instrument_results.set_values(value=solver.interpolateAt(self.f0))
  results.greeks.set_delta(Some(solver.derivativeX(self.f0)))
  results.greeks.set_gamma(Some(solver.derivativeXX(self.f0)))
  results.greeks.set_theta(Some(solver.thetaAt(self.f0)))
}

///|
pub impl @instruments.OneAssetOptionEngine for FdCEVVanillaEngine with fn core(
  self,
) {
  self.engine
}

///|
pub impl @valuation.AbstractPricingEngine for FdCEVVanillaEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for FdCEVVanillaEngine with fn reset(
  self,
) {
  @valuation.GenericEngine::reset(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for FdCEVVanillaEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
pub impl @observe.Observable for FdCEVVanillaEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}
