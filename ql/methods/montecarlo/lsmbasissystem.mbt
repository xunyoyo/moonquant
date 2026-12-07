// Ported from QuantLib v1.44 ql/methods/montecarlo/lsmbasissystem.hpp.
// Ported from QuantLib v1.44 ql/methods/montecarlo/lsmbasissystem.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Klaus Spanderen
// Copyright (C) 2010 Kakhkhor Abdijalilov

///|
/// Polynomial family used to construct Longstaff-Schwartz regression bases.
pub(all) enum PolynomialType {
  Monomial
  Laguerre
  Hermite
  Hyperbolic
  Legendre
  Chebyshev
  Chebyshev2nd
}

///|
/// Factory for single-factor and multi-factor Longstaff-Schwartz bases.
pub struct LsmBasisSystem(Unit)

///|
/// Creates the basis-system factory.
pub fn LsmBasisSystem::new() -> LsmBasisSystem {
  LsmBasisSystem(())
}

///|
/// Builds basis functions from degree zero through `order` for one factor.
pub fn LsmBasisSystem::path_basis_system(
  order : Int32,
  polynomial_type : PolynomialType,
) -> Array[(Double) -> Double raise] raise @base.QlError {
  @base.ql_require(order >= 0, "negative polynomial order")
  let basis : Array[(Double) -> Double raise] = Array::make(order + 1, fn(
    _x : Double,
  ) raise {
    0.0
  })
  for degree in 0..<=order {
    basis[degree] = match polynomial_type {
      Monomial => fn(x) { monomial(x, degree) }
      Laguerre => {
        let polynomial = @integrals.GaussLaguerrePolynomial::new()
        fn(x) raise {
          @integrals.GaussianOrthogonalPolynomial::weighted_value(
            polynomial, degree, x,
          )
        }
      }
      Hermite => {
        let polynomial = @integrals.GaussHermitePolynomial::new()
        fn(x) raise {
          @integrals.GaussianOrthogonalPolynomial::weighted_value(
            polynomial, degree, x,
          )
        }
      }
      Hyperbolic => {
        let polynomial = @integrals.GaussHyperbolicPolynomial::new()
        fn(x) raise {
          @integrals.GaussianOrthogonalPolynomial::weighted_value(
            polynomial, degree, x,
          )
        }
      }
      Legendre => {
        let polynomial = @integrals.GaussLegendrePolynomial::new()
        fn(x) raise {
          @integrals.GaussianOrthogonalPolynomial::weighted_value(
            polynomial, degree, x,
          )
        }
      }
      Chebyshev => {
        let polynomial = @integrals.GaussChebyshevPolynomial::new()
        fn(x) raise {
          @integrals.GaussianOrthogonalPolynomial::weighted_value(
            polynomial, degree, x,
          )
        }
      }
      Chebyshev2nd => {
        let polynomial = @integrals.GaussChebyshev2ndPolynomial::new()
        fn(x) raise {
          @integrals.GaussianOrthogonalPolynomial::weighted_value(
            polynomial, degree, x,
          )
        }
      }
    }
  }
  basis
}

///|
/// Builds tensor-product terms through the requested total polynomial order.
pub fn LsmBasisSystem::multi_path_basis_system(
  dimension : Int32,
  order : Int32,
  polynomial_type : PolynomialType,
) -> Array[(@linear_algebra.QlArray) -> Double raise] raise @base.QlError {
  @base.ql_require(dimension > 0, "zero dimension")
  @base.ql_require(order >= 0, "negative polynomial order")
  let scalar_basis = LsmBasisSystem::path_basis_system(order, polynomial_type)
  let result : Array[(@linear_algebra.QlArray) -> Double raise] = Array(
    capacity=1,
  )
  let zero_tuple = Array::make(dimension, 0)
  result.push(make_multidimensional_basis(scalar_basis, zero_tuple))
  for degree in 1..<=order {
    for tuple in tuples_of_order(dimension, degree) {
      result.push(make_multidimensional_basis(scalar_basis, tuple))
    }
  }
  result
}

///|
fn monomial(x : Double, order : Int32) -> Double {
  let mut result = 1.0
  for _ in 0..<order {
    result *= x
  }
  result
}

///|
fn tuples_of_order(dimension : Int32, order : Int32) -> Array[Array[Int32]] {
  let result = Array(capacity=0)
  append_tuples(result, Array::make(dimension, 0), 0, order)
  result
}

///|
fn append_tuples(
  result : Array[Array[Int32]],
  tuple : Array[Int32],
  position : Int32,
  remaining : Int32,
) -> Unit {
  if position == tuple.length() - 1 {
    tuple[position] = remaining
    result.push(tuple.copy())
  } else {
    for value in 0..<=remaining {
      tuple[position] = value
      append_tuples(result, tuple, position + 1, remaining - value)
    }
  }
}

///|
fn make_multidimensional_basis(
  scalar_basis : Array[(Double) -> Double raise],
  tuple : Array[Int32],
) -> (@linear_algebra.QlArray) -> Double raise {
  fn(values) raise {
    let mut result = 1.0
    for i in 0..<tuple.length() {
      result *= scalar_basis[tuple[i]](values[i])
    }
    result
  }
}
