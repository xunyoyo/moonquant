// Ported from QuantLib v1.44 ql/experimental/credit/gaussianlhplossmodel.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/gaussianlhplossmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Roland Lichters
// Copyright (C) 2009, 2014 Jose Aparicio

///|
priv struct GaussianLHPCorrelation {
  sqrt_one_minus_correlation : Double
  beta : Double
  bivariate : @integrals.BivariateCumulativeNormalDistributionWe04DP
}

///|
/// One-factor Gaussian loss model for a large homogeneous portfolio.
pub struct GaussianLHPLossModel {
  priv loss_base : DefaultLossModelBase
  priv latent : @experimental_math.LatentModel[
    @experimental_math.GaussianCopulaPolicy,
  ]
  priv correlation : @observe.Handle[&@quotes.Quote]
  priv recoveries : Array[@observe.Handle[RecoveryRateQuote]]
  priv normal : @distributions.CumulativeNormalDistribution
  priv mut parameters : GaussianLHPCorrelation
  priv mut correlation_revision : UInt64
}

///|
fn GaussianLHPCorrelation::new(
  correlation : Double,
) -> Self raise @base.QlError {
  let beta = correlation.sqrt()
  {
    sqrt_one_minus_correlation: (1.0 - correlation).sqrt(),
    beta,
    bivariate: @integrals.BivariateCumulativeNormalDistributionWe04DP::new(
      -beta,
    ),
  }
}

///|
pub fn GaussianLHPLossModel::with_quote_handles(
  correlation : @observe.Handle[&@quotes.Quote],
  recoveries : ArrayView[@observe.Handle[RecoveryRateQuote]],
) -> Self raise @base.QlError {
  let model = GaussianLHPLossModel::from_quotes(
    correlation,
    recoveries.length(),
    () => recoveries.to_owned(),
  )
  let node = model.loss_base.node()
  node.register_with(@observe.Observable::node(correlation))
  for recovery in recoveries {
    node.register_with(@observe.Observable::node(recovery))
  }
  model
}

///|
pub fn GaussianLHPLossModel::new(
  correlation : Double,
  recoveries : ArrayView[Double],
) -> Self raise @base.QlError {
  GaussianLHPLossModel::from_quotes(
    @quotes.make_quote_handle(correlation),
    recoveries.length(),
    () => gaussian_lhp_recovery_handles(recoveries),
  )
}

///|
pub fn GaussianLHPLossModel::with_correlation_quote(
  correlation : @observe.Handle[&@quotes.Quote],
  recoveries : ArrayView[Double],
) -> Self raise @base.QlError {
  let model = GaussianLHPLossModel::from_quotes(
    correlation,
    recoveries.length(),
    () => gaussian_lhp_recovery_handles(recoveries),
  )
  model.loss_base.node().register_with(@observe.Observable::node(correlation))
  model
}

///|
fn gaussian_lhp_recovery_handles(
  recoveries : ArrayView[Double],
) -> Array[@observe.Handle[RecoveryRateQuote]] raise @base.QlError {
  let handles = []
  for recovery in recoveries {
    let handle = @observe.Handle::new(@observe.Observable::node)
    handle.link_to(Some(RecoveryRateQuote::new(value=recovery)))
    handles.push(handle)
  }
  handles
}

///|
fn GaussianLHPLossModel::from_quotes(
  correlation : @observe.Handle[&@quotes.Quote],
  size : Int32,
  recovery_quotes : () -> Array[@observe.Handle[RecoveryRateQuote]] raise,
) -> Self raise @base.QlError {
  let value = @quotes.Quote::value(correlation.get())
  let latent = @experimental_math.LatentModel::new_equal_factor(
    value.sqrt(),
    size,
    @experimental_math.GaussianCopulaPolicy::new(),
  )
  let parameters = GaussianLHPCorrelation::new(value)
  {
    loss_base: DefaultLossModelBase::new(),
    latent,
    correlation,
    recoveries: @base.ql_wrap(recovery_quotes),
    normal: @distributions.CumulativeNormalDistribution::new(),
    parameters,
    correlation_revision: @observe.Observable::node(correlation).verify(),
  }
}

