// Ported from QuantLib v1.44 ql/experimental/credit/recursivelossmodel.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009, 2014 Jose Aparicio

///|
/// Recursive heterogeneous-pool tranche loss model.
pub struct RecursiveLossModelBase[P] {
  priv loss_base : DefaultLossModelBase
  /// C++ protected copula_ member.
  copula : ConstantLossLatentmodel[P]
  priv n_buckets : Int32
  priv mut loss_unit : Double
  priv mut attachment_amount : Double
  priv mut detachment_amount : Double
  priv mut notional : Double
  priv mut remaining_basket_size : Int32
  priv mut notionals : Array[Double]
  priv weights : Array[Double]
}

///|
pub struct RecursiveLossModel[P] {
  priv base : RecursiveLossModelBase[P]
}

///|
pub type RecursiveGaussLossModel = RecursiveLossModel[
  @experimental_math.GaussianCopulaPolicy,
]

///|
pub fn[P : @experimental_math.LatentCopula] RecursiveLossModel::new(
  copula : ConstantLossLatentmodel[P],
  n_buckets~ : Int32 = 1,
) -> Self[P] {
  { base: RecursiveLossModelBase::new(copula, n_buckets), }
}

///|
pub fn[P] RecursiveLossModelBase::copula(
  self : Self[P],
) -> ConstantLossLatentmodel[P] {
  self.copula
}

///|
pub fn[P : @experimental_math.LatentCopula] RecursiveLossModelBase::new(
  copula : ConstantLossLatentmodel[P],
  n_buckets : Int32,
) -> Self[P] {
  {
    loss_base: DefaultLossModelBase::new(),
    copula,
    n_buckets,
    loss_unit: 0.0,
    attachment_amount: 0.0,
    detachment_amount: 0.0,
    notional: 0.0,
    remaining_basket_size: 0,
    notionals: [],
    weights: [],
  }
}

///|
pub fn[P] RecursiveLossModelBase::as_model(
  self : Self[P],
) -> RecursiveLossModel[P] {
  { base: self, }
}

///|
/// C++ protected resetModel hook, exposed for model extensions.
pub fn[P : @experimental_math.LatentCopula] RecursiveLossModelBase::reset_model(
  self : Self[P],
) -> Unit raise @base.QlError {
  let basket = self.loss_base.basket()
  self.notionals = basket.remainingNotionals()
  self.notional = basket.remainingNotional()
  self.attachment_amount = basket.remainingAttachmentAmount()
  self.detachment_amount = basket.remainingDetachmentAmount()
  self.remaining_basket_size = self.notionals.length()
  self.copula.resetBasket(basket)

  let lgds = []
  for i in 0..<self.remaining_basket_size {
    let recovery = self.copula.recoveries().get(i)
    guard recovery is Some(value) else {
      return @base.ql_fail(
        "RecursiveLossModel::resetModel: recovery index out of range.",
      )
    }
    lgds.push(self.notionals[i] * (1.0 - value))
  }

  let positive_lgd = lgds.filter(value => value != 0.0)
  @base.ql_require(
    positive_lgd.length() > 0,
    "RecursiveLossModel::resetModel: no positive loss amounts.",
  )
  @base.ql_require(
    self.n_buckets > 0,
    "RecursiveLossModel::resetModel: bucket count must be positive.",
  )
  let mut minimum_lgd = positive_lgd[0]
  for value in positive_lgd {
    minimum_lgd = minimum_lgd.min(value)
  }
  self.loss_unit = minimum_lgd / self.n_buckets.to_double()
  // v1.44 appends to wk_ without clearing it on basket reset.
  for value in lgds {
    self.weights.push(@core_math.floor(value / self.loss_unit + 0.5))
  }
}

///|
fn[P : @experimental_math.LatentCopula] RecursiveLossModel::loss_base(
  self : Self[P],
) -> DefaultLossModelBase {
  self.base.loss_base
}

///|
pub fn[P : @experimental_math.LatentCopula] RecursiveLossModel::lossProbability(
  self : Self[P],
  date : @time.Date,
) -> Array[Double] raise @base.QlError {
  let probabilities = self.loss_base().basket().remainingProbabilities(date)
  BinomialLossLatentModel::integrated_expected_value_v(self.base.copula, factors => {
    self.conditional_loss_prob(probabilities, factors)
  })
}

///|
fn[P : @experimental_math.LatentCopula] RecursiveLossModel::conditional_loss_prob(
  self : Self[P],
  probabilities : Array[Double],
  market_factors : Array[Double],
) -> Array[Double] raise @base.QlError {
  let distribution = self.conditional_loss_distribution(
    probabilities, market_factors,
  )
  distribution.values().to_array()
}

