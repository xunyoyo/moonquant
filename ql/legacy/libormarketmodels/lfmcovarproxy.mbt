// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lfmcovarproxy.hpp.
// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lfmcovarproxy.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006 Klaus Spanderen

///|
/// Covariance parameterization composed from caplet volatility and correlation models.
pub struct LfmCovarianceProxy {
  base : LfmCovarianceParameterizationBase
  volatility_model : &LmVolatilityModel
  correlation_model : &LmCorrelationModel
}

///|
pub fn LfmCovarianceProxy::new(
  volatility_model : &LmVolatilityModel,
  correlation_model : &LmCorrelationModel,
) -> Self raise @base.QlError {
  @base.ql_require(
    LmVolatilityModel::size(volatility_model) ==
    LmCorrelationModel::size(correlation_model),
    "different size for the volatility (" +
    LmVolatilityModel::size(volatility_model).to_string() +
    ") and correlation (" +
    LmCorrelationModel::size(correlation_model).to_string() +
    ") models",
  )
  {
    base: LfmCovarianceParameterizationBase::new(
      LmCorrelationModel::size(correlation_model),
      LmCorrelationModel::factors(correlation_model),
    ),
    volatility_model,
    correlation_model,
  }
}

///|
pub fn LfmCovarianceProxy::volatilityModel(
  self : LfmCovarianceProxy,
) -> &LmVolatilityModel {
  self.volatility_model
}

///|
pub fn LfmCovarianceProxy::correlationModel(
  self : LfmCovarianceProxy,
) -> &LmCorrelationModel {
  self.correlation_model
}

///|
pub impl LfmCovarianceParameterization for LfmCovarianceProxy with fn base(self) {
  self.base
}

///|
pub impl LfmCovarianceParameterization for LfmCovarianceProxy with fn diffusion(
  self,
  time,
  state,
) raise @base.QlError {
  let result = LmCorrelationModel::pseudo_sqrt(
    self.correlation_model,
    time,
    state,
  ).copy()
  let volatilities = LmVolatilityModel::volatility(
    self.volatility_model,
    time,
    state,
  )
  for i in 0..<self.base.size() {
    let row = result.row(i)
    for j in 0..<result.columns() {
      row[j] = row[j] * volatilities.get_checked(i)
    }
  }
  result
}

///|
pub impl LfmCovarianceParameterization for LfmCovarianceProxy with fn covariance(
  self,
  time,
  state,
) raise @base.QlError {
  let volatility = LmVolatilityModel::volatility(
    self.volatility_model,
    time,
    state,
  )
  let correlation = LmCorrelationModel::correlation(
    self.correlation_model,
    time,
    state,
  )
  let result = @linear_algebra.Matrix::new(self.base.size(), self.base.size())
  for i in 0..<self.base.size() {
    for j in 0..<self.base.size() {
      result.set(
        (i, j),
        volatility.get_checked(i) *
        correlation.get_checked(i, j) *
        volatility.get_checked(j),
      )
    }
  }
  result
}

///|
/// Extensible interface for the scalar overload on C++ `LfmCovarianceProxy`.
/// Accept `&LfmCovarianceProxyBehavior` to dispatch to a derived proxy.
pub(open) trait LfmCovarianceProxyBehavior: LfmCovarianceParameterization {
  fn covariance_proxy_base(Self) -> LfmCovarianceProxy
  fn integrated_covariance_at(
    Self,
    Int32,
    Int32,
    Double,
    @linear_algebra.QlArray,
  ) -> Double raise @base.QlError = _
}

///|
impl LfmCovarianceProxyBehavior with fn integrated_covariance_at(
  self,
  i,
  j,
  time,
  state,
) raise @base.QlError {
  self.covariance_proxy_base().integrated_covariance_at_base(i, j, time, state)
}

///|
pub impl LfmCovarianceProxyBehavior for LfmCovarianceProxy with fn covariance_proxy_base(
  self,
) {
  self
}

///|
pub fn LfmCovarianceProxy::integrated_covariance_at(
  self : LfmCovarianceProxy,
  i : Int32,
  j : Int32,
  time : Double,
  state : @linear_algebra.QlArray,
) -> Double raise @base.QlError {
  LfmCovarianceProxyBehavior::integrated_covariance_at(self, i, j, time, state)
}

///|
fn LfmCovarianceProxy::integrated_covariance_at_base(
  self : LfmCovarianceProxy,
  i : Int32,
  j : Int32,
  time : Double,
  state : @linear_algebra.QlArray,
) -> Double raise @base.QlError {
  if LmCorrelationModel::isTimeIndependent(self.correlation_model) {
    try
      LmCorrelationModel::correlation_at(
        self.correlation_model,
        i,
        j,
        0.0,
        state,
      ) *
      LmVolatilityModel::integratedVariance(
        self.volatility_model,
        j,
        i,
        time,
        state,
      )
    catch {
      _ => self.integrated_covariance_numeric(i, j, time, state)
    }
  } else {
    self.integrated_covariance_numeric(i, j, time, state)
  }
}

///|
fn LfmCovarianceProxy::integrated_covariance_numeric(
  self : LfmCovarianceProxy,
  i : Int32,
  j : Int32,
  time : Double,
  state : @linear_algebra.QlArray,
) -> Double raise @base.QlError {
  @base.ql_require(state.is_empty(), "can not handle given x here")
  let integrand = fn(t) raise {
    let first = LmVolatilityModel::volatility_at(
      self.volatility_model,
      i,
      t,
      state,
    )
    let second = if i == j {
      first
    } else {
      LmVolatilityModel::volatility_at(self.volatility_model, j, t, state)
    }
    first *
    LmCorrelationModel::correlation_at(self.correlation_model, i, j, t, state) *
    second
  }
  let mut result = 0.0
  let integrator = @integrals.GaussKronrodAdaptive::new(
    1.0e-10,
    max_function_evaluations=10000,
  )
  for k in 0..<64 {
    result += @base.ql_wrap(fn() raise {
      @integrals.Integrator::call(
        integrator,
        integrand,
        k.to_double() * time / 64.0,
        (k + 1).to_double() * time / 64.0,
      )
    })
  }
  result
}