///|
/// Access to the inherited Gaussian latent-model operations.
/// The factor weights retain the construction-time correlation, as in v1.44.
pub fn GaussianLHPLossModel::latent_model(
  self : Self,
) -> @experimental_math.LatentModel[@experimental_math.GaussianCopulaPolicy] {
  self.latent
}

///|
pub impl @experimental_math.LatentModelBehavior for GaussianLHPLossModel with fn base(
  self,
) {
  self.latent.base
}

///|
pub impl @experimental_math.LatentModelBehavior for GaussianLHPLossModel with fn copula(
  self,
) raise @base.QlError {
  @experimental_math.LatentModelBehavior::copula(self.latent)
}

///|
pub impl @experimental_math.LatentModelBehavior for GaussianLHPLossModel with fn update(
  self,
) raise @base.QlError {
  self.update()
}

///|
pub impl @observe.Observable for GaussianLHPLossModel with fn node(self) {
  self.loss_base.node()
}

///|
pub impl DefaultLossModel for GaussianLHPLossModel with fn default_loss_model_base(
  self,
) {
  self.loss_base
}

///|
pub impl DefaultLossModel for GaussianLHPLossModel with fn reset_model(_self) {

}

///|
pub fn GaussianLHPLossModel::update(self : Self) -> Unit raise @base.QlError {
  let value = @quotes.Quote::value(self.correlation.get())
  self.parameters = GaussianLHPCorrelation::new(value)
  self.correlation_revision = @observe.Observable::node(self.correlation).verify()
  if !self.loss_base.basket.empty() {
    @observe.Observable::node(self.loss_base.basket()).touch()
  }
}

///|
fn GaussianLHPLossModel::current_parameters(
  self : Self,
) -> GaussianLHPCorrelation raise @base.QlError {
  // Refresh from the current quote on demand (K0046).
  let revision = @observe.Observable::node(self.correlation).verify()
  if revision != self.correlation_revision {
    self.update()
  }
  self.parameters
}

///|
fn GaussianLHPLossModel::recovery_at(
  self : Self,
  index : Int32,
) -> Double raise @base.QlError {
  guard self.recoveries.get(index) is Some(recovery) else {
    return @base.ql_fail(
      "Recovery index out of range in Gaussian LHP loss model.",
    )
  }
  recovery.get().value()
}

///|
pub impl DefaultLossModel for GaussianLHPLossModel with fn expectedRecovery(
  self,
  _date,
  index,
  _key,
) raise @base.QlError {
  self.recovery_at(index)
}

///|
pub fn GaussianLHPLossModel::averageProb(
  self : Self,
  date : @time.Date,
) -> Double raise @base.QlError {
  let basket = self.loss_base.basket()
  let probabilities = basket.remainingProbabilities(date)
  let notionals = basket.remainingNotionals(end_date=date)
  @base.ql_require(
    probabilities.length() <= notionals.length(),
    "Missing remaining notional for a default probability.",
  )
  let mut weighted_probability = 0.0
  for i, probability in probabilities {
    weighted_probability += probability * notionals[i]
  }
  weighted_probability / basket.remainingNotional(end_date=date)
}

///|
pub fn GaussianLHPLossModel::averageRecovery(
  self : Self,
  date : @time.Date,
) -> Double raise @base.QlError {
  let basket = self.loss_base.basket()
  let probabilities = basket.remainingProbabilities(date)
  // v1.44 uses the first remainingSize() quotes in their original order.
  let recoveries = []
  for i in 0..<basket.remainingSize() {
    recoveries.push(self.recovery_at(i))
  }
  let notionals = basket.remainingNotionals(end_date=date)
  @base.ql_require(
    notionals.length() <= probabilities.length(),
    "Missing default probability for a remaining notional.",
  )
  let mut denominator = 0.0
  for i, notional in notionals {
    notionals[i] = notional * probabilities[i]
    denominator += notionals[i]
  }
  if denominator == 0.0 {
    return 0.0
  }
  @base.ql_require(
    recoveries.length() <= notionals.length(),
    "Missing remaining notional for a recovery rate.",
  )
  let mut numerator = 0.0
  for i, recovery in recoveries {
    numerator += recovery * notionals[i]
  }
  numerator / denominator
}

///|
// std::min and std::max preserve their first argument on unordered comparisons.
fn gaussian_lhp_min(first : Double, second : Double) -> Double {
  if second < first {
    second
  } else {
    first
  }
}

