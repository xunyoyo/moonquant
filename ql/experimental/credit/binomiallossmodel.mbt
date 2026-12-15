// Ported from QuantLib v1.44 ql/experimental/credit/binomiallossmodel.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Jose Aparicio

///|
/// Conditional adjusted-binomial approximation to a basket loss distribution.
pub struct BinomialLossModelBase[L] {
  priv loss_base : DefaultLossModelBase
  copula : L
  priv mut attachment_amount : Double
  priv mut detachment_amount : Double
}

///|
/// C++ protected attachment amount, exposed for downstream model extensions.
pub fn[L] BinomialLossModelBase::attachment_amount(self : Self[L]) -> Double {
  self.attachment_amount
}

///|
/// C++ protected detachment amount, exposed for downstream model extensions.
pub fn[L] BinomialLossModelBase::detachment_amount(self : Self[L]) -> Double {
  self.detachment_amount
}

///|
pub fn[L] BinomialLossModelBase::set_tranche_amounts(
  self : Self[L],
  attachment : Double,
  detachment : Double,
) -> Unit {
  self.attachment_amount = attachment
  self.detachment_amount = detachment
}

///|
/// Duck-typed contract for the loss latent model accepted by QuantLib's
/// BinomialLossModel template.
pub(open) trait BinomialLossLatentModel: @observe.Observable {
  fn reset_basket(Self, Basket) -> Unit raise @base.QlError
  fn conditional_recovery(Self, @time.Date, Int32, ArrayView[Double]) -> Double raise @base.QlError
  fn conditional_default_probability_inv_p(
    Self,
    Double,
    Int32,
    ArrayView[Double],
  ) -> Double raise @base.QlError
  fn inverse_cumulative_y(Self, Double, Int32) -> Double raise @base.QlError
  fn integrated_expected_value(Self, (Array[Double]) -> Double raise) -> Double raise @base.QlError
  fn integrated_expected_value_v(Self, (Array[Double]) -> Array[Double] raise) -> Array[
    Double,
  ] raise @base.QlError
}

///|
pub impl[P : @experimental_math.LatentCopula] BinomialLossLatentModel for ConstantLossLatentmodel[
  P,
] with fn reset_basket(self, basket) raise @base.QlError {
  self.resetBasket(basket)
}

///|
pub impl[P : @experimental_math.LatentCopula] BinomialLossLatentModel for ConstantLossLatentmodel[
  P,
] with fn conditional_recovery(self, date, name, factors) raise @base.QlError {
  self.conditionalRecovery(date, name, factors)
}

///|
pub impl[P : @experimental_math.LatentCopula] BinomialLossLatentModel for ConstantLossLatentmodel[
  P,
] with fn conditional_default_probability_inv_p(
  self,
  inverse_probability,
  name,
  factors,
) raise @base.QlError {
  self.conditionalDefaultProbabilityInvP(inverse_probability, name, factors)
}

///|
pub impl[P : @experimental_math.LatentCopula] BinomialLossLatentModel for ConstantLossLatentmodel[
  P,
] with fn inverse_cumulative_y(self, probability, name) raise @base.QlError {
  self.default_latent_model().inverse_cumulative_y(probability, name)
}

///|
pub impl[P : @experimental_math.LatentCopula] BinomialLossLatentModel for ConstantLossLatentmodel[
  P,
] with fn integrated_expected_value(self, f) raise @base.QlError {
  @base.ql_wrap(fn() raise {
    self.default_latent_model().integrated_expected_value(f)
  })
}

///|
pub impl[P : @experimental_math.LatentCopula] BinomialLossLatentModel for ConstantLossLatentmodel[
  P,
] with fn integrated_expected_value_v(self, f) raise @base.QlError {
  @base.ql_wrap(fn() raise {
    self.default_latent_model().latent_model().integrated_expected_value_v(f)
  })
}

///|
pub struct BinomialLossModel[L] {
  priv base : BinomialLossModelBase[L]
}

///|
pub type GaussianBinomialLossModel = BinomialLossModel[GaussianConstantLossLM]

///|
pub type TBinomialLossModel = BinomialLossModel[TConstantLossLM]

