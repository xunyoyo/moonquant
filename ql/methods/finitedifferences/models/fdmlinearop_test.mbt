// Ported from QuantLib v1.44 test-suite/fdmlinearop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008, 2009, 2010, 2015 Klaus Spanderen

///|
test "fdmlinearop.cpp::testFdmLinearOpLayout" {
  let dim = [5, 7, 8]
  let layout = @grid.FdmLinearOpLayout::new(dim)
  assert_eq(layout.dim().length(), dim.length())
  assert_eq(layout.size(), dim[0] * dim[1] * dim[2])
  for x in 0..<dim[0] {
    for y in 0..<dim[1] {
      for z in 0..<dim[2] {
        assert_eq(layout.index([x, y, z]), x + y * dim[0] + z * dim[0] * dim[1])
      }
    }
  }
  let iter = layout.begin()
  for z in 0..<dim[2] {
    for y in 0..<dim[1] {
      for x in 0..<dim[0] {
        for n in 1..<4 {
          let normal = y + n
          let reflected = if normal < dim[1] {
            normal
          } else {
            2 * (dim[1] - 1) - normal
          }
          let expected = x + z * dim[0] * dim[1] + reflected * dim[0]
          assert_eq(layout.neighbourhood(iter, 1, n), expected)
        }
        for n in 1..<7 {
          let expected = x + y * dim[0] + (z - n).abs() * dim[0] * dim[1]
          assert_eq(layout.neighbourhood(iter, 2, -n), expected)
        }
        iter.next()
      }
    }
  }
}

///|
test "fdmlinearop.cpp::testUniformGridMesher" {
  let dim = [5, 7, 8]
  let layout = @grid.FdmLinearOpLayout::new(dim)
  let mesher = @grid.UniformGridMesher::new(layout, [
    (-5.0, 10.0),
    (5.0, 100.0),
    (10.0, 20.0),
  ])
  let widths = [15.0, 95.0, 10.0]
  for direction in 0..<3 {
    let expected = widths[direction] / (dim[direction] - 1).to_double()
    let tolerance = 100.0 * @base.QL_EPSILON
    @testkit.assert_golden(
      mesher.dminus(layout.begin(), direction),
      expected,
      atol=tolerance,
      rtol=0.0,
    )
    @testkit.assert_golden(
      mesher.dplus(layout.begin(), direction),
      expected,
      atol=tolerance,
      rtol=0.0,
    )
  }
}

///|
test "fdmlinearop.cpp::testFirstDerivativesMapApply" {
  let layout = @grid.FdmLinearOpLayout::new([400, 100, 50])
  let mesher = @grid.UniformGridMesher::new(layout, [
    (-5.0, 5.0),
    (0.0, 10.0),
    (5.0, 15.0),
  ])
  let derivative = @grid.FirstDerivativeOp::new(2, mesher)
  let values = @linear_algebra.QlArray::new(layout.size())
  let iter = layout.begin()
  let end = layout.end()
  while iter != end {
    values[iter.index()] = @math.sin(mesher.location(iter, 0)) +
      @math.cos(mesher.location(iter, 2))
    iter.next()
  }
  let calculated = derivative.apply(values)
  let step = 10.0 / 49.0
  for z in 0..<50 {
    let expected = if z == 0 {
      (@math.cos(5.0 + step) - @math.cos(5.0)) / step
    } else if z == 49 {
      (@math.cos(15.0) - @math.cos(15.0 - step)) / step
    } else {
      let lower = 5.0 + (z - 1).to_double() * step
      let upper = 5.0 + (z + 1).to_double() * step
      (@math.cos(upper) - @math.cos(lower)) / (2.0 * step)
    }
    for offset in 0..<40000 {
      @testkit.assert_golden(
        calculated[z * 40000 + offset],
        expected,
        atol=1.0e-10,
        rtol=0.0,
      )
    }
  }
}

///|
fn fdm_derivative_fixture() -> (
  @grid.UniformGridMesher,
  @linear_algebra.QlArray,
) raise @base.QlError {
  let layout = @grid.FdmLinearOpLayout::new([50, 50, 50])
  let mesher = @grid.UniformGridMesher::new(layout, [
    (0.0, 0.5),
    (0.0, 0.5),
    (0.0, 0.5),
  ])
  let values = @linear_algebra.QlArray::new(layout.size())
  let iter = layout.begin()
  let end = layout.end()
  while iter != end {
    values[iter.index()] = @math.sin(mesher.location(iter, 0)) *
      @math.cos(mesher.location(iter, 1)) *
      @math.exp(mesher.location(iter, 2))
    iter.next()
  }
  (mesher, values)
}

