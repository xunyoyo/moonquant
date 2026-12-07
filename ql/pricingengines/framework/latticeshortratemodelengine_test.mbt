///|
struct LatticeEngineTestTree {
  base : @lattice.LatticeBase
  identity : @lattice.LatticeIdentity
}

///|
impl @lattice.Lattice for LatticeEngineTestTree with fn base(self) {
  self.base
}

///|
impl @lattice.Lattice for LatticeEngineTestTree with fn identity(self) {
  self.identity
}

///|
impl @lattice.Lattice for LatticeEngineTestTree with fn initialize(
  _self,
  _asset,
  _time,
) {
  ()
}

///|
impl @lattice.Lattice for LatticeEngineTestTree with fn rollback(
  _self,
  _asset,
  _time,
) {
  ()
}

///|
impl @lattice.Lattice for LatticeEngineTestTree with fn partial_rollback(
  _self,
  _asset,
  _time,
) {
  ()
}

///|
impl @lattice.Lattice for LatticeEngineTestTree with fn present_value(
  _self,
  _asset,
) {
  0.0
}

///|
impl @lattice.Lattice for LatticeEngineTestTree with fn grid(_self, _time) {
  @linear_algebra.QlArray::new(0)
}

///|
struct LatticeEngineTestModel {
  base : @models.CalibratedModelBase
  tree : LatticeEngineTestTree
  tree_builds : @ref.Ref[Int32]
  mut fail_tree : Bool
}

///|
impl @models.CalibratedModel for LatticeEngineTestModel with fn calibrated_model_base(
  self,
) {
  self.base
}

///|
impl @observe.Observable for LatticeEngineTestModel with fn node(self) {
  self.base.node()
}

///|
impl @models.ShortRateModel for LatticeEngineTestModel with fn tree(self, _grid) {
  self.tree_builds.val += 1
  if self.fail_tree {
    @base.ql_fail("tree build failed")
  }
  self.tree
}

///|
fn lattice_engine_test_model() -> LatticeEngineTestModel raise {
  {
    base: @models.CalibratedModelBase::new(0),
    tree: {
      base: @lattice.LatticeBase::new(@lattice.TimeGrid::new(1.0, 1)),
      identity: @lattice.LatticeIdentity::new(),
    },
    tree_builds: @ref.Ref(0),
    fail_tree: false,
  }
}

///|
struct DerivedLatticeEngine {
  base : @framework.LatticeShortRateModelEngineBase[
    Unit,
    @valuation.InstrumentResults,
  ]
}

///|
impl @observe.Observable for DerivedLatticeEngine with fn node(self) {
  @observe.Observable::node(self.base.generic_engine())
}

///|
impl @valuation.AbstractPricingEngine for DerivedLatticeEngine with fn calculate(
  _self,
) {
  ()
}

///|
impl @valuation.AbstractPricingEngine for DerivedLatticeEngine with fn reset(
  self,
) {
  self.base.generic_engine().reset()
}

///|
impl @framework.LatticeShortRateModelEngine for DerivedLatticeEngine with fn time_grid(
  self,
) {
  self.base.time_grid()
}

///|
impl @framework.LatticeShortRateModelEngine for DerivedLatticeEngine with fn set_time_grid(
  self,
  grid,
) {
  self.base.set_time_grid(grid)
}

///|
impl @framework.LatticeShortRateModelEngine for DerivedLatticeEngine with fn time_steps(
  self,
) {
  self.base.time_steps()
}

///|
impl @framework.LatticeShortRateModelEngine for DerivedLatticeEngine with fn set_time_steps(
  self,
  steps,
) {
  self.base.set_time_steps(steps)
}

///|
impl @framework.LatticeShortRateModelEngine for DerivedLatticeEngine with fn lattice(
  self,
) {
  self.base.lattice()
}

///|
impl @framework.LatticeShortRateModelEngine for DerivedLatticeEngine with fn set_lattice(
  self,
  tree,
) {
  self.base.set_lattice(tree)
}

///|
impl @framework.LatticeShortRateModelEngine for DerivedLatticeEngine with fn model(
  self,
) {
  self.base.generic_engine().model()
}

///|
impl @framework.LatticeShortRateModelEngine for DerivedLatticeEngine with fn rebuild_lattice(
  self,
) {
  self.base.rebuild_lattice()
}

