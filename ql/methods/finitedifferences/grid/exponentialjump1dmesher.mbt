// Ported from QuantLib v1.44 ql/methods/finitedifferences/meshers/exponentialjump1dmesher.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/meshers/exponentialjump1dmesher.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
/// Mesher for an exponential jump process with high mean reversion and low intensity.
pub struct ExponentialJump1dMesher {
  base_ : Fdm1dMesherBase
  beta_ : Double
  jump_intensity_ : Double
  eta_ : Double
}

///|
pub fn ExponentialJump1dMesher::new(
  steps : Int32,
  beta : Double,
  jump_intensity : Double,
  eta : Double,
  epsilon~ : Double = 1.0e-3,
) -> ExponentialJump1dMesher raise @base.QlError {
  @base.ql_require(epsilon > 0.0 && epsilon < 1.0, "eps > 0.0 and eps < 1.0")
  @base.ql_require(steps > 1, "minimum number of steps is two")
  let base = Fdm1dMesherBase::new(steps)
  let dx = (1.0 - epsilon) / (steps - 1).to_double()
  let scale = 1.0 / (1.0 - @core_math.exp(-beta / jump_intensity))
  for i in 0..<steps {
    let p = i.to_double() * dx
    base.set_location(i, scale * (-1.0 / eta * @core_math.ln(1.0 - p)))
  }
  for i in 0..<(steps - 1) {
    let spacing = base.location(i + 1) - base.location(i)
    base.set_dminus(i + 1, spacing)
    base.set_dplus(i, spacing)
  }
  base.set_dplus(steps - 1, @base.null())
  base.set_dminus(0, @base.null())
  { base_: base, beta_: beta, jump_intensity_: jump_intensity, eta_: eta, }
}

///|
pub impl Fdm1dMesher for ExponentialJump1dMesher with fn base(self) {
  self.base_
}

///|
pub fn ExponentialJump1dMesher::jump_size_density(
  self : ExponentialJump1dMesher,
  x : Double,
  t? : Double,
) -> Double raise @base.QlError {
  match t {
    Some(time) => {
      let a = 1.0 - self.jump_intensity_ / self.beta_
      let norm = 1.0 - @core_math.exp(-self.jump_intensity_ * time)
      let gamma_value = @core_math.exp(
        @distributions.GammaFunction::new().log_value(a),
      )
      self.jump_intensity_ *
      gamma_value /
      norm *
      (
        @distributions.incomplete_gamma_function(
          a,
          x * @core_math.exp(self.beta_ * time) * self.eta_,
        ) -
        @distributions.incomplete_gamma_function(a, x * self.eta_)
      ) *
      @core_math.pow(self.eta_, self.jump_intensity_ / self.beta_) /
      (self.beta_ * @core_math.pow(x, a))
    }
    None => {
      let a = 1.0 - self.jump_intensity_ / self.beta_
      let gamma_value = @core_math.exp(
        @distributions.GammaFunction::new().log_value(
          self.jump_intensity_ / self.beta_,
        ),
      )
      @core_math.exp(-x * self.eta_) *
      @core_math.pow(x, -a) *
      @core_math.pow(self.eta_, 1.0 - a) /
      gamma_value
    }
  }
}

///|
pub fn ExponentialJump1dMesher::jump_size_distribution(
  self : ExponentialJump1dMesher,
  x : Double,
  t? : Double,
) -> Double raise {
  match t {
    Some(time) => {
      let xmin = min_real(x, 1.0e-100)
      let integrator = @integrals.GaussLobattoIntegral::new(1000000, 1.0e-12)
      @integrals.Integrator::call(
        integrator,
        fn(y) raise { self.jump_size_density(y, t=time) },
        xmin,
        max_real(x, xmin),
      )
    }
    None => {
      let a = self.jump_intensity_ / self.beta_
      let xmin = min_real(x, @base.QL_EPSILON)
      let gamma_value = @core_math.exp(
        @distributions.GammaFunction::new().log_value(a),
      )
      let lower_eps = (
          @core_math.pow(xmin, a) / a -
          @core_math.pow(xmin, a + 1.0) / (a + 1.0)
        ) /
        gamma_value
      let integrator = @integrals.GaussLobattoIntegral::new(10000, 1.0e-12)
      lower_eps +
      @integrals.Integrator::call(
        integrator,
        fn(y) raise { self.jump_size_density(y) },
        xmin / self.eta_,
        max_real(x, xmin / self.eta_),
      )
    }
  }
}