///|
test "fdmlinearop.cpp::testSecondDerivativesMapApply" {
  let (mesher, values) = fdm_derivative_fixture()
  let layout = mesher.layout()
  let end = layout.end()
  for direction in 0..<3 {
    let calculated = @grid.SecondDerivativeOp::new(direction, mesher).apply(
      values,
    )
    let iter = layout.begin()
    while iter != end {
      let i = iter.index()
      let coordinate = iter.coordinates()[direction]
      let expected = if coordinate == 0 || coordinate == 49 {
        0.0
      } else if direction == 2 {
        values[i]
      } else {
        -values[i]
      }
      @testkit.assert_golden(calculated[i], expected, atol=5.0e-2, rtol=0.0)
      iter.next()
    }
  }
}

///|
test "fdmlinearop.cpp::testSecondOrderMixedDerivativesMapApply" {
  let (mesher, values) = fdm_derivative_fixture()
  let layout = mesher.layout()
  let end = layout.end()
  for pair in [(0, 1), (0, 2), (1, 2)] {
    let (first, second) = pair
    let calculated = @grid.SecondOrderMixedDerivativeOp::new(
      first, second, mesher,
    ).apply(values)
    let reversed = @grid.SecondOrderMixedDerivativeOp::new(
      second, first, mesher,
    ).apply(values)
    let iter = layout.begin()
    while iter != end {
      let x = mesher.location(iter, 0)
      let y = mesher.location(iter, 1)
      let z = mesher.location(iter, 2)
      let expected = match pair {
        (0, 1) => -@math.cos(x) * @math.sin(y) * @math.exp(z)
        (0, 2) => @math.cos(x) * @math.cos(y) * @math.exp(z)
        _ => -@math.sin(x) * @math.sin(y) * @math.exp(z)
      }
      let i = iter.index()
      @testkit.assert_golden(calculated[i], expected, atol=5.0e-2, rtol=0.0)
      @testkit.assert_golden(
        calculated[i],
        reversed[i],
        atol=1.0e5 * @base.QL_EPSILON,
        rtol=0.0,
      )
      iter.next()
    }
  }
}

///|
test "fdmlinearop.cpp::testDerivativeWeightsOnNonUniformGrids" {
  let x = @grid.Concentrating1dMesher::new(
    -2.0,
    3.0,
    50,
    c_point=0.5,
    density=0.01,
  )
  let y = @grid.Concentrating1dMesher::new(
    0.5,
    5.0,
    25,
    c_point=0.5,
    density=0.1,
  )
  let z = @grid.Concentrating1dMesher::new(
    -1.0,
    2.0,
    31,
    c_point=1.5,
    density=0.01,
  )
  let mesher = @grid.FdmMesherComposite::three(x, y, z)
  let layout = mesher.layout()
  let end = layout.end()
  for direction in 0..<3 {
    let first = @grid.FirstDerivativeOp::new(direction, mesher).to_matrix()
    let second = @grid.SecondDerivativeOp::new(direction, mesher).to_matrix()
    let points = mesher.locations(direction)
    let dimension = layout.dim()[direction]
    let iter = layout.begin()
    while iter != end {
      let i = iter.index()
      let coordinate = iter.coordinates()[direction]
      let lower = layout.neighbourhood(iter, direction, -1)
      let upper = layout.neighbourhood(iter, direction, 1)
      let columns = if coordinate == 0 {
        [i, upper]
      } else if coordinate == dimension - 1 {
        [lower, i]
      } else {
        [lower, i, upper]
      }
      let offsets = @linear_algebra.QlArray::from_iter(
        columns.iter().map(j => points[j] - points[i]),
      )
      let first_weights = @grid.NumericalDifferentiation::new(
        _ => 0.0,
        1,
        offsets,
      ).weights()
      let second_weights = if columns.length() == 3 {
        @grid.NumericalDifferentiation::new(_ => 0.0, 2, offsets).weights()
      } else {
        @linear_algebra.QlArray::new(2)
      }
      for k, column in columns {
        let first_weight = first.values.get((i, column)).unwrap_or(0.0)
        @testkit.assert_golden(
          first_weight,
          first_weights[k],
          atol=1.0e-13 * first_weight.abs(),
          rtol=0.0,
        )
        let second_weight = second.values.get((i, column)).unwrap_or(0.0)
        let tolerance = if columns.length() == 3 {
          1.0e-13 * second_weight.abs()
        } else {
          @base.QL_EPSILON
        }
        @testkit.assert_golden(
          second_weight,
          second_weights[k],
          atol=tolerance,
          rtol=0.0,
        )
      }
      iter.next()
    }
  }
}

