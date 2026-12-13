///|
// Ported from QuantLib v1.44 ql/models/marketmodels/models/alphafinder.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/models/alphafinder.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Mark Joshi

///|
pub struct AlphaFinder {
  priv parametric_form : &AlphaForm
  priv mut step_index : Int32
  priv mut rate_one_vols : Array[Double]
  priv mut rate_two_homogeneous_vols : Array[Double]
  priv mut putative_vols : Array[Double]
  priv mut correlations : Array[Double]
  priv mut w0 : Double
  priv mut w1 : Double
  priv mut constant_part : Double
  priv mut linear_part : Double
  priv mut quadratic_part : Double
  priv mut total_var : Double
  priv mut target_variance : Double
}

///|
pub fn AlphaFinder::new(parametric_form : &AlphaForm) -> Self {
  {
    parametric_form,
    step_index: 0,
    rate_one_vols: [],
    rate_two_homogeneous_vols: [],
    putative_vols: [],
    correlations: [],
    w0: 0.0,
    w1: 0.0,
    constant_part: 0.0,
    linear_part: 0.0,
    quadratic_part: 0.0,
    total_var: 0.0,
    target_variance: 0.0,
  }
}

///|
fn AlphaFinder::compute_linear_part(
  self : AlphaFinder,
  alpha : Double,
) -> Double {
  let mut cov = 0.0
  self.parametric_form.set_alpha(alpha)
  for i in 0..<(self.step_index + 1) {
    let vol1 = self.rate_two_homogeneous_vols[i] * self.parametric_form.call(i)
    cov = cov + vol1 * self.rate_one_vols[i] * self.correlations[i]
  }
  cov * (2.0 * self.w0 * self.w1)
}

///|
fn AlphaFinder::compute_quadratic_part(
  self : AlphaFinder,
  alpha : Double,
) -> Double {
  let mut variance = 0.0
  self.parametric_form.set_alpha(alpha)
  for i in 0..<(self.step_index + 1) {
    let vol = self.rate_two_homogeneous_vols[i] * self.parametric_form.call(i)
    variance = variance + vol * vol
  }
  variance * (self.w1 * self.w1)
}

///|
fn AlphaFinder::final_part(
  self : AlphaFinder,
  alpha_found : Double,
  step_index : Int32,
  homogeneous_vols : Array[Double],
  quadratic_part : Double,
  linear_part : Double,
  constant_part : Double,
  alpha : @ref.Ref[Double],
  a : @ref.Ref[Double],
  b : @ref.Ref[Double],
  rate_two_vols : Array[Double],
) -> Bool {
  alpha.val = alpha_found
  let q = @math.Quadratic::new(
    quadratic_part,
    linear_part,
    constant_part - self.target_variance,
  )
  self.parametric_form.set_alpha(alpha_found)
  let root_y = @ref.Ref::new(0.0)
  ignore(q.roots(a, root_y))
  let mut variance_so_far = 0.0
  for i in 0..<(step_index + 1) {
    rate_two_vols[i] = homogeneous_vols[i] *
      self.parametric_form.call(i) *
      a.val
    variance_so_far = variance_so_far + rate_two_vols[i] * rate_two_vols[i]
  }
  let variance_to_find = self.total_var - variance_so_far
  if variance_to_find < 0.0 {
    return false
  }
  let required_sd = variance_to_find.sqrt()
  b.val = required_sd /
    (homogeneous_vols[step_index + 1] * self.parametric_form.call(step_index))
  rate_two_vols[step_index + 1] = required_sd
  true
}

///|
fn AlphaFinder::value_at_turning_point(
  self : AlphaFinder,
  alpha : Double,
) -> Double {
  self.linear_part = self.compute_linear_part(alpha)
  self.quadratic_part = self.compute_quadratic_part(alpha)
  @math.Quadratic::new(
    self.quadratic_part,
    self.linear_part,
    self.constant_part,
  ).value_at_turning_point()
}

///|
fn AlphaFinder::test_if_solution_exists(
  self : AlphaFinder,
  alpha : Double,
) -> Bool {
  if !(self.value_at_turning_point(alpha) < self.target_variance) {
    return false
  }
  self.final_part(
    alpha,
    self.step_index,
    self.rate_two_homogeneous_vols,
    self.compute_quadratic_part(alpha),
    self.compute_linear_part(alpha),
    self.constant_part,
    @ref.Ref::new(0.0),
    @ref.Ref::new(0.0),
    @ref.Ref::new(0.0),
    self.putative_vols,
  )
}

///|
fn bisect_value(
  finder : AlphaFinder,
  target : Double,
  low : Double,
  high : Double,
  tolerance : Double,
  use_negative : Bool,
) -> Double {
  let mut low = low
  let mut high = high
  let mut x = 0.5 * (low + high)
  let mut y = finder.value_at_turning_point(x)
  if use_negative {
    y = -y
  }
  while true {
    if y < target {
      low = x
    } else if y > target {
      high = x
    }
    x = 0.5 * (low + high)
    y = finder.value_at_turning_point(x)
    if use_negative {
      y = -y
    }
    if !((high - low).abs() > tolerance) {
      break
    }
  }
  x
}

