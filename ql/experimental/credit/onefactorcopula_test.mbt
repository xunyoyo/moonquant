///|
priv struct UniformFactorCopula {
  base_ : @credit.OneFactorCopulaBase
  calculations : Ref[Int32]
}

///|
impl @observe.Observable for UniformFactorCopula with fn node(self) {
  self.base_.base().node()
}

///|
impl @observe.LazyObjectBehavior for UniformFactorCopula with fn base(self) {
  self.base_.base()
}

///|
impl @observe.LazyObjectBehavior for UniformFactorCopula with fn perform_calculations(
  self,
) raise {
  self.calculations.val += 1
  self.base_.set_cumulative_y_table([-1.0, 1.0], [0.0, 1.0])
}

///|
impl @credit.OneFactorCopula for UniformFactorCopula with fn copula_base(self) {
  self.base_
}

///|
impl @credit.OneFactorCopula for UniformFactorCopula with fn density(_, _) raise @base.QlError {
  0.5
}

///|
impl @credit.OneFactorCopula for UniformFactorCopula with fn cumulative_z(_, z) raise @base.QlError {
  ((z + 1.0) / 2.0).max(0.0).min(1.0)
}

///|
test "Copula interpolates and integrates conditional loss densities" {
  let quote = @quotes.SimpleQuote::new(Some(0.0))
  let handle = @quotes.quote_handle(quote)
  let calculations = Ref(0)
  let copula : &@credit.OneFactorCopula = UniformFactorCopula::{
    base_: @credit.OneFactorCopulaBase::new(
      handle,
      minimum=-1.0,
      maximum=1.0,
      integration_steps=2,
    ),
    calculations,
  }
  assert_eq(copula.cumulative_y(-2.0), 0.0)
  assert_eq(copula.cumulative_y(0.0), 0.5)
  assert_eq(copula.cumulative_y(2.0), 1.0)
  assert_eq(copula.inverse_cumulative_y(0.25), -0.5)
  assert_eq(copula.integral(0.25), 0.25)
  let distribution = copula.integral_distribution(
    (nominals, conditional) => {
      let distribution = @credit.Distribution::new(
        size=2,
        xmin=0.0,
        xmax=nominals[0],
      )
      distribution.add_density(0, 1.0 - conditional[0])
      distribution.add_density(1, conditional[0])
      distribution
    },
    [2.0],
    [0.25],
    buckets=2,
    maximum=2.0,
  )
  assert_eq(distribution.density(0), 0.75)
  assert_eq(distribution.density(1), 0.25)
  assert_eq(calculations.val, 1)
  quote.set_value(0.36)
  assert_eq(copula.correlation(), 0.36)
  assert_eq(calculations.val, 2)
}
