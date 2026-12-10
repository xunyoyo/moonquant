// Ported from QuantLib v1.44 test-suite/interpolations.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Ferdinando Ametrano
// Copyright (C) 2005, 2006 StatPro Italia srl
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2009 Dimitri Reiswich
// Copyright (C) 2014 Peter Caspers
// Copyright (C) 2018 Klaus Spanderen

///|
fn check_interpolation_close(
  actual : Double,
  expected : Double,
  tolerance : Double,
) -> Unit raise {
  assert_true(
    (actual - expected).abs() <= tolerance,
    msg="expected \{actual} to match \{expected} within \{tolerance}",
  )
}

///|
test "interpolations.cpp::testAkimaWithFewPoints" {
  let failed : Result[Unit, @base.QlError] = Ok(
    {
      let _ = @interpolations.AkimaCubicInterpolation::new([0.0, 1.0, 2.0], [
        1.0, 2.0, 0.5,
      ])
      ()
    },
  ) catch {
    error => Err(error)
  }
  match failed {
    Err(error) => {
      assert_true(error is @base.QlError::Requirement(_))
      assert_true(
        error
        .message()
        .contains("Akima approximation requires at least 4 points"),
      )
    }
    Ok(_) => fail("expected Akima construction to fail")
  }
  let x = [0.0, 1.0, 2.0, 3.0]
  let y = [1.0, 2.0, 0.5, 1.5]
  let interpolation = @interpolations.AkimaCubicInterpolation::new(x, y)
  for i in 0..<4 {
    @testkit.assert_close_percent(interpolation.call(x[i]), y[i], 1.0e-12)
  }
}

///|
test "interpolations.cpp::testAsFunctor" {
  let interpolation = @interpolations.LinearInterpolation::new(
    [0.0, 1.0, 2.0, 3.0, 4.0],
    [5.0, 4.0, 3.0, 2.0, 1.0],
  )
  let x = [-2.0, -1.0, 0.0, 1.0, 3.0, 4.0, 5.0, 6.0, 7.0]
  assert_true((Some(interpolation.call(x[0])) catch { _ => None }) is None)
  interpolation.enable_extrapolation()
  for value in x {
    check_interpolation_close(interpolation.call(value), 5.0 - value, 1.0e-12)
  }
}

///|
test "interpolations.cpp::testBSplines" {
  let knots = [-1.0, 0.5, 0.75, 1.2, 3.0, 4.0, 5.0]
  let spline = @math.BSpline::new(2, knots.length() - 4, knots)
  let references = [
    (0, -0.95, 9.5238095238e-04),
    (0, -0.01, 0.37337142857),
    (0, 0.49, 0.84575238095),
    (0, 1.21, 0.0),
    (1, 1.49, 0.562987654321),
    (1, 1.59, 0.490888888889),
    (2, 1.99, 0.62429409171),
    (3, 1.19, 0.0),
    (3, 1.99, 0.12382936508),
    (3, 3.59, 0.765914285714),
  ]
  for (index, x, expected) in references {
    check_interpolation_close(spline.evaluate(index, x), expected, 1.0e-10)
  }
}

///|
test "interpolations.cpp::testBackwardFlat" {
  let x = [0.0, 1.0, 2.0, 3.0, 4.0]
  let y = [5.0, 4.0, 3.0, 2.0, 1.0]
  let f = @interpolations.BackwardFlatInterpolation::new(x, y)
  for i in 0..<5 {
    check_interpolation_close(f.call(x[i]), y[i], 1.0e-12)
  }
  for i in 0..<4 {
    check_interpolation_close(
      f.call((x[i] + x[i + 1]) / 2.0),
      y[i + 1],
      1.0e-12,
    )
  }
  f.enable_extrapolation()
  check_interpolation_close(f.call(-0.5), y[0], 1.0e-12)
  check_interpolation_close(f.call(4.5), y[4], 1.0e-12)
  check_interpolation_close(f.primitive(x[0]), 0.0, 1.0e-12)
  let mut sum = 0.0
  for i in 1..<5 {
    sum += (x[i] - x[i - 1]) * y[i]
    check_interpolation_close(f.primitive(x[i]), sum, 1.0e-12)
  }
  sum = 0.0
  for i in 0..<4 {
    let mid = (x[i] + x[i + 1]) / 2.0
    sum += y[i + 1] / 2.0
    check_interpolation_close(f.primitive(mid), sum, 1.0e-12)
    sum += y[i + 1] / 2.0
  }
}