///|
pub fn[L : BinomialLossLatentModel] BinomialLossModel::new(
  copula : L,
) -> Self[L] {
  BinomialLossModelBase::new(copula).as_model()
}

///|
/// A downstream model keeps this state to use the C++ protected members.
pub fn[L : BinomialLossLatentModel] BinomialLossModelBase::new(
  copula : L,
) -> Self[L] {
  {
    loss_base: DefaultLossModelBase::new(),
    copula,
    attachment_amount: 0.0,
    detachment_amount: 0.0,
  }
}

///|
pub fn[L] BinomialLossModelBase::as_model(
  self : Self[L],
) -> BinomialLossModel[L] {
  { base: self, }
}

///|
/// C++ protected conditional LGDs for names live on the evaluation date.
pub fn[L : BinomialLossLatentModel] BinomialLossModel::expConditionalLgd(
  self : Self[L],
  date : @time.Date,
  market_factors : ArrayView[Double],
) -> Array[Double] raise @base.QlError {
  let fractions = []
  for name in self.base.loss_base.basket().liveList() {
    fractions.push(
      1.0 -
      BinomialLossLatentModel::conditional_recovery(
        self.base.copula,
        date,
        name,
        market_factors,
      ),
    )
  }
  fractions
}

///|
/// C++ protected conditional loss distribution helper.
pub fn[L : BinomialLossLatentModel] BinomialLossModel::lossProbability(
  self : Self[L],
  date : @time.Date,
  notionals : ArrayView[Double],
  inverse_probabilities : ArrayView[Double],
  market_factors : ArrayView[Double],
) -> Array[Double] raise @base.QlError {
  let basket_size = self.base.loss_base.basket().remainingSize()
  // K0078: the C++ code indexes query-date notionals with the evaluation-date size.
  @base.ql_require(
    basket_size > 0,
    "BinomialLossModel::loss_probability: no names remain at the evaluation date",
  )
  @base.ql_require(
    notionals.length() >= basket_size,
    "BinomialLossModel::loss_probability: too few notionals for the live names",
  )
  @base.ql_require(
    inverse_probabilities.length() >= basket_size,
    "BinomialLossModel::loss_probability: too few inverse probabilities for the live names",
  )
  let lgd_volumes = self.expConditionalLgd(date, market_factors)
  for i in 0..<basket_size {
    lgd_volumes[i] *= notionals[i]
  }
  let mut total_lgd = 0.0
  for value in lgd_volumes {
    total_lgd += value
  }
  let average_lgd = total_lgd / basket_size.to_double()
  let conditional_probabilities = []
  for i in 0..<basket_size {
    conditional_probabilities.push(
      BinomialLossLatentModel::conditional_default_probability_inv_p(
        self.base.copula,
        inverse_probabilities[i],
        i,
        market_factors,
      ),
    )
  }
  let average_probability = if average_lgd <= @base.QL_EPSILON {
    0.0
  } else {
    let mut weighted = 0.0
    for i in 0..<basket_size {
      weighted += conditional_probabilities[i] * lgd_volumes[i]
    }
    weighted / (average_lgd * basket_size.to_double())
  }
  let mean = average_probability * basket_size.to_double()
  let floor_value = @core_math.floor(mean)
  let floor_mean = if floor_value < (basket_size - 1).to_double() {
    floor_value
  } else {
    (basket_size - 1).to_double()
  }
  let ceil_mean = floor_mean + 1.0
  let binomial_variance = average_probability *
    (1.0 - average_probability) /
    basket_size.to_double()
  let mut variance = 0.0
  for i in 0..<basket_size {
    let q = conditional_probabilities[i]
    let lgd = lgd_volumes[i]
    variance += q * (1.0 - q) * (lgd * lgd)
  }
  variance = if average_lgd <= @base.QL_EPSILON {
    0.0
  } else {
    variance /
    (
      basket_size.to_double() *
      basket_size.to_double() *
      average_lgd *
      average_lgd
    )
  }
  let sum_averages = -((ceil_mean - mean) * (ceil_mean - mean)) -
    ((floor_mean - mean) * (floor_mean - mean) - ceil_mean * ceil_mean) *
    (ceil_mean - mean)
  let alpha = (variance * basket_size.to_double() + sum_averages) /
    (binomial_variance * basket_size.to_double() + sum_averages)
  let density = Array::make(basket_size + 1, 0.0)
  if average_probability >= 1.0 - @base.QL_EPSILON {
    density[basket_size] = 1.0
  } else if average_probability <= @base.QL_EPSILON {
    density[0] = 1.0
  } else {
    @base.ql_require(
      floor_mean >= 0.0 && ceil_mean <= basket_size.to_double(),
      "BinomialLossModel::lossProbability: adjusted-binomial density index out of range",
    )
    let ratio = average_probability / (1.0 - average_probability)
    density[0] = @core_math.pow(
      1.0 - average_probability,
      basket_size.to_double(),
    )
    for i in 1..<=basket_size {
      density[i] = density[i - 1] *
        ratio *
        (basket_size - i + 1).to_double() /
        i.to_double()
    }
    for i in 0..<=basket_size {
      density[i] *= alpha
    }
    let epsilon = (1.0 - alpha) * (ceil_mean - mean)
    let epsilon_plus = 1.0 - alpha - epsilon
    density[floor_mean.to_int()] += epsilon
    density[ceil_mean.to_int()] += epsilon_plus
  }
  density
}

