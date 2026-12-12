// Ported from QuantLib v1.44 ql/termstructures/volatility/zabr.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/zabr.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Peter Caspers
// Copyright (C) 2026 Aaditya Panikath

///|
/// ZABR short-maturity volatility and finite-difference pricing model.
pub struct ZabrModel {
  priv expiry_time_ : Double
  priv forward_ : Double
  priv alpha_ : Double
  priv beta_ : Double
  priv nu_ : Double
  priv rho_ : Double
  priv gamma_ : Double
}

///|
pub fn ZabrModel::new(
  expiry_time : Double,
  forward : Double,
  alpha : Double,
  beta : Double,
  nu : Double,
  rho : Double,
  gamma : Double,
) -> ZabrModel raise @base.QlError {
  let standardized_nu = nu * @core_math.pow(alpha, 1.0 - gamma)
  @parametric.validate_sabr_parameters(alpha, beta, nu, rho)
  @base.ql_require(
    gamma >= 0.0,
    "gamma must be non negative: \{gamma} not allowed",
  )
  @base.ql_require(
    forward >= 0.0,
    "forward must be non negative: \{forward} not allowed",
  )
  @base.ql_require(
    expiry_time > 0.0,
    "expiry time must be positive: \{expiry_time} not allowed",
  )
  {
    expiry_time_: expiry_time,
    forward_: forward,
    alpha_: alpha,
    beta_: beta,
    nu_: standardized_nu,
    rho_: rho,
    gamma_: gamma,
  }
}

///|
pub fn ZabrModel::forward(self : ZabrModel) -> Double {
  self.forward_
}

///|
pub fn ZabrModel::expiry_time(self : ZabrModel) -> Double {
  self.expiry_time_
}

///|
pub fn ZabrModel::alpha(self : ZabrModel) -> Double {
  self.alpha_
}

///|
pub fn ZabrModel::beta(self : ZabrModel) -> Double {
  self.beta_
}

///|
/// Returns the standardized vol-of-vol used by the model.
pub fn ZabrModel::nu(self : ZabrModel) -> Double {
  self.nu_
}

///|
pub fn ZabrModel::rho(self : ZabrModel) -> Double {
  self.rho_
}

///|
pub fn ZabrModel::gamma(self : ZabrModel) -> Double {
  self.gamma_
}

///|
fn ZabrModel::y(self : ZabrModel, strike : Double) -> Double {
  let scale = @core_math.pow(self.alpha_, self.gamma_ - 2.0)
  if @math.close(self.beta_, 1.0) {
    @core_math.ln(self.forward_ / strike) * scale
  } else {
    let exponent = 1.0 - self.beta_
    let forward_power = @core_math.pow(self.forward_, exponent)
    let difference = if strike < 0.0 {
      forward_power + @core_math.pow(-strike, exponent)
    } else {
      forward_power - @core_math.pow(strike, exponent)
    }
    difference * scale / exponent
  }
}

///|
fn ZabrModel::ode_derivative(
  self : ZabrModel,
  y : Double,
  u : Double,
) -> Double {
  let gamma_minus_two = self.gamma_ - 2.0
  let one_minus_gamma = 1.0 - self.gamma_
  let nu = self.nu_
  let rho = self.rho_
  let a = 1.0 +
    gamma_minus_two * gamma_minus_two * nu * nu * y * y +
    2.0 * rho * gamma_minus_two * nu * y
  let b = 2.0 * rho * one_minus_gamma * nu +
    2.0 * one_minus_gamma * gamma_minus_two * nu * nu * y
  let c = one_minus_gamma * one_minus_gamma * nu * nu
  (-b * u + (b * b * u * u - 4.0 * a * (c * u * u - 1.0)).sqrt()) / (2.0 * a)
}

///|
fn ZabrModel::x(
  self : ZabrModel,
  strikes : ArrayView[Double],
) -> Array[Double] raise @base.QlError {
  let size = strikes.length()
  @base.ql_require(size > 0, "strikes must not be empty")
  @base.ql_require(
    strikes[0] > 0.0 || self.beta_ < 1.0,
    "strikes must be positive (\{strikes[0]}) if beta = 1",
  )
  for i in 1..<size {
    @base.ql_require(
      strikes[i] > strikes[i - 1],
      "strikes must be strictly ascending (\{strikes[i - 1]},\{strikes[i]})",
    )
  }

  // Applying y to the reversed strikes puts the integration targets in order.
  let ys = Array::makei(size, i => self.y(strikes[size - 1 - i]))
  let result = Array::make(size, 0.0)
  if @math.close(self.gamma_, 1.0) {
    let nu = self.nu_
    let rho = self.rho_
    for i, y in ys {
      let j = (1.0 + nu * nu * y * y - 2.0 * rho * nu * y).sqrt()
      result[size - 1 - i] = @core_math.ln((j + nu * y - rho) / (1.0 - rho)) /
        nu
    }
  } else {
    let mut split = 0
    while split < size && !(0.0 < ys[split]) {
      split += 1
    }
    if split > 0 && @math.close(ys[split - 1], 0.0) {
      split -= 1
    }
    if split == size {
      split -= 1
    }

    let rk = @ode.AdaptiveRungeKutta::new(eps=1.0e-8, h1=1.0e-5, hmin=0.0)
    let scale = @core_math.pow(self.alpha_, 1.0 - self.gamma_)
    let derivative : (Double, Double) -> Double raise = (y, u) => {
      self.ode_derivative(y, u)
    }
    @base.ql_wrap(() => {
      for direction in [1, -1] {
        let start = if direction > 0 { split } else { split - 1 }
        for i = start, y0 = 0.0, u0 = 0.0; i >= 0 && i < size; {
          let y = ys[i]
          let u = rk.evaluate_scalar(derivative, u0, y0, y)
          result[size - 1 - i] = u * scale
          continue i + direction, y, u
        }
      }
    })
  }
  result
}