///|
test "interpolations.cpp::testBackwardFlatOnSinglePoint" {
  let knots = [1.0]
  let values = [2.5]
  let f = @interpolations.BackwardFlat::interpolate(knots, values)
  for x in [-1.0, 1.0, 2.0, 3.0] {
    assert_true(
      @math.close_enough(f.call(x, allow_extrapolation=true), values[0]),
    )
    assert_true(
      @math.close_enough(
        f.primitive(x, allow_extrapolation=true),
        values[0] * (x - knots[0]),
      ),
    )
  }
}

///|
test "interpolations.cpp::testBicubicDerivatives" {
  let x = Array::make(100, 0.0)
  let y = Array::make(100, 0.0)
  let z = @linear_algebra.Matrix::new(100, 100)
  for i in 0..<100 {
    x[i] = i.to_double() / 20.0
    y[i] = x[i]
  }
  for i in 0..<100 {
    for j in 0..<100 {
      z[(i, j)] = y[i] / 10.0 * @core_math.sin(x[j]) + @core_math.cos(y[i])
    }
  }
  let spline = @interpolations.BicubicSpline::new(x, y, z)
  for i in [5, 15, 25, 35, 45, 55, 65, 75, 85] {
    for j in [5, 15, 25, 35, 45, 55, 65, 75, 85] {
      check_interpolation_close(
        spline.derivativeX(x[j], y[i]),
        y[i] / 10.0 * @core_math.cos(x[j]),
        0.005,
      )
      check_interpolation_close(
        spline.secondDerivativeX(x[j], y[i]),
        -y[i] / 10.0 * @core_math.sin(x[j]),
        0.005,
      )
      check_interpolation_close(
        spline.derivativeY(x[j], y[i]),
        @core_math.sin(x[j]) / 10.0 - @core_math.sin(y[i]),
        0.005,
      )
      check_interpolation_close(
        spline.secondDerivativeY(x[j], y[i]),
        -@core_math.cos(y[i]),
        0.005,
      )
      check_interpolation_close(
        spline.derivativeXY(x[j], y[i]),
        @core_math.cos(x[j]) / 10.0,
        0.005,
      )
    }
  }
}

///|
test "interpolations.cpp::testBicubicUpdate" {
  let x = [0.0, 0.2, 0.4, 0.6, 0.8, 1.0]
  let z = @linear_algebra.Matrix::new(6, 6)
  for i in 0..<6 {
    for j in 0..<6 {
      z[(i, j)] = x[j] * (x[j] + x[i])
    }
  }
  let spline = @interpolations.BicubicSpline::new(x, x, z)
  let old = spline.value(x[2] + 0.1, x[4])
  z[(4, 3)] = z[(4, 3)] + 1.0
  spline.update()
  assert_true((old - spline.value(x[2] + 0.1, x[4])).abs() >= 0.5)
}

///|
test "interpolations.cpp::testChebyshevInterpolation" {
  for (order, tol) in [(11, 1.0e-5), (20, 1.0e-11)] {
    for kind in 0..<3 {
      let f = match kind {
        0 => fn(x) raise { @core_math.sin(x) }
        1 => fn(x) raise { @core_math.cos(x) }
        _ => fn(x) raise { @core_math.exp(-x * x) }
      }
      let interpolation = @interpolations.ChebyshevInterpolation::from_function(
        order, f,
      )
      let mut x = -0.99
      while x < 1.0 {
        check_interpolation_close(interpolation.value(x), f(x), tol)
        x += 0.01
      }
    }
  }
}

