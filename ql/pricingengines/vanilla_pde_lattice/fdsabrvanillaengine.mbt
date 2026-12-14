// Ported from QuantLib v1.44 ql/pricingengines/vanilla/fdsabrvanillaengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/fdsabrvanillaengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2019 Klaus Spanderen

///|
/// Finite-difference pricing engine for vanilla options under the SABR model.
pub struct FdSabrVanillaEngine {
  priv engine : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv f0 : Double
  priv alpha : Double
  priv beta : Double
  priv nu : Double
  priv rho : Double
  priv r_ts : @observe.Handle[&@yield.YieldTermStructure]
  priv t_grid : Int32
  priv f_grid : Int32
  priv x_grid : Int32
  priv damping_steps : Int32
  priv scaling_factor : Double
  priv eps : Double
  priv scheme_desc : @solvers.FdmSchemeDesc
}

///|
pub fn FdSabrVanillaEngine::new(
  f0 : Double,
  alpha : Double,
  beta : Double,
  nu : Double,
  rho : Double,
  r_ts : @observe.Handle[&@yield.YieldTermStructure],
  t_grid~ : Int32 = 50,
  f_grid~ : Int32 = 400,
  x_grid~ : Int32 = 50,
  damping_steps~ : Int32 = 0,
  scaling_factor~ : Double = 1.0,
  eps~ : Double = 0.0001,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::hundsdorfer(),
) -> FdSabrVanillaEngine raise @base.QlError {
  @parametric.validate_sabr_parameters(alpha, 0.5, nu, rho)
  @base.ql_require(beta < 1.0, "beta must be smaller than 1.0")
  let engine = @valuation.GenericEngine::new(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(r_ts),
  )
  {
    engine,
    f0,
    alpha,
    beta,
    nu,
    rho,
    r_ts,
    t_grid,
    f_grid,
    x_grid,
    damping_steps,
    scaling_factor,
    eps,
    scheme_desc,
  }
}

///|
pub fn FdSabrVanillaEngine::calculate(self : FdSabrVanillaEngine) -> Unit raise {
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
  let curve = self.r_ts.get()
  let day_counter = @curvebase.TermStructure::day_counter(curve)
  let reference_date = @curvebase.TermStructure::reference_date(curve)
  let maturity_date = @valuation.Exercise::last_date(exercise)
  let maturity = @time.DayCounter::year_fraction(
    day_counter, reference_date, maturity_date,
  )
  let strike = @instruments.StrikedTypePayoff::strike(payoff)
  let upper_alpha = self.alpha *
    @core_math.exp(
      self.nu *
      @core_math.pow(maturity, 0.5) *
      @distributions.InverseCumulativeNormal::standard_value(0.75),
    )
  let f_mesher : &@grid.Fdm1dMesher = @models.FdmCEV1dMesher::new(
    self.f_grid,
    self.f0,
    upper_alpha,
    self.beta,
    maturity,
    eps=self.eps,
    scale_factor=self.scaling_factor,
    c_point=(strike, 0.025),
  )
  let norm_inv_eps = @distributions.InverseCumulativeNormal::standard_value(
    1.0 - self.eps,
  )
  let log_drift = -0.5 * self.nu * self.nu * maturity
  let vol_range = self.nu *
    @core_math.pow(maturity, 0.5) *
    norm_inv_eps *
    self.scaling_factor
  let log_alpha = @core_math.ln(self.alpha)
  let x_min = log_alpha + log_drift - vol_range
  let x_max = log_alpha + log_drift + vol_range
  let x_mesher : &@grid.Fdm1dMesher = @grid.Concentrating1dMesher::new(
    x_min,
    x_max,
    self.x_grid,
    c_point=log_alpha,
    density=0.1,
  )
  let mesher : &@grid.FdmMesher = @grid.FdmMesherComposite::two(
    f_mesher, x_mesher,
  )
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
  let f_locations = @grid.Fdm1dMesher::locations(f_mesher)
  let lower_bound = f_locations[0]
  let upper_bound = f_locations[f_locations.length() - 1]
  let boundaries : @grid.FdmBoundaryConditionSet = [
    @grid.FdmDiscountDirichletBoundary::new(
      mesher,
      curve,
      maturity,
      @valuation.Payoff::evaluate(payoff, upper_bound),
      0,
      @legacy.Upper,
    ),
    @grid.FdmDiscountDirichletBoundary::new(
      mesher,
      curve,
      maturity,
      @valuation.Payoff::evaluate(payoff, lower_bound),
      0,
      @legacy.Lower,
    ),
  ]
  let solver_desc = @models.FdmSolverDesc::new(
    mesher,
    boundaries,
    conditions,
    calculator,
    maturity,
    self.t_grid,
    self.damping_steps,
  )
  let op : &@grid.FdmLinearOpComposite = @models.FdmSabrOp::new(
    mesher,
    curve,
    self.f0,
    self.alpha,
    self.beta,
    self.nu,
    self.rho,
  )
  let solver = @solvers.Fdm2DimSolver::new(solver_desc, self.scheme_desc, op)
  results.instrument_results.set_values(
    value=solver.interpolateAt(self.f0, log_alpha),
  )
}

///|
pub impl @instruments.OneAssetOptionEngine for FdSabrVanillaEngine with fn core(
  self,
) {
  self.engine
}

///|
pub impl @valuation.AbstractPricingEngine for FdSabrVanillaEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for FdSabrVanillaEngine with fn reset(
  self,
) {
  @valuation.GenericEngine::reset(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for FdSabrVanillaEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
pub impl @observe.Observable for FdSabrVanillaEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}