///|
fn[P : @experimental_math.LatentCopula] RecursiveLossModel::conditional_loss_distribution(
  self : Self[P],
  probabilities : Array[Double],
  market_factors : Array[Double],
) -> @sorted_map.SortedMap[Double, Double] raise @base.QlError {
  let mut distribution : @sorted_map.SortedMap[Double, Double] = @sorted_map.SortedMap::new()
  distribution.set(0.0, 1.0)
  for i in 0..<self.base.remaining_basket_size {
    let probability = self.base.copula.conditionalDefaultProbability(
      probabilities[i],
      i,
      market_factors,
    )
    let next : @sorted_map.SortedMap[Double, Double] = @sorted_map.SortedMap::new()
    for (loss, mass) in distribution.iter() {
      next.set(
        loss,
        next.get_or_default(loss, 0.0) + mass * (1.0 - probability),
      )
      let default_loss = loss + self.base.weights[i]
      next.set(
        default_loss,
        next.get_or_default(default_loss, 0.0) + mass * probability,
      )
    }
    distribution = next
  }
  distribution
}

///|
pub fn[P : @experimental_math.LatentCopula] RecursiveLossModel::expectedTrancheLoss(
  self : Self[P],
  date : @time.Date,
) -> Double raise @base.QlError {
  let probabilities = self.loss_base().basket().remainingProbabilities(date)
  let inverse_probabilities = []
  for i in 0..<probabilities.length() {
    inverse_probabilities.push(
      self.base.copula
      .default_latent_model()
      .inverse_cumulative_y(probabilities[i], i),
    )
  }
  BinomialLossLatentModel::integrated_expected_value(self.base.copula, factors => {
    self.expected_conditional_loss(inverse_probabilities, factors)
  })
}

///|
fn[P : @experimental_math.LatentCopula] RecursiveLossModel::expected_conditional_loss(
  self : Self[P],
  inverse_probabilities : Array[Double],
  market_factors : Array[Double],
) -> Double raise @base.QlError {
  let distribution = self.conditional_loss_distribution_inv_p(
    inverse_probabilities, market_factors,
  )
  let mut expected_loss = 0.0
  for (loss_units, probability) in distribution.iter() {
    let loss = loss_units * self.base.loss_unit
    let tranche_loss = (loss - self.base.attachment_amount)
      .max(0.0)
      .min(self.base.detachment_amount - self.base.attachment_amount)
    expected_loss += tranche_loss * probability
  }
  expected_loss
}

///|
fn[P : @experimental_math.LatentCopula] RecursiveLossModel::conditional_loss_distribution_inv_p(
  self : Self[P],
  inverse_probabilities : Array[Double],
  market_factors : Array[Double],
) -> @sorted_map.SortedMap[Double, Double] raise @base.QlError {
  let mut distribution : @sorted_map.SortedMap[Double, Double] = @sorted_map.SortedMap::new()
  distribution.set(0.0, 1.0)
  for i in 0..<self.base.remaining_basket_size {
    let probability = self.base.copula.conditionalDefaultProbabilityInvP(
      inverse_probabilities[i],
      i,
      market_factors,
    )
    let next : @sorted_map.SortedMap[Double, Double] = @sorted_map.SortedMap::new()
    for (loss, mass) in distribution.iter() {
      next.set(
        loss,
        next.get_or_default(loss, 0.0) + mass * (1.0 - probability),
      )
      let default_loss = loss + self.base.weights[i]
      next.set(
        default_loss,
        next.get_or_default(default_loss, 0.0) + mass * probability,
      )
    }
    distribution = next
  }
  distribution
}

///|
pub fn[P : @experimental_math.LatentCopula] RecursiveLossModel::lossDistribution(
  self : Self[P],
  date : @time.Date,
) -> @sorted_map.SortedMap[Double, Double] raise @base.QlError {
  let probabilities = self.lossProbability(date)
  let distribution = @sorted_map.SortedMap::new()
  let mut cumulative = 0.0
  for i in 0..<probabilities.length() {
    // Preserve v1.44's insertion of the cumulative probability before adding
    // the current bucket's mass.
    distribution.set(
      i.to_double() * self.base.loss_unit,
      cumulative + probabilities[i],
    )
    cumulative += probabilities[i]
  }
  distribution
}

