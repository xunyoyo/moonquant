// Ported from QuantLib v1.44 ql/math/optimization/levenbergmarquardt.hpp.
// Ported from QuantLib v1.44 ql/math/optimization/levenbergmarquardt.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Klaus Spanderen
// Copyright (C) 2015 Peter Caspers
// Copyright (C) 2026 Aaditya Panikath

///|
/// Levenberg-Marquardt least-squares optimizer backed by MINPACK lmdif.
pub struct LevenbergMarquardt {
  epsfcn : Double
  xtol : Double
  gtol : Double
  use_cost_functions_jacobian : Bool
}

///|
pub fn LevenbergMarquardt::new(
  epsfcn~ : Double = 1.0e-8,
  xtol~ : Double = 1.0e-8,
  gtol~ : Double = 1.0e-8,
  use_cost_functions_jacobian~ : Bool = false,
) -> LevenbergMarquardt {
  { epsfcn, xtol, gtol, use_cost_functions_jacobian, }
}

///|
pub fn LevenbergMarquardt::minimize(
  self : LevenbergMarquardt,
  problem : Problem,
  end_criteria : EndCriteria,
) -> Type raise {
  problem.reset()
  let initial_x = problem.current_value()
  let cost_function = problem.cost_function()
  let residuals = cost_function.values(initial_x)
  let m = residuals.length()
  let n = initial_x.length()
  let initial_jacobian = if self.use_cost_functions_jacobian {
    let matrix = @linear_algebra.Matrix::new(m, n)
    CostFunction::jacobian(cost_function, matrix, initial_x)
    Some(matrix)
  } else {
    None
  }
  let max_evaluations = end_criteria.max_iterations() * (n + 1)
  @base.ql_require(n > 0, "no variables given")
  @base.ql_require(
    m >= n,
    "less functions (\{m}) than available variables (\{n})",
  )
  @base.ql_require(
    end_criteria.function_epsilon() >= 0.0,
    "negative f tolerance",
  )
  @base.ql_require(self.xtol >= 0.0, "negative x tolerance")
  @base.ql_require(self.gtol >= 0.0, "negative g tolerance")
  @base.ql_require(max_evaluations > 0, "null number of evaluations")
  let x : FixedArray[Double] = FixedArray::make(n, 0.0)
  let fvec : FixedArray[Double] = FixedArray::make(m, 0.0)
  for i in 0..<n {
    x[i] = initial_x[i]
  }
  let diag : FixedArray[Double] = FixedArray::make(n, 0.0)
  let fjac : FixedArray[Double] = FixedArray::make(m * n, 0.0)
  let ipvt : FixedArray[Int32] = FixedArray::make(n, 0)
  let qtf : FixedArray[Double] = FixedArray::make(n, 0.0)
  let wa1 : FixedArray[Double] = FixedArray::make(n, 0.0)
  let wa2 : FixedArray[Double] = FixedArray::make(n, 0.0)
  let wa3 : FixedArray[Double] = FixedArray::make(n, 0.0)
  let wa4 : FixedArray[Double] = FixedArray::make(m, 0.0)
  let constraint = problem.constraint()
  let residual_callback : @linear_algebra.LmdifCostFunction = fn(
    m,
    n,
    x,
    values,
    _iflag,
  ) raise {
    let point = @linear_algebra.QlArray::new(n)
    for i in 0..<n {
      point.set(i, x[i])
    }
    if constraint.test_parameters(point) {
      let evaluated = problem.values(point)
      if evaluated.iter().all(Double::is_finite) {
        for i in 0..<m {
          values[i] = evaluated[i]
        }
        return
      }
    }
    for i in 0..<m {
      values[i] = 1.0e10
    }
  }
  let jacobian_callback : @linear_algebra.LmdifCostFunction? = match
    initial_jacobian {
    Some(saved) =>
      Some(fn(m, n, x, values, _iflag) raise {
        let point = @linear_algebra.QlArray::new(n)
        for i in 0..<n {
          point.set(i, x[i])
        }
        let matrix = if constraint.test_parameters(point) {
          let trial = @linear_algebra.Matrix::new(m, n)
          CostFunction::jacobian(cost_function, trial, point)
          if trial.iter().all(Double::is_finite) {
            trial
          } else {
            saved
          }
        } else {
          saved
        }
        // MINPACK stores the Jacobian in column-major order (K0013).
        for j in 0..<n {
          for i in 0..<m {
            values[j * m + i] = matrix[(i, j)]
          }
        }
      })
    None => None
  }
  let info = @ref.Ref(0)
  let nfev = @ref.Ref(0)
  @linear_algebra.lmdif(
    m,
    n,
    x,
    fvec,
    end_criteria.function_epsilon(),
    self.xtol,
    self.gtol,
    max_evaluations,
    self.epsfcn,
    diag,
    1,
    100.0,
    0,
    info,
    nfev,
    fjac,
    m,
    ipvt,
    qtf,
    wa1,
    wa2,
    wa3,
    wa4,
    residual_callback,
    jacobian_callback,
  )
  @base.ql_require(info.val != 0, "MINPACK: improper input parameters")
  @base.ql_require(
    info.val != 7,
    "MINPACK: xtol is too small. no further improvement in the approximate solution x is possible.",
  )
  @base.ql_require(
    info.val != 8,
    "MINPACK: gtol is too small. fvec is orthogonal to the columns of the jacobian to machine precision.",
  )
  let ec_type = match info.val {
    1 | 2 | 3 | 4 => Type::StationaryFunctionValue
    5 => Type::MaxIterations
    6 => Type::FunctionEpsilonTooSmall
    _ => @base.ql_fail("unknown MINPACK result: \{info.val}")
  }
  let result = @linear_algebra.QlArray::new(n)
  for i in 0..<n {
    result.set(i, x[i])
  }
  problem.set_current_value(result)
  problem.set_function_value(CostFunction::value(cost_function, result))
  ec_type
}

///|
pub impl OptimizationMethod for LevenbergMarquardt with fn minimize(
  self,
  problem,
  end_criteria,
) {
  LevenbergMarquardt::minimize(self, problem, end_criteria)
}