///|
/// C++ protected average loss per credit helper.
pub fn[L : BinomialLossLatentModel] BinomialLossModel::averageLoss(
  self : Self[L],
  date : @time.Date,
  notionals : ArrayView[Double],
  market_factors : ArrayView[Double],
) -> Double raise @base.QlError {
  let lgds = self.expConditionalLgd(date, market_factors)
  @base.ql_require(
    notionals.length() >= lgds.length(),
    "BinomialLossModel::average_loss: too few notionals for the live names",
  )
  let mut total_notional = 0.0
  for notional in notionals {
    total_notional += notional
  }
  let mut total_expected_loss = 0.0
  for i, lgd in lgds {
    total_expected_loss += notionals[i] * lgd
  }
  total_expected_loss / (lgds.length().to_double() * total_notional)
}

///|
/// C++ protected attainable loss points helper.
pub fn[L : BinomialLossLatentModel] BinomialLossModel::lossPoints(
  self : Self[L],
  date : @time.Date,
) -> Array[Double] raise @base.QlError {
  let basket = self.base.loss_base.basket()
  let notionals = basket.remainingNotionals(end_date=date)
  let live_count = basket.remainingSize()
  @base.ql_require(
    notionals.length() >= live_count,
    "BinomialLossModel::loss_points: too few query-date notionals for the live names",
  )
  // As in QuantLib, zero survivors give 0/0 in averageLoss and a single NaN loss point.
  let average_loss_fraction = BinomialLossLatentModel::integrated_expected_value(
    self.base.copula,
    fn(factors) raise { self.averageLoss(date, notionals[:], factors[:]) },
  )
  let size = live_count + 1
  let remaining_notional = basket.remainingNotional(end_date=date)
  let values = []
  for i in 0..<size {
    values.push(i.to_double() * average_loss_fraction * remaining_notional)
  }
  values
}

///|
/// Probabilities for the attainable loss points before tranche clipping.
pub fn[L : BinomialLossLatentModel] BinomialLossModel::expectedDistribution(
  self : Self[L],
  date : @time.Date,
) -> Array[Double] raise @base.QlError {
  let basket = self.base.loss_base.basket()
  let notionals = basket.remainingNotionals(end_date=date)
  let probabilities = basket.remainingProbabilities(date)
  let inverse_probabilities = []
  for i in 0..<probabilities.length() {
    inverse_probabilities.push(
      BinomialLossLatentModel::inverse_cumulative_y(
        self.base.copula,
        probabilities[i],
        i,
      ),
    )
  }
  BinomialLossLatentModel::integrated_expected_value_v(self.base.copula, fn(
    factors,
  ) raise {
    self.lossProbability(
      date,
      notionals[:],
      inverse_probabilities[:],
      factors[:],
    )
  })
}