///|
fn fdm_assert_band_solve(
  op : @grid.TripleBandLinearOp,
  copy : @grid.TripleBandLinearOp,
  values : @linear_algebra.QlArray,
) -> Unit raise {
  let calculated = op.solve_splitting(copy.apply(values), 1.0, b=0.0)
  for i in 0..<values.length() {
    @testkit.assert_golden(calculated[i], values[i], atol=1.0e-6, rtol=0.0)
  }
}

///|
test "fdmlinearop.cpp::testTripleBandMapSolve" {
  let layout = @grid.FdmLinearOpLayout::new([100, 400])
  let mesher = @grid.UniformGridMesher::new(layout, [(0.0, 1.0), (0.0, 1.0)])
  let ones = @linear_algebra.QlArray::new(layout.size(), fill=1.0)
  let one = @linear_algebra.QlArray::new(1, fill=1.0)
  let dy = @grid.FirstDerivativeOp::new(1, mesher).mult(ones)
  dy.axpyb(@linear_algebra.QlArray::new(1, fill=2.0), dy, dy, one)
  let values = @linear_algebra.QlArray::from_buffer(
    FixedArray::makei(layout.size(), i => {
      @math.sin(0.1 * i.to_double()) + @math.cos(0.35 * i.to_double())
    }),
  )
  fdm_assert_band_solve(dy, dy.copy(), values)

  let dx = @grid.FirstDerivativeOp::new(0, mesher).mult(ones)
  dx.axpyb(@linear_algebra.QlArray::new(0), dx, dx, one)
  let copy_dx = @grid.TripleBandLinearOp::new(0, mesher)
  copy_dx.assign(dx)
  fdm_assert_band_solve(dx, copy_dx, values)

  let dxx = @grid.SecondDerivativeOp::new(0, mesher).mult(ones)
  dxx.axpyb(@linear_algebra.QlArray::new(1, fill=0.5), dxx, dx, one)
  let copy_dxx = dxx.copy()
  fdm_assert_band_solve(dxx, copy_dxx, values)
  copy_dxx.add(@grid.SecondDerivativeOp::new(1, mesher).mult(ones)) |> ignore
  copy_dxx.assign(dxx)
  fdm_assert_band_solve(dxx, copy_dxx, values)
}

///|
fn fdm_krylov_fixture() -> (
  @linear_algebra.SparseMatrix,
  @linear_algebra.QlArray,
) raise @base.QlError {
  let n = 41
  let m = 21
  let matrix = @linear_algebra.SparseMatrix::new(n * m, n * m)
  for i in 0..<n {
    for j in 0..<m {
      let k = i * m + j
      matrix.set(k, k, 1.0)
      if i > 0 && j > 0 && i < n - 1 && j < m - 1 {
        let delta = 1.0 / 4.0
        matrix.set(k, (i - 1) * m + j - 1, delta)
        matrix.set(k, (i - 1) * m + j + 1, -delta)
        matrix.set(k, (i + 1) * m + j - 1, -delta)
        matrix.set(k, (i + 1) * m + j + 1, delta)
      }
    }
  }
  let rng = @randomnumbers.MersenneTwisterUniformRng::new(seed=1234UL)
  let rhs = @linear_algebra.QlArray::from_buffer(
    FixedArray::makei(n * m, _ => rng.nextReal()),
  )
  (matrix, rhs)
}

///|
test "fdmlinearop.cpp::testBiCGstab" {
  let (matrix, rhs) = fdm_krylov_fixture()
  let ilu = @linear_algebra.SparseILUPreconditioner::new(matrix, lfil=4)
  let tolerance = 1.0e-10
  let solver = @linear_algebra.BiCGstab::new(
    v => @linear_algebra.prod(matrix, v),
    rhs.length(),
    tolerance,
    preconditioner=v => ilu.apply(v),
  )
  let residual = rhs - @linear_algebra.prod(matrix, solver.solve(rhs).x)
  let error = (residual.dot_product(residual) / rhs.dot_product(rhs)).sqrt()
  assert_true(error <= tolerance)
}

