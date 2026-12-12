// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lfmcovarparam.hpp.
// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lfmcovarparam.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006 Klaus Spanderen

///|
/// Shared protected size and factor-count state for covariance parameterizations.
pub struct LfmCovarianceParameterizationBase {
  size_ : Int32
  factors_ : Int32
}

///|
pub fn LfmCovarianceParameterizationBase::new(
  size : Int32,
  factors : Int32,
) -> LfmCovarianceParameterizationBase {
  { size_: size, factors_: factors, }
}

///|
pub fn LfmCovarianceParameterizationBase::size(
  self : LfmCovarianceParameterizationBase,
) -> Int32 {
  self.size_
}

///|
pub fn LfmCovarianceParameterizationBase::factors(
  self : LfmCovarianceParameterizationBase,
) -> Int32 {
  self.factors_
}

///|
/// Covariance parameterization for a Libor market model.
pub(open) trait LfmCovarianceParameterization {
  fn base(Self) -> LfmCovarianceParameterizationBase
  fn diffusion(Self, Double, @linear_algebra.QlArray) -> @linear_algebra.Matrix raise @base.QlError
  fn size(Self) -> Int32 = _
  fn factors(Self) -> Int32 = _
  fn covariance(Self, Double, @linear_algebra.QlArray) -> @linear_algebra.Matrix raise @base.QlError = _
  fn integratedCovariance(Self, Double, @linear_algebra.QlArray) -> @linear_algebra.Matrix raise @base.QlError = _
}

///|
impl LfmCovarianceParameterization with fn size(self) {
  self.base().size()
}

///|
impl LfmCovarianceParameterization with fn factors(self) {
  self.base().factors()
}

///|
impl LfmCovarianceParameterization with fn covariance(self, time, state) raise @base.QlError {
  let sigma = self.diffusion(time, state)
  sigma.mul_checked(@linear_algebra.transpose(sigma))
}

///|
/// Testing/R&D fallback from the C++ implementation. Derived classes should
/// override this slow numerical integration for production use.
impl LfmCovarianceParameterization with fn integratedCovariance(
  self,
  time,
  state,
) raise @base.QlError {
  @base.ql_require(state.is_empty(), "can not handle given x here")
  let size = self.size()
  let result = @linear_algebra.Matrix::new(size, size)
  for i in 0..<size {
    for j in 0..<=i {
      let integrand = fn(t) raise {
        let diffusion = self.diffusion(t, @linear_algebra.QlArray::new(0))
        let mut covariance = 0.0
        for k in 0..<diffusion.columns() {
          covariance += diffusion[(i, k)] * diffusion[(j, k)]
        }
        covariance
      }
      let mut value = 0.0
      for k in 0..<64 {
        let integrator = @integrals.GaussKronrodAdaptive::new(
          1.0e-10,
          max_function_evaluations=10000,
        )
        value += @base.ql_wrap(fn() raise {
          @integrals.Integrator::call(
            integrator,
            integrand,
            k.to_double() * time / 64.0,
            (k + 1).to_double() * time / 64.0,
          )
        })
      }
      result.set((i, j), value)
      result.set((j, i), value)
    }
  }
  result
}