///|
test "interpolations.cpp::testChebyshevInterpolationOnNodes" {
  let tol = 10.0 * @base.QL_EPSILON
  for kind in [@interpolations.FirstKind, @interpolations.SecondKind] {
    let nodes = @interpolations.ChebyshevInterpolation::nodes_for(7, kind)
    let y = nodes.map(fn(x) { @core_math.sin(x) })
    let f = @interpolations.ChebyshevInterpolation::new(y, points_type=kind)
    for node in nodes {
      check_interpolation_close(f.value(node), @core_math.sin(node), tol)
      let mut i = -50
      while i < 50 {
        let x = node + i.to_double() * @base.QL_EPSILON
        check_interpolation_close(
          f.value(x, allow_extrapolation=true),
          @core_math.sin(x),
          tol,
        )
        i += 1
      }
    }
  }
}

///|
test "interpolations.cpp::testChebyshevInterpolationUpdateY" {
  let f = @interpolations.ChebyshevInterpolation::new([1.0, 4.0, 7.0, 4.0])
  let y = [6.0, 4.0, 5.0, 6.0]
  f.updateY(y)
  let nodes = f.nodes()
  for i in 0..<4 {
    check_interpolation_close(
      f.value(nodes[i], allow_extrapolation=true),
      y[i],
      10.0 * @base.QL_EPSILON,
    )
  }
}

///|
test "interpolations.cpp::testDerivativeEndConditions" {
  let x = [-2.0, -2.0 / 3.0, 2.0 / 3.0, 2.0]
  let y = x.map(fn(x) { -x * x })
  let conditions = [
    (@interpolations.NotAKnot, 0.0, @interpolations.NotAKnot, 0.0),
    (
      @interpolations.FirstDerivative,
      4.0,
      @interpolations.FirstDerivative,
      -4.0,
    ),
    (
      @interpolations.SecondDerivative,
      -2.0,
      @interpolations.SecondDerivative,
      -2.0,
    ),
  ]
  for (lc, lv, rc, rv) in conditions {
    for monotonic in [false, true] {
      let f = @interpolations.CubicInterpolation::new(
        x,
        y,
        approximation=@interpolations.Spline,
        monotonic~,
        left_condition=lc,
        left_condition_value=lv,
        right_condition=rc,
        right_condition_value=rv,
      )
      for i in 0..<4 {
        check_interpolation_close(f.call(x[i]), y[i], 2.0e-15)
      }
      check_interpolation_close(f.derivative(x[0]), 4.0, 1.0e-14)
      check_interpolation_close(f.derivative(x[3]), -4.0, 1.0e-14)
      check_interpolation_close(f.second_derivative(x[0]), -2.0, 1.0e-13)
      check_interpolation_close(f.second_derivative(x[3]), -2.0, 1.0e-13)
    }
  }
}

