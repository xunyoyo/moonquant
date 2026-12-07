// Ported from QuantLib v1.44 ql/math/matrixutilities/pseudosqrt.hpp.
// Ported from QuantLib v1.44 ql/math/matrixutilities/pseudosqrt.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2006 Yiping Chen
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Neil Firth

///|
/// This enum corresponds to QuantLib SalvagingAlgorithm::Type. `NoSalvaging`
/// corresponds to SalvagingAlgorithm::None and is renamed by D0180.
pub(all) enum SalvagingAlgorithmType {
  /// Corresponds to QuantLib SalvagingAlgorithm::None, renamed by D0180.
  NoSalvaging
  Spectral
  Hypersphere
  LowerDiagonal
  Higham
  Principal
}

///|
fn normalize_pseudo_root(
  matrix : @linear_algebra.Matrix,
  pseudo : @linear_algebra.Matrix,
) -> Unit raise @base.QlError {
  let size = matrix.rows()
  @base.ql_require(
    size == pseudo.rows(),
    "matrix/pseudo mismatch: matrix rows are {size} while pseudo rows are {pseudo.columns()}",
  )
  let pseudo_columns = pseudo.columns()
  for i in 0..<size {
    let mut norm = 0.0
    for j in 0..<pseudo_columns {
      norm += pseudo[(i, j)] * pseudo[(i, j)]
    }
    if norm > 0.0 {
      let norm_adjustment = (matrix[(i, i)] / norm).sqrt()
      for j in 0..<pseudo_columns {
        pseudo.set((i, j), pseudo[(i, j)] * norm_adjustment)
      }
    }
  }
}

///|
struct HypersphereCostFunction {
  size : Int32
  lower_diagonal : Bool
  target_matrix : @linear_algebra.Matrix
  target_variance : @linear_algebra.QlArray
  current_root : @linear_algebra.Matrix
  mut temp_matrix : @linear_algebra.Matrix
  mut current_matrix : @linear_algebra.Matrix
}

///|
fn HypersphereCostFunction::new(
  target_matrix : @linear_algebra.Matrix,
  target_variance : @linear_algebra.QlArray,
  lower_diagonal : Bool,
) -> HypersphereCostFunction raise @base.QlError {
  let size = target_matrix.rows()
  {
    size,
    lower_diagonal,
    target_matrix,
    target_variance,
    current_root: @linear_algebra.Matrix::new(size, size),
    temp_matrix: @linear_algebra.Matrix::new(size, size),
    current_matrix: @linear_algebra.Matrix::new(size, size),
  }
}

///|
pub impl CostFunction for HypersphereCostFunction with fn values(_, _) {
  @base.ql_fail("values method not implemented")
}

///|
pub impl CostFunction for HypersphereCostFunction with fn value(self, x) raise {
  let size = self.size
  for i in 0..<size {
    for k in 0..<size {
      self.current_root.set((i, k), 1.0)
    }
  }
  if self.lower_diagonal {
    for i in 0..<size {
      for k in 0..<size {
        if k > i {
          self.current_root.set((i, k), 0.0)
        } else {
          for j in 0..<=k {
            if j == k && k != i {
              self.current_root.set(
                (i, k),
                self.current_root[(i, k)] *
                @core_math.cos(x[i * (i - 1) / 2 + j]),
              )
            } else if j != i {
              self.current_root.set(
                (i, k),
                self.current_root[(i, k)] *
                @core_math.sin(x[i * (i - 1) / 2 + j]),
              )
            }
          }
        }
      }
    }
  } else {
    for i in 0..<size {
      for k in 0..<size {
        for j in 0..<=k {
          if j == k && k != size - 1 {
            self.current_root.set(
              (i, k),
              self.current_root[(i, k)] * @core_math.cos(x[j * size + i]),
            )
          } else if j != size - 1 {
            self.current_root.set(
              (i, k),
              self.current_root[(i, k)] * @core_math.sin(x[j * size + i]),
            )
          }
        }
      }
    }
  }
  self.temp_matrix = @linear_algebra.transpose(self.current_root)
  self.current_matrix = self.current_root.mul_checked(self.temp_matrix)
  let mut error = 0.0
  for i in 0..<size {
    for j in 0..<size {
      let temp = self.current_matrix[(i, j)] *
        self.target_variance[i] *
        self.target_variance[j] -
        self.target_matrix[(i, j)]
      error += temp * temp
    }
  }
  error
}

