// Ported from QuantLib v1.44 ql/experimental/credit/homogeneouspooldef.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Roland Lichters
// Copyright (C) 2009, 2014 Jose Aparicio

///|
/// Shared state and protected algorithms for homogeneous pool model extensions.
pub struct HomogeneousPoolLossModelBase[P] {
  priv loss_base : DefaultLossModelBase
  priv copula : ConstantLossLatentmodel[P]
  priv mut n_buckets : Int32
  priv maximum : Double
  priv minimum : Double
  priv n_steps : Int32
  priv delta : Double
  priv mut attach : Double
  priv mut detach : Double
  priv mut notional : Double
  priv mut attach_amount : Double
  priv mut detach_amount : Double
  priv mut notionals : Array[Double]
}

///|
pub fn[P : @experimental_math.LatentCopula] HomogeneousPoolLossModelBase::new(
  copula : ConstantLossLatentmodel[P],
  n_buckets : Int32,
  maximum~ : Double = 5.0,
  minimum~ : Double = -5.0,
  n_steps~ : Int32 = 50,
) -> Self[P] raise @base.QlError {
  @base.ql_require(
    copula.default_latent_model().latent_model().num_factors() == 1,
    "Inhomogeneous model not implemented for multifactor",
  )
  {
    loss_base: DefaultLossModelBase::new(),
    copula,
    n_buckets,
    maximum,
    minimum,
    n_steps,
    delta: (maximum - minimum) / n_steps.to_double(),
    attach: 0.0,
    detach: 0.0,
    notional: 0.0,
    attach_amount: 0.0,
    detach_amount: 0.0,
    notionals: [],
  }
}

///|
pub fn[P] HomogeneousPoolLossModelBase::default_loss_model_base(
  self : Self[P],
) -> DefaultLossModelBase {
  self.loss_base
}

///|
/// C++ protected loss latent model.
pub fn[P] HomogeneousPoolLossModelBase::copula(
  self : Self[P],
) -> ConstantLossLatentmodel[P] {
  self.copula
}

///|
/// C++ protected number of loss buckets.
pub fn[P] HomogeneousPoolLossModelBase::buckets(self : Self[P]) -> Int32 {
  self.n_buckets
}

///|
pub fn[P] HomogeneousPoolLossModelBase::set_buckets(
  self : Self[P],
  buckets : Int32,
) -> Unit {
  self.n_buckets = buckets
}

///|
/// C++ protected cached attachment fraction.
pub fn[P] HomogeneousPoolLossModelBase::attachment(self : Self[P]) -> Double {
  self.attach
}

///|
/// C++ protected cached detachment fraction.
pub fn[P] HomogeneousPoolLossModelBase::detachment(self : Self[P]) -> Double {
  self.detach
}

///|
/// C++ protected cached remaining notional.
pub fn[P] HomogeneousPoolLossModelBase::notional(self : Self[P]) -> Double {
  self.notional
}

///|
/// C++ protected cached attachment amount.
pub fn[P] HomogeneousPoolLossModelBase::attachment_amount(
  self : Self[P],
) -> Double {
  self.attach_amount
}

///|
/// C++ protected cached detachment amount.
pub fn[P] HomogeneousPoolLossModelBase::detachment_amount(
  self : Self[P],
) -> Double {
  self.detach_amount
}

///|
/// C++ protected cached notionals, returned by value.
pub fn[P] HomogeneousPoolLossModelBase::notionals(
  self : Self[P],
) -> Array[Double] {
  self.notionals.copy()
}

///|
pub fn[P] HomogeneousPoolLossModelBase::set_notionals(
  self : Self[P],
  notionals : ArrayView[Double],
) -> Unit {
  self.notionals = notionals.to_owned()
}

///|
pub fn[P] HomogeneousPoolLossModelBase::set_notional(
  self : Self[P],
  notional : Double,
) -> Unit {
  self.notional = notional
}

///|
pub fn[P] HomogeneousPoolLossModelBase::set_tranche_ratios(
  self : Self[P],
  attachment : Double,
  detachment : Double,
) -> Unit {
  self.attach = attachment
  self.detach = detachment
}

///|
pub fn[P] HomogeneousPoolLossModelBase::set_tranche_amounts(
  self : Self[P],
  attachment : Double,
  detachment : Double,
) -> Unit {
  self.attach_amount = attachment
  self.detach_amount = detachment
}

///|
pub fn[P : @experimental_math.LatentCopula] HomogeneousPoolLossModelBase::reset_model(
  self : Self[P],
) -> Unit raise @base.QlError {
  let basket = self.loss_base.basket()
  let remaining_notional = basket.remainingNotional()
  self.attach = (basket.remainingAttachmentAmount() / remaining_notional).min(
    1.0,
  )
  self.detach = (basket.remainingDetachmentAmount() / remaining_notional).min(
    1.0,
  )
  self.notional = remaining_notional
  self.notionals = basket.remainingNotionals()
  self.attach_amount = basket.remainingAttachmentAmount()
  self.detach_amount = basket.remainingDetachmentAmount()
  self.copula.resetBasket(basket)
}