///|
test "interpolations.cpp::testFlatExtrapolation" {
  let x = [0.0, 1.0, 2.0, 3.0, 4.0]
  let y = [5.0, 3.0, 4.0, 2.0, 1.0]
  let cubic = @interpolations.CubicInterpolation::new(
    x,
    y,
    approximation=@interpolations.Spline,
    monotonic=false,
    left_condition=@interpolations.SecondDerivative,
    left_condition_value=0.0,
    right_condition=@interpolations.SecondDerivative,
    right_condition_value=0.0,
  )
  cubic.enable_extrapolation()
  let f = @interpolations.FlatExtrapolator::new(cubic)
  let denied : Result[Double, Error] = Ok(f.call(-1.0)) catch {
    error => Err(error)
  }
  assert_true(denied is Err(@base.QlError::Requirement(_)))
  f.enable_extrapolation()
  for i in 0..<5 {
    check_interpolation_close(f.call(x[i]), y[i], 1.0e-12)
  }
  for i in 0..<4 {
    let mid = (x[i] + x[i + 1]) / 2.0
    check_interpolation_close(f.call(mid), cubic.call(mid), 1.0e-12)
  }
  for p in [-2.0, -1.0, -0.01] {
    check_interpolation_close(f.call(p), y[0], 1.0e-12)
  }
  for p in [4.01, 5.0, 10.0] {
    check_interpolation_close(f.call(p), y[4], 1.0e-12)
  }
  check_interpolation_close(f.derivative(-1.0), 0.0, 1.0e-12)
  check_interpolation_close(f.derivative(5.0), 0.0, 1.0e-12)
  check_interpolation_close(f.second_derivative(-1.0), 0.0, 1.0e-12)
  check_interpolation_close(f.second_derivative(5.0), 0.0, 1.0e-12)
  for p in [0.5, 1.5, 2.5, 3.5] {
    check_interpolation_close(f.derivative(p), cubic.derivative(p), 1.0e-12)
    check_interpolation_close(
      f.second_derivative(p),
      cubic.second_derivative(p),
      1.0e-12,
    )
    check_interpolation_close(f.primitive(p), cubic.primitive(p), 1.0e-12)
  }
  check_interpolation_close(
    f.primitive(-1.0),
    cubic.primitive(x[0], allow_extrapolation=true) + y[0] * (-1.0 - x[0]),
    1.0e-12,
  )
  check_interpolation_close(
    f.primitive(5.0),
    cubic.primitive(x[4], allow_extrapolation=true) + y[4] * (5.0 - x[4]),
    1.0e-12,
  )
  let xs = f.x_values()
  let ys = f.y_values()
  assert_eq(xs.length(), 5)
  assert_eq(ys.length(), 5)
  for i in 0..<5 {
    check_interpolation_close(xs[i], x[i], 1.0e-12)
    check_interpolation_close(ys[i], y[i], 1.0e-12)
  }
  assert_true(f.is_in_range(2.0))
  assert_false(f.is_in_range(-1.0))
  f.update()
  check_interpolation_close(f.call(2.0), cubic.call(2.0), 1.0e-12)
}

///|
test "interpolations.cpp::testFlochKennedySabrIsSmoothAroundATM" {
  let forward = 1.1
  let alpha = 0.35
  let nu = 1.1
  let rho = 0.25
  let beta = 0.3
  let expiry = 2.1
  check_interpolation_close(
    @parametric.sabr_floch_kennedy_volatility(
      forward, forward, expiry, alpha, beta, nu, rho,
    ),
    0.3963883944,
    1.0e-8,
  )
  let mut strike = 0.996 * forward
  let mut last = @parametric.sabr_floch_kennedy_volatility(
    strike, forward, expiry, alpha, beta, nu, rho,
  )
  while strike < 1.004 * forward {
    let vol = @parametric.sabr_floch_kennedy_volatility(
      strike, forward, expiry, alpha, beta, nu, rho,
    )
    assert_true((last - vol).abs() <= 1.0e-5)
    last = vol
    strike += 0.0001 * forward
  }
}

///|
test "interpolations.cpp::testForwardFlat" {
  let x = [0.0, 1.0, 2.0, 3.0, 4.0]
  let y = [5.0, 4.0, 3.0, 2.0, 1.0]
  let f = @interpolations.ForwardFlatInterpolation::new(x, y)
  for i in 0..<5 {
    check_interpolation_close(f.call(x[i]), y[i], 1.0e-12)
  }
  for i in 0..<4 {
    check_interpolation_close(f.call((x[i] + x[i + 1]) / 2.0), y[i], 1.0e-12)
  }
  f.enable_extrapolation()
  check_interpolation_close(f.call(-0.5), y[0], 1.0e-12)
  check_interpolation_close(f.call(4.5), y[4], 1.0e-12)
  check_interpolation_close(f.primitive(x[0]), 0.0, 1.0e-12)
  let mut sum = 0.0
  for i in 1..<5 {
    sum += y[i - 1]
    check_interpolation_close(f.primitive(x[i]), sum, 1.0e-12)
  }
  sum = 0.0
  for i in 0..<4 {
    let mid = (x[i] + x[i + 1]) / 2.0
    sum += y[i] / 2.0
    check_interpolation_close(f.primitive(mid), sum, 1.0e-12)
    sum += y[i] / 2.0
  }
}

