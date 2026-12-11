// Ported from QuantLib v1.44 ql/experimental/math/multidimintegrator.hpp.
// Ported from QuantLib v1.44 ql/experimental/math/multidimintegrator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Jose Aparicio

///|
pub struct MultidimIntegral {
  priv integrators : Array[&@integrals.Integrator]
}

///|
/// Recursive dimension binding equivalent to the C++ vectorBinder<T_N>.
fn MultidimIntegral::integrate_level(
  self : MultidimIntegral,
  dimension : Int32,
  f : (Array[Double]) -> Double raise,
  a : Array[Double],
  b : Array[Double],
  variables : Array[Double],
) -> Double raise {
  if dimension == 0 {
    return f(variables.copy())
  }
  let index = dimension - 1
  @integrals.Integrator::call(
    self.integrators[index],
    value => {
      variables[index] = value
      self.integrate_level(index, f, a, b, variables)
    },
    a[index],
    b[index],
  )
}

///|
pub fn MultidimIntegral::new(
  integrators : ArrayView[&@integrals.Integrator],
) -> MultidimIntegral raise @base.QlError {
  @base.ql_require(
    integrators.length() <= 15,
    "Too many dimensions in integration.",
  )
  { integrators: integrators.to_owned(), }
}

///|
pub fn MultidimIntegral::call(
  self : MultidimIntegral,
  f : (Array[Double]) -> Double raise,
  a : ArrayView[Double],
  b : ArrayView[Double],
) -> Double raise {
  @base.ql_require(
    a.length() == b.length(),
    "Incompatible integration problem dimensions",
  )
  @base.ql_require(
    a.length() == self.integrators.length(),
    "Incompatible integration problem dimensions",
  )
  // QuantLib v1.44 indexes size() - 1 in operator(), which is undefined for an empty list.
  @base.ql_require(
    !self.integrators.is_empty(),
    "MultidimIntegral::call requires at least one integration dimension",
  )
  let aa = a.to_owned()
  let bb = b.to_owned()
  let vars = Array::make(a.length(), 0.0)
  self.integrate_level(self.integrators.length(), f, aa, bb, vars)
}

///|
pub fn MultidimIntegral::integrate(
  self : MultidimIntegral,
  f : (Array[Double]) -> Double raise,
  a : ArrayView[Double],
  b : ArrayView[Double],
) -> Double raise {
  self.call(f, a, b)
}
