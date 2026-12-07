// Ported from QuantLib v1.44 ql/pricingengines/latticeshortratemodelengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2005 StatPro Italia srl

///|
priv enum LatticeState {
  Unbuilt(UInt64)
  ModelTree(&@lattice.Lattice, UInt64, @lattice.TimeGrid)
  ExplicitLattice(&@lattice.Lattice?, UInt64)
}

///|
/// State for a lattice short-rate pricing engine. The fields correspond to
/// the protected C++ members `timeGrid_`, `timeSteps_`, and `lattice_`.
pub struct LatticeShortRateModelEngineBase[Arguments, Results] {
  priv generic_engine : GenericModelEngine[
    &@models.ShortRateModel,
    Arguments,
    Results,
  ]
  priv mut time_grid : @lattice.TimeGrid
  priv mut time_steps : Int32
  priv mut lattice_state : LatticeState
}

///|
/// Creates the shared state for a model and a positive time-step count.
pub fn[Arguments, Results] LatticeShortRateModelEngineBase::with_model_and_steps(
  arguments : Arguments,
  results : Results,
  model : &@models.ShortRateModel,
  time_steps : Int32,
) -> LatticeShortRateModelEngineBase[Arguments, Results] raise @base.QlError {
  @base.ql_require(
    time_steps > 0,
    "timeSteps must be positive, " + time_steps.to_string() + " not allowed",
  )
  let generic_engine = GenericModelEngine::from_model(arguments, results, model)
  let lattice_revision = @observe.Observable::node(generic_engine.model()).verify()
  {
    generic_engine,
    time_grid: @lattice.TimeGrid::default(),
    time_steps,
    lattice_state: Unbuilt(lattice_revision),
  }
}

///|
/// Creates the shared state from a model handle and positive step count.
pub fn[Arguments, Results] LatticeShortRateModelEngineBase::with_handle_and_steps(
  arguments : Arguments,
  results : Results,
  model : @observe.Handle[&@models.ShortRateModel],
  time_steps : Int32,
) -> LatticeShortRateModelEngineBase[Arguments, Results] raise @base.QlError {
  @base.ql_require(
    time_steps > 0,
    "timeSteps must be positive, " + time_steps.to_string() + " not allowed",
  )
  let generic_engine = GenericModelEngine::new(arguments, results, model~)
  let lattice_revision = @observe.Observable::node(generic_engine.model()).verify()
  {
    generic_engine,
    time_grid: @lattice.TimeGrid::default(),
    time_steps,
    lattice_state: Unbuilt(lattice_revision),
  }
}

///|
/// Creates the shared state from an explicit grid and immediately builds its
/// lattice, matching the C++ time-grid constructor.
pub fn[Arguments, Results] LatticeShortRateModelEngineBase::with_model_and_time_grid(
  arguments : Arguments,
  results : Results,
  model : &@models.ShortRateModel,
  time_grid : @lattice.TimeGrid,
) -> LatticeShortRateModelEngineBase[Arguments, Results] raise {
  let generic_engine = GenericModelEngine::from_model(arguments, results, model)
  let lattice_revision = @observe.Observable::node(generic_engine.model()).verify()
  let lattice = model.tree(time_grid)
  {
    generic_engine,
    time_grid,
    time_steps: 0,
    lattice_state: ModelTree(lattice, lattice_revision, time_grid),
  }
}

///|
/// Returns the C++ protected time grid for use by derived engines.
pub fn[Arguments, Results] LatticeShortRateModelEngineBase::time_grid(
  self : LatticeShortRateModelEngineBase[Arguments, Results],
) -> @lattice.TimeGrid {
  self.time_grid
}

///|
/// Replaces the C++ protected time grid for use by derived engines.
pub fn[Arguments, Results] LatticeShortRateModelEngineBase::set_time_grid(
  self : LatticeShortRateModelEngineBase[Arguments, Results],
  time_grid : @lattice.TimeGrid,
) -> Unit {
  self.time_grid = time_grid
}

///|
/// Returns the C++ protected number of time steps for derived engines.
pub fn[Arguments, Results] LatticeShortRateModelEngineBase::time_steps(
  self : LatticeShortRateModelEngineBase[Arguments, Results],
) -> Int32 {
  self.time_steps
}

///|
/// Sets the C++ protected number of time steps for derived engines.
pub fn[Arguments, Results] LatticeShortRateModelEngineBase::set_time_steps(
  self : LatticeShortRateModelEngineBase[Arguments, Results],
  time_steps : Int32,
) -> Unit {
  self.time_steps = time_steps
}

