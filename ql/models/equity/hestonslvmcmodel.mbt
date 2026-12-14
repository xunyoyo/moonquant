// Ported from QuantLib v1.44 ql/models/equity/hestonslvmcmodel.hpp.
// Ported from QuantLib v1.44 ql/models/equity/hestonslvmcmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Johannes Göttker-Schnetmann
// Copyright (C) 2015 Klaus Spanderen

///|
/// Calibrates the leverage surface of a Heston stochastic-local volatility
/// model by estimating conditional variance in equal-population spot bins.
pub struct HestonSLVMCModel {
  priv lazy_base : @observe.LazyObjectBase
  priv local_vol_handle : @observe.Handle[&@equityfx.LocalVolTermStructure]
  priv heston_model : @observe.Handle[HestonModel]
  priv brownian_generator_factory : &@marketmodels.BrownianGeneratorFactory
  priv time_grid : @lattice.TimeGrid
  priv n_bins : Int32
  priv calibration_paths : Int32
  priv mixing_factor : Double
  priv mut leverage_surface : &@equityfx.LocalVolTermStructure?
}

///|
/// Builds the calibration grid from the Heston risk-free curve's reference date
/// and day counter. The Monte Carlo simulation is deferred until calculation.
pub fn HestonSLVMCModel::new(
  local_vol : @observe.Handle[&@equityfx.LocalVolTermStructure],
  heston_model : @observe.Handle[HestonModel],
  brownian_generator_factory : &@marketmodels.BrownianGeneratorFactory,
  end_date : @time.Date,
  time_steps_per_year~ : Int32 = 365,
  n_bins~ : Int32 = 201,
  calibration_paths~ : Int32 = 32768,
  mandatory_dates~ : ArrayView[@time.Date] = [],
  mixing_factor~ : Double = 1.0,
) -> HestonSLVMCModel raise @base.QlError {
  let lazy_base = @observe.LazyObjectBase::new()
  // Observe the handles so updates and relinks invalidate the cache on demand.
  lazy_base.node().register_with(@observe.Observable::node(local_vol))
  lazy_base.node().register_with(@observe.Observable::node(heston_model))
  let risk_free = heston_model.get().process().risk_free_rate().get()
  let day_counter = @curvebase.TermStructure::day_counter(risk_free)
  let reference_date = @curvebase.TermStructure::reference_date(risk_free)
  let grid_times = Array(capacity=mandatory_dates.length() + 1)
  for date in mandatory_dates {
    grid_times.push(day_counter.year_fraction(reference_date, date))
  }
  let end_time = day_counter.year_fraction(reference_date, end_date)
  grid_times.push(end_time)
  @base.ql_require(time_steps_per_year >= 0, "negative steps per year")
  let requested_steps = end_time * time_steps_per_year.to_double()
  @base.ql_require(
    requested_steps < @base.QL_MAX_INTEGER.to_double(),
    "time grid size exceeds the index range",
  )
  let steps = requested_steps.to_int().max(2)
  let time_grid = @lattice.TimeGrid::from_iter_with_steps(
    grid_times.iter(),
    steps,
  )
  {
    lazy_base,
    local_vol_handle: local_vol,
    heston_model,
    brownian_generator_factory,
    time_grid,
    n_bins,
    calibration_paths,
    mixing_factor,
    leverage_surface: None,
  }
}

///|
/// Returns the current Heston process, following relinks of the model handle.
pub fn HestonSLVMCModel::heston_process(
  self : HestonSLVMCModel,
) -> @heston.HestonProcess raise @base.QlError {
  self.heston_model.get().process()
}

///|
/// Returns the current target local volatility term structure.
pub fn HestonSLVMCModel::local_vol(
  self : HestonSLVMCModel,
) -> &@equityfx.LocalVolTermStructure raise @base.QlError {
  self.local_vol_handle.get()
}

///|
/// Returns the cached leverage surface after lazy calibration. A model frozen
/// before its first calculation has no surface yet.
pub fn HestonSLVMCModel::leverage_function(
  self : HestonSLVMCModel,
) -> &@equityfx.LocalVolTermStructure? raise {
  @observe.LazyObjectBehavior::calculate(self)
  self.leverage_surface
}

///|
pub impl @observe.Observable for HestonSLVMCModel with fn node(self) {
  self.lazy_base.node()
}

///|
pub impl @observe.LazyObjectBehavior for HestonSLVMCModel with fn base(self) {
  self.lazy_base
}