///|
pub fn ZabrModel::lognormal_volatility(
  self : ZabrModel,
  strike : Double,
) -> Double raise @base.QlError {
  self.lognormal_volatility_vector([strike])[0]
}

///|
/// Returns short-maturity lognormal volatilities at strictly increasing strikes.
pub fn ZabrModel::lognormal_volatility_vector(
  self : ZabrModel,
  strikes : ArrayView[Double],
) -> Array[Double] raise @base.QlError {
  let x = self.x(strikes)
  Array::makei(strikes.length(), i => {
    let strike = strikes[i]
    if @math.close(strike, self.forward_) {
      @core_math.pow(self.forward_, self.beta_ - 1.0) * self.alpha_
    } else {
      @core_math.ln(self.forward_ / strike) / x[i]
    }
  })
}

///|
pub fn ZabrModel::normal_volatility(
  self : ZabrModel,
  strike : Double,
) -> Double raise @base.QlError {
  self.normal_volatility_vector([strike])[0]
}

///|
/// Returns short-maturity normal volatilities at strictly increasing strikes.
pub fn ZabrModel::normal_volatility_vector(
  self : ZabrModel,
  strikes : ArrayView[Double],
) -> Array[Double] raise @base.QlError {
  let x = self.x(strikes)
  Array::makei(strikes.length(), i => {
    let strike = strikes[i]
    if @math.close(strike, self.forward_) {
      @core_math.pow(self.forward_, self.beta_) * self.alpha_
    } else {
      (self.forward_ - strike) / x[i]
    }
  })
}

///|
pub fn ZabrModel::local_volatility(
  self : ZabrModel,
  forward : Double,
) -> Double raise @base.QlError {
  self.local_volatility_vector([forward])[0]
}

///|
/// Returns local volatilities at strictly increasing forwards.
pub fn ZabrModel::local_volatility_vector(
  self : ZabrModel,
  forwards : ArrayView[Double],
) -> Array[Double] raise @base.QlError {
  let x = self.x(forwards)
  let scale = @core_math.pow(self.alpha_, self.gamma_ - 1.0)
  Array::makei(forwards.length(), i => {
    let forward = forwards[i]
    self.alpha_ *
    @core_math.pow(forward.abs(), self.beta_) /
    self.ode_derivative(self.y(forward), scale * x[i])
  })
}

///|
/// Prices a call with the one-dimensional Dupire equation in strike space.
pub fn ZabrModel::fd_price(
  self : ZabrModel,
  strike : Double,
) -> Double raise @base.QlError {
  self.fd_price_vector([strike])[0]
}

///|
/// Prices calls on a shared strike grid bounded using the first and last strikes.
pub fn ZabrModel::fd_price_vector(
  self : ZabrModel,
  strikes : ArrayView[Double],
) -> Array[Double] raise @base.QlError {
  @base.ql_require(strikes.length() > 0, "strikes must not be empty")
  let start = 0.00001.min(strikes[0] * 0.5)
  let end = 0.10.max(strikes[strikes.length() - 1] * 1.5)
  let size = 500
  let steps = (self.expiry_time_ * 24.0).ceil().to_int()
  let damping_steps = 5

  @base.ql_wrap(() => {
    let strike_mesher : &@grid.Fdm1dMesher = @grid.Concentrating1dMesher::new(
      start,
      end,
      size,
      c_point=self.forward_,
      density=0.1,
      require_c_point=true,
    )
    let mesher = @grid.FdmMesherComposite::one(strike_mesher)
    let strikes_on_grid = strike_mesher.locations()
    let rhs = Ref(
      @linear_algebra.QlArray::from_buffer(
        FixedArray::makei(size, i => {
          (self.forward_ - strikes_on_grid[i]).max(0.0)
        }),
      ),
    )
    let local_vol = @linear_algebra.QlArray::from_iter(
      self.local_volatility_vector(strikes_on_grid).iter(),
    )
    let op = @fdm_experimental.FdmDupire1dOp::new(mesher, local_vol)
    let solver = @solvers.FdmBackwardSolver::new(
      op,
      [],
      @solvers.FdmSchemeDesc::douglas(),
    )
    solver.rollback(rhs, self.expiry_time_, 0.0, steps, damping_steps)

    let values = Array::makei(size, i => rhs.val[i])
    let solution = @interpolations.MonotonicCubicNaturalSpline::new(
      strikes_on_grid, values,
    )
    Array::makei(strikes.length(), i => solution.call(strikes[i]))
  })
}

