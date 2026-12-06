///|
test "FixedLocalVolSurface interpolates between fixed time slices" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let matrix = @linear_algebra.Matrix::new(2, 2)
  matrix.set((0, 0), 0.2)
  matrix.set((1, 0), 0.2)
  matrix.set((0, 1), 0.3)
  matrix.set((1, 1), 0.3)
  let surface = @equityfx.FixedLocalVolSurface::new(
    reference_date,
    [reference_date, reference_date.add_days(365)],
    [50.0, 100.0],
    matrix,
    day_counter,
  )
  let local_vol : &@equityfx.LocalVolTermStructure = surface

  assert_eq(surface.max_time(), 1.0)
  assert_eq(surface.min_strike(), 50.0)
  assert_eq(surface.max_strike(), 100.0)
  assert_true(@math.close(local_vol.local_vol_time(0.5, 50.0), 0.25))
}

///|
test "FixedLocalVolSurface supports strike grids that vary by time" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let matrix = @linear_algebra.Matrix::new(2, 2)
  matrix.set((0, 0), 0.2)
  matrix.set((1, 0), 0.2)
  matrix.set((0, 1), 0.3)
  matrix.set((1, 1), 0.3)
  let surface = @equityfx.FixedLocalVolSurface::with_times_and_strike_grids(
    reference_date,
    [0.0, 1.0],
    [[50.0, 100.0], [60.0, 120.0]],
    matrix,
    day_counter,
  )
  let local_vol : &@equityfx.LocalVolTermStructure = surface

  assert_true(
    @math.close(local_vol.local_vol_time(0.5, 55.0, extrapolate=true), 0.25),
  )
}

///|
test "FixedLocalVolSurface handles rectangular volatility matrices" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let matrix = @linear_algebra.Matrix::new(2, 3)
  for column in 0..<3 {
    matrix.set((0, column), 0.2 + column.to_double() * 0.1)
    matrix.set((1, column), 0.2 + column.to_double() * 0.1)
  }
  let surface = @equityfx.FixedLocalVolSurface::new(
    reference_date,
    [reference_date, reference_date.add_days(365), reference_date.add_days(730)],
    [50.0, 100.0],
    matrix,
    day_counter,
  )
  let local_vol : &@equityfx.LocalVolTermStructure = surface

  assert_eq(surface.max_time(), 2.0)
  assert_true(@math.close(local_vol.local_vol_time(2.0, 50.0), 0.4))
}

///|
test "FixedLocalVolSurface copies times and enforces the input max time" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let times = [0.0, 0.5001]
  let matrix = @linear_algebra.Matrix::new(2, 2, fill=0.2)
  let surface = @equityfx.FixedLocalVolSurface::with_times(
    reference_date,
    times,
    [50.0, 100.0],
    matrix,
    day_counter,
  )
  let local_vol : &@equityfx.LocalVolTermStructure = surface
  times[1] = 2.0

  assert_eq(surface.max_time(), 0.5001)
  let rejected : Result[Double, @base.QlError] = Ok(
    local_vol.local_vol_time(0.501, 75.0),
  ) catch {
    error => Err(error)
  }
  assert_true(rejected is Err(@base.QlError::Requirement(_)))
}

///|
test "FixedLocalVolSurface reads shared matrix changes and falls back for flat earlier strikes" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let matrix = @linear_algebra.Matrix::new(2, 2)
  matrix.set((0, 0), 0.20)
  matrix.set((1, 0), 0.24)
  matrix.set((0, 1), 0.30)
  matrix.set((1, 1), 0.40)
  let surface = @equityfx.FixedLocalVolSurface::with_times_and_strike_grids(
    reference_date,
    [0.0, 1.0],
    [[100.0, 100.0], [90.0, 110.0]],
    matrix,
    day_counter,
  )
  let local_vol : &@equityfx.LocalVolTermStructure = surface

  assert_true(@math.close(local_vol.local_vol_time(0.5, 100.0), 0.295))
  let shared_matrix = @linear_algebra.Matrix::new(2, 2)
  shared_matrix.set((0, 0), 0.20)
  shared_matrix.set((1, 0), 0.40)
  shared_matrix.set((0, 1), 0.20)
  shared_matrix.set((1, 1), 0.40)
  let shared_surface = @equityfx.FixedLocalVolSurface::with_times(
    reference_date,
    [0.0, 1.0],
    [50.0, 100.0],
    shared_matrix,
    day_counter,
  )
  let shared_local_vol : &@equityfx.LocalVolTermStructure = shared_surface
  shared_matrix.set((0, 0), 0.35)
  assert_true(@math.close(shared_local_vol.local_vol_time(0.0, 50.0), 0.35))
}

///|
test "FixedLocalVolSurface updates coefficients for a replacement interpolator" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let matrix = @linear_algebra.Matrix::new(2, 2)
  matrix.set((0, 0), 0.20)
  matrix.set((1, 0), 0.40)
  matrix.set((0, 1), 0.20)
  matrix.set((1, 1), 0.40)
  let surface = @equityfx.FixedLocalVolSurface::with_times(
    reference_date,
    [0.0, 1.0],
    [80.0, 100.0],
    matrix,
    day_counter,
  )
  let local_vol : &@equityfx.LocalVolTermStructure = surface
  surface.set_interpolation(
    @interpolations.InterpolationFactory::with_update_flag(fn(
      x,
      y,
      update,
    ) raise @base.QlError {
      @interpolations.LinearInterpolation::new(x, y, update~)
    }),
  )

  assert_true(@math.close(local_vol.local_vol_time(0.0, 90.0), 0.30))
}