///|
fn HestonSLVMCModel::brownian_paths(
  self : HestonSLVMCModel,
  time_steps : Int32,
) -> Array[FixedArray[Double]] raise {
  let generator = self.brownian_generator_factory.create(2, time_steps)
  let paths = Array(capacity=self.calibration_paths)
  for _ in 0..<self.calibration_paths {
    ignore(generator.next_path())
    let factors = [0.0, 0.0]
    let path = FixedArray::make(2 * time_steps, 0.0)
    for step in 0..<time_steps {
      ignore(generator.next_step(factors))
      path[2 * step] = factors[0]
      path[2 * step + 1] = factors[1]
    }
    paths.push(path)
  }
  paths
}

///|
/// Implements the protected QuantLib LazyObject calculation hook.
pub impl @observe.LazyObjectBehavior for HestonSLVMCModel with fn perform_calculations(
  self,
) raise {
  let heston_process = self.heston_process()
  let spot = heston_process.s0().get()
  let v0 = heston_process.v0()
  let risk_free = heston_process.risk_free_rate().get()
  let day_counter = @curvebase.TermStructure::day_counter(risk_free)
  let reference_date = @curvebase.TermStructure::reference_date(risk_free)
  let initial_leverage = self.local_vol().local_vol_time(0.0, spot.value()) /
    v0.sqrt()

  let time_grid = self.time_grid
  let time_steps = time_grid.size() - 1
  let n_bins = self.n_bins
  let calibration_paths = self.calibration_paths
  @base.ql_require(n_bins > 0, "number of leverage bins must be positive")
  @base.ql_require(calibration_paths >= 0, "negative calibration path count")
  @base.ql_require(
    time_steps == 0 || calibration_paths >= n_bins,
    "calibration needs at least one path per leverage bin",
  )
  @base.ql_require(
    time_steps <= @base.QL_MAX_INTEGER / 2,
    "Brownian path size exceeds the index range",
  )

  let leverage = @linear_algebra.Matrix::new(n_bins, time_grid.size())
  let strikes = Array(capacity=time_grid.size())
  for _ in 0..<time_grid.size() {
    let spacing = spot.value() * @base.QL_EPSILON.sqrt()
    let slice = Array(capacity=n_bins)
    for bin in 0..<n_bins {
      slice.push(spot.value() + (bin - n_bins / 2).to_double() * spacing)
    }
    strikes.push(slice)
  }
  for bin in 0..<n_bins {
    leverage[(bin, 0)] = initial_leverage
  }
  let surface = @equityfx.FixedLocalVolSurface::with_times_and_strike_grids(
    reference_date,
    time_grid.iter().to_array(),
    strikes,
    leverage,
    day_counter,
  )
  // QuantLib stores the surface before simulation. Reentrant and frozen
  // queries can read it even if a later calibration step raises.
  self.leverage_surface = Some(surface)

  let slv_process = @heston.HestonSLVProcess::new(
    heston_process,
    surface,
    mixing_factor=self.mixing_factor,
  )
  let pairs = Array::make(calibration_paths, (spot.value(), v0))
  let paths_per_bin = calibration_paths / n_bins
  let extra_paths = calibration_paths % n_bins
  let paths = self.brownian_paths(time_steps)
  let linear = @interpolations.InterpolationFactory::with_update_flag(fn(
    x,
    y,
    update,
  ) raise @base.QlError {
    @interpolations.LinearInterpolation::new(x, y, update~)
  })
  for step in 0..<time_steps {
    let t = time_grid.at(step)
    let dt = time_grid.dt(step)
    let state = @linear_algebra.QlArray::new(2)
    let increments = @linear_algebra.QlArray::new(2)
    for i in 0..<calibration_paths {
      let (spot, variance) = pairs[i]
      state[0] = spot
      state[1] = variance
      increments[0] = paths[i][2 * step]
      increments[1] = paths[i][2 * step + 1]
      let next = @stochastic.StochasticProcess::evolve(
        slv_process, t, state, dt, increments,
      )
      pairs[i] = (next[0], next[1])
    }
    pairs.sort_by((left, right) => {
      let by_spot = left.0.compare(right.0)
      if by_spot == 0 {
        left.1.compare(right.1)
      } else {
        by_spot
      }
    })

    let column = step + 1
    let mut start = 0
    for bin in 0..<n_bins {
      let count = paths_per_bin + (if bin < extra_paths { 1 } else { 0 })
      let end = start + count
      let mut variance_sum = 0.0
      for j in start..<end {
        variance_sum += pairs[j].1
      }
      let mean_variance = variance_sum / count.to_double()
      let strike = 0.5 * (pairs[end - 1].0 + pairs[start].0)
      strikes[column][bin] = strike
      let local_vol = self
        .local_vol()
        .local_vol_time(t, strike, extrapolate=true)
      leverage[(bin, column)] = (local_vol * local_vol / mean_variance).sqrt()
      start = end
    }
    surface.set_interpolation(linear)
  }
}