///|
test "fdmlinearop.cpp::testGMRES" {
  let (matrix, rhs) = fdm_krylov_fixture()
  let ilu = @linear_algebra.SparseILUPreconditioner::new(matrix, lfil=4)
  let tolerance = 1.0e-10
  let solver = @linear_algebra.GMRES::new(
    v => @linear_algebra.prod(matrix, v),
    rhs.length(),
    tolerance,
    preconditioner=v => ilu.apply(v),
  )
  let result = solver.solve(rhs, x0=rhs)
  let residual = rhs - @linear_algebra.prod(matrix, result.x)
  let error = (residual.dot_product(residual) / rhs.dot_product(rhs)).sqrt()
  assert_true(error <= tolerance)
  @testkit.assert_golden(
    error,
    result.errors[result.errors.length() - 1],
    atol=10.0 * @base.QL_EPSILON,
    rtol=0.0,
  )
  let restart = @linear_algebra.GMRES::new(
    v => @linear_algebra.prod(matrix, v),
    5,
    tolerance,
    preconditioner=v => ilu.apply(v),
  )
  let restarted = restart.solve_with_restart(5, rhs, x0=rhs)
  assert_true(restarted.errors[restarted.errors.length() - 1] <= tolerance)
}

///|
test "fdmlinearop.cpp::testSpareMatrixReference" {
  let rng = @randomnumbers.MersenneTwisterUniformRng::new(seed=1234UL)
  let expected = @linear_algebra.SparseMatrix::new(10, 10)
  let matrices = []
  for _ in 0..<5 {
    let matrix = @linear_algebra.SparseMatrix::new(10, 10)
    let reference : @linear_algebra.SparseMatrixReference = matrix
    for _ in 0..<50 {
      let row = (rng.nextReal() * 10.0).to_int()
      let column = (rng.nextReal() * 10.0).to_int()
      let value = rng.nextReal()
      reference.set(
        row,
        column,
        reference.values.get((row, column)).unwrap_or(0.0) + value,
      )
      expected.set(
        row,
        column,
        expected.values.get((row, column)).unwrap_or(0.0) + value,
      )
    }
    matrices.push(matrix)
  }
  for row in 0..<10 {
    for column in 0..<10 {
      let mut calculated = 0.0
      for matrix in matrices {
        calculated += matrix.values.get((row, column)).unwrap_or(0.0)
      }
      @testkit.assert_golden(
        calculated,
        expected.values.get((row, column)).unwrap_or(0.0),
        atol=100.0 * @base.QL_EPSILON,
        rtol=0.0,
      )
    }
  }
}

///|
test "fdmlinearop.cpp::testFdmMesherIntegral" {
  let x = @grid.Concentrating1dMesher::new(
    -1.0,
    1.6,
    21,
    c_point=0.0,
    density=0.1,
  )
  let y = @grid.Concentrating1dMesher::new(
    -3.0,
    4.0,
    11,
    c_point=1.0,
    density=0.01,
  )
  let z = @grid.Concentrating1dMesher::new(
    -2.0,
    1.0,
    5,
    c_point=0.5,
    density=0.1,
  )
  let mesher = @grid.FdmMesherComposite::three(x, y, z)
  let layout = mesher.layout()
  let values = @linear_algebra.QlArray::new(layout.size())
  let iter = layout.begin()
  let end = layout.end()
  while iter != end {
    let x = mesher.location(iter, 0)
    let y = mesher.location(iter, 1)
    let z = mesher.location(iter, 2)
    values[iter.index()] = x * x +
      3.0 * y * y -
      3.0 * z * z +
      2.0 * x * y -
      x * z -
      3.0 * y * z +
      4.0 * x -
      y -
      3.0 * z +
      2.0
    iter.next()
  }
  let simpson = @integrals.DiscreteSimpsonIntegral::new()
  let trapezoid = @integrals.DiscreteTrapezoidIntegral::new()
  let simpson_value = @grid.FdmMesherIntegral::new(mesher, (x, y) => {
    simpson.call(x, y)
  }).integrate(values)
  let trapezoid_value = @grid.FdmMesherIntegral::new(mesher, (x, y) => {
    trapezoid.call(x, y)
  }).integrate(values)
  @testkit.assert_golden(
    simpson_value,
    876.512,
    atol=876.512 * 1.0e-12,
    rtol=0.0,
  )
  @testkit.assert_golden(
    trapezoid_value,
    917.0148209153263,
    atol=917.0148209153263 * 1.0e-12,
    rtol=0.0,
  )
}

