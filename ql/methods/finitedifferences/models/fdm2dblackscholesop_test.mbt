// Supplemental tests for the two-asset finite-difference operator.

///|
fn fdm_2d_test_volatility(
  reference : @time.Date,
  day_counter : @time.DayCounter,
  sigma : Double,
) -> &@equityfx.BlackVolTermStructure {
  @equityfx.BlackConstantVol::new(
    reference,
    @time.Calendar::new(),
    sigma,
    day_counter,
  )
}

///|
fn fdm_2d_test_process(
  reference : @time.Date,
  day_counter : @time.DayCounter,
  rate : Double,
  sigma : Double,
  local_vol? : &@equityfx.LocalVolTermStructure,
) -> @equity.GeneralizedBlackScholesProcess raise @base.QlError {
  let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(yield_curve => {
      @observe.Observable::node(yield_curve)
    },
  )
  curve.link_to(
    Some(@yield.FlatForward::with_rate(reference, rate, day_counter)),
  )
  let dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(yield_curve => {
      @observe.Observable::node(yield_curve)
    },
  )
  dividend.link_to(
    Some(@yield.FlatForward::with_rate(reference, 0.01, day_counter)),
  )
  let black : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(vol => {
      @observe.Observable::node(vol)
    },
  )
  black.link_to(Some(fdm_2d_test_volatility(reference, day_counter, sigma)))
  let spot = @quotes.make_quote_handle(1.0)
  match local_vol {
    None =>
      @equity.GeneralizedBlackScholesProcess::new(spot, dividend, curve, black)
    Some(surface) => {
      let local_handle : @observe.Handle[&@equityfx.LocalVolTermStructure] = @observe.Handle::new(vol => {
          @observe.Observable::node(vol)
        },
      )
      local_handle.link_to(Some(surface))
      @equity.GeneralizedBlackScholesProcess::with_local_volatility(
        spot, dividend, curve, black, local_handle,
      )
    }
  }
}

///|
fn fdm_2d_test_mesher() -> @grid.UniformGridMesher raise @base.QlError {
  @grid.UniformGridMesher::new(@grid.FdmLinearOpLayout::new([3, 3]), [
    (-1.0, 1.0),
    (-1.0, 1.0),
  ])
}

