// Ported from QuantLib v1.44 ql/math/interpolations/kernelinterpolation2d.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Dimitri Reiswich

///|
pub struct KernelInterpolation2DImpl {
  priv grid : Template2DImpl
  priv kernel : (Double) -> Double raise
  priv mut alpha : @linear_algebra.QlArray
  priv mut inverse_result_precision : Double
}

///|
pub fn KernelInterpolation2DImpl::new(
  x : Array[Double],
  y : Array[Double],
  z : @linear_algebra.Matrix,
  kernel : (Double) -> Double raise,
) -> KernelInterpolation2DImpl raise {
  let grid = Template2DImpl::new(x, y, z)
  @base.ql_require(
    z.rows() == x.length() && z.columns() == y.length(),
    "Z value matrix has wrong dimensions",
  )
  let count = x.length() * y.length()
  let self = {
    grid,
    kernel,
    alpha: @linear_algebra.QlArray::new(count),
    inverse_result_precision: 1.0e-10,
  }
  self
}

///|
pub fn KernelInterpolation2DImpl::setInverseResultPrecision(
  self : KernelInterpolation2DImpl,
  precision : Double,
) -> Unit {
  self.inverse_result_precision = precision
}

///|
pub impl Interpolation2DImpl for KernelInterpolation2DImpl with fn base(self) {
  self.grid
}

///|
fn KernelInterpolation2DImpl::distance(
  self : KernelInterpolation2DImpl,
  x1 : Double,
  y1 : Double,
  x2 : Double,
  y2 : Double,
) -> Double raise {
  (self.kernel)(@core_math.hypot(x1 - x2, y1 - y2))
}

///|
fn KernelInterpolation2DImpl::gamma(
  self : KernelInterpolation2DImpl,
  x : Double,
  y : Double,
) -> Double raise {
  let xs = self.grid.x_values()
  let ys = self.grid.y_values()
  let mut result = 0.0
  for j in 0..<ys.length() {
    for i in 0..<xs.length() {
      result += KernelInterpolation2DImpl::distance(self, x, y, xs[i], ys[j])
    }
  }
  result
}

///|
pub impl Interpolation2DImpl for KernelInterpolation2DImpl with fn calculate(
  self,
) raise {
  let xs = self.grid.x_values()
  let ys = self.grid.y_values()
  let z = self.grid.z_data()
  let count = xs.length() * ys.length()
  let matrix = @linear_algebra.Matrix::new(count, count)
  let ordinates = @linear_algebra.QlArray::new(count)
  for row in 0..<count {
    let j = row / xs.length()
    let i = row % xs.length()
    ordinates[row] = z[(i, j)]
    let scale = 1.0 / self.gamma(xs[i], ys[j])
    for column in 0..<count {
      let jm = column / xs.length()
      let im = column % xs.length()
      matrix[(row, column)] = KernelInterpolation2DImpl::distance(
          self,
          xs[i],
          ys[j],
          xs[im],
          ys[jm],
        ) *
        scale
    }
  }
  self.alpha = @linear_algebra.qrSolve(matrix, ordinates)
  let fitted = matrix.mul_vector(self.alpha)
  for i in 0..<count {
    @base.ql_require(
      (fitted[i] - ordinates[i]).abs() < self.inverse_result_precision,
      "inversion failed in 2d kernel interpolation",
    )
  }
}

///|
pub impl Interpolation2DImpl for KernelInterpolation2DImpl with fn value(
  self,
  x,
  y,
) raise {
  let xs = self.grid.x_values()
  let ys = self.grid.y_values()
  let mut result = 0.0
  for j in 0..<ys.length() {
    for i in 0..<xs.length() {
      let index = j * xs.length() + i
      result += self.alpha[index] *
        KernelInterpolation2DImpl::distance(self, x, y, xs[i], ys[j])
    }
  }
  result / self.gamma(x, y)
}

///|
pub struct KernelInterpolation2D {
  priv interpolation : Interpolation2D
  priv implementation : KernelInterpolation2DImpl
}

///|
pub fn KernelInterpolation2D::new(
  x : Array[Double],
  y : Array[Double],
  z : @linear_algebra.Matrix,
  kernel : (Double) -> Double raise,
) -> KernelInterpolation2D raise {
  let implementation = KernelInterpolation2DImpl::new(x, y, z, kernel)
  Interpolation2DImpl::calculate(implementation)
  let trait_impl : &Interpolation2DImpl = implementation
  {
    interpolation: Interpolation2D::new(implementation=Some(trait_impl)),
    implementation,
  }
}

///|
pub fn KernelInterpolation2D::setInverseResultPrecision(
  self : KernelInterpolation2D,
  precision : Double,
) -> Unit {
  KernelInterpolation2DImpl::setInverseResultPrecision(
    self.implementation,
    precision,
  )
}

///|
pub fn KernelInterpolation2D::update(
  self : KernelInterpolation2D,
) -> Unit raise {
  Interpolation2DImpl::calculate(self.implementation)
}

///|
pub fn KernelInterpolation2D::value(
  self : KernelInterpolation2D,
  x : Double,
  y : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise {
  self.interpolation.call(x, y, allow_extrapolation~)
}

///|
pub fn KernelInterpolation2D::as_interpolation(
  self : KernelInterpolation2D,
) -> Interpolation2D {
  self.interpolation
}