///|
pub fn[P : @experimental_math.LatentCopula] RecursiveLossModel::percentile(
  self : Self[P],
  date : @time.Date,
  percentile : Double,
) -> Double raise @base.QlError {
  let distribution = self.lossDistribution(date)
  let entries = distribution.iter().to_array()
  @base.ql_require(
    entries.length() > 0,
    "RecursiveLossModel::percentile: empty loss distribution.",
  )
  if entries[0].1 >= 1.0 {
    return entries[0].0
  }
  if entries.length() == 1 {
    return entries[0].0
  }
  // Keep the v1.44 endpoint behavior, which returns the cumulative value.
  if percentile == 1.0 {
    return entries[entries.length() - 1].1
  }
  if percentile == 0.0 {
    return entries[0].1
  }
  let mut upper = 0
  while upper < entries.length() && entries[upper].1 <= percentile {
    upper += 1
  }
  // K0078: v1.44 advances the CDF iterator in the loop condition, then
  // dereferences end() if the requested percentile exceeds the final point.
  @base.ql_require(
    upper < entries.length(),
    "RecursiveLossModel::percentile: recursivelossmodel.hpp:246 dereferences the CDF end iterator.",
  )
  // K0078: v1.44 decrements the CDF iterator after the search. A search that
  // stops at begin() is undefined behavior, so report the source location.
  @base.ql_require(
    upper > 0,
    "RecursiveLossModel::percentile: recursivelossmodel.hpp:250 decrements the CDF iterator before begin.",
  )
  let lower = upper - 1
  let upper_probability = entries[upper].1
  let upper_loss = entries[upper].0
  let lower_probability = entries[lower].1
  let lower_loss = entries[lower].0
  let portfolio_loss = upper_loss -
    (upper_loss - lower_loss) *
    (upper_probability - percentile) /
    (upper_probability - lower_probability)
  (portfolio_loss - self.base.attachment_amount)
  .max(0.0)
  .min(self.base.detachment_amount - self.base.attachment_amount)
}

///|
pub fn[P : @experimental_math.LatentCopula] RecursiveLossModel::expectedShortfall(
  self : Self[P],
  date : @time.Date,
  percentile : Double,
) -> Double raise @base.QlError {
  match @observe.Settings::current().evaluation_date() {
    Some(evaluation_date) if date == evaluation_date => return 0.0
    _ => ()
  }
  let entries = self.lossDistribution(date).iter().to_array()
  let mut next_index = 0
  while next_index < entries.length() && entries[next_index].1 < percentile {
    next_index += 1
  }
  if next_index == entries.length() {
    return 0.0
  }
  // K0078: v1.44 decrements the CDF iterator unconditionally. Its begin() case
  // is undefined, so report the source location.
  @base.ql_require(
    next_index > 0,
    "RecursiveLossModel::expectedShortfall: recursivelossmodel.hpp:271 decrements the CDF iterator before begin.",
  )
  let mut index = next_index - 1
  let mut loss_next = tranche_loss(self.base, entries[next_index].0)
  let loss_here = tranche_loss(self.base, entries[index].0)
  let value = loss_next -
    (entries[next_index].1 - percentile) *
    (loss_next - loss_here) /
    (entries[next_index].1 - entries[index].1)
  let mut sum = (entries[next_index].1 - percentile) * (loss_next + value) * 0.5
  index += 1
  next_index += 1
  // K0078: the v1.44 do-while body dereferences itNxt before testing end().
  @base.ql_require(
    next_index < entries.length(),
    "RecursiveLossModel::expectedShortfall: recursivelossmodel.hpp:287 dereferences the CDF end iterator.",
  )
  while next_index < entries.length() {
    loss_next = tranche_loss(self.base, entries[next_index].0)
    let current_loss = tranche_loss(self.base, entries[index].0)
    sum += 0.5 *
      (current_loss + loss_next) *
      (entries[next_index].1 - entries[index].1)
    index += 1
    next_index += 1
  }
  sum / (1.0 - percentile)
}

///|
fn[P] tranche_loss(base : RecursiveLossModelBase[P], loss : Double) -> Double {
  (loss - base.attachment_amount)
  .max(0.0)
  .min(base.detachment_amount - base.attachment_amount)
}

///|
pub impl[P : @experimental_math.LatentCopula] @observe.Observable for RecursiveLossModel[
  P,
] with fn node(self) {
  self.base.loss_base.node()
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for RecursiveLossModel[
  P,
] with fn default_loss_model_base(self) {
  self.base.loss_base
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for RecursiveLossModel[
  P,
] with fn reset_model(self) raise @base.QlError {
  self.base.reset_model()
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for RecursiveLossModel[
  P,
] with fn expectedTrancheLoss(self, date) raise @base.QlError {
  self.expectedTrancheLoss(date)
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for RecursiveLossModel[
  P,
] with fn lossDistribution(self, date) raise @base.QlError {
  self.lossDistribution(date)
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for RecursiveLossModel[
  P,
] with fn percentile(self, date, percentile) raise @base.QlError {
  self.percentile(date, percentile)
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for RecursiveLossModel[
  P,
] with fn expectedShortfall(self, date, percentile) raise @base.QlError {
  self.expectedShortfall(date, percentile)
}