///|
fn check_lattice_update(
  update : (DerivedLatticeEngine) -> Unit raise,
) -> Unit raise {
  let model = lattice_engine_test_model()
  let base = @framework.LatticeShortRateModelEngineBase::with_model_and_steps(
    (),
    @valuation.InstrumentResults::new(),
    model,
    2,
  )
  let derived = DerivedLatticeEngine::{ base, }
  let engine : &@framework.LatticeShortRateModelEngine = derived
  let node = @observe.Observable::node(engine)
  let observer = @observe.Node::new()
  observer.register_with(node)
  let downstream = @observe.Node::new()
  downstream.register_with(observer)
  let before = downstream.verify()
  update(derived)
  assert_eq(model.tree_builds.val, 0)
  assert_true(engine.lattice() is None)
  let empty_update = node.verify()
  assert_true(empty_update > before)
  assert_eq(observer.verify(), empty_update)
  assert_eq(downstream.verify(), empty_update)

  engine.set_time_grid(@lattice.TimeGrid::new(1.0, 1))
  model.fail_tree = true
  let failed : Result[Unit, Error] = Ok(update(derived)) catch {
    error => Err(error)
  }
  assert_true(failed is Err(@base.QlError::Failure("tree build failed")))
  assert_eq(model.tree_builds.val, 1)
  assert_eq(node.verify(), empty_update)
  assert_eq(observer.verify(), empty_update)
  assert_eq(downstream.verify(), empty_update)
  let failed_query : Result[&@lattice.Lattice?, Error] = Ok(engine.lattice()) catch {
    error => Err(error)
  }
  assert_true(failed_query is Err(@base.QlError::Failure("tree build failed")))
  assert_eq(model.tree_builds.val, 2)
  assert_eq(downstream.verify(), empty_update)

  model.fail_tree = false
  update(derived)
  assert_eq(model.tree_builds.val, 3)
  guard engine.lattice() is Some(tree) else { fail("missing rebuilt tree") }
  assert_true(physical_equal(tree.identity(), model.tree.identity))
  assert_eq(model.tree_builds.val, 3)
  let rebuilt = node.verify()
  assert_true(rebuilt > empty_update)
  assert_eq(observer.verify(), rebuilt)
  assert_eq(downstream.verify(), rebuilt)

  engine.set_time_grid(@lattice.TimeGrid::new(1.0, 1))
  assert_true(engine.lattice() is Some(_))
  assert_eq(model.tree_builds.val, 3)
  engine.set_time_grid(@lattice.TimeGrid::new(2.0, 1))
  assert_true(engine.lattice() is Some(_))
  assert_eq(model.tree_builds.val, 4)
}

///|
test "derived engine inherits lattice refresh and notification order" {
  check_lattice_update(derived => {
    let engine : &@framework.LatticeShortRateModelEngine = derived
    engine.update()
  })
}

///|
test "base lattice update refreshes before notifying" {
  check_lattice_update(derived => derived.base.update())
}

///|
test "short-rate lattice refreshes after model revisions and handle relinks" {
  let grid = @lattice.TimeGrid::new(1.0, 1)
  let model = lattice_engine_test_model()
  let model_ref : &@models.ShortRateModel = model
  let explicit = LatticeShortRateModelEngineBase::with_model_and_time_grid(
    (),
    @valuation.InstrumentResults::new(),
    model_ref,
    grid,
  )
  assert_eq(model.tree_builds.val, 1)
  @models.CalibratedModel::update(model)
  ignore(explicit.lattice())
  assert_eq(model.tree_builds.val, 2)

  let steps_model = lattice_engine_test_model()
  let steps_model_ref : &@models.ShortRateModel = steps_model
  let from_steps = LatticeShortRateModelEngineBase::with_model_and_steps(
    (),
    @valuation.InstrumentResults::new(),
    steps_model_ref,
    2,
  )
  from_steps.set_time_grid(grid)
  from_steps.update()
  assert_eq(steps_model.tree_builds.val, 1)
  @models.CalibratedModel::update(steps_model)
  ignore(from_steps.lattice())
  assert_eq(steps_model.tree_builds.val, 2)

  let first_model = lattice_engine_test_model()
  let second_model = lattice_engine_test_model()
  let first_model_ref : &@models.ShortRateModel = first_model
  let second_model_ref : &@models.ShortRateModel = second_model
  let model_handle = @observe.Handle::new(fn(model : &@models.ShortRateModel) {
    @observe.Observable::node(model)
  })
  model_handle.link_to(Some(first_model_ref))
  let from_handle = LatticeShortRateModelEngineBase::with_handle_and_steps(
    (),
    @valuation.InstrumentResults::new(),
    model_handle,
    2,
  )
  from_handle.set_time_grid(grid)
  from_handle.update()
  assert_eq(first_model.tree_builds.val, 1)
  model_handle.link_to(Some(second_model_ref))
  ignore(from_handle.lattice())
  assert_eq(second_model.tree_builds.val, 1)
}

