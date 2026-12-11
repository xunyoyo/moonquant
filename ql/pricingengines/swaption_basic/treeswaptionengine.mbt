// Ported from QuantLib v1.44 ql/pricingengines/swaption/treeswaptionengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/swaption/treeswaptionengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2005, 2007 StatPro Italia srl

///|
/// Numerical lattice engine for swaptions.
pub struct TreeSwaptionEngine {
  priv base : @framework.LatticeShortRateModelEngineBase[
    @rates_options.SwaptionArguments,
    @rates_options.SwaptionResults,
  ]
  priv term_structure : @observe.Handle[&@yield.YieldTermStructure]
}

///|
/// Pricing-engine family for swaptions.
pub(open) trait SwaptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    @rates_options.SwaptionArguments,
    @rates_options.SwaptionResults,
  ]
}

///|
fn TreeSwaptionEngine::with_base(
  base : @framework.LatticeShortRateModelEngineBase[
    @rates_options.SwaptionArguments,
    @rates_options.SwaptionResults,
  ],
  term_structure : @observe.Handle[&@yield.YieldTermStructure]?,
) -> TreeSwaptionEngine raise @base.QlError {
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
pub fn TreeSwaptionEngine::new(
  model : &@models.ShortRateModel,
  time_steps : Int32,
  term_structure? : @observe.Handle[&@yield.YieldTermStructure],
) -> TreeSwaptionEngine raise @base.QlError {
  let base = @framework.LatticeShortRateModelEngineBase::with_model_and_steps(
    @rates_options.SwaptionArguments::new(),
    @valuation.InstrumentResults::new(),
    model,
    time_steps,
  )
  TreeSwaptionEngine::with_base(base, term_structure)
}

///|
/// Constructs an engine from a short-rate model handle and a fixed step count.
pub fn TreeSwaptionEngine::with_handle_and_steps(
  model : @observe.Handle[&@models.ShortRateModel],
  time_steps : Int32,
  term_structure? : @observe.Handle[&@yield.YieldTermStructure],
) -> TreeSwaptionEngine raise @base.QlError {
  let base = @framework.LatticeShortRateModelEngineBase::with_handle_and_steps(
    @rates_options.SwaptionArguments::new(),
    @valuation.InstrumentResults::new(),
    model,
    time_steps,
  )
  TreeSwaptionEngine::with_base(base, term_structure)
}

///|
/// Constructs an engine using an explicit lattice time grid.
pub fn TreeSwaptionEngine::with_time_grid(
  model : &@models.ShortRateModel,
  time_grid : @lattice.TimeGrid,
  term_structure? : @observe.Handle[&@yield.YieldTermStructure],
) -> TreeSwaptionEngine raise {
  let base = @framework.LatticeShortRateModelEngineBase::with_model_and_time_grid(
    @rates_options.SwaptionArguments::new(),
    @valuation.InstrumentResults::new(),
    model,
    time_grid,
  )
  TreeSwaptionEngine::with_base(base, term_structure)
}

///|
pub impl @observe.Observable for TreeSwaptionEngine with fn node(self) {
  @observe.Observable::node(self.base.generic_engine())
}

///|
pub impl SwaptionEngine for TreeSwaptionEngine with fn core(self) {
  self.base.generic_engine().engine()
}

///|
pub impl @rates_options.SwaptionEngine for TreeSwaptionEngine with fn core(self) {
  self.base.generic_engine().engine()
}

///|
pub impl @valuation.AbstractPricingEngine for TreeSwaptionEngine with fn reset(
  self,
) {
  self.base.generic_engine().reset()
}

///|
pub impl @valuation.AbstractPricingEngine for TreeSwaptionEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for TreeSwaptionEngine with fn publish_self(
  self,
) {
  @rates_options.publish_swaption_engine(self)
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeSwaptionEngine with fn time_grid(
  self,
) {
  self.base.time_grid()
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeSwaptionEngine with fn set_time_grid(
  self,
  grid,
) {
  self.base.set_time_grid(grid)
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeSwaptionEngine with fn time_steps(
  self,
) {
  self.base.time_steps()
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeSwaptionEngine with fn set_time_steps(
  self,
  steps,
) {
  self.base.set_time_steps(steps)
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeSwaptionEngine with fn lattice(
  self,
) raise {
  self.base.lattice()
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeSwaptionEngine with fn set_lattice(
  self,
  lattice,
) {
  self.base.set_lattice(lattice)
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeSwaptionEngine with fn model(
  self,
) {
  self.base.generic_engine().model()
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeSwaptionEngine with fn rebuild_lattice(
  self,
) raise {
  self.base.rebuild_lattice()
}

///|
pub fn TreeSwaptionEngine::calculate(self : Self) -> Unit raise {
  let engine = self.base.generic_engine()
  let arguments = engine.get_arguments()
  @base.ql_require(
    arguments.settlement_method !=
    Some(@rates_options.SettlementMethod::ParYieldCurve),
    "cash settled (ParYieldCurve) swaptions not priced with TreeSwaptionEngine",
  )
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
  let swaption = DiscretizedSwaption::new(
    arguments, reference_date, day_counter,
  )
  let times = @lattice.DiscretizedAsset::mandatory_times(swaption)
  let lattice = match self.base.lattice() {
    Some(lattice) => lattice
    None => {
      let grid = @lattice.TimeGrid::from_iter_with_steps(
        times.iter(),
        self.base.time_steps(),
      )
      model.tree(grid)
    }
  }
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("exercise not set")
  }
  let exercise_dates = @valuation.Exercise::dates(exercise)
  @base.ql_require(!exercise_dates.is_empty(), "exercise dates are empty")
  let stopping_times = Array::make(exercise_dates.length(), 0.0)
  for i in 0..<exercise_dates.length() {
    stopping_times[i] = day_counter.year_fraction(
      reference_date,
      exercise_dates[i],
    )
  }
  @lattice.DiscretizedAsset::initialize(
    swaption,
    lattice,
    stopping_times[stopping_times.length() - 1],
  )
  let mut next_exercise = None
  for stopping_time in stopping_times {
    if next_exercise is None && stopping_time >= 0.0 {
      next_exercise = Some(stopping_time)
    }
  }
  let next_exercise = match next_exercise {
    Some(time) => time
    None => @base.ql_fail("no exercise date on or after reference date")
  }
  @lattice.DiscretizedAsset::rollback(swaption, next_exercise)
  let value = @lattice.DiscretizedAsset::present_value(swaption)
  let results = engine.get_results()
  results.set_values(
    value~,
    error_estimate?=results.error_estimate,
    valuation_date?=results.valuation_date,
  )
}
