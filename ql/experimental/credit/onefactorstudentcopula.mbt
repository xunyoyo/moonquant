// Ported from QuantLib v1.44 ql/experimental/credit/onefactorstudentcopula.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/onefactorstudentcopula.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Roland Lichters

///|
/// One-factor copula with Student t marginals for both the factor and idiosyncratic variable.
pub struct OneFactorStudentCopula {
  priv base : OneFactorCopulaBase
  priv density_ : @distributions.StudentDistribution
  priv density_z_ : @distributions.StudentDistribution
  priv cumulative_ : @distributions.CumulativeStudentDistribution
  priv nm_ : Int32
  priv scale_m : Double
  priv scale_z : Double
}

///|
pub fn OneFactorStudentCopula::new(
  correlation : @observe.Handle[&@quotes.Quote],
  nz : Int32,
  nm : Int32,
  maximum~ : Double = 10.0,
  integration_steps~ : Int32 = 200,
) -> OneFactorStudentCopula raise @base.QlError {
  @base.ql_require(nz > 2 && nm > 2, "degrees of freedom must be > 2")
  let result = {
    base: OneFactorCopulaBase::new(correlation, maximum~, integration_steps~),
    density_: @distributions.StudentDistribution::new(nm),
    density_z_: @distributions.StudentDistribution::new(nz),
    cumulative_: @distributions.CumulativeStudentDistribution::new(nz),
    nm_: nm,
    scale_m: ((nm - 2).to_double() / nm.to_double()).sqrt(),
    scale_z: ((nz - 2).to_double() / nz.to_double()).sqrt(),
  }
  @base.ql_wrap(fn() raise { @observe.LazyObjectBehavior::calculate(result) })
  result
}

///|
pub fn OneFactorStudentCopula::density(
  self : OneFactorStudentCopula,
  value : Double,
) -> Double raise @base.QlError {
  self.density_.evaluate(value / self.scale_m) / self.scale_m
}

///|
pub fn OneFactorStudentCopula::cumulative_z(
  self : OneFactorStudentCopula,
  value : Double,
) -> Double raise @base.QlError {
  self.cumulative_.evaluate(value / self.scale_z)
}

///|
pub fn OneFactorStudentCopula::copula_base(
  self : OneFactorStudentCopula,
) -> OneFactorCopulaBase {
  self.base
}

///|
pub impl @observe.Observable for OneFactorStudentCopula with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @observe.LazyObjectBehavior for OneFactorStudentCopula with fn base(
  self,
) {
  self.base.base()
}

///|
pub impl @observe.LazyObjectBehavior for OneFactorStudentCopula with fn perform_calculations(
  self,
) raise {
  build_student_copula_table(self.base, fn(y) {
    student_cumulative_y_integral(
      y,
      self.base,
      fn(value) { self.density_.evaluate(value / self.scale_m) / self.scale_m },
      fn(value) {
        self.density_z_.evaluate(value / self.scale_z) / self.scale_z
      },
      fn(value) { self.cumulative_.evaluate(value / self.scale_z) },
      fn(value) {
        @distributions.CumulativeStudentDistribution::new(self.nm_).evaluate(
          value / self.scale_m,
        )
      },
    )
  })
}

///|
pub impl OneFactorCopula for OneFactorStudentCopula with fn copula_base(self) {
  self.base
}

///|
pub impl OneFactorCopula for OneFactorStudentCopula with fn density(self, value) raise @base.QlError {
  self.density(value)
}

///|
pub impl OneFactorCopula for OneFactorStudentCopula with fn cumulative_z(
  self,
  value,
) raise @base.QlError {
  self.cumulative_z(value)
}

///|
/// One-factor copula with a Gaussian factor and Student t idiosyncratic variables.
pub struct OneFactorGaussianStudentCopula {
  priv base : OneFactorCopulaBase
  priv density_ : @distributions.NormalDistribution
  priv density_z_ : @distributions.StudentDistribution
  priv cumulative_ : @distributions.CumulativeStudentDistribution
  priv nz_ : Int32
  priv scale_z : Double
}

