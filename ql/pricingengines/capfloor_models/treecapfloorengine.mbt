// Ported from QuantLib v1.44 ql/pricingengines/capfloor/treecapfloorengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/capfloor/treecapfloorengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb

///|
/// Numerical lattice engine for cap/floors.
pub struct TreeCapFloorEngine {
  priv base : @framework.LatticeShortRateModelEngineBase[
    @capfloor.CapFloorArguments,
    @valuation.InstrumentResults,
  ]
  priv term_structure : @observe.Handle[&@yield.YieldTermStructure]
}

///|
fn TreeCapFloorEngine::with_base(
  base : @framework.LatticeShortRateModelEngineBase[
    @capfloor.CapFloorArguments,
    @valuation.InstrumentResults,
  ],
  term_structure : @observe.Handle[&@yield.YieldTermStructure]?,
) -> TreeCapFloorEngine raise @base.QlError {
  let term_structure = match term_structure {
    Some(handle) => handle
    None => @observe.Handle::new(curve => @observe.Observable::node(curve))
  }
  @observe.Observable::node(base.generic_engine()).register_with(
    @observe.Observable::node(term_structure),
  )
  { base, term_structure, }
}

///|
/// Constructs an engine using a fixed number of lattice steps.
pub fn TreeCapFloorEngine::new(
  model : &@models.ShortRateModel,
  time_steps : Int32,
  term_structure? : @observe.Handle[&@yield.YieldTermStructure],
) -> TreeCapFloorEngine raise @base.QlError {
  let base = @framework.LatticeShortRateModelEngineBase::with_model_and_steps(
    @capfloor.CapFloorArguments::new(),
    @valuation.InstrumentResults::new(),
    model,
    time_steps,
  )
  TreeCapFloorEngine::with_base(base, term_structure)
}

///|
/// Constructs an engine from an explicit lattice time grid.
pub fn TreeCapFloorEngine::with_time_grid(
  model : &@models.ShortRateModel,
  time_grid : @lattice.TimeGrid,
  term_structure? : @observe.Handle[&@yield.YieldTermStructure],
) -> TreeCapFloorEngine raise {
  let base = @framework.LatticeShortRateModelEngineBase::with_model_and_time_grid(
    @capfloor.CapFloorArguments::new(),
    @valuation.InstrumentResults::new(),
    model,
    time_grid,
  )
  TreeCapFloorEngine::with_base(base, term_structure)
}

///|
/// Pricing-engine family for cap/floors.
pub impl @capfloor.CapFloorEngine for TreeCapFloorEngine with fn core(self) {
  self.base.generic_engine().engine()
}

///|
pub impl @observe.Observable for TreeCapFloorEngine with fn node(self) {
  @observe.Observable::node(self.base.generic_engine())
}

///|
pub impl @valuation.AbstractPricingEngine for TreeCapFloorEngine with fn reset(
  self,
) {
  self.base.generic_engine().reset()
}

///|
pub impl @valuation.AbstractPricingEngine for TreeCapFloorEngine with fn publish_self(
  self,
) {
  @capfloor.publish_cap_floor_engine(self)
}

///|
pub impl @valuation.AbstractPricingEngine for TreeCapFloorEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeCapFloorEngine with fn time_grid(
  self,
) {
  self.base.time_grid()
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeCapFloorEngine with fn set_time_grid(
  self,
  grid,
) {
  self.base.set_time_grid(grid)
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeCapFloorEngine with fn time_steps(
  self,
) {
  self.base.time_steps()
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeCapFloorEngine with fn set_time_steps(
  self,
  steps,
) {
  self.base.set_time_steps(steps)
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeCapFloorEngine with fn lattice(
  self,
) raise {
  self.base.lattice()
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeCapFloorEngine with fn set_lattice(
  self,
  lattice,
) {
  self.base.set_lattice(lattice)
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeCapFloorEngine with fn model(
  self,
) {
  self.base.generic_engine().model()
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeCapFloorEngine with fn rebuild_lattice(
  self,
) raise {
  self.base.rebuild_lattice()
}

///|
/// Prices the cap/floor by rolling its discretized value back to the start.
pub fn TreeCapFloorEngine::calculate(self : Self) -> Unit raise {
  let engine = self.base.generic_engine()
  let model_handle = engine.model()
  @base.ql_require(!model_handle.empty(), "no model specified")
  let model = model_handle.get()
  let curve_handle = match
    @models.ShortRateModel::as_term_structure_consistent_model(model) {
    Some(consistent_model) =>
      @models.TermStructureConsistentModel::term_structure(consistent_model)
    None => self.term_structure
  }
  let curve = curve_handle.get()
  let reference_date = @curvebase.TermStructure::reference_date(curve)
  let day_counter = @curvebase.TermStructure::day_counter(curve)
  let arguments = engine.get_arguments()
  let capfloor = DiscretizedCapFloor::new(
    arguments, reference_date, day_counter,
  )
  let lattice = match self.base.lattice() {
    Some(lattice) => lattice
    None => {
      let times = @lattice.DiscretizedAsset::mandatory_times(capfloor)
      let time_grid = @lattice.TimeGrid::from_iter_with_steps(
        times.iter(),
        self.base.time_steps(),
      )
      model.tree(time_grid)
    }
  }
  let first_time = day_counter.year_fraction(
    reference_date,
    arguments.start_dates[0],
  )
  let last_time = day_counter.year_fraction(
    reference_date,
    arguments.end_dates[arguments.end_dates.length() - 1],
  )
  @lattice.DiscretizedAsset::initialize(capfloor, lattice, last_time)
  @lattice.DiscretizedAsset::rollback(capfloor, first_time)
  let value = @lattice.DiscretizedAsset::present_value(capfloor)
  let results = engine.get_results()
  results.set_values(
    value~,
    error_estimate?=results.error_estimate,
    valuation_date?=results.valuation_date,
  )
}