///|
/// Prices a call with the full two-dimensional ZABR PDE.
pub fn ZabrModel::full_fd_price(
  self : ZabrModel,
  strike : Double,
) -> Double raise @base.QlError {
  let tail = @distributions.InverseCumulativeNormal::standard_value(1.0 - 0.01)
  let alpha_i = self.alpha_ * @core_math.pow(self.forward_, self.beta_ - 1.0)
  let volatility_span = 1.5 * tail * self.expiry_time_.sqrt() * self.nu_
  let forward_span = 1.5 * tail * self.expiry_time_.sqrt() * alpha_i
  let v0 = self.alpha_ * @core_math.exp(-volatility_span)
  let upper_volatility = self.alpha_ * @core_math.exp(volatility_span)
  let v1 = if 2.0 < upper_volatility { 2.0 } else { upper_volatility }
  let f0 = (strike / 2.0).min(self.forward_ * @core_math.exp(-forward_span))
  let strike_end = strike * 1.5
  let forward_cap = 2.0.max(strike_end)
  let upper_forward = self.forward_ * @core_math.exp(forward_span)
  let capped_forward = if forward_cap < upper_forward {
    forward_cap
  } else {
    upper_forward
  }
  // Match the ordered max: a zero forward can produce NaN in upper_forward.
  let f1 = if strike_end < capped_forward { capped_forward } else { strike_end }
  let size_f = 100
  let size_v = 100
  let steps = (24.0 * self.expiry_time_ + 1.0).to_int()
  let damping_steps = 5
  @base.ql_require(
    strike >= f0 && strike <= f1,
    "strike (\{strike}) must be inside pde grid [\{f0};\{f1}]",
  )

  let x0 = self.forward_.min(strike)
  let x1 = self.forward_.max(strike)
  let midpoint = (x0 + x1) / 2.0
  let left_count = ((midpoint - f0) / (f1 - f0) * size_f.to_double())
    .ceil()
    .to_int()
  let size_left = left_count.max(4)
  let size_right = size_f - size_left + 1
  @base.ql_wrap(() => {
    let left = @grid.Concentrating1dMesher::new(
      f0,
      midpoint,
      size_left,
      c_point=x0,
      density=0.1,
      require_c_point=true,
    )
    let right = @grid.Concentrating1dMesher::new(
      midpoint,
      f1,
      size_right,
      c_point=x1,
      density=0.1,
      require_c_point=true,
    )
    let forward_mesher = @fdm_experimental.Glued1dMesher::new(left, right)
    let volatility_mesher = @grid.Concentrating1dMesher::new(
      v0,
      v1,
      size_v,
      c_point=self.alpha_,
      density=0.1,
      require_c_point=true,
    )
    let forward_axis : &@grid.Fdm1dMesher = forward_mesher
    let volatility_axis : &@grid.Fdm1dMesher = volatility_mesher
    let mesher = @grid.FdmMesherComposite::with_layout(
      @grid.FdmLinearOpLayout::new([size_f, size_v]),
      [forward_axis, volatility_axis],
    )
    let forwards = forward_axis.locations()
    let volatilities = volatility_axis.locations()
    let rhs = Ref(
      @linear_algebra.QlArray::from_buffer(
        FixedArray::makei(mesher.layout().size(), i => {
          (forwards[i % size_f] - strike).max(0.0)
        }),
      ),
    )
    let op = @fdm_experimental.FdmZabrOp::new(
      mesher,
      self.beta_,
      self.nu_,
      self.rho_,
      gamma=self.gamma_,
    )
    let solver = @solvers.FdmBackwardSolver::new(
      op,
      [],
      @solvers.FdmSchemeDesc::hundsdorfer(),
    )
    solver.rollback(rhs, self.expiry_time_, 0.0, steps, damping_steps)

    // The layout varies forward first, so each matrix row is a volatility slice.
    let values = @linear_algebra.Matrix::from_iter(
      size_v,
      size_f,
      rhs.val.iter(),
    )
    @interpolations.BicubicSpline::new(forwards, volatilities, values).value(
      self.forward_,
      self.alpha_,
    )
  })
}