///|
test "fdmlinearop.cpp::testSparseMatrixZeroAssignment" {
  let matrix = @linear_algebra.SparseMatrix::new(5, 5)
  let input = @linear_algebra.QlArray::new(5, fill=1.0, increment=1.0)
  let before = @linear_algebra.prod(matrix, input)
  // D0402 covers the uBLAS explicit-zero storage counts in the original.
  // The baseline SparseMatrix::set removes an entry when assigned zero.
  matrix.set(0, 0, 0.0)
  matrix.set(1, 2, 0.0)
  assert_eq(matrix.values.get((0, 0)).unwrap_or(0.0), 0.0)
  assert_eq(matrix.values.get((1, 2)).unwrap_or(0.0), 0.0)
  assert_true(@linear_algebra.prod(matrix, input) == before)
  matrix.set(1, 3, 1.0)
  assert_eq(matrix.values.get((1, 3)), Some(1.0))
  assert_eq(@linear_algebra.prod(matrix, input)[1], input[3])
  matrix.set(1, 3, 0.0)
  assert_eq(matrix.values.get((1, 3)).unwrap_or(0.0), 0.0)
  assert_true(@linear_algebra.prod(matrix, input) == before)
}

///|
fn fdm_linear_op_black_scholes(
  today : @time.Date,
  dc : @time.DayCounter,
  risk_free : Double,
  dividend : Double,
  sigma : Double,
) -> @equity.GeneralizedBlackScholesProcess raise @base.QlError {
  let risk_free = fdm_linear_op_yield_handle(
    @yield.FlatForward::with_rate(today, risk_free, dc),
  )
  let dividend = fdm_linear_op_yield_handle(
    @yield.FlatForward::with_rate(today, dividend, dc),
  )
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let volatility : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
    today, calendar, sigma, dc,
  )
  let vol_handle = @observe.Handle::new(v => @observe.Observable::node(v))
  vol_handle.link_to(Some(volatility))
  @equity.GeneralizedBlackScholesProcess::new(
    @quotes.make_quote_handle(100.0),
    dividend,
    risk_free,
    vol_handle,
  )
}

///|
test "fdmlinearop.cpp::testHighInterestRateBlackScholesMesher" {
  let today = @time.Date::new(2018, 2, 11)
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let process = fdm_linear_op_black_scholes(today, dc, 0.21, 0.02, 0.25)
  let maturity = 2.0
  let locations = @models.FdmBlackScholesMesher::new(
    10,
    process,
    maturity,
    100.0,
    eps=0.05,
    scale_factor=2.5,
  ).locations()
  let range = 1.64485363 * 2.5 * 0.25 * maturity.sqrt()
  let minimum = 100.0 * @math.exp(-range)
  let maximum = 100.0 /
    process.risk_free_rate().get().discount_time(maturity) *
    process.dividend_yield().get().discount_time(maturity) *
    @math.exp(range)
  @testkit.assert_golden(
    @math.exp(locations[0]),
    minimum,
    atol=1.0e-7 * minimum,
    rtol=0.0,
  )
  @testkit.assert_golden(
    @math.exp(locations[9]),
    maximum,
    atol=1.0e-7 * maximum,
    rtol=0.0,
  )
}

///|
test "fdmlinearop.cpp::testLowVolatilityHighDiscreteDividendBlackScholesMesher" {
  let today = @time.Date::new(2018, 1, 28)
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let process = fdm_linear_op_black_scholes(today, dc, 0.16, 0.07, 0.0)
  let first = today.add_period(@time.Period::new(7, Months))
  let second = today.add_period(@time.Period::new(11, Months))
  let dividends : Array[&@core.Dividend] = [
    @core.FixedDividend::new(10.0, first),
    @core.FixedDividend::new(5.0, second),
  ]
  let locations = @models.FdmBlackScholesMesher::new(
    5,
    process,
    1.0,
    100.0,
    eps=0.0001,
    scale_factor=1.5,
    dividend_schedule=dividends[:],
  ).locations()
  let risk_free = process.risk_free_rate().get()
  let dividend = process.dividend_yield().get()
  let maximum = 100.0 * dividend.discount(first) / risk_free.discount(first)
  let minimum = (1.0 - 10.0 / maximum) *
    100.0 *
    dividend.discount(second) /
    risk_free.discount(second) -
    5.0
  let tolerance = 1.0e5 * @base.QL_EPSILON
  @testkit.assert_golden(
    @math.exp(locations[0]),
    minimum,
    atol=tolerance * minimum,
    rtol=0.0,
  )
  @testkit.assert_golden(
    @math.exp(locations[4]),
    maximum,
    atol=tolerance * maximum,
    rtol=0.0,
  )
}