///|
test "setting a grid preserves a lattice supplied by the derived engine" {
  let grid = @lattice.TimeGrid::new(1.0, 1)

  let model = lattice_engine_test_model()
  let model_ref : &@models.ShortRateModel = model
  let model_tree = @models.ShortRateModel::tree(model_ref, grid)
  let with_model = LatticeShortRateModelEngineBase::with_model_and_steps(
    (),
    @valuation.InstrumentResults::new(),
    model_ref,
    2,
  )
  with_model.set_lattice(Some(model_tree))
  guard with_model.lattice() is Some(before_grid) else {
    fail("missing supplied lattice on an empty grid")
  }
  assert_true(physical_equal(before_grid.identity(), model_tree.identity()))
  with_model.set_time_grid(grid)
  guard with_model.lattice() is Some(after_grid) else {
    fail("missing supplied lattice after setting the grid")
  }
  assert_true(physical_equal(after_grid.identity(), model_tree.identity()))
  assert_eq(model.tree_builds.val, 1)
  @models.CalibratedModel::update(model)
  assert_true(with_model.lattice() is Some(_))
  assert_eq(model.tree_builds.val, 2)

  let empty_handle = @observe.Handle::new(fn(model : &@models.ShortRateModel) {
    @observe.Observable::node(model)
  })
  let with_empty_handle = LatticeShortRateModelEngineBase::with_handle_and_steps(
    (),
    @valuation.InstrumentResults::new(),
    empty_handle,
    2,
  )
  with_empty_handle.set_time_grid(grid)
  assert_true(with_empty_handle.lattice() is None)

  let handle_model = lattice_engine_test_model()
  let handle_model_ref : &@models.ShortRateModel = handle_model
  let handle_tree = @models.ShortRateModel::tree(handle_model_ref, grid)
  let with_custom_tree = LatticeShortRateModelEngineBase::with_handle_and_steps(
    (),
    @valuation.InstrumentResults::new(),
    empty_handle,
    2,
  )
  with_custom_tree.set_time_grid(grid)
  with_custom_tree.set_lattice(Some(handle_tree))
  ignore(with_custom_tree.lattice())
  assert_eq(handle_model.tree_builds.val, 1)
}

///|
test "model lattice uses the current grid and reuses an equal grid" {
  let model = lattice_engine_test_model()
  let engine = LatticeShortRateModelEngineBase::with_model_and_steps(
    (),
    @valuation.InstrumentResults::new(),
    model,
    2,
  )
  engine.set_time_grid(@lattice.TimeGrid::new(1.0, 1))
  assert_eq(model.tree_builds.val, 0)
  assert_true(engine.lattice() is Some(_))
  assert_eq(model.tree_builds.val, 1)

  engine.set_time_grid(@lattice.TimeGrid::new(1.0, 1))
  assert_true(engine.lattice() is Some(_))
  assert_eq(model.tree_builds.val, 1)

  engine.set_time_grid(@lattice.TimeGrid::from_iter([0.0, 1.0].iter()))
  assert_true(engine.lattice() is Some(_))
  assert_eq(model.tree_builds.val, 2)

  engine.set_time_grid(@lattice.TimeGrid::default())
  assert_true(engine.lattice() is None)
  assert_eq(model.tree_builds.val, 2)
}

///|
test "a model change on an empty grid builds once when a grid becomes available" {
  let model = lattice_engine_test_model()
  let engine = LatticeShortRateModelEngineBase::with_model_and_steps(
    (),
    @valuation.InstrumentResults::new(),
    model,
    2,
  )
  @models.CalibratedModel::update(model)
  assert_true(engine.lattice() is None)
  assert_eq(model.tree_builds.val, 0)

  // K0046 approves sampling the grid on query. QuantLib already processed
  // the model notification with an empty grid and would keep its null lattice.
  engine.set_time_grid(@lattice.TimeGrid::new(1.0, 1))
  assert_eq(model.tree_builds.val, 0)
  guard engine.lattice() is Some(tree) else {
    fail("missing tree for new grid")
  }
  assert_true(physical_equal(tree.identity(), model.tree.identity))
  assert_eq(model.tree_builds.val, 1)
  ignore(engine.lattice())
  assert_eq(model.tree_builds.val, 1)
}
