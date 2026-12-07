// Ported from QuantLib v1.44 ql/math/optimization/cmaes.hpp.
// Ported from QuantLib v1.44 ql/math/optimization/cmaes.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Colin Alberts

///|
pub struct CmaesConfiguration {
  pub mut population_size : Int32
  pub mut sigma : Double
  pub mut seed : UInt64
  pub mut lower_bound : @linear_algebra.QlArray
  pub mut upper_bound : @linear_algebra.QlArray
  pub mut initial_mean : @linear_algebra.QlArray
}

///|
pub fn CmaesConfiguration::new() -> CmaesConfiguration raise {
  {
    population_size: 0,
    sigma: 0.3,
    seed: 0,
    lower_bound: @linear_algebra.QlArray::new(0),
    upper_bound: @linear_algebra.QlArray::new(0),
    initial_mean: @linear_algebra.QlArray::new(0),
  }
}

///|
pub fn CmaesConfiguration::with_population_size(
  self : CmaesConfiguration,
  size : Int32,
) -> CmaesConfiguration {
  self.population_size = size
  self
}

///|
pub fn CmaesConfiguration::with_sigma(
  self : CmaesConfiguration,
  sigma : Double,
) -> CmaesConfiguration raise @base.QlError {
  @base.ql_require(sigma > 0.0, "sigma must be positive")
  self.sigma = sigma
  self
}

///|
pub fn CmaesConfiguration::with_seed(
  self : CmaesConfiguration,
  seed : UInt64,
) -> CmaesConfiguration {
  self.seed = seed
  self
}

///|
pub fn CmaesConfiguration::with_bounds(
  self : CmaesConfiguration,
  lower : @linear_algebra.QlArray,
  upper : @linear_algebra.QlArray,
) -> CmaesConfiguration {
  self.lower_bound = lower.copy()
  self.upper_bound = upper.copy()
  self
}

///|
pub fn CmaesConfiguration::with_initial_mean(
  self : CmaesConfiguration,
  mean : @linear_algebra.QlArray,
) -> CmaesConfiguration {
  self.initial_mean = mean.copy()
  self
}

///|
pub struct Cmaes {
  priv configuration_ : CmaesConfiguration
  priv rng : @randomnumbers.MersenneTwisterUniformRng
}

///|
pub fn Cmaes::new(
  configuration~ : CmaesConfiguration = CmaesConfiguration::new(),
) -> Cmaes raise {
  let owned_configuration = {
    population_size: configuration.population_size,
    sigma: configuration.sigma,
    seed: configuration.seed,
    lower_bound: configuration.lower_bound.copy(),
    upper_bound: configuration.upper_bound.copy(),
    initial_mean: configuration.initial_mean.copy(),
  }
  {
    configuration_: owned_configuration,
    rng: @randomnumbers.MersenneTwisterUniformRng::new(
      seed=owned_configuration.seed,
    ),
  }
}

///|
pub fn Cmaes::configuration(self : Cmaes) -> CmaesConfiguration {
  {
    population_size: self.configuration_.population_size,
    sigma: self.configuration_.sigma,
    seed: self.configuration_.seed,
    lower_bound: self.configuration_.lower_bound.copy(),
    upper_bound: self.configuration_.upper_bound.copy(),
    initial_mean: self.configuration_.initial_mean.copy(),
  }
}

///|
fn forward_substitution(
  lower : @linear_algebra.Matrix,
  rhs : Array[Double],
) -> Array[Double] {
  let n = rhs.length()
  let result = Array::make(n, 0.0)
  for i in 0..<n {
    let mut dot = 0.0
    for j in 0..<i {
      dot = dot + lower[(i, j)] * result[j]
    }
    result[i] = (rhs[i] - dot) / lower[(i, i)]
  }
  result
}

