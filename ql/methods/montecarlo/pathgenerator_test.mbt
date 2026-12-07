// Regression for the one-dimensional dynamic cast used by PathGenerator.

///|
priv struct PathGeneratorRegressionProcess {
  state : @processes.StochasticProcess1DBase
  node_ : @observe.Node
}

///|
impl @observe.Observable for PathGeneratorRegressionProcess with fn node(self) {
  self.node_
}

///|
impl @processes.StochasticProcess1D for PathGeneratorRegressionProcess with fn base_1d(
  self,
) {
  self.state
}

///|
impl @processes.StochasticProcess1D for PathGeneratorRegressionProcess with fn x0(
  _self,
) raise {
  100.0
}

///|
impl @processes.StochasticProcess1D for PathGeneratorRegressionProcess with fn drift(
  _self,
  _t,
  _x,
) raise {
  0.0
}

///|
impl @processes.StochasticProcess1D for PathGeneratorRegressionProcess with fn diffusion(
  _self,
  _t,
  _x,
) raise {
  1.0
}

///|
impl @processes.StochasticProcess1D for PathGeneratorRegressionProcess with fn evolve(
  _self,
  _t,
  x,
  _dt,
  dw,
) raise {
  x + dw
}

///|
impl @processes.StochasticProcess for PathGeneratorRegressionProcess with fn base(
  self,
) {
  self.state.process_base()
}

///|
impl @processes.StochasticProcess for PathGeneratorRegressionProcess with fn size(
  _self,
) {
  1
}

///|
impl @processes.StochasticProcess for PathGeneratorRegressionProcess with fn initial_values(
  _self,
) raise {
  @linear_algebra.QlArray::from_iter([100.0].iter())
}

///|
impl @processes.StochasticProcess for PathGeneratorRegressionProcess with fn drift(
  _self,
  _t,
  _x,
) raise {
  @linear_algebra.QlArray::new(1)
}

///|
impl @processes.StochasticProcess for PathGeneratorRegressionProcess with fn diffusion(
  _self,
  _t,
  _x,
) raise {
  @linear_algebra.Matrix::new(1, 1)
}

///|
impl @processes.StochasticProcess for PathGeneratorRegressionProcess with fn evolve(
  _self,
  _t,
  x,
  _dt,
  dw,
) raise {
  @linear_algebra.QlArray::from_iter([x[0] + 2.0 * dw[0]].iter())
}

///|
priv struct PathGeneratorRegressionSequence {
  sequence : @randomnumbers.Sample[Array[Double]]
}

///|
impl MonteCarloSequenceGenerator for PathGeneratorRegressionSequence with fn dimension(
  _self,
) {
  1
}

///|
impl MonteCarloSequenceGenerator for PathGeneratorRegressionSequence with fn next_sequence(
  self,
) raise {
  self.sequence
}

///|
impl MonteCarloSequenceGenerator for PathGeneratorRegressionSequence with fn last_sequence(
  self,
) {
  self.sequence
}

///|
fn path_generator_regression_sequence() -> PathGeneratorRegressionSequence {
  { sequence: @randomnumbers.Sample::new([1.0], 1.0), }
}

///|
fn check_path_generator_regression(
  generator : PathGenerator[PathGeneratorRegressionSequence],
) -> Unit raise {
  assert_eq(generator.next().value.back(), 101.0)
  assert_eq(generator.antithetic().value.back(), 99.0)
}

///|
test "PathGenerator keeps scalar evolution for a base process" {
  let process_1d : &@processes.StochasticProcess1D = PathGeneratorRegressionProcess::{
    state: @processes.StochasticProcess1DBase::new(),
    node_: @observe.Node::new(),
  }
  let process : &@processes.StochasticProcess = process_1d.stochastic_process_1d_as_process()
  let sequence = path_generator_regression_sequence()
  let time_grid = @lattice.TimeGrid::new(1.0, 1) catch {
    _ => @lattice.TimeGrid::default()
  }
  let generator = PathGenerator::with_time_grid(
    process, time_grid, sequence, false,
  ) catch {
    error => abort(error.message())
  }
  check_path_generator_regression(generator)
  let generator = PathGenerator::new(
    process,
    1.0,
    1,
    path_generator_regression_sequence(),
    false,
  ) catch {
    error => abort(error.message())
  }
  check_path_generator_regression(generator)
}

///|
test "PathGenerator keeps array evolution for a multidimensional interface" {
  let process : &@processes.StochasticProcess = PathGeneratorRegressionProcess::{
    state: @processes.StochasticProcess1DBase::new(),
    node_: @observe.Node::new(),
  }
  let time_grid = @lattice.TimeGrid::new(1.0, 1) catch {
    _ => @lattice.TimeGrid::default()
  }
  let generator = PathGenerator::with_time_grid(
    process,
    time_grid,
    path_generator_regression_sequence(),
    false,
  ) catch {
    error => abort(error.message())
  }
  assert_eq(generator.next().value.back(), 102.0)
  assert_eq(generator.antithetic().value.back(), 98.0)
}