///|
/// C++ protected cumulative distribution before tranche clipping.
pub fn[L : BinomialLossLatentModel] BinomialLossModel::lossDistribution(
  self : Self[L],
  date : @time.Date,
) -> @sorted_map.SortedMap[Double, Double] raise @base.QlError {
  let points = self.lossPoints(date)
  let values = self.expectedDistribution(date)
  @base.ql_require(
    values.length() >= points.length(),
    "BinomialLossModel::loss_distribution: integrated density count differs from loss point count",
  )
  let result = @sorted_map.SortedMap::new()
  let mut cumulative = 0.0
  for i in 0..<points.length() {
    if result.get(points[i]) is None {
      result.set(points[i], (cumulative + values[i]).min(1.0))
    }
    cumulative += values[i]
  }
  result
}

///|
/// C++ protected expected tranche loss conditional on one market factor.
pub fn[L : BinomialLossLatentModel] BinomialLossModel::condTrancheLoss(
  self : Self[L],
  date : @time.Date,
  loss_values : ArrayView[Double],
  notionals : ArrayView[Double],
  inverse_probabilities : ArrayView[Double],
  market_factors : ArrayView[Double],
) -> Double raise @base.QlError {
  let conditional_probabilities = self.lossProbability(
    date, notionals, inverse_probabilities, market_factors,
  )
  @base.ql_require(
    loss_values.length() <= conditional_probabilities.length(),
    "BinomialLossModel::condTrancheLoss: loss point count differs from probability count",
  )
  let mut total = 0.0
  for i in 0..<loss_values.length() {
    let loss = (loss_values[i] - self.base.attachment_amount)
      .max(0.0)
      .min(self.base.detachment_amount - self.base.attachment_amount)
    total += conditional_probabilities[i] * loss
  }
  total
}

///|
pub fn[L : BinomialLossLatentModel] BinomialLossModel::percentile(
  self : Self[L],
  date : @time.Date,
  percentile : Double,
) -> Double raise @base.QlError {
  self.base.percentile_base(self, date, percentile)
}

///|
/// Reuse the protected percentile formula with the current model's virtual distribution.
pub fn[L] BinomialLossModelBase::percentile_base(
  self : Self[L],
  model : &DefaultLossModel,
  date : @time.Date,
  percentile : Double,
) -> Double raise @base.QlError {
  let distribution = model.lossDistribution(date)
  let entries = distribution.iter().to_array()
  @base.ql_require(entries.length() > 0, "empty loss distribution")
  if entries[0].1 >= percentile {
    return entries[0].0
  }
  if entries.length() == 1 {
    return entries[0].0
  }
  if percentile == 1.0 {
    return entries[entries.length() - 1].0
  }
  if percentile == 0.0 {
    return entries[0].0
  }
  let mut upper = 1
  while upper < entries.length() && entries[upper].1 <= percentile {
    upper += 1
  }
  // K0078: the C++ search can reach end() when the binomial recurrence underflows.
  @base.ql_require(
    upper < entries.length(),
    "BinomialLossModel::percentile: cumulative probability at the last loss point does not reach the requested percentile",
  )
  let low = entries[upper - 1]
  let high = entries[upper]
  let portfolio_loss = high.0 -
    (high.0 - low.0) * (high.1 - percentile) / (high.1 - low.1)
  (portfolio_loss - self.attachment_amount)
  .max(0.0)
  .min(self.detachment_amount - self.attachment_amount)
}

///|
pub fn[L : BinomialLossLatentModel] BinomialLossModel::expectedShortfall(
  self : Self[L],
  date : @time.Date,
  percentile : Double,
) -> Double raise @base.QlError {
  self.base.expected_shortfall_base(self, date, percentile)
}