///|
fn hypersphere_optimize(
  target_matrix : @linear_algebra.Matrix,
  current_root : @linear_algebra.Matrix,
  lower_diagonal : Bool,
) -> @linear_algebra.Matrix raise @base.QlError {
  let size = target_matrix.rows()
  let result = current_root.copy()
  let variance = @linear_algebra.QlArray::new(size)
  for i in 0..<size {
    variance.set(i, target_matrix[(i, i)].sqrt())
  }
  if lower_diagonal {
    let approximate_matrix = result.mul_checked(
      @linear_algebra.transpose(result),
    )
    let cholesky = @linear_algebra.cholesky_decomposition(
      approximate_matrix,
      flexible=true,
    )
    for i in 0..<size {
      for j in 0..<size {
        result.set((i, j), cholesky[(i, j)] / approximate_matrix[(i, i)].sqrt())
      }
    }
  } else {
    for i in 0..<size {
      for j in 0..<size {
        result.set((i, j), result[(i, j)] / variance[i])
      }
    }
  }

  let optimize = ConjugateGradient::new() catch {
    _ => @base.ql_fail("failed to create conjugate-gradient optimizer")
  }
  let end_criteria = EndCriteria::new(100, 10, 1.0e-8, 1.0e-8, 1.0e-8)
  let cost_function = HypersphereCostFunction::new(
    target_matrix, variance, lower_diagonal,
  )
  let constraint = NoConstraint::new()
  let theta_size = if lower_diagonal {
    size * (size - 1) / 2
  } else {
    size * (size - 1)
  }
  let theta = @linear_algebra.QlArray::new(theta_size)
  let epsilon = 1.0e-16
  if lower_diagonal {
    for i in 1..<size {
      for j in 0..<i {
        let index = i * (i - 1) / 2 + j
        theta.set(index, result[(i, j)])
        theta.set(index, clamp_unit(theta[index], epsilon))
        for k in 0..<j {
          theta.set(
            index,
            theta[index] / @core_math.sin(theta[i * (i - 1) / 2 + k]),
          )
          theta.set(index, clamp_unit(theta[index], epsilon))
        }
        theta.set(index, @core_math.acos(theta[index]))
        if j == i - 1 && result[(i, i)] < 0.0 {
          theta.set(index, -theta[index])
        }
      }
    }
  } else {
    for i in 0..<size {
      for j in 0..<(size - 1) {
        let index = j * size + i
        theta.set(index, result[(i, j)])
        theta.set(index, clamp_unit(theta[index], epsilon))
        for k in 0..<j {
          theta.set(index, theta[index] / @core_math.sin(theta[k * size + i]))
          theta.set(index, clamp_unit(theta[index], epsilon))
        }
        theta.set(index, @core_math.acos(theta[index]))
        if j == size - 2 && result[(i, j + 1)] < 0.0 {
          theta.set(index, -theta[index])
        }
      }
    }
  }
  let problem = Problem::new(cost_function, constraint, initial_value=theta)
  let _ = OptimizationMethod::minimize(optimize, problem, end_criteria) catch {
    _ => @base.ql_fail("hypersphere optimization failed")
  }
  let optimized_theta = problem.current_value()
  for i in 0..<size {
    for k in 0..<size {
      result.set((i, k), if lower_diagonal && k > i { 0.0 } else { 1.0 })
    }
  }
  if lower_diagonal {
    for i in 0..<size {
      for k in 0..<(i + 1) {
        for j in 0..<=k {
          if j == k && k != i {
            result.set(
              (i, k),
              result[(i, k)] *
              @core_math.cos(optimized_theta[i * (i - 1) / 2 + j]),
            )
          } else if j != i {
            result.set(
              (i, k),
              result[(i, k)] *
              @core_math.sin(optimized_theta[i * (i - 1) / 2 + j]),
            )
          }
        }
      }
    }
  } else {
    for i in 0..<size {
      for k in 0..<size {
        for j in 0..<=k {
          if j == k && k != size - 1 {
            result.set(
              (i, k),
              result[(i, k)] * @core_math.cos(optimized_theta[j * size + i]),
            )
          } else if j != size - 1 {
            result.set(
              (i, k),
              result[(i, k)] * @core_math.sin(optimized_theta[j * size + i]),
            )
          }
        }
      }
    }
  }
  for i in 0..<size {
    for j in 0..<size {
      result.set((i, j), result[(i, j)] * variance[i])
    }
  }
  result
}