///|
pub fn OneFactorGaussianStudentCopula::new(
  correlation : @observe.Handle[&@quotes.Quote],
  nz : Int32,
  maximum~ : Double = 10.0,
  integration_steps~ : Int32 = 200,
) -> OneFactorGaussianStudentCopula raise @base.QlError {
  @base.ql_require(nz > 2, "degrees of freedom must be > 2")
  let result = {
    base: OneFactorCopulaBase::new(correlation, maximum~, integration_steps~),
    density_: @distributions.NormalDistribution::new(),
    density_z_: @distributions.StudentDistribution::new(nz),
    cumulative_: @distributions.CumulativeStudentDistribution::new(nz),
    nz_: nz,
    scale_z: ((nz - 2).to_double() / nz.to_double()).sqrt(),
  }
  @base.ql_wrap(fn() raise { @observe.LazyObjectBehavior::calculate(result) })
  result
}

///|
pub fn OneFactorGaussianStudentCopula::density(
  self : OneFactorGaussianStudentCopula,
  value : Double,
) -> Double {
  self.density_.evaluate(value)
}

///|
pub fn OneFactorGaussianStudentCopula::cumulative_z(
  self : OneFactorGaussianStudentCopula,
  value : Double,
) -> Double raise @base.QlError {
  self.cumulative_.evaluate(value / self.scale_z)
}

///|
pub fn OneFactorGaussianStudentCopula::copula_base(
  self : OneFactorGaussianStudentCopula,
) -> OneFactorCopulaBase {
  self.base
}

///|
pub impl @observe.Observable for OneFactorGaussianStudentCopula with fn node(
  self,
) {
  @observe.Observable::node(self.base)
}

///|
pub impl @observe.LazyObjectBehavior for OneFactorGaussianStudentCopula with fn base(
  self,
) {
  self.base.base()
}

///|
pub impl @observe.LazyObjectBehavior for OneFactorGaussianStudentCopula with fn perform_calculations(
  self,
) raise {
  build_student_copula_table(self.base, fn(y) {
    student_cumulative_y_integral(
      y,
      self.base,
      fn(value) { self.density_.evaluate(value) },
      fn(value) {
        self.density_z_.evaluate(value / self.scale_z) / self.scale_z
      },
      fn(value) { self.cumulative_.evaluate(value / self.scale_z) },
      fn(value) {
        @distributions.CumulativeNormalDistribution::new().evaluate(value)
      },
    )
  })
}

///|
pub impl OneFactorCopula for OneFactorGaussianStudentCopula with fn copula_base(
  self,
) {
  self.base
}

///|
pub impl OneFactorCopula for OneFactorGaussianStudentCopula with fn density(
  self,
  value,
) raise @base.QlError {
  self.density(value)
}

///|
pub impl OneFactorCopula for OneFactorGaussianStudentCopula with fn cumulative_z(
  self,
  value,
) raise @base.QlError {
  self.cumulative_z(value)
}

///|
/// One-factor copula with a Student t factor and Gaussian idiosyncratic variables.
pub struct OneFactorStudentGaussianCopula {
  priv base : OneFactorCopulaBase
  priv density_ : @distributions.StudentDistribution
  priv density_z_ : @distributions.NormalDistribution
  priv cumulative_ : @distributions.CumulativeNormalDistribution
  priv nm_ : Int32
  priv scale_m : Double
}

///|
pub fn OneFactorStudentGaussianCopula::new(
  correlation : @observe.Handle[&@quotes.Quote],
  nm : Int32,
  maximum~ : Double = 10.0,
  integration_steps~ : Int32 = 200,
) -> OneFactorStudentGaussianCopula raise @base.QlError {
  @base.ql_require(nm > 2, "degrees of freedom must be > 2")
  let result = {
    base: OneFactorCopulaBase::new(correlation, maximum~, integration_steps~),
    density_: @distributions.StudentDistribution::new(nm),
    density_z_: @distributions.NormalDistribution::new(),
    cumulative_: @distributions.CumulativeNormalDistribution::new(),
    nm_: nm,
    scale_m: ((nm - 2).to_double() / nm.to_double()).sqrt(),
  }
  @base.ql_wrap(fn() raise { @observe.LazyObjectBehavior::calculate(result) })
  result
}

