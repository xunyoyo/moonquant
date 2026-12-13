// Ported from QuantLib v1.44 ql/experimental/callablebonds/treecallablebondengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/callablebonds/treecallablebondengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Allen Kuo
// Copyright (C) 2021 Ralf Konrad Eckel

///|
/// Numerical lattice engine for callable and puttable fixed-rate bonds.
pub struct TreeCallableFixedRateBondEngine {
  priv base : @framework.LatticeShortRateModelEngineBase[
    CallableBondArguments,
    CallableBondResults,
  ]
  priv term_structure : @observe.Handle[&@yield.YieldTermStructure]
  priv mut term_structure_revision : UInt64
}

///|
/// Uses the given step count to build a grid that includes the bond's event times.
pub fn TreeCallableFixedRateBondEngine::new(
  model : &@models.ShortRateModel,
  time_steps : Int32,
  term_structure? : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  let base = @framework.LatticeShortRateModelEngineBase::with_model_and_steps(
    CallableBondArguments::new(),
    CallableBondResults::new(),
    model,
    time_steps,
  )
  TreeCallableFixedRateBondEngine::with_base(base, term_structure)
}

///|
/// Builds and caches the model's lattice on an explicit time grid.
pub fn TreeCallableFixedRateBondEngine::with_time_grid(
  model : &@models.ShortRateModel,
  time_grid : @lattice.TimeGrid,
  term_structure? : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise {
  let base = @framework.LatticeShortRateModelEngineBase::with_model_and_time_grid(
    CallableBondArguments::new(),
    CallableBondResults::new(),
    model,
    time_grid,
  )
  TreeCallableFixedRateBondEngine::with_base(base, term_structure)
}

///|
fn TreeCallableFixedRateBondEngine::with_base(
  base : @framework.LatticeShortRateModelEngineBase[
    CallableBondArguments,
    CallableBondResults,
  ],
  term_structure : @observe.Handle[&@yield.YieldTermStructure]?,
) -> Self raise @base.QlError {
  let term_structure = match term_structure {
    Some(handle) => handle
    None => @observe.Handle::new(curve => @observe.Observable::node(curve))
  }
  let curve_node = @observe.Observable::node(term_structure)
  @observe.Observable::node(base.generic_engine()).register_with(curve_node)
  { base, term_structure, term_structure_revision: curve_node.verify(), }
}

///|
fn TreeCallableFixedRateBondEngine::current_lattice(
  self : Self,
) -> &@lattice.Lattice? raise {
  // The framework tracks the model revision. A separate curve notification
  // also rebuilds a cached explicit-grid lattice on the next query (K0046).
  let revision = @observe.Observable::node(self.term_structure).verify()
  if revision != self.term_structure_revision {
    self.base.rebuild_lattice()
    self.term_structure_revision = revision
  }
  self.base.lattice()
}

///|
pub fn TreeCallableFixedRateBondEngine::calculate(self : Self) -> Unit raise {
  let engine = self.base.generic_engine()
  let arguments = engine.get_arguments()
  let spread = arguments.spread
  let model_handle = engine.model()
  @base.ql_require(!model_handle.empty(), "no model specified")
  let model = model_handle.get()
  let discount_curve = match
    @models.ShortRateModel::as_term_structure_consistent_model(model) {
    Some(consistent_model) =>
      @models.TermStructureConsistentModel::term_structure(consistent_model)
    None => self.term_structure
  }
  let callable_bond = DiscretizedCallableFixedRateBond::new(
    arguments, discount_curve,
  )
  let lattice = match self.current_lattice() {
    Some(lattice) => lattice
    None => {
      let times = callable_bond.mandatory_times()
      let grid = @lattice.TimeGrid::from_iter_with_steps(
        times.iter(),
        self.base.time_steps(),
      )
      model.tree(grid)
    }
  }
  if spread != 0.0 {
    // Cast the selected lattice itself, as in QuantLib (D0389, K0056).
    match @shortrate.as_short_rate_tree(lattice) {
      Some(tree) => tree.set_spread(spread)
      None =>
        @base.ql_require(
          false, "Spread is not supported for trees other than OneFactorModel",
        )
    }
  }
  let curve = discount_curve.get()
  let reference_date = @curvebase.TermStructure::reference_date(curve)
  let day_counter = @curvebase.TermStructure::day_counter(curve)
  let redemption_time = day_counter.year_fraction(
    reference_date,
    arguments.redemption_date,
  )
  @lattice.DiscretizedAsset::initialize(callable_bond, lattice, redemption_time)
  @lattice.DiscretizedAsset::rollback(callable_bond, 0.0)

  let results = engine.get_results().bond_results
  let value = @lattice.DiscretizedAsset::present_value(callable_bond)
  let instrument_results = results.instrument_results
  instrument_results.set_values(
    value~,
    error_estimate?=instrument_results.error_estimate,
    valuation_date?=instrument_results.valuation_date,
  )
  let discount = curve.discount(arguments.bond_arguments.settlement_date)
  results.settlement_value = Some(value / discount)
}

///|
/// Numerical lattice engine for callable and puttable zero-coupon bonds.
pub struct TreeCallableZeroCouponBondEngine {
  priv fixed_rate_engine : TreeCallableFixedRateBondEngine
}

///|
pub fn TreeCallableZeroCouponBondEngine::new(
  model : &@models.ShortRateModel,
  time_steps : Int32,
  term_structure? : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  {
    fixed_rate_engine: TreeCallableFixedRateBondEngine::new(
      model,
      time_steps,
      term_structure?,
    ),
  }
}

///|
pub fn TreeCallableZeroCouponBondEngine::with_time_grid(
  model : &@models.ShortRateModel,
  time_grid : @lattice.TimeGrid,
  term_structure? : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise {
  {
    fixed_rate_engine: TreeCallableFixedRateBondEngine::with_time_grid(
      model,
      time_grid,
      term_structure?,
    ),
  }
}

///|
pub fn TreeCallableZeroCouponBondEngine::calculate(self : Self) -> Unit raise {
  self.fixed_rate_engine.calculate()
}

///|
pub impl @observe.Observable for TreeCallableFixedRateBondEngine with fn node(
  self,
) {
  @observe.Observable::node(self.base.generic_engine())
}

///|
pub impl CallableBondEngine for TreeCallableFixedRateBondEngine with fn core(
  self,
) {
  self.base.generic_engine().engine()
}

///|
pub impl @valuation.AbstractPricingEngine for TreeCallableFixedRateBondEngine with fn reset(
  self,
) {
  self.base.generic_engine().reset()
}

///|
pub impl @valuation.AbstractPricingEngine for TreeCallableFixedRateBondEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeCallableFixedRateBondEngine with fn time_grid(
  self,
) {
  self.base.time_grid()
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeCallableFixedRateBondEngine with fn set_time_grid(
  self,
  grid,
) {
  self.base.set_time_grid(grid)
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeCallableFixedRateBondEngine with fn time_steps(
  self,
) {
  self.base.time_steps()
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeCallableFixedRateBondEngine with fn set_time_steps(
  self,
  steps,
) {
  self.base.set_time_steps(steps)
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeCallableFixedRateBondEngine with fn lattice(
  self,
) raise {
  self.current_lattice()
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeCallableFixedRateBondEngine with fn set_lattice(
  self,
  lattice,
) {
  self.base.set_lattice(lattice)
  self.term_structure_revision = @observe.Observable::node(self.term_structure).verify()
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeCallableFixedRateBondEngine with fn model(
  self,
) {
  self.base.generic_engine().model()
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeCallableFixedRateBondEngine with fn rebuild_lattice(
  self,
) raise {
  self.base.rebuild_lattice()
  self.term_structure_revision = @observe.Observable::node(self.term_structure).verify()
}

///|
pub impl @observe.Observable for TreeCallableZeroCouponBondEngine with fn node(
  self,
) {
  @observe.Observable::node(self.fixed_rate_engine)
}

///|
pub impl CallableBondEngine for TreeCallableZeroCouponBondEngine with fn core(
  self,
) {
  CallableBondEngine::core(self.fixed_rate_engine)
}

///|
pub impl @valuation.AbstractPricingEngine for TreeCallableZeroCouponBondEngine with fn reset(
  self,
) {
  @valuation.AbstractPricingEngine::reset(self.fixed_rate_engine)
}

///|
pub impl @valuation.AbstractPricingEngine for TreeCallableZeroCouponBondEngine with fn calculate(
  self,
) raise {
  @valuation.AbstractPricingEngine::calculate(self.fixed_rate_engine)
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeCallableZeroCouponBondEngine with fn time_grid(
  self,
) {
  @framework.LatticeShortRateModelEngine::time_grid(self.fixed_rate_engine)
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeCallableZeroCouponBondEngine with fn set_time_grid(
  self,
  grid,
) {
  @framework.LatticeShortRateModelEngine::set_time_grid(
    self.fixed_rate_engine,
    grid,
  )
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeCallableZeroCouponBondEngine with fn time_steps(
  self,
) {
  @framework.LatticeShortRateModelEngine::time_steps(self.fixed_rate_engine)
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeCallableZeroCouponBondEngine with fn set_time_steps(
  self,
  steps,
) {
  @framework.LatticeShortRateModelEngine::set_time_steps(
    self.fixed_rate_engine,
    steps,
  )
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeCallableZeroCouponBondEngine with fn lattice(
  self,
) raise {
  @framework.LatticeShortRateModelEngine::lattice(self.fixed_rate_engine)
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeCallableZeroCouponBondEngine with fn set_lattice(
  self,
  lattice,
) {
  @framework.LatticeShortRateModelEngine::set_lattice(
    self.fixed_rate_engine,
    lattice,
  )
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeCallableZeroCouponBondEngine with fn model(
  self,
) {
  @framework.LatticeShortRateModelEngine::model(self.fixed_rate_engine)
}

///|
pub impl @framework.LatticeShortRateModelEngine for TreeCallableZeroCouponBondEngine with fn rebuild_lattice(
  self,
) raise {
  @framework.LatticeShortRateModelEngine::rebuild_lattice(
    self.fixed_rate_engine,
  )
}
