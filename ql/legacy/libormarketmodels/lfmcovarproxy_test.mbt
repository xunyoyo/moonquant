// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lfmcovarproxy.hpp.
// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lfmcovarproxy.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006 Klaus Spanderen

///|
test "covariance proxy preserves the model covariance and both integration paths" {
  let state = @linear_algebra.QlArray::new(0)
  let correlation = @libormarketmodels.LmExponentialCorrelationModel::new(
    2, 0.2,
  )
  let wrapped_correlation = @libormarketmodels.LmConstWrapperCorrelationModel::new(
    correlation,
  )
  let volatility = @libormarketmodels.LmExtLinearExponentialVolModel::new(
    [1.0, 2.0],
    0.5,
    0.6,
    0.1,
    0.1,
  )
  let wrapped_volatility = @libormarketmodels.LmConstWrapperVolatilityModel::new(
    volatility,
  )
  let proxy = @libormarketmodels.LfmCovarianceProxy::new(
    wrapped_volatility, wrapped_correlation,
  )
  let covariance_model : &@libormarketmodels.LfmCovarianceParameterization = proxy
  let diffusion = covariance_model.diffusion(0.25, state)
  let implied = diffusion.mul_checked(@linear_algebra.transpose(diffusion))
  let covariance = covariance_model.covariance(0.25, state)
  for i in 0..<2 {
    for j in 0..<2 {
      assert_true((implied[(i, j)] - covariance[(i, j)]).abs() < 1.0e-14)
    }
  }
  let matrix_integral = covariance_model.integratedCovariance(0.5, state)
  assert_true(
    (proxy.integrated_covariance_at(0, 1, 0.5, state) - matrix_integral[(0, 1)]).abs() <
    1.0e-12,
  )

  let fixed = @libormarketmodels.LmFixedVolatilityModel::new(
    @linear_algebra.QlArray::from_iter([0.2, 0.3].iter()),
    [0.0, 1.0],
  )
  let fallback = @libormarketmodels.LfmCovarianceProxy::new(fixed, correlation)
  let expected = 0.5 * 0.2 * @core_math.exp(-0.2) * 0.3
  assert_true(
    (fallback.integrated_covariance_at(0, 1, 0.5, state) - expected).abs() <
    1.0e-12,
  )
}

///|
priv struct AnalyticCovarianceProxy {
  proxy : @libormarketmodels.LfmCovarianceProxy
}

///|
impl @libormarketmodels.LfmCovarianceParameterization for AnalyticCovarianceProxy with fn base(
  self,
) {
  @libormarketmodels.LfmCovarianceParameterization::base(self.proxy)
}

///|
impl @libormarketmodels.LfmCovarianceParameterization for AnalyticCovarianceProxy with fn diffusion(
  self,
  time,
  state,
) raise @base.QlError {
  @libormarketmodels.LfmCovarianceParameterization::diffusion(
    self.proxy,
    time,
    state,
  )
}

///|
impl @libormarketmodels.LfmCovarianceProxyBehavior for AnalyticCovarianceProxy with fn covariance_proxy_base(
  self,
) {
  self.proxy
}

///|
impl @libormarketmodels.LfmCovarianceProxyBehavior for AnalyticCovarianceProxy with fn integrated_covariance_at(
  self,
  i,
  j,
  time,
  state,
) raise @base.QlError {
  if i == 0 && j == 1 {
    time * state.get_checked(0)
  } else {
    self.proxy.integrated_covariance_at(i, j, time, state)
  }
}

///|
test "covariance proxy dispatches the scalar overload through a derived proxy reference" {
  let correlation = @libormarketmodels.LmExponentialCorrelationModel::new(
    2, 0.2,
  )
  let volatility = @libormarketmodels.LmFixedVolatilityModel::new(
    @linear_algebra.QlArray::from_iter([0.2, 0.3].iter()),
    [0.0, 1.0],
  )
  let proxy = @libormarketmodels.LfmCovarianceProxy::new(
    volatility, correlation,
  )
  let derived : AnalyticCovarianceProxy = { proxy, }
  let reference : &@libormarketmodels.LfmCovarianceProxyBehavior = derived
  let state = @linear_algebra.QlArray::new(1, fill=3.0)
  assert_eq(reference.integrated_covariance_at(0, 1, 0.5, state), 1.5)

  let empty = @linear_algebra.QlArray::new(0)
  let expected = proxy.integrated_covariance_at(1, 0, 0.5, empty)
  assert_eq(reference.integrated_covariance_at(1, 0, 0.5, empty), expected)
  let matrix = @libormarketmodels.LfmCovarianceParameterization::integratedCovariance(
    reference, 0.5, empty,
  )
  assert_true((matrix[(0, 1)] - expected).abs() < 1.0e-12)
}
