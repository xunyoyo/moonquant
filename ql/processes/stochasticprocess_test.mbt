// Ported from QuantLib v1.44 ql/stochasticprocess.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano

///|
priv struct EulerDiscretization {}

///|
impl StochasticProcess1DDiscretization for EulerDiscretization with fn drift(
  _self,
  _process,
  _t0,
  _x0,
  dt,
) {
  0.25 * dt
}

///|
impl StochasticProcess1DDiscretization for EulerDiscretization with fn diffusion(
  _self,
  _process,
  _t0,
  _x0,
  dt,
) {
  2.0 * dt.sqrt()
}

///|
impl StochasticProcess1DDiscretization for EulerDiscretization with fn variance(
  _self,
  _process,
  _t0,
  _x0,
  dt,
) {
  4.0 * dt
}

///|
priv struct TestProcess1D {
  state : StochasticProcess1DBase
  exposed_node : @observe.Node
  initial : Double
  initial_error : Bool
  factor_count : Int32
  time_value : Double
}

///|
priv struct TestProcess {
  state : StochasticProcessBase
  exposed_node : @observe.Node
}

///|
impl @observe.Observable for TestProcess with fn node(self) {
  self.exposed_node
}

///|
impl StochasticProcess for TestProcess with fn base(self) {
  self.state
}

///|
impl StochasticProcess for TestProcess with fn size(_self) {
  1
}

///|
impl StochasticProcess for TestProcess with fn initial_values(_self) raise {
  @linear_algebra.QlArray::new(1)
}

///|
impl StochasticProcess for TestProcess with fn drift(_self, _t, _x) raise {
  @linear_algebra.QlArray::new(1)
}

///|
impl StochasticProcess for TestProcess with fn diffusion(_self, _t, _x) raise {
  @linear_algebra.Matrix::new(1, 1)
}

///|
impl StochasticProcess1D for TestProcess1D with fn base_1d(self) {
  self.state
}

///|
impl @observe.Observable for TestProcess1D with fn node(self) {
  self.exposed_node
}

///|
impl StochasticProcess1D for TestProcess1D with fn x0(self) raise {
  @base.ql_require(!self.initial_error, "initial value unavailable")
  self.initial
}

///|
impl StochasticProcess1D for TestProcess1D with fn factors(self) {
  self.factor_count
}

///|
impl StochasticProcess1D for TestProcess1D with fn time(self, _date) {
  self.time_value
}

///|
impl StochasticProcess1D for TestProcess1D with fn drift(_self, _t, _x) {
  0.0
}

///|
impl StochasticProcess1D for TestProcess1D with fn diffusion(_self, _t, _x) {
  0.0
}

///|
fn[P : StochasticProcess] check_as_stochastic_process(
  process : P,
  x : @linear_algebra.QlArray,
  dw : @linear_algebra.QlArray,
) -> Unit raise {
  assert_eq(process.size(), 1)
  assert_eq(process.initial_values()[0], 10.0)
  assert_eq(process.expectation(0.0, x, 2.0)[0], 10.5)
  assert_eq(process.covariance(0.0, x, 2.0).at((0, 0)), 8.0)
  assert_eq(process.evolve(0.0, x, 2.0, dw)[0], 10.5 + 6.0 * 2.0.sqrt())
}

///|
fn[P : StochasticProcess] apply_invalid_dimensions(
  process : P,
  empty : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  process.apply(empty, empty)
}

///|
fn[P : StochasticProcess] check_parent_metadata(
  process : P,
  date : @time.Date,
  expected_time : Double,
  expected_factors : Int32,
) -> Unit raise {
  assert_eq(process.time(date), expected_time)
  assert_eq(process.factors(), expected_factors)
}

///|
fn[P : StochasticProcess] parent_initial_values(
  process : P,
) -> @linear_algebra.QlArray raise @base.QlError {
  process.initial_values()
}

///|
test "one dimensional process applies discretization and wraps array interface" {
  let discretization = EulerDiscretization::{ }
  let process : &StochasticProcess1D = TestProcess1D::{
    state: StochasticProcess1DBase::new(discretization=Some(discretization)),
    exposed_node: @observe.Node::new(),
    initial: 10.0,
    initial_error: false,
    factor_count: 1,
    time_value: 1.0 / 365.0,
  }
  assert_eq(process.expectation(0.0, 10.0, 2.0), 10.5)
  assert_eq(process.std_deviation(0.0, 10.0, 2.0), 2.0 * 2.0.sqrt())
  assert_eq(process.variance(0.0, 10.0, 2.0), 8.0)
  assert_eq(process.evolve(0.0, 10.0, 2.0, 3.0), 10.5 + 6.0 * 2.0.sqrt())
  let x = @linear_algebra.QlArray::from_iter([10.0].iter())
  let dw = @linear_algebra.QlArray::from_iter([3.0].iter())
  let parent_view = process.stochastic_process_1d_as_process()
  check_as_stochastic_process(parent_view, x, dw)
  let date = @time.Date::new(2025, 1, 2)
  check_parent_metadata(parent_view, date, 1.0 / 365.0, 1)
  let observed_node = @observe.Observable::node(process)
  let unexposed_base_node = process.base_1d().node()
  let observed_revision = observed_node.changed_at()
  let base_revision = unexposed_base_node.changed_at()
  process.update()
  assert_true(observed_node.changed_at() > observed_revision)
  assert_eq(unexposed_base_node.changed_at(), base_revision)
}

///|
test "multidimensional process update touches its observable node" {
  let process : &StochasticProcess = TestProcess::{
    state: StochasticProcessBase::new(),
    exposed_node: @observe.Node::new(),
  }
  let observed_node = @observe.Observable::node(process)
  let unexposed_base_node = process.base().node()
  let observed_revision = observed_node.changed_at()
  let base_revision = unexposed_base_node.changed_at()
  process.update()
  assert_true(observed_node.changed_at() > observed_revision)
  assert_eq(unexposed_base_node.changed_at(), base_revision)
}

///|
test "one dimensional process rejects invalid array dimensions" {
  let process : &StochasticProcess1D = TestProcess1D::{
    state: StochasticProcess1DBase::new(),
    exposed_node: @observe.Node::new(),
    initial: 1.0,
    initial_error: true,
    factor_count: 2,
    time_value: 0.0,
  }
  let initial_result = Ok(
    parent_initial_values(process.stochastic_process_1d_as_process()),
  ) catch {
    error => Err(error)
  }
  assert_true(initial_result is Err(@base.QlError::Requirement(_)))
  let empty = @linear_algebra.QlArray::new(0)
  let parent_view = process.stochastic_process_1d_as_process()
  let result = Ok(apply_invalid_dimensions(parent_view, empty)) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.QlError::Requirement(_)))
  check_parent_metadata(parent_view, @time.Date::new(2025, 1, 2), 0.0, 2)
}