///|
/// Reuse the protected shortfall formula with the current model's virtual distribution.
pub fn[L] BinomialLossModelBase::expected_shortfall_base(
  self : Self[L],
  model : &DefaultLossModel,
  date : @time.Date,
  percentile : Double,
) -> Double raise @base.QlError {
  if @observe.Settings::current().evaluation_date() is Some(today) &&
    date == today {
    return 0.0
  }
  let entries = model.lossDistribution(date).iter().to_array()
  let mut next = 0
  while next < entries.length() && entries[next].1 < percentile {
    next += 1
  }
  @base.ql_require(
    next > 0 && next < entries.length(),
    "BinomialLossModel::expectedShortfall: percentile lacks a pair of surrounding loss points",
  )
  // K0078: the first iteration of the C++ do-while dereferences end() here.
  @base.ql_require(
    next < entries.length() - 1,
    "BinomialLossModel::expectedShortfall: integration would advance beyond the last loss point",
  )
  let mut next_index = next
  let mut current_index = next - 1
  let clip = fn(loss : Double) {
    (loss - self.attachment_amount)
    .max(0.0)
    .min(self.detachment_amount - self.attachment_amount)
  }
  let next_loss = clip(entries[next_index].0)
  let current_loss = clip(entries[current_index].0)
  let interpolated = next_loss -
    (entries[next_index].1 - percentile) *
    (next_loss - current_loss) /
    (entries[next_index].1 - entries[current_index].1)
  let mut area = (entries[next_index].1 - percentile) *
    (next_loss + interpolated) *
    0.5
  next_index += 1
  current_index += 1
  while next_index < entries.length() {
    let x_next = clip(entries[next_index].0)
    let x_here = clip(entries[current_index].0)
    area += 0.5 *
      (x_here + x_next) *
      (entries[next_index].1 - entries[current_index].1)
    next_index += 1
    current_index += 1
  }
  area / (1.0 - percentile)
}

///|
pub impl[L : BinomialLossLatentModel] @observe.Observable for BinomialLossModel[
  L,
] with fn node(self) {
  self.base.loss_base.node()
}

///|
pub impl[L : BinomialLossLatentModel] DefaultLossModel for BinomialLossModel[L] with fn default_loss_model_base(
  self,
) {
  self.base.loss_base
}

///|
pub impl[L : BinomialLossLatentModel] DefaultLossModel for BinomialLossModel[L] with fn reset_model(
  self,
) raise @base.QlError {
  let basket = self.base.loss_base.basket()
  self.base.attachment_amount = basket.remainingAttachmentAmount()
  self.base.detachment_amount = basket.remainingDetachmentAmount()
  BinomialLossLatentModel::reset_basket(self.base.copula, basket)
}

///|
pub impl[L : BinomialLossLatentModel] DefaultLossModel for BinomialLossModel[L] with fn lossDistribution(
  self,
  date,
) raise @base.QlError {
  self.lossDistribution(date)
}

///|
pub impl[L : BinomialLossLatentModel] DefaultLossModel for BinomialLossModel[L] with fn percentile(
  self,
  date,
  percentile,
) raise @base.QlError {
  self.percentile(date, percentile)
}

///|
pub impl[L : BinomialLossLatentModel] DefaultLossModel for BinomialLossModel[L] with fn expectedShortfall(
  self,
  date,
  percentile,
) raise @base.QlError {
  self.expectedShortfall(date, percentile)
}

///|
/// C++ protected unconditional tranche loss.
pub fn[L : BinomialLossLatentModel] BinomialLossModel::expectedTrancheLoss(
  self : Self[L],
  date : @time.Date,
) -> Double raise @base.QlError {
  let points = self.lossPoints(date)
  let basket = self.base.loss_base.basket()
  let notionals = basket.remainingNotionals(end_date=date)
  let probabilities = basket.remainingProbabilities(date)
  let inverse_probabilities = []
  for i in 0..<probabilities.length() {
    inverse_probabilities.push(
      BinomialLossLatentModel::inverse_cumulative_y(
        self.base.copula,
        probabilities[i],
        i,
      ),
    )
  }
  BinomialLossLatentModel::integrated_expected_value(self.base.copula, fn(
    factors,
  ) raise {
    self.condTrancheLoss(
      date,
      points[:],
      notionals[:],
      inverse_probabilities[:],
      factors[:],
    )
  })
}

///|
pub impl[L : BinomialLossLatentModel] DefaultLossModel for BinomialLossModel[L] with fn expectedTrancheLoss(
  self,
  date,
) raise @base.QlError {
  self.expectedTrancheLoss(date)
}