///|
fn clamp_unit(value : Double, epsilon : Double) -> Double {
  if value > 1.0 - epsilon {
    1.0 - epsilon
  } else if value < -1.0 + epsilon {
    -1.0 + epsilon
  } else {
    value
  }
}

///|
fn norm_inf(matrix : @linear_algebra.Matrix) -> Double {
  let mut norm = 0.0
  for i in 0..<matrix.rows() {
    let mut row_sum = 0.0
    for j in 0..<matrix.columns() {
      row_sum += matrix[(i, j)].abs()
    }
    norm = if row_sum > norm { row_sum } else { norm }
  }
  norm
}

///|
fn project_to_unit_diagonal_matrix(
  matrix : @linear_algebra.Matrix,
) -> @linear_algebra.Matrix raise @base.QlError {
  let size = matrix.rows()
  @base.ql_require(size == matrix.columns(), "matrix not square")
  let result = matrix.copy()
  for i in 0..<size {
    result.set((i, i), 1.0)
  }
  result
}

///|
fn project_to_positive_semidefinite_matrix(
  matrix : @linear_algebra.Matrix,
) -> @linear_algebra.Matrix raise @base.QlError {
  let size = matrix.rows()
  @base.ql_require(size == matrix.columns(), "matrix not square")
  let decomposition = @linear_algebra.SymmetricSchurDecomposition::new(matrix)
  let eigenvalues = decomposition.eigenvalues()
  let eigenvectors = decomposition.eigenvectors()
  let diagonal = @linear_algebra.Matrix::new(size, size)
  for i in 0..<size {
    diagonal.set(
      (i, i),
      if eigenvalues[i] > 0.0 {
        eigenvalues[i]
      } else {
        0.0
      },
    )
  }
  eigenvectors
  .mul_checked(diagonal)
  .mul_checked(@linear_algebra.transpose(eigenvectors))
}

///|
fn higham_implementation(
  matrix : @linear_algebra.Matrix,
  max_iterations : Int32,
  tolerance : Double,
) -> @linear_algebra.Matrix raise @base.QlError {
  let size = matrix.rows()
  let mut y = matrix.copy()
  let mut x = matrix.copy()
  let delta_s = @linear_algebra.Matrix::new(size, size)
  let mut last_x = x.copy()
  let mut last_y = y.copy()
  let mut iteration = 0
  let mut converged = false
  while iteration < max_iterations && !converged {
    let r = y.sub_checked(delta_s)
    x = project_to_positive_semidefinite_matrix(r)
    delta_s.assign(x.sub_checked(r))
    y = project_to_unit_diagonal_matrix(x)
    let relative_x = norm_inf(x.sub_checked(last_x)) / norm_inf(x)
    let relative_y = norm_inf(y.sub_checked(last_y)) / norm_inf(y)
    let relative_yx = norm_inf(y.sub_checked(x)) / norm_inf(y)
    let maximum = if relative_x > relative_y { relative_x } else { relative_y }
    converged = (if maximum > relative_yx { maximum } else { relative_yx }) <=
      tolerance
    if !converged {
      last_x = x.copy()
      last_y = y.copy()
    }
    iteration += 1
  }
  for i in 0..<size {
    for j in 0..<i {
      y.set((i, j), y[(j, i)])
    }
  }
  y
}

