// Ported from QuantLib v1.44 ql/pricingengines/swaption/fdhullwhiteswaptionengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/swaption/fdhullwhiteswaptionengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
/// Finite-difference engine for swaptions under the Hull-White model.
pub struct FdHullWhiteSwaptionEngine {
  priv base : @framework.GenericModelEngine[
    @onefactor.HullWhite,
    @rates_options.SwaptionArguments,
    @rates_options.SwaptionResults,
  ]
  priv t_grid : Int32
  priv x_grid : Int32
  priv damping_steps : Int32
  priv inv_eps : Double
  priv scheme_desc : @fd_solvers.FdmSchemeDesc
}

///|
/// Constructs the engine with the time and rate grid sizes, damping steps,
/// mesher tail probability, and finite-difference scheme.
pub fn FdHullWhiteSwaptionEngine::new(
  model : @onefactor.HullWhite,
  t_grid~ : Int32 = 100,
  x_grid~ : Int32 = 100,
  damping_steps~ : Int32 = 0,
  inv_eps~ : Double = 1.0e-5,
  scheme_desc~ : @fd_solvers.FdmSchemeDesc = @fd_solvers.FdmSchemeDesc::douglas(),
) -> Self raise @base.QlError {
  let base = @framework.GenericModelEngine::from_model(
    @rates_options.SwaptionArguments::new(),
    @rates_options.SwaptionResults::new(),
    model,
  )
  { base, t_grid, x_grid, damping_steps, inv_eps, scheme_desc, }
}

///|
/// Prices the swaption by rolling back the Hull-White finite-difference PDE.
pub fn FdHullWhiteSwaptionEngine::calculate(
  self : Self,
) -> Unit raise @base.QlError {
  let model_handle = self.base.model()
  @base.ql_require(!model_handle.empty(), "no model specified")
  let model = model_handle.get()
  let arguments = self.base.get_arguments()
  let results = self.base.get_results()
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("exercise not set")
  }
  let swap = match arguments.swap {
    Some(swap) => swap
    None => @base.ql_fail("swap not set")
  }

  let term_structure = @models.TermStructureConsistentModel::term_structure(
    model,
  ).get()
  let day_counter = @curvebase.TermStructure::day_counter(term_structure)
  let reference_date = @curvebase.TermStructure::reference_date(term_structure)
  let maturity = day_counter.year_fraction(
    reference_date,
    @valuation.Exercise::last_date(exercise),
  )

  let mean_reversion = @base.ql_wrap(() => model.a())
  let volatility = @base.ql_wrap(() => model.sigma())
  let process = @processes.OrnsteinUhlenbeckProcess::new(
    mean_reversion, volatility,
  )
  let rate_mesher : &@grid.Fdm1dMesher = @grid.FdmSimpleProcess1dMesher::new(
    self.x_grid,
    process,
    maturity,
    t_avg_steps=1,
    epsilon=self.inv_eps,
  )
  let composite_mesher = @grid.FdmMesherComposite::one(rate_mesher)
  let mesher : &@grid.FdmMesher = composite_mesher

  let exercise_dates = @sorted_map.SortedMap::new()
  for exercise_date in @valuation.Exercise::dates(exercise) {
    let time = day_counter.year_fraction(reference_date, exercise_date)
    @base.ql_require(time >= 0.0, "exercise dates must not contain past date")
    exercise_dates.set(time, exercise_date)
  }

  let discount_curve = @models.TermStructureConsistentModel::term_structure(
    model,
  )
  let forwarding_curve = @swapbase.FixedVsFloatingSwap::ibor_index(swap)
    .forwarding_term_structure()
    .get()
  let discount_curve_value = discount_curve.get()
  @base.ql_require(
    @time.DayCounter::equal(
      @curvebase.TermStructure::day_counter(forwarding_curve),
      @curvebase.TermStructure::day_counter(discount_curve_value),
    ),
    "day counter of forward and discount curve must match",
  )
  @base.ql_require(
    @curvebase.TermStructure::reference_date(forwarding_curve) ==
    @curvebase.TermStructure::reference_date(discount_curve_value),
    "reference date of forward and discount curve must match",
  )

  let forwarding_curve_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  forwarding_curve_handle.link_to(Some(forwarding_curve))
  let forward_model = @base.ql_wrap(() => {
    @onefactor.HullWhite::new(
      forwarding_curve_handle,
      a=mean_reversion,
      sigma=volatility,
    )
  })
  let calculator = @fdm_models.FdmAffineModelSwapInnerValue::new(
    model, forward_model, swap, exercise_dates, mesher, 0,
  )
  let calculator_trait : &@fdm_models.FdmInnerValueCalculator = calculator
  let conditions = @fdm_models.FdmStepConditionComposite::vanillaComposite(
    [],
    exercise,
    mesher,
    calculator_trait,
    reference_date,
    day_counter,
  )
  let solver_desc = @fdm_models.FdmSolverDesc::new(
    mesher,
    [],
    conditions,
    calculator_trait,
    maturity,
    self.t_grid,
    self.damping_steps,
  )

  let solver_model : @observe.Handle[@onefactor.HullWhite] = @observe.Handle::new(model => {
      @observe.Observable::node(model)
    },
  )
  solver_model.link_to(Some(model))
  let solver = @fd_solvers.FdmHullWhiteSolver::new(
    solver_model,
    solver_desc,
    scheme_desc=self.scheme_desc,
  )
  results.set_values(value=@base.ql_wrap(() => solver.valueAt(0.0)))
}

///|
pub impl @observe.Observable for FdHullWhiteSwaptionEngine with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @rates_options.SwaptionEngine for FdHullWhiteSwaptionEngine with fn core(
  self,
) {
  self.base.engine()
}

///|
pub impl @valuation.AbstractPricingEngine for FdHullWhiteSwaptionEngine with fn reset(
  self,
) {
  self.base.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for FdHullWhiteSwaptionEngine with fn calculate(
  self,
) raise {
  FdHullWhiteSwaptionEngine::calculate(self)
}

///|
pub impl @valuation.AbstractPricingEngine for FdHullWhiteSwaptionEngine with fn publish_self(
  self,
) {
  @rates_options.publish_swaption_engine(self)
}