///|
fn find_highest_ok(
  finder : AlphaFinder,
  low : Double,
  high : Double,
  tolerance : Double,
) -> Double {
  let mut low = low
  let mut high = high
  let mut x = 0.5 * (low + high)
  let mut ok = finder.test_if_solution_exists(x)
  while true {
    if ok {
      low = x
    } else {
      high = x
    }
    x = 0.5 * (low + high)
    ok = finder.test_if_solution_exists(x)
    if !((high - low).abs() > tolerance) {
      break
    }
  }
  x
}

///|
fn find_lowest_ok(
  finder : AlphaFinder,
  low : Double,
  high : Double,
  tolerance : Double,
) -> Double {
  let mut low = low
  let mut high = high
  let mut x = 0.5 * (low + high)
  let mut ok = finder.test_if_solution_exists(x)
  while true {
    if ok {
      high = x
    } else {
      low = x
    }
    x = 0.5 * (low + high)
    ok = finder.test_if_solution_exists(x)
    if !((high - low).abs() > tolerance) {
      break
    }
  }
  x
}

///|
fn minimize_homogeneity(
  finder : AlphaFinder,
  low : Double,
  high : Double,
  tolerance : Double,
) -> Double {
  let mut low = low
  let mut high = high
  let mut left_value = finder.homogeneity_failure(low)
  let mut right_value = finder.homogeneity_failure(high)
  let w = 0.5 * (3.0 - 5.0.sqrt())
  let mut x = w * low + (1.0 - w) * high
  let mut mid_value = finder.homogeneity_failure(x)
  while high - low > tolerance {
    if x - low > high - x {
      let tentative = w * low + (1.0 - w) * x
      let tentative_value = finder.homogeneity_failure(tentative)
      if !finder.test_if_solution_exists(tentative_value) {
        if finder.test_if_solution_exists(x) {
          return x
        }
        return if left_value < right_value { low } else { high }
      }
      if tentative_value < mid_value {
        high = x
        right_value = mid_value
        x = tentative
        mid_value = tentative_value
      } else {
        low = tentative
        left_value = tentative_value
      }
    } else {
      let tentative = w * x + (1.0 - w) * high
      let tentative_value = finder.homogeneity_failure(tentative)
      if !finder.test_if_solution_exists(tentative_value) {
        if finder.test_if_solution_exists(x) {
          return x
        }
        return if left_value < right_value { low } else { high }
      }
      if tentative_value < mid_value {
        low = x
        left_value = mid_value
        x = tentative
        mid_value = tentative_value
      } else {
        high = tentative
        right_value = tentative_value
      }
    }
  }
  x
}

///|
fn AlphaFinder::homogeneity_failure(
  self : AlphaFinder,
  alpha : Double,
) -> Double {
  ignore(
    self.final_part(
      alpha,
      self.step_index,
      self.rate_two_homogeneous_vols,
      self.compute_quadratic_part(alpha),
      self.compute_linear_part(alpha),
      self.constant_part,
      @ref.Ref::new(0.0),
      @ref.Ref::new(0.0),
      @ref.Ref::new(0.0),
      self.putative_vols,
    ),
  )
  let mut result = 0.0
  for i in 0..<(self.step_index + 2) {
    let diff = self.putative_vols[i] - self.rate_two_homogeneous_vols[i]
    result = result + diff * diff
  }
  result
}

///|
fn AlphaFinder::initialize(
  self : AlphaFinder,
  step_index : Int32,
  rate_one_vols : Array[Double],
  homogeneous_vols : Array[Double],
  correlations : Array[Double],
  w0 : Double,
  w1 : Double,
  target_variance : Double,
) -> Unit {
  self.step_index = step_index
  self.rate_one_vols = rate_one_vols.copy()
  self.rate_two_homogeneous_vols = homogeneous_vols.copy()
  self.putative_vols = Array::make(homogeneous_vols.length(), 0.0)
  self.correlations = correlations.copy()
  self.w0 = w0
  self.w1 = w1
  self.total_var = 0.0
  for i in 0..<(step_index + 2) {
    self.total_var = self.total_var + homogeneous_vols[i] * homogeneous_vols[i]
  }
  self.target_variance = target_variance
  self.constant_part = 0.0
  for i in 0..<(step_index + 1) {
    self.constant_part = self.constant_part +
      rate_one_vols[i] * rate_one_vols[i]
  }
  self.constant_part = self.constant_part * (w0 * w0)
}

