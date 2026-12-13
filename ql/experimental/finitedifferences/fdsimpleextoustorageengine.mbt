// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdsimpleextoustorageengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdsimpleextoustorageengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen
// Copyright (C) 2014 Ralph Schreyer

///|
priv struct FdmStorageValue {
  mesher : &@grid.FdmMesher
}

///|
fn FdmStorageValue::innerValue(
  self : FdmStorageValue,
  iter : @grid.FdmLinearOpIterator,
  _time : Double,
) -> Double {
  @core_math.exp(@grid.FdmMesher::location(self.mesher, iter, 0)) *
  @grid.FdmMesher::location(self.mesher, iter, 1)
}

///|
impl @models.FdmInnerValueCalculator for FdmStorageValue with fn innerValue(
  self,
  iter,
  time,
) {
  self.innerValue(iter, time)
}

///|
impl @models.FdmInnerValueCalculator for FdmStorageValue with fn avgInnerValue(
  self,
  iter,
  time,
) {
  self.innerValue(iter, time)
}

///|
priv struct StorageLevel(Double)

///|
impl Eq for StorageLevel with fn equal(self, other) {
  @math.close_enough(self.0, other.0, n=100)
}

///|
impl Compare for StorageLevel with fn compare(self, other) {
  if self == other {
    0
  } else {
    self.0.compare(other.0)
  }
}

///|
pub struct FdSimpleExtOUStorageEngine {
  priv engine : @valuation.GenericEngine[
    @options.VanillaStorageOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @experimental_processes.ExtendedOrnsteinUhlenbeckProcess
  priv r_ts : &@yield.YieldTermStructure
  priv t_grid : Int32
  priv x_grid : Int32
  priv y_grid : Int32?
  priv shape : Shape?
  priv scheme_desc : @solvers.FdmSchemeDesc
}

///|
pub fn FdSimpleExtOUStorageEngine::new(
  process : @experimental_processes.ExtendedOrnsteinUhlenbeckProcess,
  r_ts : &@yield.YieldTermStructure,
  t_grid~ : Int32 = 50,
  x_grid~ : Int32 = 100,
  y_grid? : Int32,
  shape? : Shape,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::douglas(),
) -> FdSimpleExtOUStorageEngine {
  {
    engine: @valuation.GenericEngine::new(
      @options.VanillaStorageOptionArguments::new(),
      @instruments.OneAssetOptionResults::new(),
    ),
    process,
    r_ts,
    t_grid,
    x_grid,
    y_grid,
    shape,
    scheme_desc,
  }
}

///|
pub fn FdSimpleExtOUStorageEngine::calculate(
  self : FdSimpleExtOUStorageEngine,
) -> Unit raise {
  let arguments = self.engine.get_arguments()
  guard arguments.exercise is Some(exercise) else {
    @base.ql_fail("no exercise given")
  }
  guard (arguments.capacity, arguments.load, arguments.change_rate)
    is (Some(capacity), Some(load), Some(change_rate)) else {
    @base.ql_fail("incomplete storage option arguments")
  }
  @base.ql_require(
    @valuation.Exercise::type_(exercise) == @valuation.Bermudan,
    "Bermudan exercise supported only",
  )

  let day_counter = @curvebase.TermStructure::day_counter(self.r_ts)
  let reference_date = @curvebase.TermStructure::reference_date(self.r_ts)
  let maturity = @time.DayCounter::year_fraction(
    day_counter,
    reference_date,
    @valuation.Exercise::last_date(exercise),
  )
  let x_mesher : &@grid.Fdm1dMesher = @grid.FdmSimpleProcess1dMesher::new(
    self.x_grid,
    self.process,
    maturity,
  )
  let storage_mesher : &@grid.Fdm1dMesher = match self.y_grid {
    Some(y_grid) if !@base.is_null(y_grid) => {
      let uniform : &@grid.Fdm1dMesher = @grid.Uniform1dMesher::new(
        0.0, capacity, y_grid,
      )
      uniform
    }
    _ => {
      @base.ql_require(change_rate > 0.0, "positive change rate required")
      let storage_values = @sorted_set.singleton(StorageLevel(capacity))
      for level = 0.0; level <= capacity; level = level + change_rate {
        storage_values.insert(StorageLevel(level))
        storage_values.insert(StorageLevel(capacity - level))
      }
      @grid.Predefined1dMesher::new(
        storage_values.iter().map(level => level.0).to_array(),
      )
    }
  }
  let mesher : &@grid.FdmMesher = @grid.FdmMesherComposite::two(
    x_mesher, storage_mesher,
  )
  let storage_calculator : &@models.FdmInnerValueCalculator = FdmStorageValue::{
    mesher,
  }
  let exercise_times = []
  for date in @valuation.Exercise::dates(exercise) {
    let time = @time.DayCounter::year_fraction(
      day_counter, reference_date, date,
    )
    @base.ql_require(time >= 0.0, "exercise dates must not contain past date")
    exercise_times.push(time)
  }
  let payoff : &@valuation.Payoff = @instruments.PlainVanillaPayoff::new(
    @valuation.Call,
    0.0,
  )
  let underlying_calculator : &@models.FdmInnerValueCalculator = FdmExpExtOUInnerValueCalculator::new(
    payoff,
    mesher,
    shape?=self.shape,
  )
  let condition = @models.FdmSimpleStorageCondition::new(
    exercise_times, mesher, underlying_calculator, change_rate,
  )
  let conditions = @models.FdmStepConditionComposite::new([exercise_times][:], [
    condition.as_step_condition(),
  ])
  let solver_desc = @models.FdmSolverDesc::new(
    mesher,
    [],
    conditions,
    storage_calculator,
    maturity,
    self.t_grid,
    0,
  )
  let op : &@grid.FdmLinearOpComposite = FdmExtendedOrnsteinUhlenbeckOp::new(
    mesher,
    self.process,
    self.r_ts,
    [],
  )
  let solver = @solvers.Fdm2DimSolver::new(solver_desc, self.scheme_desc, op)
  let value = solver.interpolateAt(
    @processes.StochasticProcess1D::x0(self.process),
    load,
  )
  self.engine.get_results().instrument_results.set_values(value~)
}

///|
pub impl @observe.Observable for FdSimpleExtOUStorageEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for FdSimpleExtOUStorageEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for FdSimpleExtOUStorageEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.VanillaStorageOptionEngine for FdSimpleExtOUStorageEngine with fn core(
  self,
) {
  self.engine
}
