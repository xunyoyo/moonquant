// Ported from QuantLib v1.44 ql/math/optimization/simulatedannealing.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013 Peter Caspers

///|
#derive(Eq)
pub(all) enum Scheme {
  ConstantFactor
  ConstantBudget
}

///|
pub struct SimulatedAnnealing {
  priv scheme : Scheme
  priv lambda : Double
  priv initial_temperature : Double
  priv epsilon : Double
  priv moves_per_temperature : Int32
  priv budget : Int32
  priv alpha : Double
  priv rng : &@randomnumbers.UniformRng
}

///|
/// Multiplies the temperature by `1 - epsilon` after each block of moves.
/// A supplied RNG is retained as-is. Pass a copy for an independent
/// random stream (K0025, D0054).
pub fn SimulatedAnnealing::new(
  lambda : Double,
  initial_temperature : Double,
  epsilon : Double,
  moves_per_temperature : Int32,
  rng? : &@randomnumbers.UniformRng,
) -> SimulatedAnnealing {
  {
    scheme: ConstantFactor,
    lambda,
    initial_temperature,
    epsilon,
    moves_per_temperature,
    budget: 0,
    alpha: 0.0,
    rng: match rng {
      Some(rng) => rng
      None => @randomnumbers.MersenneTwisterUniformRng::new()
    },
  }
}

///|
/// Cools according to the fraction of the move budget that remains.
/// A supplied RNG is retained as-is (K0025, D0054).
pub fn SimulatedAnnealing::with_budget(
  lambda : Double,
  initial_temperature : Double,
  budget : Int32,
  alpha : Double,
  rng? : &@randomnumbers.UniformRng,
) -> SimulatedAnnealing {
  {
    scheme: ConstantBudget,
    lambda,
    initial_temperature,
    epsilon: 0.0,
    moves_per_temperature: 1,
    budget,
    alpha,
    rng: match rng {
      Some(rng) => rng
      None => @randomnumbers.MersenneTwisterUniformRng::new()
    },
  }
}

///|
priv struct AnnealingSimplex {
  vertices : Array[@linear_algebra.QlArray]
  values : Array[Double]
  mut best_point : @linear_algebra.QlArray
  mut best_value : Double
}

///|
fn annealing_value(
  problem : Problem,
  point : @linear_algebra.QlArray,
) -> Double raise {
  if !problem.constraint().test_parameters(point) {
    return @base.QL_MAX_REAL
  }
  let value = problem.value(point)
  if value.is_nan() {
    @base.QL_MAX_REAL
  } else {
    value
  }
}

///|
fn SimulatedAnnealing::try_vertex(
  self : SimulatedAnnealing,
  problem : Problem,
  simplex : AnnealingSimplex,
  sum : @linear_algebra.QlArray,
  highest : Int32,
  highest_value : Double,
  negative_temperature : Double,
  factor : Double,
) -> (Double, Double) raise {
  let n = sum.length()
  let factor1 = (1.0 - factor) / n.to_double()
  let factor2 = factor1 - factor
  let vertex = simplex.vertices[highest]
  let trial = sum.mul_scalar(factor1).sub_checked(vertex.mul_scalar(factor2))
  let value = annealing_value(problem, trial)
  if value <= simplex.best_value {
    simplex.best_value = value
    simplex.best_point = trial.copy()
  }
  let fluctuated = value -
    negative_temperature * @core_math.ln(self.rng.next().value)
  if fluctuated < highest_value {
    simplex.values[highest] = value
    sum.add_assign(trial.sub_checked(vertex))
    simplex.vertices[highest] = trial
    (fluctuated, fluctuated)
  } else {
    (fluctuated, highest_value)
  }
}

