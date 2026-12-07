// Ported from QuantLib v1.44 ql/math/optimization/bfgs.hpp.
// Ported from QuantLib v1.44 ql/math/optimization/bfgs.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Frédéric Degraeve

///|
/// Broyden-Fletcher-Goldfarb-Shanno optimizer state.
pub struct BFGS {
  priv base : LineSearchBasedMethodBase
  priv mut inverse_hessian : @linear_algebra.Matrix
}

///|
/// Creates a BFGS optimizer with the supplied line search.
pub fn BFGS::new(line_search? : &LineSearch) -> BFGS raise {
  let base = match line_search {
    Some(search) => LineSearchBasedMethodBase::new(line_search=search)
    None => LineSearchBasedMethodBase::new()
  }
  { base, inverse_hessian: @linear_algebra.Matrix::new(0, 0), }
}

///|
pub impl LineSearchBasedMethodHooks for BFGS with fn base(self) {
  self.base
}

///|
pub impl LineSearchBasedMethodHooks for BFGS with fn get_updated_direction(
  self,
  problem,
  _old_gradient_norm2,
  old_gradient,
) {
  let current_value = problem.current_value()
  let dimension = current_value.length()
  if self.inverse_hessian.rows() == 0 {
    self.inverse_hessian = @linear_algebra.Matrix::new(
      dimension,
      dimension,
      fill=0.0,
    )
    for i in 0..<dimension {
      self.inverse_hessian[(i, i)] = 1.0
    }
  }

  let line_search = self.base.line_search()
  let gradient_difference = line_search.last_gradient() - old_gradient
  let search_direction = line_search.search_direction()
  let hessian_applied = @linear_algebra.QlArray::new(dimension)
  for i in 0..<dimension {
    for j in 0..<dimension {
      hessian_applied[i] += self.inverse_hessian[(i, j)] *
        gradient_difference[j]
    }
  }

  let mut fac = 0.0
  let mut fae = 0.0
  let mut sum_gradient_difference2 = 0.0
  let mut sum_search_direction2 = 0.0
  for i in 0..<dimension {
    fac += gradient_difference[i] * search_direction[i]
    fae += gradient_difference[i] * hessian_applied[i]
    sum_gradient_difference2 += gradient_difference[i] * gradient_difference[i]
    sum_search_direction2 += search_direction[i] * search_direction[i]
  }

  if fac > (1.0e-8 * sum_gradient_difference2 * sum_search_direction2).sqrt() {
    fac = 1.0 / fac
    let fad = 1.0 / fae
    let correction = @linear_algebra.QlArray::new(dimension)
    for i in 0..<dimension {
      correction.set(i, fac * search_direction[i] - fad * hessian_applied[i])
    }
    for i in 0..<dimension {
      for j in 0..<dimension {
        self.inverse_hessian[(i, j)] = self.inverse_hessian[(i, j)] +
          fac * search_direction[i] * search_direction[j] -
          fad * hessian_applied[i] * hessian_applied[j] +
          fae * correction[i] * correction[j]
      }
    }
  }

  let last_gradient = line_search.last_gradient()
  let direction = @linear_algebra.QlArray::new(dimension)
  for i in 0..<dimension {
    let mut value = 0.0
    for j in 0..<dimension {
      value -= self.inverse_hessian[(i, j)] * last_gradient[j]
    }
    direction.set(i, value)
  }
  direction
}

///|
pub impl OptimizationMethod for BFGS with fn minimize(
  self,
  problem,
  end_criteria,
) {
  line_search_based_minimize(self, problem, end_criteria)
}

///|
pub impl LineSearchBasedMethod for BFGS
