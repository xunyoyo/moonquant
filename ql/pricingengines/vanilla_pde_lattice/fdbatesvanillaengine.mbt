// Ported from QuantLib v1.44 ql/pricingengines/vanilla/fdbatesvanillaengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/fdbatesvanillaengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Klaus Spanderen

///|
/// Model interface shared by Bates models accepted by the finite-difference engine.
pub(open) trait FdBatesModel: @observe.Observable {
  fn heston_model(Self) -> @equity_models.HestonModel
  fn process(Self) -> @heston.BatesProcess
}

///|
pub impl FdBatesModel for @equity_models.BatesModel with fn heston_model(self) {
  @equity_models.BatesModel::heston_model(self)
}

///|
pub impl FdBatesModel for @equity_models.BatesModel with fn process(self) {
  @equity_models.BatesModel::process(self)
}

///|
pub impl FdBatesModel for @equity_models.BatesDetJumpModel with fn heston_model(
  self,
) {
  @equity_models.BatesDetJumpModel::heston_model(self)
}

///|
pub impl FdBatesModel for @equity_models.BatesDetJumpModel with fn process(self) {
  @equity_models.BatesDetJumpModel::process(self)
}

///|
/// Partial integro-differential finite-difference engine for Bates vanilla options.
pub struct FdBatesVanillaEngine {
  priv engine : @framework.GenericModelEngine[
    &FdBatesModel,
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv dividends : @instruments.DividendSchedule
  priv t_grid : Int32
  priv x_grid : Int32
  priv v_grid : Int32
  priv damping_steps : Int32
  priv scheme_desc : @solvers.FdmSchemeDesc
}

///|
pub fn FdBatesVanillaEngine::new(
  model : &FdBatesModel,
  t_grid~ : Int32 = 100,
  x_grid~ : Int32 = 100,
  v_grid~ : Int32 = 50,
  damping_steps~ : Int32 = 0,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::hundsdorfer(),
) -> FdBatesVanillaEngine raise @base.QlError {
  FdBatesVanillaEngine::with_dividends(
    model,
    [],
    t_grid~,
    x_grid~,
    v_grid~,
    damping_steps~,
    scheme_desc~,
  )
}

///|
pub fn FdBatesVanillaEngine::with_dividends(
  model : &FdBatesModel,
  dividends : @instruments.DividendSchedule,
  t_grid~ : Int32 = 100,
  x_grid~ : Int32 = 100,
  v_grid~ : Int32 = 50,
  damping_steps~ : Int32 = 0,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::hundsdorfer(),
) -> FdBatesVanillaEngine raise @base.QlError {
  let engine = @framework.GenericModelEngine::from_model(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
    model,
  )
  {
    engine,
    dividends: dividends.copy(),
    t_grid,
    x_grid,
    v_grid,
    damping_steps,
    scheme_desc,
  }
}

///|
pub fn FdBatesVanillaEngine::calculate(
  self : FdBatesVanillaEngine,
) -> Unit raise {
  let model = self.engine.model().get()
  let helper = @heston_engine.FdHestonVanillaEngine::with_dividends(
    model.heston_model(),
    self.dividends,
    t_grid=self.t_grid,
    x_grid=self.x_grid,
    v_grid=self.v_grid,
    damping_steps=self.damping_steps,
    scheme_desc=self.scheme_desc,
  )
  let arguments = self.engine.get_arguments()
  let helper_arguments = helper.core().get_arguments()
  helper_arguments.set_payoff(arguments.payoff)
  helper_arguments.set_exercise(arguments.exercise)
  let solver_desc = helper.getSolverDesc(2.0)

  let process = model.process()
  let handle = @observe.Handle::new(fn(process : @heston.BatesProcess) {
    @processes.StochasticProcess::node(process)
  })
  handle.link_to(Some(process))
  let solver = @solvers.FdmBatesSolver::new(
    handle,
    solver_desc,
    scheme_desc=self.scheme_desc,
  )
  let v0 = process.v0()
  let spot = process.s0().get().value()
  let results = self.engine.get_results()
  results.instrument_results.set_values(value=solver.valueAt(spot, v0))
  results.greeks.set_delta(Some(solver.deltaAt(spot, v0)))
  results.greeks.set_gamma(Some(solver.gammaAt(spot, v0)))
  results.greeks.set_theta(Some(solver.thetaAt(spot, v0)))
}

///|
pub impl @instruments.OneAssetOptionEngine for FdBatesVanillaEngine with fn core(
  self,
) {
  self.engine.engine()
}

///|
pub impl @valuation.AbstractPricingEngine for FdBatesVanillaEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for FdBatesVanillaEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for FdBatesVanillaEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
pub impl @observe.Observable for FdBatesVanillaEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}