///|
pub fn SimulatedAnnealing::minimize(
  self : SimulatedAnnealing,
  problem : Problem,
  end_criteria : EndCriteria,
) -> Type raise {
  problem.reset()
  let x = problem.current_value()
  let n = x.length()
  @base.ql_require(n > 0, "no variables given")
  let constraint = problem.constraint()
  let vertices = [x]
  for i in 0..<n {
    let direction = @linear_algebra.QlArray::new(n)
    direction[i] = 1.0
    let vertex = x.copy()
    let _ = constraint.update(vertex, direction, self.lambda)
    vertices.push(vertex)
  }
  let values = Array::make(n + 1, 0.0)
  for i in 0..<=n {
    // The upstream NaN check here reads ytry_ before assigning it.
    // Check the evaluated vertex value as indicated by the source comment.
    values[i] = annealing_value(problem, vertices[i])
  }
  let simplex = {
    vertices,
    values,
    best_point: @linear_algebra.QlArray::new(n),
    best_value: @base.QL_MAX_REAL,
  }

  let stationary_iterations = @ref.Ref(0)
  let ec_type = @ref.Ref(Type::None)
  let mut temperature = self.initial_temperature
  let mut iteration = 0
  let mut temperature_iteration = 0
  for ;; {
    let sum = @linear_algebra.QlArray::new(n)
    for vertex in vertices {
      sum.add_assign(vertex)
    }
    let negative_temperature = -temperature
    let mut lowest = 0
    let mut highest = 1
    let mut next_highest_value = values[0] +
      negative_temperature * @core_math.ln(self.rng.next().value)
    let mut lowest_value = next_highest_value
    let mut highest_value = values[1] +
      negative_temperature * @core_math.ln(self.rng.next().value)
    if lowest_value > highest_value {
      highest = 0
      lowest = 1
      next_highest_value = highest_value
      highest_value = lowest_value
      lowest_value = next_highest_value
    }
    for i in 2..<=n {
      let value = values[i] +
        negative_temperature * @core_math.ln(self.rng.next().value)
      if value <= lowest_value {
        lowest = i
        lowest_value = value
      }
      if value > highest_value {
        next_highest_value = highest_value
        highest = i
        highest_value = value
      } else if value > next_highest_value {
        next_highest_value = value
      }
    }

    if end_criteria.check_stationary_point(
        simplex_size(vertices),
        0.0,
        stationary_iterations,
        ec_type,
      ) ||
      end_criteria.check_max_iterations(iteration, ec_type) {
      problem.set_current_value(simplex.best_point)
      problem.set_function_value(simplex.best_value)
      return ec_type.val
    }

    iteration += 2
    let (reflected, highest_value) = self.try_vertex(
      problem, simplex, sum, highest, highest_value, negative_temperature, -1.0,
    )
    if reflected <= lowest_value {
      let _ = self.try_vertex(
        problem, simplex, sum, highest, highest_value, negative_temperature, 2.0,
      )
    } else if reflected >= next_highest_value {
      let (contracted, _) = self.try_vertex(
        problem, simplex, sum, highest, highest_value, negative_temperature, 0.5,
      )
      if contracted >= highest_value {
        for i in 0..<=n {
          if i != lowest {
            let vertex = vertices[i]
            for j in 0..<n {
              sum[j] = 0.5 * (vertex[j] + vertices[lowest][j])
              vertex[j] = sum[j]
            }
            values[i] = problem.value(sum)
          }
        }
        iteration += n
        // The vertex sum is recomputed at the start of the next iteration.
      }
    } else {
      iteration += 1
    }

    if iteration - temperature_iteration >= self.moves_per_temperature {
      temperature = match self.scheme {
        ConstantFactor => temperature * (1.0 - self.epsilon)
        ConstantBudget =>
          if iteration <= self.budget {
            self.initial_temperature *
            @core_math.pow(
              1.0 - iteration.to_double() / self.budget.to_double(),
              self.alpha,
            )
          } else {
            0.0
          }
      }
      temperature_iteration = iteration
    }
  }
}

///|
pub impl OptimizationMethod for SimulatedAnnealing with fn minimize(
  self,
  problem,
  end_criteria,
) {
  self.minimize(problem, end_criteria)
}
