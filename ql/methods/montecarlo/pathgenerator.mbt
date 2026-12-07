// Ported from QuantLib v1.44 ql/methods/montecarlo/pathgenerator.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl

///|
/// Generates scalar paths from a Gaussian sequence generator.
pub struct PathGenerator[Generator] {
  priv brownian_bridge : Bool
  priv generator : Generator
  priv dimension : Int32
  priv time_grid : @lattice.TimeGrid
  priv process : &@processes.StochasticProcess
  priv process_1d : &@processes.StochasticProcess1D?
  priv next : @randomnumbers.Sample[Path]
  priv temp : Array[Double]
  priv bridge : BrownianBridge
}

///|
/// Creates a path generator over a uniform time grid.
pub fn[Generator : MonteCarloSequenceGenerator] PathGenerator::new(
  process : &@processes.StochasticProcess,
  length : Double,
  time_steps : Int32,
  generator : Generator,
  brownian_bridge : Bool,
) -> PathGenerator[Generator] raise @base.QlError {
  let time_grid = @lattice.TimeGrid::new(length, time_steps)
  PathGenerator::with_time_grid(process, time_grid, generator, brownian_bridge)
}

///|
/// Creates a path generator over the supplied time grid.
pub fn[Generator : MonteCarloSequenceGenerator] PathGenerator::with_time_grid(
  process : &@processes.StochasticProcess,
  time_grid : @lattice.TimeGrid,
  generator : Generator,
  brownian_bridge : Bool,
) -> PathGenerator[Generator] raise @base.QlError {
  let dimension = generator.dimension()
  let process_1d = process.as_stochastic_process_1d()
  if process_1d is Some(_) {
    ()
  } else {
    @base.ql_require(
      process.size() == 1 && process.factors() == 1,
      "a one-dimensional stochastic process is required",
    )
  }
  @base.ql_require(
    dimension == time_grid.size() - 1,
    "sequence generator dimensionality does not match time steps",
  )
  {
    brownian_bridge,
    generator,
    dimension,
    time_grid,
    process,
    process_1d,
    next: @randomnumbers.Sample::new(Path::new(time_grid), 1.0),
    temp: Array::make(dimension, 0.0),
    bridge: BrownianBridge::with_time_grid(time_grid),
  }
}

///|
/// Generates the next path using the next random sequence.
pub fn[Generator : MonteCarloSequenceGenerator] PathGenerator::next(
  self : PathGenerator[Generator],
) -> @randomnumbers.Sample[Path] raise @base.QlError {
  self.next_with_antithetic(false)
}

///|
/// Generates the antithetic path using the most recent random sequence.
pub fn[Generator : MonteCarloSequenceGenerator] PathGenerator::antithetic(
  self : PathGenerator[Generator],
) -> @randomnumbers.Sample[Path] raise @base.QlError {
  self.next_with_antithetic(true)
}

///|
/// Number of random variates consumed for each path.
pub fn[Generator] PathGenerator::size(self : PathGenerator[Generator]) -> Int32 {
  self.dimension
}

///|
/// Time grid used to generate paths.
pub fn[Generator] PathGenerator::time_grid(
  self : PathGenerator[Generator],
) -> @lattice.TimeGrid {
  self.time_grid
}

///|
/// C++ private helper `next(bool)` shared by regular and antithetic paths.
fn[Generator : MonteCarloSequenceGenerator] PathGenerator::next_with_antithetic(
  self : PathGenerator[Generator],
  antithetic : Bool,
) -> @randomnumbers.Sample[Path] raise @base.QlError {
  let sequence = if antithetic {
    self.generator.last_sequence()
  } else {
    self.generator.next_sequence()
  }
  let increments = if self.brownian_bridge {
    self.bridge.transform(sequence.value, self.temp)
    self.temp
  } else {
    sequence.value
  }
  self.next.weight = sequence.weight
  let path = self.next.value
  match self.process_1d {
    Some(process) => path.set_front(process.x0())
    None => {
      let initial_values = self.process.initial_values()
      @base.ql_require(
        initial_values.length() == 1,
        "one process value is required",
      )
      path.set_front(initial_values[0])
    }
  }
  for i in 1..<path.length() {
    let t = self.time_grid[i - 1]
    let dt = self.time_grid.dt(i - 1)
    let increment = if antithetic {
      -increments[i - 1]
    } else {
      increments[i - 1]
    }
    match self.process_1d {
      Some(process) =>
        path.set_value(i, process.evolve(t, path[i - 1], dt, increment))
      None => {
        let state = @linear_algebra.QlArray::from_iter([path[i - 1]].iter())
        let noise = @linear_algebra.QlArray::from_iter([increment].iter())
        let evolved = self.process.evolve(t, state, dt, noise)
        @base.ql_require(evolved.length() == 1, "one process value is required")
        path.set_value(i, evolved[0])
      }
    }
  }
  @randomnumbers.Sample::new(
    Path::new(
      self.time_grid,
      values=@linear_algebra.QlArray::from_iter(self.next.value.begin()),
    ),
    self.next.weight,
  )
}