///|
/// C++ protected loss distribution algorithm.
pub fn[P : @experimental_math.LatentCopula] HomogeneousPoolLossModelBase::loss_distribution(
  self : Self[P],
  date : @time.Date,
) -> Distribution raise @base.QlError {
  let basket = self.loss_base.basket()
  let recoveries = self.copula.recoveries()
  // K0078: C++ multiplies recoveries by notionals using an unchecked range.
  @base.ql_require(
    recoveries.length() == self.notionals.length(),
    "HomogeneousPoolLossModelBase::loss_distribution: recovery count \{recoveries.length()} differs from cached live notional count \{self.notionals.length()} at \{date}",
  )
  @base.ql_require(
    self.notionals.length() > 0,
    "HomogeneousPoolLossModelBase::loss_distribution: no live names at \{date}",
  )
  let lgds = []
  for i in 0..<recoveries.length() {
    lgds.push((1.0 - recoveries[i]) * self.notionals[i])
  }
  let probabilities = basket.remainingProbabilities(date)
  @base.ql_require(
    probabilities.length() == self.notionals.length(),
    "HomogeneousPoolLossModelBase::loss_distribution: default probability count \{probabilities.length()} differs from cached live notional count \{self.notionals.length()} at \{date}",
  )
  let latent = self.copula.default_latent_model()
  let copula = @experimental_math.LatentModelBehavior::copula(latent)
  let inverse_probabilities = []
  for i in 0..<probabilities.length() {
    inverse_probabilities.push(latent.inverse_cumulative_y(probabilities[i], i))
  }
  let distribution = Distribution::new(
    size=self.n_buckets,
    xmin=0.0,
    xmax=self.detach_amount,
  )
  let factors = [self.minimum + self.delta / 2.0]
  let bucketer = LossDistHomogeneous::new(self.n_buckets, self.detach_amount)
  for _ in 0..<self.n_steps {
    let conditional_probabilities = []
    for i in 0..<self.notionals.length() {
      conditional_probabilities.push(
        latent.conditionalDefaultProbabilityInvP(
          inverse_probabilities[i],
          i,
          factors[:],
        ),
      )
    }
    let bucket_distribution = bucketer.call(
      lgds[:],
      conditional_probabilities[:],
    )
    let density_mass = self.delta * copula.density(factors[:])
    for bucket in 0..<self.n_buckets {
      distribution.add_density(
        bucket,
        bucket_distribution.density(bucket) * density_mass,
      )
    }
    factors[0] += self.delta
  }
  distribution
}

///|
pub struct HomogeneousPoolLossModel[P] {
  priv base : HomogeneousPoolLossModelBase[P]
}

///|
pub type HomogGaussPoolLossModel = HomogeneousPoolLossModel[
  @experimental_math.GaussianCopulaPolicy,
]

///|
pub type HomogTPoolLossModel = HomogeneousPoolLossModel[
  @experimental_math.TCopulaPolicy,
]

///|
pub fn[P : @experimental_math.LatentCopula] HomogeneousPoolLossModel::new(
  copula : ConstantLossLatentmodel[P],
  n_buckets : Int32,
  maximum~ : Double = 5.0,
  minimum~ : Double = -5.0,
  n_steps~ : Int32 = 50,
) -> Self[P] raise @base.QlError {
  HomogeneousPoolLossModelBase::new(
    copula,
    n_buckets,
    maximum~,
    minimum~,
    n_steps~,
  ).as_model()
}

///|
/// Construct the model view of state owned by a downstream extension.
pub fn[P] HomogeneousPoolLossModelBase::as_model(
  self : Self[P],
) -> HomogeneousPoolLossModel[P] {
  { base: self, }
}

///|
pub fn[P : @experimental_math.LatentCopula] HomogeneousPoolLossModel::loss_distribution(
  self : Self[P],
  date : @time.Date,
) -> Distribution raise @base.QlError {
  self.base.loss_distribution(date)
}

///|
pub fn[P : @experimental_math.LatentCopula] HomogeneousPoolLossModel::expectedTrancheLoss(
  self : Self[P],
  date : @time.Date,
) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise {
    self.base
    .loss_distribution(date)
    .cumulative_excess_probability(
      self.base.attach_amount,
      self.base.detach_amount,
    )
  })
}

///|
pub fn[P : @experimental_math.LatentCopula] HomogeneousPoolLossModel::percentile(
  self : Self[P],
  date : @time.Date,
  percentile : Double,
) -> Double raise @base.QlError {
  let portfolio_loss = @base.ql_wrap(fn() raise {
    self.base.loss_distribution(date).confidence_level(percentile)
  })
  (portfolio_loss - self.base.attach_amount)
  .max(0.0)
  .min(self.base.detach_amount - self.base.attach_amount)
}

///|
pub fn[P : @experimental_math.LatentCopula] HomogeneousPoolLossModel::expectedShortfall(
  self : Self[P],
  date : @time.Date,
  percentile : Double,
) -> Double raise @base.QlError {
  let distribution = @base.ql_wrap(fn() raise {
    self.base.loss_distribution(date)
  })
  distribution.tranche(self.base.attach_amount, self.base.detach_amount)
  distribution.expected_shortfall(percentile)
}

///|
pub impl[P : @experimental_math.LatentCopula] @observe.Observable for HomogeneousPoolLossModel[
  P,
] with fn node(self) {
  self.base.loss_base.node()
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for HomogeneousPoolLossModel[
  P,
] with fn default_loss_model_base(self) {
  self.base.loss_base
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for HomogeneousPoolLossModel[
  P,
] with fn reset_model(self) raise @base.QlError {
  self.base.reset_model()
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for HomogeneousPoolLossModel[
  P,
] with fn expectedTrancheLoss(self, date) raise @base.QlError {
  self.expectedTrancheLoss(date)
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for HomogeneousPoolLossModel[
  P,
] with fn percentile(self, date, percentile) raise @base.QlError {
  self.percentile(date, percentile)
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for HomogeneousPoolLossModel[
  P,
] with fn expectedShortfall(self, date, percentile) raise @base.QlError {
  self.expectedShortfall(date, percentile)
}
