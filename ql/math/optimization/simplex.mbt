// Ported from QuantLib v1.44 ql/math/optimization/simplex.hpp.
// Ported from QuantLib v1.44 ql/math/optimization/simplex.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2007 Marco Bianchetti
// Copyright (C) 2007 François du Vignaud

///|
/// Downhill simplex optimizer.
pub struct Simplex {
  lambda_ : Double
}

///|
pub fn Simplex::new(lambda_ : Double) -> Simplex {
  { lambda_, }
}

///|
pub fn Simplex::lambda(self : Simplex) -> Double {
  self.lambda_
}

///|
fn simplex_size(vertices : Array[@linear_algebra.QlArray]) -> Double raise {
  let center = @linear_algebra.QlArray::new(vertices[0].length())
  for vertex in vertices {
    center.add_assign(vertex)
  }
  center.mul_scalar_assign(1.0 / vertices.length().to_double())
  let mut size = 0.0
  for vertex in vertices {
    size += (vertex - center).norm2()
  }
  size / vertices.length().to_double()
}

///|
fn simplex_extrapolate(
  problem : Problem,
  constraint : Constraint,
  vertices : Array[@linear_algebra.QlArray],
  values : Array[Double],
  sum : @linear_algebra.QlArray,
  highest : Int32,
  input_factor : Double,
) -> (Double, Double) raise {
  let n = values.length() - 1
  let mut factor = input_factor
  let mut trial = @linear_algebra.QlArray::new(n)
  while true {
    let factor1 = (1.0 - factor) / n.to_double()
    let factor2 = factor1 - factor
    trial = sum.mul_scalar(factor1) - vertices[highest].mul_scalar(factor2)
    factor *= 0.5
    if constraint.test_parameters(trial) || factor.abs() <= @base.QL_EPSILON {
      break
    }
  }
  if factor.abs() <= @base.QL_EPSILON {
    return (values[highest], factor)
  }
  factor *= 2.0
  let value = problem.value(trial)
  if value < values[highest] {
    values[highest] = value
    sum.add_assign(trial - vertices[highest])
    vertices[highest] = trial
  }
  (value, factor)
}

///|
pub fn Simplex::minimize(
  self : Simplex,
  problem : Problem,
  end_criteria : EndCriteria,
) -> Type raise {
  problem.reset()
  let x = problem.current_value()
  let constraint = problem.constraint()
  if !constraint.test_parameters(x) {
    @base.ql_fail("Initial guess \{x} is not in the feasible region.")
  }
  let n = x.length()
  @base.ql_require(n > 0, "no variables given")
  let vertices = Array::make(n + 1, x.copy())
  for i in 0..<n {
    let direction = @linear_algebra.QlArray::new(n)
    direction.set(i, 1.0)
    let vertex = x.copy()
    let _ = constraint.update(vertex, direction, self.lambda_)
    vertices[i + 1] = vertex
  }
  let values = Array::make(n + 1, 0.0)
  for i in 0..<=n {
    values[i] = problem.value(vertices[i])
  }
  let mut sum = @linear_algebra.QlArray::new(n)
  let mut iteration = 0
  let ec_type = @ref.Ref(Type::None)
  while true {
    sum = @linear_algebra.QlArray::new(n)
    for vertex in vertices {
      sum.add_assign(vertex)
    }
    let mut lowest = 0
    let mut highest = if values[0] < values[1] { 1 } else { 0 }
    let mut next_highest = if highest == 1 { 0 } else { 1 }
    for i in 1..<=n {
      if values[i] > values[highest] {
        next_highest = highest
        highest = i
      } else if values[i] > values[next_highest] && i != highest {
        next_highest = i
      }
      if values[i] < values[lowest] {
        lowest = i
      }
    }
    iteration += 1
    if simplex_size(vertices) < end_criteria.root_epsilon() ||
      end_criteria.check_max_iterations(iteration, ec_type) {
      let stationary_iterations = @ref.Ref(
        end_criteria.max_stationary_state_iterations(),
      )
      let _ = end_criteria.check_stationary_point(
        0.0, 0.0, stationary_iterations, ec_type,
      )
      let _ = end_criteria.check_max_iterations(iteration, ec_type)
      problem.set_function_value(values[lowest])
      problem.set_current_value(vertices[lowest])
      return ec_type.val
    }
    let (trial_value, initial_factor) = simplex_extrapolate(
      problem, constraint, vertices, values, sum, highest, -1.0,
    )
    let mut factor = initial_factor
    if trial_value <= values[lowest] && factor == -1.0 {
      let (_, expanded_factor) = simplex_extrapolate(
        problem, constraint, vertices, values, sum, highest, 2.0,
      )
      factor = expanded_factor
    } else if factor.abs() > @base.QL_EPSILON &&
      trial_value >= values[next_highest] {
      let saved = values[highest]
      let (contracted_value, contraction_factor) = simplex_extrapolate(
        problem, constraint, vertices, values, sum, highest, 0.5,
      )
      factor = contraction_factor
      if contracted_value >= saved &&
        contraction_factor.abs() > @base.QL_EPSILON {
        for i in 0..<=n {
          if i != lowest {
            vertices[i] = (vertices[i] + vertices[lowest]).mul_scalar(0.5)
            values[i] = problem.value(vertices[i])
          }
        }
      }
    }
    if factor.abs() <= @base.QL_EPSILON {
      problem.set_function_value(values[lowest])
      problem.set_current_value(vertices[lowest])
      return Type::StationaryFunctionValue
    }
  } nobreak {
    @base.ql_fail("optimization failed: unexpected behavior")
  }
}

///|
pub impl OptimizationMethod for Simplex with fn minimize(
  self,
  problem,
  end_criteria,
) {
  Simplex::minimize(self, problem, end_criteria)
}