///|
test "2D Black-Scholes splits directions and adds the first rate to the mixed stencil" {
  let reference = @time.Date::new(2024, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let px = fdm_2d_test_process(reference, day_counter, 0.05, 0.2)
  let py = fdm_2d_test_process(reference, day_counter, 0.07, 0.3)
  let mesher = fdm_2d_test_mesher()
  let op : &@grid.FdmLinearOpComposite = @models.Fdm2dBlackScholesOp::new(
    mesher, px, py, 0.5, 1.0,
  )
  op.set_time(0.25, 0.75)
  assert_eq(op.size(), 2)
  let ones = @linear_algebra.QlArray::new(9, fill=1.0)
  let discounted = @grid.FdmLinearOp::apply(op, ones)
  let xy = mesher.locations(0).mul_checked(mesher.locations(1))
  let mixed = op.apply_mixed(xy)
  for i in 0..<9 {
    assert_true((discounted[i] + 0.07).abs() < 1.0e-12)
  }
  let decomp = @grid.FdmLinearOp::to_matrix_decomp(op)
  assert_eq(decomp.length(), 3)
  for direction in 0..<2 {
    let direct = op.apply_direction(direction, xy)
    let sparse = @linear_algebra.prod(decomp[direction], xy)
    let solution = op.solve_splitting(direction, xy, -0.1)
    let residual = solution -
      op.apply_direction(direction, solution).mul_scalar(0.1) -
      xy
    for i in 0..<9 {
      assert_true((direct[i] - sparse[i]).abs() < 1.0e-12)
      assert_true(residual[i].abs() < 1.0e-12)
    }
  }
  let sparse_mixed = @linear_algebra.prod(decomp[2], xy)
  for i in 0..<9 {
    assert_true((mixed[i] - sparse_mixed[i]).abs() < 1.0e-12)
  }
  assert_true(op.preconditioner(xy, -0.1) == op.solve_splitting(0, xy, -0.1))
  let bad_apply = Ok(op.apply_direction(2, xy)) catch { error => Err(error) }
  let bad_solve = Ok(op.solve_splitting(2, xy, -0.1)) catch {
    error => Err(error)
  }
  assert_true(
    bad_apply is Err(@base.QlError::Failure("direction is too large")),
  )
  assert_true(
    bad_solve is Err(@base.QlError::Failure("direction is too large")),
  )

  // The directional volatility is captured when the operator is constructed.
  // The mixed stencil uses the process's current black-volatility links.
  let before = op.apply_direction(0, xy)
  px
  .black_volatility()
  .link_to(Some(fdm_2d_test_volatility(reference, day_counter, 0.4)))
  op.set_time(0.25, 0.75)
  assert_true(op.apply_direction(0, xy) == before)
  let updated_mixed = op.apply_mixed(xy)
  assert_true((updated_mixed[4] - 0.06).abs() < 1.0e-12)
  for i in 0..<9 {
    let expected = 0.03 + 0.05 * xy[i]
    assert_true(
      (mixed[i] - expected).abs() < 1.0e-12,
      msg="Mixed stencil at node \{i}: expected \{expected}, got \{mixed[i]}",
    )
  }
}

///|
test "2D Black-Scholes overwrites failed local volatility by axis and can retry a strict update" {
  let reference = @time.Date::new(2024, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let quote_x = @quotes.SimpleQuote::new(Some(0.3))
  let quote_y = @quotes.SimpleQuote::new(Some(0.4))
  let local_x : &@equityfx.LocalVolTermStructure = @equityfx.LocalConstantVol::with_reference_date_quote(
    reference,
    @quotes.quote_handle(quote_x),
    day_counter,
  )
  let local_y : &@equityfx.LocalVolTermStructure = @equityfx.LocalConstantVol::with_reference_date_quote(
    reference,
    @quotes.quote_handle(quote_y),
    day_counter,
  )
  let px = fdm_2d_test_process(
    reference,
    day_counter,
    0.05,
    0.2,
    local_vol=local_x,
  )
  let py = fdm_2d_test_process(
    reference,
    day_counter,
    0.07,
    0.2,
    local_vol=local_y,
  )
  let mesher = fdm_2d_test_mesher()
  let strict = @models.Fdm2dBlackScholesOp::new(
    mesher,
    px,
    py,
    0.5,
    1.0,
    local_vol=true,
  )
  let overwrite = @models.Fdm2dBlackScholesOp::new(
    mesher,
    px,
    py,
    0.5,
    1.0,
    local_vol=true,
    illegal_local_vol_overwrite=0.1,
  )
  let xy = mesher.locations(0).mul_checked(mesher.locations(1))
  let x = mesher.locations(0)
  strict.set_time(0.0, 0.5)
  let previous_x = strict.apply_direction(0, x)
  let previous_mixed = strict.apply_mixed(xy)
  assert_true((previous_mixed[4] - 0.06).abs() < 1.0e-12)
  quote_x.set_value(0.5)
  quote_y.reset()
  let failed_update = Ok(strict.set_time(0.5, 1.0)) catch {
    error => Err(error)
  }
  assert_true(
    failed_update is Err(@base.QlError::Failure("invalid SimpleQuote")),
  )
  assert_true(strict.apply_direction(0, x) == previous_x)
  assert_true(strict.apply_mixed(xy) == previous_mixed)
  overwrite.set_time(0.5, 1.0)
  let mixed = overwrite.apply_mixed(xy)
  assert_true((mixed[4] - 0.025).abs() < 1.0e-12)
  quote_y.set_value(0.4)
  strict.set_time(0.5, 1.0)
  let retried = strict.apply_mixed(xy)
  assert_true((retried[4] - 0.1).abs() < 1.0e-12)
}

///|
test "2D Black-Scholes samples local volatility at each spot and the interval midpoint" {
  let reference = @time.Date::new(2024, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let local_x : &@equityfx.LocalVolTermStructure = @equityfx.FixedLocalVolSurface::with_times(
    reference,
    [0.0, 1.0],
    [@math.exp(-1.0), 1.0, @math.exp(1.0)],
    @linear_algebra.Matrix::from_rows([[0.1, 0.2], [0.2, 0.4], [0.3, 0.6]]),
    day_counter,
  )
  let local_y : &@equityfx.LocalVolTermStructure = @equityfx.LocalConstantVol::new(
    reference, 0.4, day_counter,
  )
  let px = fdm_2d_test_process(
    reference,
    day_counter,
    0.05,
    0.2,
    local_vol=local_x,
  )
  let py = fdm_2d_test_process(
    reference,
    day_counter,
    0.07,
    0.2,
    local_vol=local_y,
  )
  let mesher = fdm_2d_test_mesher()
  let op = @models.Fdm2dBlackScholesOp::new(
    mesher,
    px,
    py,
    0.5,
    1.0,
    local_vol=true,
  )
  op.set_time(0.0, 1.0)
  let xy = mesher.locations(0).mul_checked(mesher.locations(1))
  let mixed = op.apply_mixed(xy)
  let row_vols = [0.15, 0.30, 0.45]
  for i in 0..<9 {
    let expected = 0.5 * row_vols[i % 3] * 0.4 + 0.05 * xy[i]
    assert_true(
      (mixed[i] - expected).abs() < 1.0e-12,
      msg="Local-vol mixed stencil at node \{i}: expected \{expected}, got \{mixed[i]}",
    )
  }
}