///|
/// Returns the C++ protected lattice for use by derived engines.
/// Grid changes alone can rebuild a model tree on the next query (K0046).
pub fn[Arguments, Results] LatticeShortRateModelEngineBase::lattice(
  self : LatticeShortRateModelEngineBase[Arguments, Results],
) -> &@lattice.Lattice? raise {
  let model = self.generic_engine.model()
  let revision = @observe.Observable::node(model).verify()
  if self.lattice_state is ExplicitLattice(lattice, assigned_at) &&
    revision == assigned_at {
    return lattice
  }
  let grid = self.time_grid
  if grid.empty() {
    return None
  }
  match self.lattice_state {
    ModelTree(tree, built_at, built_grid) if revision == built_at &&
      same_time_grid(built_grid, grid) => Some(tree)
    // A step-count engine can wait for an initially empty handle to be linked.
    Unbuilt(initial_revision) if revision == initial_revision && model.empty() =>
      None
    _ => {
      let tree = model.get().tree(grid)
      self.lattice_state = ModelTree(tree, revision, grid)
      Some(tree)
    }
  }
}

///|
fn same_time_grid(left : @lattice.TimeGrid, right : @lattice.TimeGrid) -> Bool {
  if physical_equal(left, right) {
    return true
  }
  let size = left.size()
  if size != right.size() || left.mandatory_times() != right.mandatory_times() {
    return false
  }
  for i in 0..<size {
    if left[i].reinterpret_as_uint64() != right[i].reinterpret_as_uint64() {
      return false
    }
  }
  // Regular and mandatory grids can expose the same nodes with different dt.
  for i in 0..<(size - 1) {
    if left.dt(i).reinterpret_as_uint64() != right.dt(i).reinterpret_as_uint64() {
      return false
    }
  }
  true
}

///|
/// Replaces the C++ protected lattice for use by derived engines.
pub fn[Arguments, Results] LatticeShortRateModelEngineBase::set_lattice(
  self : LatticeShortRateModelEngineBase[Arguments, Results],
  lattice : &@lattice.Lattice?,
) -> Unit {
  let revision = @observe.Observable::node(self.generic_engine.model()).verify()
  self.lattice_state = ExplicitLattice(lattice, revision)
}

///|
/// Returns the generic model engine inherited by this engine family.
pub fn[Arguments, Results] LatticeShortRateModelEngineBase::generic_engine(
  self : LatticeShortRateModelEngineBase[Arguments, Results],
) -> GenericModelEngine[&@models.ShortRateModel, Arguments, Results] {
  self.generic_engine
}

///|
/// Refreshes the lattice when an explicit grid is present, then propagates
/// the model notification through the inherited generic engine.
pub fn[Arguments, Results] LatticeShortRateModelEngineBase::update(
  self : LatticeShortRateModelEngineBase[Arguments, Results],
) -> Unit raise {
  self.rebuild_lattice()
  self.generic_engine().update()
}

///|
/// Rebuilds the model lattice for the inherited `update` implementation.
pub fn[Arguments, Results] LatticeShortRateModelEngineBase::rebuild_lattice(
  self : LatticeShortRateModelEngineBase[Arguments, Results],
) -> Unit raise {
  let grid = self.time_grid
  if !grid.empty() {
    let model = self.generic_engine.model()
    let revision = @observe.Observable::node(model).verify()
    let tree = model.get().tree(grid)
    self.lattice_state = ModelTree(tree, revision, grid)
  }
}

///|
/// Extensible short-rate lattice engine contract. Implementations provide
/// the protected state accessors and the inherited pricing-engine methods.
/// Delegate `rebuild_lattice` to the base so the default `update` caches a
/// model-generated tree.
pub(open) trait LatticeShortRateModelEngine: @valuation.AbstractPricingEngine {
  fn time_grid(Self) -> @lattice.TimeGrid
  fn set_time_grid(Self, @lattice.TimeGrid) -> Unit
  fn time_steps(Self) -> Int32
  fn set_time_steps(Self, Int32) -> Unit
  fn lattice(Self) -> &@lattice.Lattice? raise
  fn set_lattice(Self, &@lattice.Lattice?) -> Unit
  fn model(Self) -> @observe.Handle[&@models.ShortRateModel]
  fn rebuild_lattice(Self) -> Unit raise
  fn update(Self) -> Unit raise = _
}

///|
impl LatticeShortRateModelEngine with fn update(self) {
  self.rebuild_lattice()
  @observe.Observable::node(self).touch()
}