///|
pub fn OneFactorStudentGaussianCopula::density(
  self : OneFactorStudentGaussianCopula,
  value : Double,
) -> Double raise @base.QlError {
  self.density_.evaluate(value / self.scale_m) / self.scale_m
}

///|
pub fn OneFactorStudentGaussianCopula::cumulative_z(
  self : OneFactorStudentGaussianCopula,
  value : Double,
) -> Double raise @base.QlError {
  self.cumulative_.evaluate(value)
}

///|
pub fn OneFactorStudentGaussianCopula::copula_base(
  self : OneFactorStudentGaussianCopula,
) -> OneFactorCopulaBase {
  self.base
}

///|
pub impl @observe.Observable for OneFactorStudentGaussianCopula with fn node(
  self,
) {
  @observe.Observable::node(self.base)
}

///|
pub impl @observe.LazyObjectBehavior for OneFactorStudentGaussianCopula with fn base(
  self,
) {
  self.base.base()
}

///|
pub impl @observe.LazyObjectBehavior for OneFactorStudentGaussianCopula with fn perform_calculations(
  self,
) raise {
  build_student_copula_table(self.base, fn(y) {
    student_cumulative_y_integral(
      y,
      self.base,
      fn(value) { self.density_.evaluate(value / self.scale_m) / self.scale_m },
      fn(value) { self.density_z_.evaluate(value) },
      fn(value) {
        @distributions.CumulativeNormalDistribution::new().evaluate(value)
      },
      fn(value) {
        @distributions.CumulativeStudentDistribution::new(self.nm_).evaluate(
          value / self.scale_m,
        )
      },
    )
  })
}

///|
pub impl OneFactorCopula for OneFactorStudentGaussianCopula with fn copula_base(
  self,
) {
  self.base
}

///|
pub impl OneFactorCopula for OneFactorStudentGaussianCopula with fn density(
  self,
  value,
) raise @base.QlError {
  self.density(value)
}

///|
pub impl OneFactorCopula for OneFactorStudentGaussianCopula with fn cumulative_z(
  self,
  value,
) raise @base.QlError {
  self.cumulative_z(value)
}

///|
fn build_student_copula_table(
  base : OneFactorCopulaBase,
  cumulative_y_integral : (Double) -> Double raise @base.QlError,
) -> Unit raise @base.QlError {
  let y = []
  let cumulative_y = []
  for index in 0..<=200 {
    let value = -10.0 + 20.0 * index.to_double() / 200.0
    y.push(value)
    cumulative_y.push(cumulative_y_integral(value))
  }
  base.set_cumulative_y_table(y, cumulative_y)
}

///|
fn student_cumulative_y_integral(
  y : Double,
  base : OneFactorCopulaBase,
  density_m : (Double) -> Double raise @base.QlError,
  density_z : (Double) -> Double raise @base.QlError,
  cumulative_z : (Double) -> Double raise @base.QlError,
  cumulative_m : (Double) -> Double raise @base.QlError,
) -> Double raise @base.QlError {
  let correlation = @quotes.Quote::value(base.correlation_handle().get())
  if correlation == 0.0 {
    return cumulative_z(y)
  }
  if correlation == 1.0 {
    return cumulative_m(y)
  }
  let minimum = -10.0
  let maximum = 10.0
  let steps = 400
  let delta = (maximum - minimum) / steps.to_double()
  let mut cumulated = 0.0
  if correlation < 0.5 {
    let mut m = minimum + delta / 2.0
    while m < maximum {
      let mut z = minimum + delta / 2.0
      let upper = (y - correlation.sqrt() * m) / (1.0 - correlation).sqrt()
      while z < upper {
        cumulated += density_m(m) * density_z(z)
        z += delta
      }
      m += delta
    }
  } else {
    let mut z = minimum + delta / 2.0
    while z < maximum {
      let mut m = minimum + delta / 2.0
      let upper = (y - (1.0 - correlation).sqrt() * z) / correlation.sqrt()
      while m < upper {
        cumulated += density_m(m) * density_z(z)
        m += delta
      }
      z += delta
    }
  }
  cumulated * delta * delta
}
