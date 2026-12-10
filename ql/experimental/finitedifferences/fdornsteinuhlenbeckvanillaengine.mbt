// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdornsteinuhlenbeckvanillaengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdornsteinuhlenbeckvanillaengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2016 Klaus Spanderen

///|
priv struct FdmOUInnerValue {
  payoff_ : &@valuation.Payoff
  mesher_ : &@grid.FdmMesher
  direction_ : Int32
}

///|
fn FdmOUInnerValue::innerValue(
  self : FdmOUInnerValue,
  iter : @grid.FdmLinearOpIterator,
  _t : Double,
) -> Double raise {
  let underlying = @grid.FdmMesher::location(
    self.mesher_,
    iter,
    self.direction_,
  )
  @valuation.Payoff::evaluate(self.payoff_, underlying)
}

///|
fn FdmOUInnerValue::avgInnerValue(
  self : FdmOUInnerValue,
  iter : @grid.FdmLinearOpIterator,
  t : Double,
) -> Double raise {
  self.innerValue(iter, t)
}

///|
impl @models.FdmInnerValueCalculator for FdmOUInnerValue with fn innerValue(
  self,
  iter,
  t,
) {
  self.innerValue(iter, t)
}

///|
impl @models.FdmInnerValueCalculator for FdmOUInnerValue with fn avgInnerValue(
  self,
  iter,
  t,
) {
  self.avgInnerValue(iter, t)
}

///|
pub struct FdOrnsteinUhlenbeckVanillaEngine {
  engine_ : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  process_ : @process_core.OrnsteinUhlenbeckProcess
  r_ts_ : &@yield.YieldTermStructure
  priv dividends_ : @instruments.DividendSchedule
  t_grid_ : Int32
  x_grid_ : Int32
  damping_steps_ : Int32
  epsilon_ : Double
  scheme_desc_ : @solvers.FdmSchemeDesc
}

///|
pub fn FdOrnsteinUhlenbeckVanillaEngine::new(
  process : @process_core.OrnsteinUhlenbeckProcess,
  r_ts : &@yield.YieldTermStructure,
  t_grid~ : Int32 = 100,
  x_grid~ : Int32 = 100,
  damping_steps~ : Int32 = 0,
  epsilon~ : Double = 0.0001,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::douglas(),
) -> FdOrnsteinUhlenbeckVanillaEngine raise @base.QlError {
  FdOrnsteinUhlenbeckVanillaEngine::with_dividends(
    process,
    r_ts,
    [],
    t_grid~,
    x_grid~,
    damping_steps~,
    epsilon~,
    scheme_desc~,
  )
}

///|
pub fn FdOrnsteinUhlenbeckVanillaEngine::with_dividends(
  process : @process_core.OrnsteinUhlenbeckProcess,
  r_ts : &@yield.YieldTermStructure,
  dividends : @instruments.DividendSchedule,
  t_grid~ : Int32 = 100,
  x_grid~ : Int32 = 100,
  damping_steps~ : Int32 = 0,
  epsilon~ : Double = 0.0001,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::douglas(),
) -> FdOrnsteinUhlenbeckVanillaEngine raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(r_ts),
  )
  {
    engine_: engine,
    process_: process,
    r_ts_: r_ts,
    dividends_: dividends.copy(),
    t_grid_: t_grid,
    x_grid_: x_grid,
    damping_steps_: damping_steps,
    epsilon_: epsilon,
    scheme_desc_: scheme_desc,
  }
}

///|
pub fn FdOrnsteinUhlenbeckVanillaEngine::dividends(
  self : FdOrnsteinUhlenbeckVanillaEngine,
) -> @instruments.DividendSchedule {
  self.dividends_.copy()
}

///|
pub fn FdOrnsteinUhlenbeckVanillaEngine::calculate(
  self : FdOrnsteinUhlenbeckVanillaEngine,
) -> Unit raise {
  let arguments = self.engine_.get_arguments()
  let results = self.engine_.get_results()
  let payoff = match arguments.payoff {
    Some(payoff) =>
      match @instruments.as_striked_type_payoff(payoff) {
        Some(striked) => striked
        None => @base.ql_fail("non-striked payoff given")
      }
    None => @base.ql_fail("option arguments have no payoff")
  }
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("option arguments have no exercise")
  }
  let day_counter = @curvebase.TermStructure::day_counter(self.r_ts_)
  let reference_date = @curvebase.TermStructure::reference_date(self.r_ts_)
  let maturity = @time.DayCounter::year_fraction(
    day_counter,
    reference_date,
    @valuation.Exercise::last_date(exercise),
  )
  let equity_mesher : &@grid.Fdm1dMesher = @grid.FdmSimpleProcess1dMesher::new(
    self.x_grid_,
    self.process_,
    maturity,
    t_avg_steps=1,
    epsilon=self.epsilon_,
  )
  let mesher : &@grid.FdmMesher = @grid.FdmMesherComposite::one(equity_mesher)
  let calculator : &@models.FdmInnerValueCalculator = FdmOUInnerValue::{
    payoff_: payoff,
    mesher_: mesher,
    direction_: 0,
  }
  let conditions = @models.FdmStepConditionComposite::vanillaComposite(
    self.dividends_[:],
    exercise,
    mesher,
    calculator,
    reference_date,
    day_counter,
  )
  let solver_desc = @models.FdmSolverDesc::new(
    mesher,
    [],
    conditions,
    calculator,
    maturity,
    self.t_grid_,
    self.damping_steps_,
  )
  let op : &@grid.FdmLinearOpComposite = @models.FdmOrnsteinUhlenbeckOp::new(
    mesher,
    self.process_,
    self.r_ts_,
  )
  let solver = @solvers.Fdm1DimSolver::new(solver_desc, self.scheme_desc_, op)
  let spot = @processes.StochasticProcess1D::x0(self.process_)
  results.instrument_results.set_values(value=solver.interpolateAt(spot))
  results.greeks.set_delta(Some(solver.derivativeX(spot)))
  results.greeks.set_gamma(Some(solver.derivativeXX(spot)))
  let theta = solver.thetaAt(spot)
  results.greeks.set_theta(
    if @base.is_null(theta) {
      None
    } else {
      Some(theta)
    },
  )
}

///|
pub impl @valuation.AbstractPricingEngine for FdOrnsteinUhlenbeckVanillaEngine with fn reset(
  self,
) {
  @valuation.PricingEngineResults::reset(self.engine_.get_results())
}

///|
pub impl @valuation.AbstractPricingEngine for FdOrnsteinUhlenbeckVanillaEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for FdOrnsteinUhlenbeckVanillaEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
pub impl @instruments.OneAssetOptionEngine for FdOrnsteinUhlenbeckVanillaEngine with fn core(
  self,
) {
  self.engine_
}

///|
pub impl @observe.Observable for FdOrnsteinUhlenbeckVanillaEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine_)
}
