// Ported from QuantLib v1.44 ql/pricingengines/swap/treeswapengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/swap/treeswapengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2005, 2007 StatPro Italia srl

///|
/// Numerical lattice engine for fixed-versus-floating swaps.
pub struct TreeVanillaSwapEngine {
  priv base : @framework.LatticeShortRateModelEngineBase[
    @swapbase.FixedVsFloatingSwapArguments,
    @swapbase.FixedVsFloatingSwapResults,
  ]
  priv term_structure : @observe.Handle[&@yield.YieldTermStructure]
}

///|
fn TreeVanillaSwapEngine::with_base(
  base : @framework.LatticeShortRateModelEngineBase[
    @swapbase.FixedVsFloatingSwapArguments,
    @swapbase.FixedVsFloatingSwapResults,
  ],
  term_structure : @observe.Handle[&@yield.YieldTermStructure]?,
) -> TreeVanillaSwapEngine raise @base.QlError {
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
/// Constructs a swap engine using a fixed number of lattice steps.
pub fn TreeVanillaSwapEngine::new(
  model : &@models.ShortRateModel,
  time_steps : Int32,
  term_structure? : @observe.Handle[&@yield.YieldTermStructure],
) -> TreeVanillaSwapEngine raise @base.QlError {
  let base = @framework.LatticeShortRateModelEngineBase::with_model_and_steps(
    @swapbase.FixedVsFloatingSwapArguments::new(),
    @swapbase.FixedVsFloatingSwapResults::new(),
    model,
    time_steps,
  )
  TreeVanillaSwapEngine::with_base(base, term_structure)
}

///|
/// Constructs a swap engine using an explicit lattice time grid.
pub fn TreeVanillaSwapEngine::with_time_grid(
  model : &@models.ShortRateModel,
  time_grid : @lattice.TimeGrid,
  term_structure? : @observe.Handle[&@yield.YieldTermStructure],
) -> TreeVanillaSwapEngine raise {
  let base = @framework.LatticeShortRateModelEngineBase::with_model_and_time_grid(
    @swapbase.FixedVsFloatingSwapArguments::new(),
    @swapbase.FixedVsFloatingSwapResults::new(),
    model,
    time_grid,
  )
  TreeVanillaSwapEngine::with_base(base, term_structure)
}

///|
pub impl @observe.Observable for TreeVanillaSwapEngine with fn node(self) {
  @observe.Observable::node(self.base.generic_engine())
}

///|
pub impl @swapbase.FixedVsFloatingSwapEngine for TreeVanillaSwapEngine with fn core(
  self,
) {
  self.base.generic_engine().engine()
}

///|
pub impl @valuation.AbstractPricingEngine for TreeVanillaSwapEngine with fn reset(
  self,
) {
  self.base.generic_engine().reset()
}

///|
pub impl @valuation.AbstractPricingEngine for TreeVanillaSwapEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeVanillaSwapEngine with fn time_grid(
  self,
) {
  self.base.time_grid()
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeVanillaSwapEngine with fn set_time_grid(
  self,
  grid,
) {
  self.base.set_time_grid(grid)
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeVanillaSwapEngine with fn time_steps(
  self,
) {
  self.base.time_steps()
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeVanillaSwapEngine with fn set_time_steps(
  self,
  steps,
) {
  self.base.set_time_steps(steps)
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeVanillaSwapEngine with fn lattice(
  self,
) raise {
  self.base.lattice()
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeVanillaSwapEngine with fn set_lattice(
  self,
  lattice,
) {
  self.base.set_lattice(lattice)
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeVanillaSwapEngine with fn model(
  self,
) {
  self.base.generic_engine().model()
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeVanillaSwapEngine with fn rebuild_lattice(
  self,
) raise {
  self.base.rebuild_lattice()
}

///|
pub fn TreeVanillaSwapEngine::calculate(self : Self) -> Unit raise {
  let engine = self.base.generic_engine()
  let model_handle = engine.model()
  @base.ql_require(!model_handle.empty(), "no model specified")
  let model = model_handle.get()
  // treeswapengine.cpp:50-58 uses dynamic_pointer_cast (K0053).
  let curve_handle = match
    @models.ShortRateModel::as_term_structure_consistent_model(model) {
    Some(consistent_model) =>
      @models.TermStructureConsistentModel::term_structure(consistent_model)
    None => self.term_structure
  }
  let curve = curve_handle.get()
  let reference_date = @curvebase.TermStructure::reference_date(curve)
  let day_counter = @curvebase.TermStructure::day_counter(curve)

  let swap = DiscretizedSwap::new(
    engine.get_arguments(),
    reference_date,
    day_counter,
  )
  let times = swap.mandatory_times()
  // The framework refreshes the explicit-grid lattice on demand (K0046).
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
  @base.ql_require(!times.is_empty(), "no mandatory swap times")
  let mut max_time = times[0]
  for i in 1..<times.length() {
    if times[i] > max_time {
      max_time = times[i]
    }
  }
  @lattice.DiscretizedAsset::initialize(swap, lattice, max_time)
  @lattice.DiscretizedAsset::rollback(swap, 0.0)
  let value = @lattice.DiscretizedAsset::present_value(swap)
  let results = engine.get_results().swap_results.instrument_results
  results.set_values(
    value~,
    error_estimate?=results.error_estimate,
    valuation_date?=results.valuation_date,
  )
}
