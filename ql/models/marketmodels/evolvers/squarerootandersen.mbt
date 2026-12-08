// Ported from QuantLib v1.44 ql/models/marketmodels/evolvers/volprocesses/squarerootandersen.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/evolvers/volprocesses/squarerootandersen.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Mark Joshi

///|
/// Square-root variance process using Andersen's moment-matching scheme.
pub struct SquareRootAndersen {
  priv theta : Double
  priv k : Double
  priv epsilon : Double
  priv v0 : Double
  priv number_sub_steps : Int32
  priv dt : Array[Double]
  priv exp_minus_k_dt : Array[Double]
  priv w1 : Double
  priv w2 : Double
  priv psi_c : Double
  priv mut v : Double
  priv mut current_step : Int32
  priv mut sub_step : Int32
  priv v_path : Array[Double]
  priv state : Array[Double]
}

///|
pub fn SquareRootAndersen::new(
  mean_level : Double,
  reversion_speed : Double,
  vol_var : Double,
  v0 : Double,
  evolution_times : ArrayView[Double],
  number_sub_steps : Int32,
  w1 : Double,
  w2 : Double,
  cut_point~ : Double = 1.5,
) -> Self raise {
  let total_sub_steps = evolution_times.length() * number_sub_steps
  let dt = Array::make(total_sub_steps, 0.0)
  let exp_minus_k_dt = Array::make(total_sub_steps, 0.0)
  let mut j = 0
  for _ in 0..<number_sub_steps {
    dt[j] = evolution_times[0] / number_sub_steps.to_double()
    j += 1
  }
  for i in 1..<evolution_times.length() {
    let step_dt = (evolution_times[i] - evolution_times[i - 1]) /
      number_sub_steps.to_double()
    let decay = @math.exp(-reversion_speed * step_dt)
    @base.ql_require(step_dt > 0.0, "Steps must be of positive size.")
    for _ in 0..<number_sub_steps {
      dt[j] = step_dt
      exp_minus_k_dt[j] = decay
      j += 1
    }
  }
  let path = Array::make(total_sub_steps + 1, 0.0)
  path[0] = v0
  {
    theta: mean_level,
    k: reversion_speed,
    epsilon: vol_var,
    v0,
    number_sub_steps,
    dt,
    exp_minus_k_dt,
    w1,
    w2,
    psi_c: cut_point,
    v: 0.0,
    current_step: 0,
    sub_step: 0,
    v_path: path,
    state: [0.0],
  }
}

///|
fn SquareRootAndersen::do_one_sub_step(
  self : Self,
  variate : Double,
  index : Int32,
) -> Unit raise @base.QlError {
  let decay = self.exp_minus_k_dt[index]
  let mean = self.theta + (self.v - self.theta) * decay
  let variance = self.v *
    self.epsilon *
    self.epsilon *
    decay *
    (1.0 - decay) /
    self.k +
    self.theta *
    self.epsilon *
    self.epsilon *
    (1.0 - decay) *
    (1.0 - decay) /
    (2.0 * self.k)
  let sd = variance.sqrt()
  let psi = sd * sd / (mean * mean)
  if psi <= self.psi_c {
    let inverse_psi = 1.0 / psi
    let b2 = 2.0 * inverse_psi -
      1.0 +
      (2.0 * inverse_psi * (2.0 * inverse_psi - 1.0)).sqrt()
    let b = b2.sqrt()
    let a = mean / (1.0 + b2)
    self.v = a * (b + variate) * (b + variate)
  } else {
    let p = (psi - 1.0) / (psi + 1.0)
    let beta = (1.0 - p) / mean
    let u = @distributions.CumulativeNormalDistribution::new().evaluate(variate)
    if u < p {
      self.v = 0.0
      return
    }
    self.v = @math.ln((1.0 - p) / (1.0 - u)) / beta
  }
}

///|
pub impl MarketModelVolProcess for SquareRootAndersen with fn variates_per_step(
  self,
) {
  self.number_sub_steps
}

///|
pub impl MarketModelVolProcess for SquareRootAndersen with fn number_steps(self) {
  self.dt.length().to_int() * self.number_sub_steps
}

///|
pub impl MarketModelVolProcess for SquareRootAndersen with fn next_path(self) {
  self.v = self.v0
  self.current_step = 0
  self.sub_step = 0
}

///|
pub impl MarketModelVolProcess for SquareRootAndersen with fn next_step(
  self,
  variates,
) -> Double raise {
  for j in 0..<self.number_sub_steps {
    self.do_one_sub_step(variates[j], self.sub_step)
    self.sub_step += 1
    self.v_path[self.sub_step] = self.v
  }
  self.current_step += 1
  1.0
}

///|
pub impl MarketModelVolProcess for SquareRootAndersen with fn step_sd(self) -> Double raise @base.QlError {
  @base.ql_require(
    self.current_step > 0,
    "nextStep must be called before stepSd",
  )
  let last_step_start = (self.current_step - 1) * self.number_sub_steps
  let mut variance = 0.0
  for k in 0..<self.number_sub_steps {
    variance += self.w1 * self.v_path[k + last_step_start] +
      self.w2 * self.v_path[k + last_step_start + 1]
  }
  (variance / self.number_sub_steps.to_double()).sqrt()
}

///|
pub impl MarketModelVolProcess for SquareRootAndersen with fn state_variables(
  self,
) {
  self.state[0] = self.v
  self.state.copy()
}

///|
pub impl MarketModelVolProcess for SquareRootAndersen with fn number_state_variables(
  self,
) {
  1
}

///|
pub extend SquareRootAndersen with MarketModelVolProcess::{
  variates_per_step,
  number_steps,
  next_path,
  next_step,
  step_sd,
  state_variables,
  number_state_variables,
}