///|
fn gaussian_lhp_max(first : Double, second : Double) -> Double {
  if first < second {
    second
  } else {
    first
  }
}

///|
fn gaussian_lhp_loss_threshold(
  parameters : GaussianLHPCorrelation,
  inverse_probability : Double,
  loss : Double,
) -> Double raise @base.QlError {
  let inverse_loss = @distributions.InverseCumulativeNormal::standard_value(
    loss,
  )
  (inverse_probability - parameters.sqrt_one_minus_correlation * inverse_loss) /
  parameters.beta
}

///|
fn GaussianLHPLossModel::expected_tranche_loss_impl(
  self : Self,
  remaining_notional : Double,
  probability : Double,
  recovery : Double,
  attach : Double,
  detach : Double,
) -> Double raise @base.QlError {
  if attach >= detach || remaining_notional == 0.0 {
    return 0.0
  }
  let one = 1.0 - 1.0e-12
  let lgd = 1.0 - recovery
  let k1 = gaussian_lhp_min(one, attach / lgd) + @base.QL_EPSILON
  let k2 = gaussian_lhp_min(one, detach / lgd) + @base.QL_EPSILON
  if probability > 0.0 {
    let inverse_probability = @distributions.InverseCumulativeNormal::standard_value(
      probability,
    )
    let parameters = self.current_parameters()
    let inv_attach = gaussian_lhp_loss_threshold(
      parameters, inverse_probability, k1,
    )
    let inv_detach = gaussian_lhp_loss_threshold(
      parameters, inverse_probability, k2,
    )
    @base.ql_wrap(() => {
      remaining_notional *
      (
        detach * self.normal.evaluate(inv_detach) -
        attach * self.normal.evaluate(inv_attach) +
        lgd *
        (
          parameters.bivariate.call(inverse_probability, -inv_detach) -
          parameters.bivariate.call(inverse_probability, -inv_attach)
        )
      )
    })
  } else {
    0.0
  }
}

///|
pub fn GaussianLHPLossModel::expectedTrancheLoss(
  self : Self,
  date : @time.Date,
) -> Double raise @base.QlError {
  let basket = self.loss_base.basket()
  let remaining_notional = basket.remainingNotional(end_date=date)
  let recovery = self.averageRecovery(date)
  let probability = self.averageProb(date)
  let attach = basket.remainingAttachmentAmount() / remaining_notional
  let detach = basket.remainingDetachmentAmount() / remaining_notional
  self.expected_tranche_loss_impl(
    remaining_notional, probability, recovery, attach, detach,
  )
}

///|
pub impl DefaultLossModel for GaussianLHPLossModel with fn expectedTrancheLoss(
  self,
  date,
) raise @base.QlError {
  self.expectedTrancheLoss(date)
}

///|
pub fn GaussianLHPLossModel::probOverLoss(
  self : Self,
  date : @time.Date,
  remaining_loss_fraction : Double,
) -> Double raise @base.QlError {
  @base.ql_require(remaining_loss_fraction >= 0.0, "Incorrect loss fraction.")
  @base.ql_require(remaining_loss_fraction <= 1.0, "Incorrect loss fraction.")
  let basket = self.loss_base.basket()
  let attach_amount = basket.remainingAttachmentAmount()
  let detach_amount = basket.remainingDetachmentAmount()
  let remaining_notional = basket.remainingNotional(end_date=date)
  let attach = gaussian_lhp_min(attach_amount / remaining_notional, 1.0)
  let detach = gaussian_lhp_min(detach_amount / remaining_notional, 1.0)
  let portfolio_fraction = attach + remaining_loss_fraction * (detach - attach)
  let lgd = 1.0 - self.averageRecovery(date)
  if portfolio_fraction > lgd {
    return 0.0
  }
  if portfolio_fraction <= @base.QL_EPSILON {
    return 1.0
  }
  let inverse_probability = @distributions.InverseCumulativeNormal::standard_value(
    self.averageProb(date),
  )
  let threshold = gaussian_lhp_loss_threshold(
    self.current_parameters(),
    inverse_probability,
    portfolio_fraction / lgd,
  )
  self.normal.evaluate(threshold)
}