///|
pub fn AlphaFinder::solve(
  self : AlphaFinder,
  alpha0 : Double,
  step_index : Int32,
  rate_one_vols : Array[Double],
  homogeneous_vols : Array[Double],
  correlations : Array[Double],
  w0 : Double,
  w1 : Double,
  target_variance : Double,
  tolerance : Double,
  alpha_max : Double,
  alpha_min : Double,
  steps : Int32,
  alpha : @ref.Ref[Double],
  a : @ref.Ref[Double],
  b : @ref.Ref[Double],
  rate_two_vols : Array[Double],
) -> Bool {
  self.initialize(
    step_index, rate_one_vols, homogeneous_vols, correlations, w0, w1, target_variance,
  )
  let value_at_tp = self.value_at_turning_point(alpha0)
  if value_at_tp <= target_variance {
    ignore(
      self.final_part(
        alpha0,
        step_index,
        homogeneous_vols,
        self.quadratic_part,
        self.linear_part,
        self.constant_part,
        alpha,
        a,
        b,
        rate_two_vols,
      ),
    )
    return true
  }
  let mut bottom_value = self.value_at_turning_point(alpha_min)
  let mut bottom_alpha = alpha_min
  let mut top_value = self.value_at_turning_point(alpha_max)
  let mut top_alpha = alpha_max
  let mut bilimit = alpha0
  if bottom_value > target_variance && top_value > target_variance {
    let mut i = 1
    while i < steps && top_value > target_variance {
      top_alpha = alpha0 +
        (alpha_max - alpha0) * i.to_double() / steps.to_double()
      top_value = self.value_at_turning_point(top_alpha)
      i = i + 1
    }
    if top_value <= target_variance {
      bilimit = alpha0 +
        (top_alpha - alpha0) * (i - 2).to_double() / steps.to_double()
    }
  }
  if bottom_value > target_variance && top_value > target_variance {
    let mut i = 1
    while i < steps && top_value > target_variance {
      bottom_alpha = alpha0 +
        (alpha_min - alpha0) * i.to_double() / steps.to_double()
      bottom_value = self.value_at_turning_point(bottom_alpha)
      i = i + 1
    }
    if bottom_value <= target_variance {
      bilimit = alpha0 +
        (bottom_alpha - alpha0) * (i - 2).to_double() / steps.to_double()
    }
  }
  if bottom_value > target_variance && top_value > target_variance {
    return false
  }
  alpha.val = if bottom_value <= target_variance {
    bisect_value(self, target_variance, bottom_alpha, bilimit, tolerance, false)
  } else {
    bisect_value(self, -target_variance, bilimit, top_alpha, tolerance, true)
  }
  ignore(
    self.final_part(
      alpha.val,
      step_index,
      homogeneous_vols,
      self.quadratic_part,
      self.linear_part,
      self.constant_part,
      alpha,
      a,
      b,
      rate_two_vols,
    ),
  )
  true
}

///|
pub fn AlphaFinder::solveWithMaxHomogeneity(
  self : AlphaFinder,
  alpha0 : Double,
  step_index : Int32,
  rate_one_vols : Array[Double],
  homogeneous_vols : Array[Double],
  correlations : Array[Double],
  w0 : Double,
  w1 : Double,
  target_variance : Double,
  tolerance : Double,
  alpha_max : Double,
  alpha_min : Double,
  steps : Int32,
  alpha : @ref.Ref[Double],
  a : @ref.Ref[Double],
  b : @ref.Ref[Double],
  rate_two_vols : Array[Double],
) -> Bool {
  self.initialize(
    step_index, rate_one_vols, homogeneous_vols, correlations, w0, w1, target_variance,
  )
  let alpha0_ok = self.test_if_solution_exists(alpha0)
  let alpha_max_ok = self.test_if_solution_exists(alpha_max)
  let alpha_min_ok = self.test_if_solution_exists(alpha_min)
  let mut alpha1 = alpha_min
  let mut alpha2 = alpha_max
  let found = alpha0_ok || alpha_max_ok || alpha_min_ok
  if found {
    if !alpha_min_ok {
      alpha1 = if alpha0_ok {
        find_lowest_ok(self, alpha_min, alpha0, tolerance)
      } else {
        find_lowest_ok(self, alpha0, alpha_max, tolerance)
      }
    }
    if !alpha_max_ok {
      alpha2 = find_highest_ok(self, alpha1, alpha_max, tolerance)
    }
  } else {
    let mut found_up = false
    let mut found_down = false
    let mut alpha_up = alpha0
    let mut alpha_down = alpha0
    let step_size = (alpha_max - alpha0) / steps.to_double()
    let mut j = 0
    while j < steps && !found_up && !found_down {
      alpha_up = alpha0 + j.to_double() * step_size
      found_up = self.test_if_solution_exists(alpha_up)
      alpha_down = alpha0 - j.to_double() * step_size
      found_down = self.test_if_solution_exists(alpha_down)
      j = j + 1
    }
    if !found_up && !found_down {
      return false
    }
    if found_up {
      alpha1 = alpha_up
      alpha2 = find_highest_ok(self, alpha1, alpha_max, tolerance)
    } else {
      alpha2 = alpha_down
      alpha1 = find_lowest_ok(self, alpha_min, alpha2, tolerance)
    }
  }
  alpha.val = minimize_homogeneity(self, alpha1, alpha2, tolerance)
  ignore(
    self.final_part(
      alpha.val,
      step_index,
      homogeneous_vols,
      self.compute_quadratic_part(alpha.val),
      self.compute_linear_part(alpha.val),
      self.constant_part,
      alpha,
      a,
      b,
      rate_two_vols,
    ),
  )
  true
}