///|
/// Returns a pseudo square root `S` such that `S * transpose(S) = matrix`.
pub fn pseudoSqrt(
  matrix : @linear_algebra.Matrix,
  salvaging_algorithm~ : SalvagingAlgorithmType = NoSalvaging,
) -> @linear_algebra.Matrix raise @base.QlError {
  let size = matrix.rows()
  @base.ql_require(
    size == matrix.columns(),
    "non square matrix: {size} rows, {matrix.columns()} columns",
  )
  let decomposition = @linear_algebra.SymmetricSchurDecomposition::new(matrix)
  let eigenvalues = decomposition.eigenvalues()
  let eigenvectors = decomposition.eigenvectors()
  let diagonal = @linear_algebra.Matrix::new(size, size)
  let mut result = @linear_algebra.Matrix::new(size, size)
  match salvaging_algorithm {
    NoSalvaging => {
      @base.ql_require(
        eigenvalues[size - 1] >= -1.0e-16,
        "negative eigenvalue(s) ({eigenvalues[size - 1]})",
      )
      result = @linear_algebra.cholesky_decomposition(matrix, flexible=true)
    }
    Spectral | Hypersphere | LowerDiagonal => {
      let mut negative = false
      for i in 0..<size {
        diagonal.set(
          (i, i),
          (if eigenvalues[i] > 0.0 { eigenvalues[i] } else { 0.0 }).sqrt(),
        )
        if eigenvalues[i] < 0.0 {
          negative = true
        }
      }
      result = eigenvectors.mul_checked(diagonal)
      normalize_pseudo_root(matrix, result)
      if negative &&
        (
          salvaging_algorithm is Hypersphere ||
          salvaging_algorithm is LowerDiagonal
        ) {
        result = hypersphere_optimize(
          matrix,
          result,
          salvaging_algorithm is LowerDiagonal,
        )
      }
    }
    Higham => {
      let adjusted = higham_implementation(matrix, 40, 1.0e-6)
      result = @linear_algebra.cholesky_decomposition(adjusted, flexible=true)
    }
    Principal => {
      @base.ql_require(
        eigenvalues[size - 1] >= -10.0 * @base.QL_EPSILON,
        "negative eigenvalue(s) ({eigenvalues[size - 1]})",
      )
      let sqrt_eigenvalues = @linear_algebra.QlArray::new(size)
      for i in 0..<size {
        sqrt_eigenvalues.set(
          i,
          (if eigenvalues[i] > 0.0 { eigenvalues[i] } else { 0.0 }).sqrt(),
        )
      }
      for i in 0..<size {
        for j in 0..<size {
          diagonal.set((j, i), eigenvectors[(i, j)] * sqrt_eigenvalues[j])
        }
      }
      result = eigenvectors.mul_checked(diagonal)
      result = result
        .add_checked(@linear_algebra.transpose(result))
        .mul_scalar(0.5)
    }
  }
  result
}

///|
/// Returns a pseudo square root with rank at most `max_rank`.
pub fn rankReducedSqrt(
  matrix : @linear_algebra.Matrix,
  max_rank : Int32,
  component_retained_percentage : Double,
  salvaging_algorithm~ : SalvagingAlgorithmType = NoSalvaging,
) -> @linear_algebra.Matrix raise @base.QlError {
  let size = matrix.rows()
  @base.ql_require(
    size == matrix.columns(),
    "non square matrix: {size} rows, {matrix.columns()} columns",
  )
  @base.ql_require(
    component_retained_percentage > 0.0,
    "no eigenvalues retained",
  )
  @base.ql_require(
    component_retained_percentage <= 1.0,
    "percentage to be retained > 100%",
  )
  @base.ql_require(max_rank >= 1, "max rank required < 1")
  let mut decomposition = @linear_algebra.SymmetricSchurDecomposition::new(
    matrix,
  )
  let eigenvalues = decomposition.eigenvalues()
  match salvaging_algorithm {
    NoSalvaging =>
      @base.ql_require(
        eigenvalues[size - 1] >= -1.0e-16,
        "negative eigenvalue(s) ({eigenvalues[size - 1]})",
      )
    Spectral =>
      for i in 0..<size {
        eigenvalues.set(
          i,
          if eigenvalues[i] > 0.0 {
            eigenvalues[i]
          } else {
            0.0
          },
        )
      }
    Higham => {
      let adjusted = higham_implementation(matrix, 40, 1.0e-6)
      decomposition = @linear_algebra.SymmetricSchurDecomposition::new(adjusted)
      let adjusted_eigenvalues = decomposition.eigenvalues()
      for i in 0..<size {
        eigenvalues.set(i, adjusted_eigenvalues[i])
      }
    }
    _ => @base.ql_fail("unknown or invalid salvaging algorithm")
  }
  let mut enough = component_retained_percentage *
    eigenvalues.iter().fold(init=0.0, (sum, x) => sum + x)
  if component_retained_percentage == 1.0 {
    enough *= 1.1
  }
  let mut components = eigenvalues[0]
  let mut retained_factors = 1
  let mut i = 1
  while components < enough && i < size {
    components += eigenvalues[i]
    retained_factors += 1
    i += 1
  }
  retained_factors = if retained_factors < max_rank {
    retained_factors
  } else {
    max_rank
  }
  let diagonal = @linear_algebra.Matrix::new(size, retained_factors)
  for i in 0..<retained_factors {
    diagonal.set((i, i), eigenvalues[i].sqrt())
  }
  let result = decomposition.eigenvectors().mul_checked(diagonal)
  normalize_pseudo_root(matrix, result)
  result
}