///|
pub impl OptimizationMethod for Cmaes with fn minimize(
  self,
  problem,
  end_criteria,
) {
  let ec_type = @ref.Ref(Type::None)
  problem.reset()

  let n = problem.current_value().length()
  @base.ql_require(n >= 1, "CMA-ES needs at least one dimension")
  let lambda = if self.configuration_.population_size != 0 {
    self.configuration_.population_size
  } else {
    (4.0 + 3.0 * @core_math.ln(n.to_double())).floor().to_int()
  }
  @base.ql_require(lambda >= 2, "CMA-ES population size must be at least 2")
  let mu = lambda / 2

  let weights = Array::make(mu, 0.0)
  let mut weight_sum = 0.0
  for i in 0..<mu {
    weights[i] = @core_math.ln((lambda.to_double() + 1.0) / 2.0) -
      @core_math.ln((i + 1).to_double())
    weight_sum = weight_sum + weights[i]
  }
  for i in 0..<mu {
    weights[i] = weights[i] / weight_sum
  }
  let mut weight_square_sum = 0.0
  for i in 0..<mu {
    weight_square_sum = weight_square_sum + weights[i] * weights[i]
  }
  let mu_eff = 1.0 / weight_square_sum
  let nd = n.to_double()
  let c_sigma = (mu_eff + 2.0) / (nd + mu_eff + 5.0)
  let d_sigma = 1.0 +
    2.0 * cmaes_max(0.0, ((mu_eff - 1.0) / (nd + 1.0)).sqrt() - 1.0) +
    c_sigma
  let cc = (4.0 + mu_eff / nd) / (nd + 4.0 + 2.0 * mu_eff / nd)
  let c1 = 2.0 / ((nd + 1.3) * (nd + 1.3) + mu_eff)
  let c_mu = cmaes_min(
    1.0 - c1,
    2.0 * (mu_eff - 2.0 + 1.0 / mu_eff) / ((nd + 2.0) * (nd + 2.0) + mu_eff),
  )
  let chi_n = nd.sqrt() * (1.0 - 1.0 / (4.0 * nd) + 1.0 / (21.0 * nd * nd))
  let p_sigma_gain = (c_sigma * (2.0 - c_sigma) * mu_eff).sqrt()
  let p_cov_gain = (cc * (2.0 - cc) * mu_eff).sqrt()

  let current = problem.current_value()
  let mean = if self.configuration_.initial_mean.is_empty() {
    current
  } else {
    self.configuration_.initial_mean.copy()
  }
  @base.ql_require(
    mean.length() == n,
    "initial mean size does not match problem dimension",
  )
  let mut sigma = self.configuration_.sigma
  let covariance = @linear_algebra.Matrix::new(n, n)
  for i in 0..<n {
    covariance.set((i, i), 1.0)
  }
  let mut lower = covariance.copy()
  let p_sigma = Array::make(n, 0.0)
  let p_cov = Array::make(n, 0.0)
  let constraint = problem.constraint()
  let lo = if self.configuration_.lower_bound.is_empty() {
    constraint.lower_bound(current)
  } else {
    self.configuration_.lower_bound.copy()
  }
  let up = if self.configuration_.upper_bound.is_empty() {
    constraint.upper_bound(current)
  } else {
    self.configuration_.upper_bound.copy()
  }
  @base.ql_require(
    lo.length() == n && up.length() == n,
    "bound size does not match problem dimension",
  )

  let mut best_x = mean.copy()
  let mut best_f = @base.QL_MAX_REAL
  let max_resample = 10
  let gamma = 1.0
  let degenerate_scale = 0.000000000001
  let pivot_floor = @base.QL_EPSILON.sqrt()
  let x_samples = Array::make(lambda, @linear_algebra.QlArray::new(n))
  let y_samples = Array::make(lambda, Array::make(n, 0.0))
  let f_samples = Array::make(lambda, 0.0)
  let order = Array::make(lambda, 0)
  let stat_state = @ref.Ref(0)
  let mut generation = 0
  let mut f_old = @base.QL_MAX_REAL

  while !EndCriteria::check_max_iterations(end_criteria, generation, ec_type) {
    lower = @linear_algebra.cholesky_decomposition(covariance, flexible=true)
    for i in 0..<n {
      if !(lower[(i, i)] > pivot_floor) {
        lower.set((i, i), pivot_floor)
        for j in (i + 1)..<n {
          lower.set((j, i), 0.0)
        }
      }
    }
    for k in 0..<lambda {
      let z = Array::make(n, 0.0)
      let y = Array::make(n, 0.0)
      let x = @linear_algebra.QlArray::new(n)
      let mut feasible = false
      for _attempt in 0..<max_resample {
        if !feasible {
          for i in 0..<n {
            z[i] = @distributions.InverseCumulativeNormal::standard_value(
              self.rng.nextReal(),
            )
          }
          for i in 0..<n {
            let mut value = 0.0
            for j in 0..<=i {
              value = value + lower[(i, j)] * z[j]
            }
            y[i] = value
            x.set(i, mean[i] + sigma * value)
          }
          feasible = constraint.test_parameters(x)
          for i in 0..<n {
            if feasible && !(x[i] >= lo[i] && x[i] <= up[i]) {
              feasible = false
            }
          }
        }
      }
      y_samples[k] = y
      if feasible {
        x_samples[k] = x
        f_samples[k] = problem.value(x)
      } else {
        let clamped = @linear_algebra.QlArray::new(n)
        let mut penalty = 0.0
        for i in 0..<n {
          let value = cmaes_min(cmaes_max(x[i], lo[i]), up[i])
          let excess = x[i] - value
          clamped.set(i, value)
          penalty = penalty + excess * excess
        }
        x_samples[k] = clamped
        f_samples[k] = problem.value(clamped) + gamma * penalty
      }
    }
    for i in 0..<lambda {
      order[i] = i
    }
    for i in 1..<lambda {
      let value = order[i]
      let mut j = i
      while j > 0 && f_samples[order[j - 1]] > f_samples[value] {
        order[j] = order[j - 1]
        j -= 1
      }
      order[j] = value
    }
    let yw = Array::make(n, 0.0)
    for i in 0..<mu {
      for j in 0..<n {
        yw[j] = yw[j] + weights[i] * y_samples[order[i]][j]
      }
    }
    for i in 0..<n {
      mean.set(i, mean[i] + sigma * yw[i])
    }
    if f_samples[order[0]] < best_f {
      best_f = f_samples[order[0]]
      best_x = x_samples[order[0]].copy()
    }
    let inv_sqrt_yw = forward_substitution(lower, yw)
    for i in 0..<n {
      p_sigma[i] = (1.0 - c_sigma) * p_sigma[i] + p_sigma_gain * inv_sqrt_yw[i]
    }
    let mut p_sigma_norm = 0.0
    for i in 0..<n {
      p_sigma_norm = p_sigma_norm + p_sigma[i] * p_sigma[i]
    }
    p_sigma_norm = p_sigma_norm.sqrt()
    let h_sigma_lhs = p_sigma_norm /
      (1.0 - @core_math.pow(1.0 - c_sigma, 2.0 * (generation + 1).to_double())).sqrt()
    let h_sigma = if h_sigma_lhs < (1.4 + 2.0 / (nd + 1.0)) * chi_n {
      1.0
    } else {
      0.0
    }
    for i in 0..<n {
      p_cov[i] = (1.0 - cc) * p_cov[i] + h_sigma * p_cov_gain * yw[i]
    }
    let delta_h = (1.0 - h_sigma) * cc * (2.0 - cc)
    let rank_mu = @linear_algebra.Matrix::new(n, n)
    for k in 0..<mu {
      let sample = y_samples[order[k]]
      for i in 0..<n {
        for j in 0..<n {
          rank_mu.set(
            (i, j),
            rank_mu[(i, j)] + weights[k] * sample[i] * sample[j],
          )
        }
      }
    }
    for i in 0..<n {
      for j in 0..<n {
        let old = covariance[(i, j)]
        covariance.set(
          (i, j),
          (1.0 - c1 - c_mu) * old +
          c1 * (p_cov[i] * p_cov[j] + delta_h * old) +
          c_mu * rank_mu[(i, j)],
        )
      }
    }
    sigma = sigma *
      @core_math.exp(c_sigma / d_sigma * (p_sigma_norm / chi_n - 1.0))
    let mut max_variance = 0.0
    for i in 0..<n {
      max_variance = cmaes_max(max_variance, covariance[(i, i)])
    }
    if sigma * max_variance.sqrt() < degenerate_scale {
      ec_type.val = Type::StationaryFunctionValue
      break
    }
    if EndCriteria::check_stationary_function_value(
        end_criteria, f_old, best_f, stat_state, ec_type,
      ) {
      break
    }
    f_old = best_f
    generation += 1
  }
  problem.set_current_value(best_x)
  problem.set_function_value(best_f)
  ec_type.val
}

///|
fn cmaes_min(a : Double, b : Double) -> Double {
  if a < b {
    a
  } else {
    b
  }
}

///|
fn cmaes_max(a : Double, b : Double) -> Double {
  if a > b {
    a
  } else {
    b
  }
}
