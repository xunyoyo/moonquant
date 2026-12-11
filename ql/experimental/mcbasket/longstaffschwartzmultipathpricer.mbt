// Ported from QuantLib v1.44 ql/experimental/mcbasket/longstaffschwartzmultipathpricer.hpp.
// Ported from QuantLib v1.44 ql/experimental/mcbasket/longstaffschwartzmultipathpricer.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Andrea Odetti

///|
/// Longstaff-Schwartz pricer for early-exercise multi-asset paths.
/// Its fields also serve as the C++ protected state for derived pricers.
pub struct LongstaffSchwartzMultiPathPricer {
  payoff : &PathPayoff
  coefficients : Array[@linear_algebra.QlArray]
  lower_bounds : @linear_algebra.QlArray
  time_positions : Array[Int32]
  forward_term_structures : Array[@observe.Handle[&@yield.YieldTermStructure]]
  discount_factors : @linear_algebra.QlArray
  mut paths : Array[PathInfo]
  basis_functions : Array[(@linear_algebra.QlArray) -> Double raise]
  mut calibration_phase : Bool
}

///|
/// Relevant payoff data collected from one path.
pub struct PathInfo {
  payments : @linear_algebra.QlArray
  exercises : @linear_algebra.QlArray
  states : Array[@linear_algebra.QlArray]
}

///|
pub fn PathInfo::new(number_of_times : Int32) -> PathInfo raise @base.QlError {
  let payments = @linear_algebra.QlArray::new(number_of_times)
  let empty_state = @linear_algebra.QlArray::new(0)
  {
    payments,
    exercises: @linear_algebra.QlArray::new(number_of_times),
    states: Array::makei(number_of_times, _ => empty_state.copy()),
  }
}

///|
pub fn PathInfo::path_length(self : PathInfo) -> Int32 {
  self.states.length()
}

///|
fn PathInfo::copy(self : PathInfo) -> PathInfo {
  {
    payments: self.payments.copy(),
    exercises: self.exercises.copy(),
    states: self.states.map(state => state.copy()),
  }
}

///|
pub fn LongstaffSchwartzMultiPathPricer::new(
  payoff : &PathPayoff,
  time_positions : Array[Int32],
  forward_term_structures : Array[@observe.Handle[&@yield.YieldTermStructure]],
  discounts : @linear_algebra.QlArray,
  polynomial_order : Int32,
  polynomial_type : @montecarlo.PolynomialType,
) -> LongstaffSchwartzMultiPathPricer raise @base.QlError {
  @base.ql_require(
    !time_positions.is_empty(),
    "at least one time position is required",
  )
  let basis_functions = @montecarlo.LsmBasisSystem::multi_path_basis_system(
    payoff.basis_system_dimension(),
    polynomial_order,
    polynomial_type,
  )
  match polynomial_type {
    @montecarlo.Monomial
    | @montecarlo.Laguerre
    | @montecarlo.Hermite
    | @montecarlo.Hyperbolic
    | @montecarlo.Chebyshev2nd => ()
    _ => @base.ql_fail("insufficient polynomial type")
  }
  let empty_coefficients = @linear_algebra.QlArray::new(0)
  {
    payoff,
    coefficients: Array::makei(time_positions.length() - 1, _ => {
      empty_coefficients.copy()
    }),
    lower_bounds: @linear_algebra.QlArray::new(time_positions.length()),
    time_positions: time_positions.copy(),
    forward_term_structures: forward_term_structures.copy(),
    discount_factors: discounts.copy(),
    paths: [],
    basis_functions,
    calibration_phase: true,
  }
}

///|
/// C++ protected path extraction, available to derived pricers.
pub fn LongstaffSchwartzMultiPathPricer::transform_path(
  self : LongstaffSchwartzMultiPathPricer,
  multi_path : @montecarlo.MultiPath,
) -> PathInfo raise {
  let number_of_assets = multi_path.asset_number()
  let number_of_times = self.time_positions.length()
  let path = @linear_algebra.Matrix::new(
    number_of_assets,
    number_of_times,
    fill=@base.null(),
  )
  for i in 0..<number_of_times {
    let position = self.time_positions[i]
    for j in 0..<number_of_assets {
      path.set((j, i), multi_path[j][position])
    }
  }
  let info = PathInfo::new(number_of_times)
  self.payoff.value(
    path,
    self.forward_term_structures.copy(),
    info.payments,
    info.exercises,
    info.states,
  )
  // C++ returns PathInfo by value. Detach every mutable buffer before the
  // caller can retain or mutate a payoff-owned workspace.
  info.copy()
}

///|
pub fn LongstaffSchwartzMultiPathPricer::call(
  self : LongstaffSchwartzMultiPathPricer,
  multi_path : @montecarlo.MultiPath,
) -> Double raise {
  let path = self.transform_path(multi_path)
  if self.calibration_phase {
    self.paths.push(path.copy())
    0.0
  } else {
    let len = path.path_length()
    let last = len - 1
    let mut price = 0.0
    let terminal_exercise = path.exercises[last]
    if !path.states[last].is_empty() && terminal_exercise > 0.0 {
      price += terminal_exercise
    }
    price += path.payments[last]
    for i = len - 2; i >= 0; i = i - 1 {
      price *= self.discount_factors.get_checked(i + 1) /
        self.discount_factors.get_checked(i)
      let state = path.states[i]
      let exercise = path.exercises[i]
      if !state.is_empty() {
        let coefficients = self.coefficients[i]
        if coefficients.length() == self.basis_functions.length() + 1 {
          price = exercise
        } else if !coefficients.is_empty() && exercise > self.lower_bounds[i] {
          let mut continuation_value = 0.0
          for l in 0..<self.basis_functions.length() {
            continuation_value += coefficients[l] *
              self.basis_functions[l](state)
          }
          if continuation_value < exercise {
            price = exercise
          }
        }
      }
      price += path.payments[i]
    }
    price * self.discount_factors.get_checked(0)
  }
}