///|
test "interpolations.cpp::testFritschButland" {
  let x = [0.0, 1.0, 2.0, 3.0, 4.0]
  let ys = [
    [1.0, 2.0, 1.0, 1.0, 2.0],
    [1.0, 2.0, 1.0, 1.0, 1.0],
    [2.0, 1.0, 0.0, 2.0, 3.0],
  ]
  for y in ys {
    let f = @interpolations.FritschButlandCubic::new(x, y)
    for j in 0..<4 {
      let expected = if y[j] == y[j + 1] {
        0
      } else if y[j] < y[j + 1] {
        1
      } else {
        -1
      }
      for k in 0..<10 {
        let y1 = f.call(x[j] + k.to_double() * 0.1)
        let y2 = f.call(x[j] + (k + 1).to_double() * 0.1)
        assert_true(!y1.is_nan())
        let sign = if y1 == y2 { 0 } else if y1 < y2 { 1 } else { -1 }
        assert_eq(sign, expected)
      }
    }
  }
}

///|
struct UpdateCountInterpolation {
  x : Array[Double]
  mut updates : Int32
}

///|
pub impl @interpolations.InterpolationImpl for UpdateCountInterpolation with fn update(
  self,
) {
  self.updates += 1
}

///|
pub impl @interpolations.InterpolationImpl for UpdateCountInterpolation with fn x_min(
  self,
) {
  self.x[0]
}

///|
pub impl @interpolations.InterpolationImpl for UpdateCountInterpolation with fn x_max(
  self,
) {
  self.x[self.x.length() - 1]
}

///|
pub impl @interpolations.InterpolationImpl for UpdateCountInterpolation with fn x_values(
  self,
) {
  self.x.copy()
}

///|
pub impl @interpolations.InterpolationImpl for UpdateCountInterpolation with fn y_values(
  self,
) {
  self.x.copy()
}

///|
pub impl @interpolations.InterpolationImpl for UpdateCountInterpolation with fn is_in_range(
  self,
  x,
) {
  x >= self.x[0] && x <= self.x[self.x.length() - 1]
}

///|
pub impl @interpolations.InterpolationImpl for UpdateCountInterpolation with fn value(
  self,
  _x,
) {
  self.updates.to_double()
}

///|
pub impl @interpolations.InterpolationImpl for UpdateCountInterpolation with fn primitive(
  _self,
  _x,
) {
  0.0
}

///|
pub impl @interpolations.InterpolationImpl for UpdateCountInterpolation with fn derivative(
  _self,
  _x,
) {
  0.0
}

///|
pub impl @interpolations.InterpolationImpl for UpdateCountInterpolation with fn second_derivative(
  _self,
  _x,
) {
  0.0
}

///|
fn make_update_count_interpolation(
  x : Array[Double],
  count : Int32,
) -> @interpolations.Interpolation {
  let implementation : &@interpolations.InterpolationImpl = UpdateCountInterpolation::{
    x,
    updates: count,
  }
  @interpolations.Interpolation::new(implementation=Some(implementation))
}

///|
test "interpolations.cpp::testInterpolateWithoutUpdate" {
  let x = [-2.0, -2.0 / 3.0, 2.0 / 3.0, 2.0]
  let y = x.map(fn(x) { -x * x })
  let old = @interpolations.InterpolationFactory::without_update_flag(fn(
    x,
    _y,
  ) {
    make_update_count_interpolation(x, 1)
  })
  let f = @interpolations.interpolate_without_update(old, x, y)
  assert_eq(f.call(0.0), 1.0)
  f.update()
  assert_eq(f.call(0.0), 2.0)
  let new = @interpolations.InterpolationFactory::with_update_flag(fn(
    x,
    _y,
    update,
  ) {
    make_update_count_interpolation(x, if update { 1 } else { 0 })
  })
  let g = @interpolations.interpolate_without_update(new, x, y)
  assert_eq(g.call(0.0), 0.0)
  g.update()
  assert_eq(g.call(0.0), 1.0)
}