///|
test "FixedLocalVolSurface reads linear samples beside a repeated-strike slice" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let matrix = @linear_algebra.Matrix::from_rows([[0.20, 0.20], [0.20, 0.40]])
  let surface = @equityfx.FixedLocalVolSurface::with_times_and_strike_grids(
    reference_date,
    [0.0, 1.0],
    [[100.0, 100.0], [50.0, 100.0]],
    matrix,
    day_counter,
  )
  let local_vol : &@equityfx.LocalVolTermStructure = surface
  surface.set_interpolation(
    @interpolations.InterpolationFactory::with_update_flag(fn(
      strikes,
      samples,
      update,
    ) raise @base.QlError {
      @interpolations.Linear::interpolate(strikes, samples, update~)
    }),
  )
  matrix.set((0, 1), 0.35)
  assert_true(@math.close(local_vol.local_vol_time(1.0, 75.0), 0.45))
}

///|
test "FixedLocalVolSurface reads the right sample for initially flat BackwardFlat" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let matrix = @linear_algebra.Matrix::new(2, 2, fill=0.20)
  let surface = @equityfx.FixedLocalVolSurface::with_times(
    reference_date,
    [0.0, 1.0],
    [50.0, 100.0],
    matrix,
    day_counter,
  )
  let local_vol : &@equityfx.LocalVolTermStructure = surface
  surface.set_interpolation(
    @interpolations.InterpolationFactory::with_update_flag(fn(
      strikes,
      samples,
      update,
    ) raise @base.QlError {
      @interpolations.BackwardFlat::interpolate(strikes, samples, update~)
    }),
  )
  matrix.set((1, 0), 0.40)
  assert_eq(local_vol.local_vol_time(0.0, 75.0), 0.40)
}

///|
priv struct ValueOnlyInterpolation {
  strikes : Array[Double]
  samples : Array[Double]
}

///|
impl @interpolations.InterpolationImpl for ValueOnlyInterpolation with fn update(
  _self,
) {
  ()
}

///|
impl @interpolations.InterpolationImpl for ValueOnlyInterpolation with fn x_min(
  self,
) {
  self.strikes[0]
}

///|
impl @interpolations.InterpolationImpl for ValueOnlyInterpolation with fn x_max(
  self,
) {
  self.strikes[self.strikes.length() - 1]
}

///|
impl @interpolations.InterpolationImpl for ValueOnlyInterpolation with fn x_values(
  self,
) {
  self.strikes.copy()
}

///|
impl @interpolations.InterpolationImpl for ValueOnlyInterpolation with fn y_values(
  self,
) {
  self.samples.copy()
}

///|
impl @interpolations.InterpolationImpl for ValueOnlyInterpolation with fn is_in_range(
  self,
  strike,
) {
  strike >= self.strikes[0] && strike <= self.strikes[self.strikes.length() - 1]
}

///|
impl @interpolations.InterpolationImpl for ValueOnlyInterpolation with fn value(
  _self,
  strike,
) raise @base.QlError {
  @base.ql_require(strike == 75.0, "unexpected value probe")
  0.25
}

///|
impl @interpolations.InterpolationImpl for ValueOnlyInterpolation with fn primitive(
  _self,
  _strike,
) raise @base.QlError {
  @base.ql_fail("primitive is unavailable")
}

///|
impl @interpolations.InterpolationImpl for ValueOnlyInterpolation with fn derivative(
  _self,
  _strike,
) raise @base.QlError {
  @base.ql_fail("derivative is unavailable")
}

///|
impl @interpolations.InterpolationImpl for ValueOnlyInterpolation with fn second_derivative(
  _self,
  _strike,
) raise @base.QlError {
  @base.ql_fail("second derivative is unavailable")
}

///|
test "FixedLocalVolSurface installs a value-only interpolator and notifies observers" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let surface = @equityfx.FixedLocalVolSurface::with_times(
    reference_date,
    [0.0, 1.0],
    [50.0, 100.0],
    @linear_algebra.Matrix::new(2, 2, fill=0.20),
    day_counter,
  )
  let local_vol : &@equityfx.LocalVolTermStructure = surface
  let observer = @observe.Node::new()
  observer.register_with(@observe.Observable::node(surface))
  let before = observer.verify()
  surface.set_interpolation(
    @interpolations.InterpolationFactory::without_update_flag(fn(
      strikes,
      samples,
    ) raise @base.QlError {
      let interpolation : ValueOnlyInterpolation = { strikes, samples, }
      let implementation : &@interpolations.InterpolationImpl = interpolation
      @interpolations.Interpolation::new(implementation=Some(implementation))
    }),
  )
  assert_true(observer.verify() > before)
  assert_eq(local_vol.local_vol_time(0.0, 75.0), 0.25)
}