///|
pub fn LongstaffSchwartzMultiPathPricer::calibrate(
  self : LongstaffSchwartzMultiPathPricer,
) -> Unit raise {
  let number_of_paths = self.paths.length()
  @base.ql_require(number_of_paths > 0, "no paths available for calibration")
  let len = self.paths[0].path_length()
  let prices = @linear_algebra.QlArray::new(number_of_paths)
  let exercise_values = @linear_algebra.QlArray::new(number_of_paths)
  let basis_dimension = self.payoff.basis_system_dimension()

  for j in 0..<number_of_paths {
    let payoff = self.paths[j].payments[len - 1]
    let exercise = self.paths[j].exercises[len - 1]
    if !self.paths[j].states[len - 1].is_empty() && exercise > 0.0 {
      prices[j] = exercise
    }
    prices[j] += payoff
  }
  self.lower_bounds[len - 1] = prices[0]
  for j in 1..<number_of_paths {
    if prices[j] < self.lower_bounds[len - 1] {
      self.lower_bounds[len - 1] = prices[j]
    }
  }
  let ls_exercise = Array::make(number_of_paths, false)

  for i = len - 2; i >= 0; i = i - 1 {
    let discount_ratio = self.discount_factors.get_checked(i + 1) /
      self.discount_factors.get_checked(i)
    prices.mul_scalar_assign(discount_ratio)
    self.lower_bounds[i + 1] *= discount_ratio
    let x : Array[@linear_algebra.QlArray] = []
    let y : Array[Double] = []
    for j in 0..<number_of_paths {
      exercise_values[j] = self.paths[j].exercises[i]
      let states = self.paths[j].states[i]
      @base.ql_require(
        states.is_empty() || states.length() == basis_dimension,
        "Invalid size of basis system",
      )
      if !states.is_empty() && exercise_values[j] > self.lower_bounds[i + 1] {
        x.push(states)
        y.push(prices[j])
      }
    }

    if self.basis_functions.length() <= x.length() {
      let regression = @linear_algebra.GeneralLinearLeastSquares::new(
        x,
        y,
        self.basis_functions,
      )
      self.coefficients[i] = regression.coefficients()
    } else {
      self.coefficients[i] = @linear_algebra.QlArray::new(0)
    }

    let mut sum_optimized = 0.0
    let mut sum_no_exercise = 0.0
    let mut sum_always_exercise = 0.0
    let mut k = 0
    for j in 0..<number_of_paths {
      sum_no_exercise += prices[j]
      ls_exercise[j] = false
      let can_exercise = !self.paths[j].states[i].is_empty()
      if can_exercise {
        sum_always_exercise += exercise_values[j]
        if !self.coefficients[i].is_empty() &&
          exercise_values[j] > self.lower_bounds[i + 1] {
          let mut continuation_value = 0.0
          for l in 0..<self.basis_functions.length() {
            continuation_value += self.coefficients[i][l] *
              self.basis_functions[l](x[k])
          }
          if continuation_value < exercise_values[j] {
            ls_exercise[j] = true
          }
          k += 1
        }
      } else {
        sum_always_exercise += prices[j]
      }
      sum_optimized += if ls_exercise[j] {
        exercise_values[j]
      } else {
        prices[j]
      }
    }
    let divisor = number_of_paths.to_double()
    sum_optimized /= divisor
    sum_no_exercise /= divisor
    sum_always_exercise /= divisor

    if sum_optimized >= sum_no_exercise && sum_optimized >= sum_always_exercise {
      for j in 0..<number_of_paths {
        if ls_exercise[j] {
          prices[j] = exercise_values[j]
        }
      }
    } else if sum_always_exercise > sum_no_exercise {
      for j in 0..<number_of_paths {
        if !self.paths[j].states[i].is_empty() {
          prices[j] = exercise_values[j]
        }
      }
      self.coefficients[i] = @linear_algebra.QlArray::new(
        self.basis_functions.length() + 1,
      )
    } else {
      self.coefficients[i] = @linear_algebra.QlArray::new(0)
    }

    for j in 0..<number_of_paths {
      prices[j] += self.paths[j].payments[i]
    }
    self.lower_bounds[i] = prices[0]
    for j in 1..<number_of_paths {
      if prices[j] < self.lower_bounds[i] {
        self.lower_bounds[i] = prices[j]
      }
    }
  }
  self.paths = []
  self.calibration_phase = false
}

///|
/// Shared pricing and calibration interface for the base and derived pricers.
/// Derived pricers can override either operation and reuse the concrete base.
pub(open) trait LongstaffSchwartzMultiPathPricerBehavior {
  fn multi_path_pricer_base(Self) -> LongstaffSchwartzMultiPathPricer
  fn call(Self, @montecarlo.MultiPath) -> Double raise = _
  fn calibrate(Self) -> Unit raise = _
}

///|
impl LongstaffSchwartzMultiPathPricerBehavior with fn call(self, path) raise {
  self.multi_path_pricer_base().call(path)
}

///|
impl LongstaffSchwartzMultiPathPricerBehavior with fn calibrate(self) raise {
  self.multi_path_pricer_base().calibrate()
}

///|
pub impl LongstaffSchwartzMultiPathPricerBehavior for LongstaffSchwartzMultiPathPricer with fn multi_path_pricer_base(
  self,
) {
  self
}