///|
test "interpolations.cpp::testKernelInterpolation" {
  let x = [0.10, 0.25, 0.50, 0.75, 0.90]
  let ys = [
    [11.275, 11.125, 11.250, 11.825, 12.625],
    [16.025, 13.450, 11.350, 10.150, 10.075],
    [10.300, 9.6375, 9.2000, 9.1125, 9.4000],
  ]
  for lambda in [0.05, 0.50, 0.75, 1.65, 2.55] {
    let kernel = @distributions.GaussianKernel::new(0.0, lambda)
    for y in ys {
      let f = @interpolations.KernelInterpolation::new(x, y, fn(x) {
        @distributions.KernelFunction::evaluate(kernel, x)
      })
      for i in 0..<5 {
        check_interpolation_close(f.value(x[i]), y[i], 2.0e-5)
      }
    }
  }
  let queries = [0.121, 0.279, 0.678, 0.790, 0.980]
  let refs = [
    [11.23847, 11.12003, 11.58932, 11.99168, 13.29650],
    [15.55922, 13.11088, 10.41615, 10.05153, 10.50741],
    [10.17473, 9.557842, 9.09339, 9.149687, 9.779971],
  ]
  let kernel = @distributions.GaussianKernel::new(0.0, 2.05)
  for j in 0..<3 {
    let f = @interpolations.KernelInterpolation::new(x, ys[j], fn(x) {
      @distributions.KernelFunction::evaluate(kernel, x)
    })
    f.enable_extrapolation()
    for i in 0..<5 {
      check_interpolation_close(f.value(queries[i]), refs[j][i], 2.0e-5)
    }
  }
}

///|
test "interpolations.cpp::testKernelInterpolation2D" {
  let x = [0.10, 0.20, 0.30, 0.40, 0.50, 0.60, 0.70, 0.80, 0.90, 1.00]
  let y = [1.0, 2.0, 3.5]
  let z = @linear_algebra.Matrix::new(10, 3)
  let rows = [
    [0.25, 0.24, 0.23, 0.20, 0.19, 0.20, 0.21, 0.22, 0.26, 0.29],
    [0.27, 0.26, 0.25, 0.22, 0.21, 0.22, 0.23, 0.24, 0.28, 0.31],
    [0.21, 0.22, 0.27, 0.29, 0.24, 0.28, 0.25, 0.22, 0.29, 0.30],
  ]
  for i in 0..<10 {
    for j in 0..<3 {
      z[(i, j)] = rows[j][i]
    }
  }
  let kernel = @distributions.GaussianKernel::new(0.0, 0.18)
  let f = @interpolations.KernelInterpolation2D::new(x, y, z, fn(x) {
    @distributions.KernelFunction::evaluate(kernel, x)
  })
  for i in 0..<10 {
    for j in 0..<3 {
      check_interpolation_close(f.value(x[i], y[j]), z[(i, j)], 1.0e-10)
    }
  }

  let x2 = [80.0, 90.0, 100.0, 110.0]
  let y2 = [0.5, 0.7, 1.0, 2.0, 3.5, 4.5, 5.5, 6.5]
  let values2 = @linear_algebra.Matrix::new(4, 8)
  let rows2 = [
    [10.25, 12.24, 14.23, 17.20],
    [12.25, 15.24, 16.23, 16.20],
    [12.25, 13.24, 13.23, 17.20],
    [13.25, 15.24, 12.23, 19.20],
    [14.25, 16.24, 13.23, 12.20],
    [15.25, 17.24, 14.23, 12.20],
    [16.25, 13.24, 15.23, 10.20],
    [14.25, 14.24, 16.23, 19.20],
  ]
  for i in 0..<4 {
    for j in 0..<8 {
      values2[(i, j)] = rows2[j][i]
    }
  }
  let epanechnikov = @interpolations.KernelInterpolation2D::new(
    x2,
    y2,
    values2,
    fn(value) {
      if value.abs() <= 1.0 {
        0.75 * (1.0 - value * value)
      } else {
        0.0
      }
    },
  )
  for i in 0..<4 {
    for j in 0..<8 {
      check_interpolation_close(
        epanechnikov.value(x2[i], y2[j]),
        values2[(i, j)],
        1.0e-10,
      )
    }
  }
  x2[0] = 60.0
  x2[1] = 95.0
  x2[2] = 105.0
  x2[3] = 135.0
  y2[0] = 12.5
  y2[1] = 13.7
  y2[2] = 15.0
  y2[3] = 19.0
  y2[4] = 26.5
  y2[5] = 27.5
  y2[6] = 29.2
  y2[7] = 36.5
  epanechnikov.update()
  for i in 0..<4 {
    for j in 0..<8 {
      check_interpolation_close(
        epanechnikov.value(x2[i], y2[j]),
        values2[(i, j)],
        1.0e-10,
      )
    }
  }
}

