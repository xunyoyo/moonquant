// Ported from QuantLib v1.44 ql/pricingengines/swaption/fdg2swaptionengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/swaption/fdg2swaptionengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
/// Finite-difference engine for swaptions under the two-factor G2 model.
pub struct FdG2SwaptionEngine {
  priv base : @framework.GenericModelEngine[
    @twofactormodels.G2,
    @rates_options.SwaptionArguments,
    @rates_options.SwaptionResults,
  ]
  priv t_grid : Int32
  priv x_grid : Int32
  priv y_grid : Int32
  priv damping_steps : Int32
  priv inv_eps : Double
  priv scheme_desc : @fd_solvers.FdmSchemeDesc
}

///|
pub fn FdG2SwaptionEngine::new(
  model : @twofactormodels.G2,
  t_grid~ : Int32 = 100,
  x_grid~ : Int32 = 50,
  y_grid~ : Int32 = 50,
  damping_steps~ : Int32 = 0,
  inv_eps~ : Double = 1.0e-5,
  scheme_desc~ : @fd_solvers.FdmSchemeDesc = @fd_solvers.FdmSchemeDesc::hundsdorfer(),
) -> Self raise @base.QlError {
  let base = @framework.GenericModelEngine::from_model(
    @rates_options.SwaptionArguments::new(),
    @rates_options.SwaptionResults::new(),
    model,
  )
  { base, t_grid, x_grid, y_grid, damping_steps, inv_eps, scheme_desc, }
}

///|
pub fn FdG2SwaptionEngine::calculate(self : Self) -> Unit raise @base.QlError {
  let model_handle = self.base.model()
  @base.ql_require(!model_handle.empty(), "no model specified")
  let model = model_handle.get()
  let term_structure = model.term_structure().get()
  let day_counter = @curvebase.TermStructure::day_counter(term_structure)
  let reference_date = @curvebase.TermStructure::reference_date(term_structure)
  let arguments = self.base.get_arguments()
  // D0317: report missing arguments before dereferencing them.
  guard arguments.exercise is Some(exercise) else {
    @base.ql_fail("exercise not set")
  }
  let maturity = day_counter.year_fraction(
    reference_date,
    @valuation.Exercise::last_date(exercise),
  )

  let a = @base.ql_wrap(() => model.a())
  let sigma = @base.ql_wrap(() => model.sigma())
  let b = @base.ql_wrap(() => model.b())
  let eta = @base.ql_wrap(() => model.eta())
  let x_process = @processes.OrnsteinUhlenbeckProcess::new(a, sigma)
  let y_process = @processes.OrnsteinUhlenbeckProcess::new(b, eta)
  let x_mesher = @grid.FdmSimpleProcess1dMesher::new(
    self.x_grid,
    x_process,
    maturity,
    t_avg_steps=1,
    epsilon=self.inv_eps,
  )
  let y_mesher = @grid.FdmSimpleProcess1dMesher::new(
    self.y_grid,
    y_process,
    maturity,
    t_avg_steps=1,
    epsilon=self.inv_eps,
  )
  let mesher : &@grid.FdmMesher = @grid.FdmMesherComposite::two(
    x_mesher, y_mesher,
  )

  let exercise_dates = @sorted_map.SortedMap([])
  for date in @valuation.Exercise::dates(exercise) {
    let time = day_counter.year_fraction(reference_date, date)
    @base.ql_require(time >= 0.0, "exercise dates must not contain past date")
    exercise_dates.set(time, date)
  }

  guard arguments.swap is Some(swap) else { @base.ql_fail("swap not set") }
  let forwarding_curve = @swapbase.FixedVsFloatingSwap::ibor_index(swap)
    .forwarding_term_structure()
    .get()
  @base.ql_require(
    @time.DayCounter::equal(
      @curvebase.TermStructure::day_counter(forwarding_curve),
      day_counter,
    ),
    "day counter of forward and discount curve must match",
  )
  @base.ql_require(
    @curvebase.TermStructure::reference_date(forwarding_curve) == reference_date,
    "reference date of forward and discount curve must match",
  )
  let forwarding_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  forwarding_handle.link_to(Some(forwarding_curve))
  let forward_model = @base.ql_wrap(() => {
    @twofactormodels.G2::new(
      forwarding_handle,
      a~,
      sigma~,
      b~,
      eta~,
      rho=model.rho(),
    )
  })
  let calculator : &@fdm_models.FdmInnerValueCalculator = @fdm_models.FdmAffineModelSwapInnerValue::new(
    model, forward_model, swap, exercise_dates, mesher, 0,
  )
  let conditions = @fdm_models.FdmStepConditionComposite::vanillaComposite(
    [],
    exercise,
    mesher,
    calculator,
    reference_date,
    day_counter,
  )
  let solver_desc = @fdm_models.FdmSolverDesc::new(
    mesher,
    [],
    conditions,
    calculator,
    maturity,
    self.t_grid,
    self.damping_steps,
  )
  let solver = @fd_solvers.FdmG2Solver::new(
    model_handle,
    solver_desc,
    scheme_desc=self.scheme_desc,
  )
  let results = self.base.get_results()
  results.set_values(
    value=@base.ql_wrap(() => solver.valueAt(0.0, 0.0)),
    error_estimate?=results.error_estimate,
    valuation_date?=results.valuation_date,
  )
}

///|
pub impl @observe.Observable for FdG2SwaptionEngine with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @rates_options.SwaptionEngine for FdG2SwaptionEngine with fn core(self) {
  self.base.engine()
}

///|
pub impl @valuation.AbstractPricingEngine for FdG2SwaptionEngine with fn reset(
  self,
) {
  self.base.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for FdG2SwaptionEngine with fn calculate(
  self,
) raise {
  FdG2SwaptionEngine::calculate(self)
}

///|
pub impl @valuation.AbstractPricingEngine for FdG2SwaptionEngine with fn publish_self(
  self,
) {
  @rates_options.publish_swaption_engine(self)
}