///|
pub impl DefaultLossModel for GaussianLHPLossModel with fn probOverLoss(
  self,
  date,
  loss,
) raise @base.QlError {
  self.probOverLoss(date, loss)
}

///|
/// Quantile as a fraction of the live portfolio. Protected in C++.
pub fn GaussianLHPLossModel::percentile_portfolio_loss_fraction(
  self : Self,
  date : @time.Date,
  percentile : Double,
) -> Double raise @base.QlError {
  @base.ql_require(
    percentile >= 0.0 && percentile <= 1.0,
    "Percentile argument out of bounds.",
  )
  if percentile == 0.0 {
    return 0.0
  }
  let percentile = if percentile == 1.0 {
    1.0 - @base.QL_EPSILON
  } else {
    percentile
  }
  let lgd = 1.0 - self.averageRecovery(date)
  let inverse_probability = @distributions.InverseCumulativeNormal::standard_value(
    self.averageProb(date),
  )
  let inverse_percentile = @distributions.InverseCumulativeNormal::standard_value(
    percentile,
  )
  let parameters = self.current_parameters()
  lgd *
  self.normal.evaluate(
    (inverse_probability + parameters.beta * inverse_percentile) /
    parameters.sqrt_one_minus_correlation,
  )
}

///|
pub fn GaussianLHPLossModel::percentile(
  self : Self,
  date : @time.Date,
  percentile : Double,
) -> Double raise @base.QlError {
  let basket = self.loss_base.basket()
  let remaining_notional = basket.remainingNotional(end_date=date)
  let attach = gaussian_lhp_min(
    basket.remainingAttachmentAmount() / remaining_notional,
    1.0,
  )
  let detach = gaussian_lhp_min(
    basket.remainingDetachmentAmount() / remaining_notional,
    1.0,
  )
  let loss = self.percentile_portfolio_loss_fraction(date, percentile)
  remaining_notional *
  gaussian_lhp_min(gaussian_lhp_max(loss - attach, 0.0), detach - attach)
}

///|
pub impl DefaultLossModel for GaussianLHPLossModel with fn percentile(
  self,
  date,
  percentile,
) raise @base.QlError {
  self.percentile(date, percentile)
}

///|
pub fn GaussianLHPLossModel::expectedShortfall(
  self : Self,
  date : @time.Date,
  percentile : Double,
) -> Double raise @base.QlError {
  self.expected_shortfall_base(self, date, percentile)
}

///|
/// Implement DefaultLossModel::expectedShortfall by delegating here with the
/// current loss model so its probOverLoss override supplies the tail probability.
pub fn GaussianLHPLossModel::expected_shortfall_base(
  self : Self,
  model : &DefaultLossModel,
  date : @time.Date,
  percentile : Double,
) -> Double raise @base.QlError {
  let portfolio_loss = self.percentile_portfolio_loss_fraction(date, percentile)
  let basket = self.loss_base.basket()
  let attach_amount = basket.remainingAttachmentAmount()
  let detach_amount = basket.remainingDetachmentAmount()
  let remaining_notional = basket.remainingNotional(end_date=date)
  let attach = gaussian_lhp_min(attach_amount / remaining_notional, 1.0)
  let detach = gaussian_lhp_min(detach_amount / remaining_notional, 1.0)
  if portfolio_loss >= detach - @base.QL_EPSILON {
    return remaining_notional * (detach - attach)
  }
  let max_loss = gaussian_lhp_max(attach, portfolio_loss)
  let probability = self.averageProb(date)
  let recovery = self.averageRecovery(date)
  let tail_loss = self.expected_tranche_loss_impl(
    remaining_notional, probability, recovery, max_loss, detach,
  )
  let loss_fraction = gaussian_lhp_min(
    gaussian_lhp_max((max_loss - attach) / (detach - attach), 0.0),
    1.0,
  )
  let tail_probability = DefaultLossModel::probOverLoss(
    model, date, loss_fraction,
  )
  (tail_loss + (max_loss - attach) * remaining_notional * tail_probability) /
  (1.0 - percentile)
}

///|
pub impl DefaultLossModel for GaussianLHPLossModel with fn expectedShortfall(
  self,
  date,
  percentile,
) raise @base.QlError {
  self.expectedShortfall(date, percentile)
}