///|
fn lagrange_test_function(x : Double) -> Double {
  x.abs() + 0.5 * x - x * x
}

///|
test "interpolations.cpp::testLagrangeInterpolation" {
  let x = [-1.0, -0.5, -0.25, 0.1, 0.4, 0.75, 0.96]
  let f = @interpolations.LagrangeInterpolation::new(
    x,
    x.map(lagrange_test_function),
  )
  let r = [
    -0.5000000000000000, -0.5392414024347419, -0.5591485962711904, -0.5629199661387594,
    -0.5534414777017116, -0.5333043347921566, -0.5048221831582063, -0.4700478608272949,
    -0.4307896950846587, -0.3886273460669714, -0.3449271969711449, -0.3008572908782903,
    -0.2574018141928359, -0.2153751266968088, -0.1754353382192734, -0.1380974319209344,
    -0.1037459341938971, -0.0726471311765894, -0.0449608318838433, -0.0207516779521373,
    0.0000000000000000, 0.0173877793964286, 0.0315691961126723, 0.0427562482700356,
    0.0512063534145595, 0.0572137590808174, 0.0611014067405497, 0.0632132491361394,
    0.0639070209989264, 0.0635474631523613, 0.0625000000000000, 0.0611248703983366,
    0.0597717119144768, 0.0587745984686508, 0.0584475313615655, 0.0590803836865967,
    0.0609352981268212, 0.0642435381368876, 0.0692027925097279, 0.0759749333281079,
    0.0846842273010179, 0.0954160004849021, 0.1082157563897290, 0.1230887474699003,
    0.1400000000000001, 0.1588747923353829, 0.1795995865576031, 0.2020234135046815,
    0.2259597111862140, 0.2511886165833182, 0.2774597108334206, 0.3044952177998833,
    0.3319936560264689, 0.3596339440766487, 0.3870799592577457, 0.4139855497299214,
    0.4400000000000001, 0.4647739498001331, 0.4879657663513030, 0.5092483700116673,
    0.5283165133097421, 0.5448945133624253, 0.5587444376778583, 0.5696747433431296,
    0.5775493695968156, 0.5822972837863635, 0.5839224807103117, 0.5825144353453510,
    0.5782590089582251, 0.5714498086024714, 0.5625000000000000, 0.5519545738075141,
    0.5405030652677689, 0.5289927272456703, 0.5184421566492137, 0.5100553742352614,
    0.5052363578001620, 0.5056040287552059, 0.5130076920869246,
  ]
  for i in 0..<79 {
    let value = f.call(-1.0 + i.to_double() * 0.025)
    assert_true(!value.is_nan())
    check_interpolation_close(value, r[i], 50.0 * @base.QL_EPSILON)
  }
}

///|
test "interpolations.cpp::testLagrangeInterpolationAtSupportPoint" {
  let x = Array::make(5, 0.0)
  let y = Array::make(5, 0.0)
  for i in 0..<5 {
    x[i] = i.to_double() / 5.0
    y[i] = 1.0 / (1.0 - x[i])
  }
  let f = @interpolations.LagrangeInterpolation::new(x, y)
  for i in 1..<4 {
    let mut z = x[i] - 100.0 * @base.QL_EPSILON
    while z < x[i] + 100.0 * @base.QL_EPSILON {
      check_interpolation_close(f.call(z), 1.0 / (1.0 - x[i]), 5.0e-12)
      z += 2.0 * @base.QL_EPSILON
    }
  }
}

///|
