// Ported from QuantLib v1.44 ql/experimental/credit/saddlepointlossmodel.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Jose Aparicio

///|
/// Saddlepoint approximation model for portfolio credit losses.
/// The protected state from the C++ base class lives in this base struct so
/// model extensions can reuse it across package boundaries.
pub struct SaddlePointLossModelBase[P] {
  priv loss_base : DefaultLossModelBase
  /// C++ protected copula_ member.
  copula : ConstantLossLatentmodel[P]
  priv mut remaining_size : Int32
  priv mut remaining_notionals : Array[Double]
  priv mut remaining_notional : Double
  priv mut attach_ratio : Double
  priv mut detach_ratio : Double
}

///|
/// Constructs reusable saddlepoint state for this model and its extensions.
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModelBase::new(
  copula : ConstantLossLatentmodel[P],
) -> Self[P] {
  {
    loss_base: DefaultLossModelBase::new(),
    copula,
    remaining_size: 0,
    remaining_notionals: [],
    remaining_notional: 0.0,
    attach_ratio: 0.0,
    detach_ratio: 0.0,
  }
}

///|
pub fn[P] SaddlePointLossModelBase::default_loss_model_base(
  self : Self[P],
) -> DefaultLossModelBase {
  self.loss_base
}

///|
/// Resets the shared state using the C++ base resetModel implementation.
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModelBase::reset_model(
  self : Self[P],
) -> Unit raise @base.QlError {
  let basket = self.loss_base.basket()
  self.remaining_notionals = basket.remainingNotionals()
  self.remaining_notional = basket.remainingNotional()
  self.remaining_size = self.remaining_notionals.length()
  self.attach_ratio = (basket.remainingAttachmentAmount() /
  self.remaining_notional).min(1.0)
  self.detach_ratio = (basket.remainingDetachmentAmount() /
  self.remaining_notional).min(1.0)
  self.copula.resetBasket(basket)
}

///|
pub fn[P] SaddlePointLossModelBase::set_remaining_notionals(
  self : Self[P],
  notionals : ArrayView[Double],
) -> Unit {
  self.remaining_notionals = notionals.to_owned()
  self.remaining_size = notionals.length()
}

///|
pub fn[P] SaddlePointLossModelBase::set_remaining_notional(
  self : Self[P],
  notional : Double,
) -> Unit {
  self.remaining_notional = notional
}

///|
pub fn[P] SaddlePointLossModelBase::set_attachment_ratio(
  self : Self[P],
  ratio : Double,
) -> Unit {
  self.attach_ratio = ratio
}

///|
pub fn[P] SaddlePointLossModelBase::set_detachment_ratio(
  self : Self[P],
  ratio : Double,
) -> Unit {
  self.detach_ratio = ratio
}

///|
pub struct SaddlePointLossModel[P] {
  priv base : SaddlePointLossModelBase[P]
}

///|
pub type GaussianSaddlePointLossModel = SaddlePointLossModel[
  @experimental_math.GaussianCopulaPolicy,
]

///|
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::new(
  copula : ConstantLossLatentmodel[P],
) -> Self[P] {
  { base: SaddlePointLossModelBase::new(copula), }
}

///|
pub fn[P] SaddlePointLossModelBase::as_model(
  self : Self[P],
) -> SaddlePointLossModel[P] {
  { base: self, }
}

///|
pub fn[P] SaddlePointLossModelBase::copula(
  self : Self[P],
) -> ConstantLossLatentmodel[P] {
  self.copula
}

///|
pub impl[P : @experimental_math.LatentCopula] @observe.Observable for SaddlePointLossModel[
  P,
] with fn node(self) {
  self.base.loss_base.node()
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for SaddlePointLossModel[
  P,
] with fn default_loss_model_base(self) {
  self.base.loss_base
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for SaddlePointLossModel[
  P,
] with fn reset_model(self) raise @base.QlError {
  self.base.reset_model()
}

///|
/// C++ protected access to the cached remaining basket state.
pub fn[P] SaddlePointLossModelBase::remaining_notionals(
  self : Self[P],
) -> Array[Double] {
  self.remaining_notionals.copy()
}

///|
pub fn[P] SaddlePointLossModelBase::remaining_notional(
  self : Self[P],
) -> Double {
  self.remaining_notional
}

///|
pub fn[P] SaddlePointLossModelBase::remaining_size(self : Self[P]) -> Int32 {
  self.remaining_size
}

///|
pub fn[P] SaddlePointLossModelBase::attachment_ratio(self : Self[P]) -> Double {
  self.attach_ratio
}

///|
pub fn[P] SaddlePointLossModelBase::detachment_ratio(self : Self[P]) -> Double {
  self.detach_ratio
}

///|
fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::inverse_probabilities(
  self : Self[P],
  date : @time.Date,
) -> Array[Double] raise @base.QlError {
  let probabilities = self.base.loss_base.basket().remainingProbabilities(date)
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
  inverse_probabilities
}

///|
/// C++ protected conditional cumulant generating function.
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModelBase::cumulant_generating_cond(
  self : Self[P],
  inverse_probabilities : ArrayView[Double],
  loss_fraction : Double,
  market_factor : ArrayView[Double],
) -> Double raise @base.QlError {
  let mut sum = 0.0
  for i in 0..<self.remaining_size {
    let probability = BinomialLossLatentModel::conditional_default_probability_inv_p(
      self.copula,
      inverse_probabilities[i],
      i,
      market_factor,
    )
    let recovery = self.copula.conditionalRecoveryInvP(
      inverse_probabilities[i],
      i,
      market_factor,
    )
    let loss = self.remaining_notionals[i] *
      (1.0 - recovery) /
      self.remaining_notional
    sum += @core_math.ln(
      1.0 - probability + probability * @core_math.exp(loss * loss_fraction),
    )
  }
  sum
}

///|
/// C++ protected first derivative of the conditional cumulant function.
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModelBase::cum_gen_1st_derivative_cond(
  self : Self[P],
  inverse_probabilities : ArrayView[Double],
  saddle : Double,
  market_factor : ArrayView[Double],
) -> Double raise @base.QlError {
  let mut sum = 0.0
  for i in 0..<self.remaining_size {
    let probability = BinomialLossLatentModel::conditional_default_probability_inv_p(
      self.copula,
      inverse_probabilities[i],
      i,
      market_factor,
    )
    let recovery = self.copula.conditionalRecoveryInvP(
      inverse_probabilities[i],
      i,
      market_factor,
    )
    let loss = self.remaining_notionals[i] *
      (1.0 - recovery) /
      self.remaining_notional
    let weighted_probability = probability * @core_math.exp(loss * saddle)
    sum += loss *
      weighted_probability /
      (1.0 - probability + weighted_probability)
  }
  sum
}

///|
/// C++ protected second derivative of the conditional cumulant function.
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModelBase::cum_gen_2nd_derivative_cond(
  self : Self[P],
  inverse_probabilities : ArrayView[Double],
  saddle : Double,
  market_factor : ArrayView[Double],
) -> Double raise @base.QlError {
  let mut sum = 0.0
  for i in 0..<self.remaining_size {
    let probability = BinomialLossLatentModel::conditional_default_probability_inv_p(
      self.copula,
      inverse_probabilities[i],
      i,
      market_factor,
    )
    let recovery = self.copula.conditionalRecoveryInvP(
      inverse_probabilities[i],
      i,
      market_factor,
    )
    let loss = self.remaining_notionals[i] *
      (1.0 - recovery) /
      self.remaining_notional
    let weighted_probability = probability * @core_math.exp(loss * saddle)
    let denominator = 1.0 - probability + weighted_probability
    let first_term = loss * weighted_probability / denominator
    sum += loss * loss * weighted_probability / denominator -
      first_term * first_term
  }
  sum
}

///|
/// C++ protected third derivative of the conditional cumulant function.
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModelBase::cum_gen_3rd_derivative_cond(
  self : Self[P],
  inverse_probabilities : ArrayView[Double],
  saddle : Double,
  market_factor : ArrayView[Double],
) -> Double raise @base.QlError {
  let mut sum = 0.0
  for i in 0..<self.remaining_size {
    let probability = BinomialLossLatentModel::conditional_default_probability_inv_p(
      self.copula,
      inverse_probabilities[i],
      i,
      market_factor,
    )
    let recovery = self.copula.conditionalRecoveryInvP(
      inverse_probabilities[i],
      i,
      market_factor,
    )
    let loss = self.remaining_notionals[i] *
      (1.0 - recovery) /
      self.remaining_notional
    let a0 = 1.0 - probability + probability * @core_math.exp(loss * saddle)
    let a1 = loss * probability * @core_math.exp(loss * saddle)
    let a2 = loss * a1
    let a3 = loss * a2
    sum += (a3 + (2.0 * a1 * a1 * a1 / a0 - 3.0 * a1 * a2) / a0) / a0
  }
  sum
}

///|
/// C++ protected fourth derivative of the conditional cumulant function.
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModelBase::cum_gen_4th_derivative_cond(
  self : Self[P],
  inverse_probabilities : ArrayView[Double],
  saddle : Double,
  market_factor : ArrayView[Double],
) -> Double raise @base.QlError {
  let mut sum = 0.0
  for i in 0..<self.remaining_size {
    let probability = BinomialLossLatentModel::conditional_default_probability_inv_p(
      self.copula,
      inverse_probabilities[i],
      i,
      market_factor,
    )
    let recovery = self.copula.conditionalRecoveryInvP(
      inverse_probabilities[i],
      i,
      market_factor,
    )
    let loss = self.remaining_notionals[i] *
      (1.0 - recovery) /
      self.remaining_notional
    let a0 = 1.0 - probability + probability * @core_math.exp(loss * saddle)
    let a1 = loss * probability * @core_math.exp(loss * saddle)
    let a2 = loss * a1
    let a3 = loss * a2
    let a4 = loss * a3
    sum += (
        a4 +
        (
          -4.0 * a1 * a3 -
          3.0 * a2 * a2 +
          (12.0 * a1 * a1 * a2 - 6.0 * a1 * a1 * a1 * a1 / a0) / a0
        ) /
        a0
      ) /
      a0
  }
  sum
}

///|
/// C++ protected joint cumulant and second to fourth derivatives.
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModelBase::cum_gen_0234_deriv_cond(
  self : Self[P],
  inverse_probabilities : ArrayView[Double],
  saddle : Double,
  market_factor : ArrayView[Double],
) -> (Double, Double, Double, Double) raise @base.QlError {
  let mut value = 0.0
  let mut second = 0.0
  let mut third = 0.0
  let mut fourth = 0.0
  for i in 0..<self.remaining_size {
    let probability = BinomialLossLatentModel::conditional_default_probability_inv_p(
      self.copula,
      inverse_probabilities[i],
      i,
      market_factor,
    )
    let recovery = self.copula.conditionalRecoveryInvP(
      inverse_probabilities[i],
      i,
      market_factor,
    )
    let loss = self.remaining_notionals[i] *
      (1.0 - recovery) /
      self.remaining_notional
    let a0 = 1.0 - probability + probability * @core_math.exp(loss * saddle)
    let a1 = loss * probability * @core_math.exp(loss * saddle)
    let a2 = loss * a1
    let a3 = loss * a2
    let a4 = loss * a3
    value += @core_math.ln(a0)
    second += a2 / a0 - a1 / a0 * (a1 / a0)
    third += (a3 + (2.0 * a1 * a1 * a1 / a0 - 3.0 * a1 * a2) / a0) / a0
    fourth += (
        a4 +
        (
          -4.0 * a1 * a3 -
          3.0 * a2 * a2 +
          (12.0 * a1 * a1 * a2 - 6.0 * a1 * a1 * a1 * a1 / a0) / a0
        ) /
        a0
      ) /
      a0
  }
  (value, second, third, fourth)
}

///|
/// C++ protected joint cumulant and second derivative.
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModelBase::cum_gen_02_deriv_cond(
  self : Self[P],
  inverse_probabilities : ArrayView[Double],
  saddle : Double,
  market_factor : ArrayView[Double],
) -> (Double, Double) raise @base.QlError {
  let mut value = 0.0
  let mut second = 0.0
  for i in 0..<self.remaining_size {
    let probability = BinomialLossLatentModel::conditional_default_probability_inv_p(
      self.copula,
      inverse_probabilities[i],
      i,
      market_factor,
    )
    let recovery = self.copula.conditionalRecoveryInvP(
      inverse_probabilities[i],
      i,
      market_factor,
    )
    let loss = self.remaining_notionals[i] *
      (1.0 - recovery) /
      self.remaining_notional
    let a0 = 1.0 - probability + probability * @core_math.exp(loss * saddle)
    let a1 = loss * probability * @core_math.exp(loss * saddle)
    let a2 = loss * a1
    value += @core_math.ln(a0)
    second += a2 / a0 - a1 / a0 * (a1 / a0)
  }
  (value, second)
}

///|
fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::find_saddle(
  self : Self[P],
  inverse_probabilities : ArrayView[Double],
  loss_level : Double,
  market_factor : ArrayView[Double],
  accuracy~ : Double = 1.0e-3,
  max_evaluations~ : Int32 = 50,
) -> Double raise @base.QlError {
  @base.ql_require(
    self.base.remaining_size > 0 && inverse_probabilities.length() > 0,
    "SaddlePointLossModel::findSaddle: saddlepointlossmodel.hpp:789 empty remaining basket.",
  )
  let mut max_index = 0
  let mut max_lgd = -1.0
  for i in 0..<self.base.remaining_size {
    let recovery = self.base.copula.conditionalRecoveryInvP(
      inverse_probabilities[i],
      i,
      market_factor,
    )
    let lgd = self.base.remaining_notionals[i] * (1.0 - recovery)
    if lgd > max_lgd {
      max_lgd = lgd
      max_index = i
    }
  }
  let exposure = max_lgd / self.base.remaining_notional
  let probability = BinomialLossLatentModel::conditional_default_probability_inv_p(
    self.base.copula,
    inverse_probabilities[max_index],
    max_index,
    market_factor,
  )
  let delta_min = 1.0e-5
  let saddle_min = @core_math.ln(
      delta_min *
      (1.0 - probability) /
      (probability * exposure - probability * delta_min),
    ) /
    exposure
  let min_loss = self.base.cum_gen_1st_derivative_cond(
    inverse_probabilities, saddle_min, market_factor,
  )
  if loss_level < min_loss {
    return saddle_min
  }
  let saddle_max = @core_math.ln(
      (exposure - delta_min) * (1.0 - probability) / (probability * delta_min),
    ) /
    exposure
  let max_loss = self.base.cum_gen_1st_derivative_cond(
    inverse_probabilities, saddle_max, market_factor,
  )
  if loss_level > max_loss {
    return saddle_max
  }
  let solver = @solvers1d.Brent::new()
  @solvers1d.Brent::set_max_evaluations(solver, max_evaluations)
  let objective = SaddlePointObjective::new(
    self.base,
    inverse_probabilities.to_owned(),
    loss_level,
    market_factor.to_owned(),
  )
  @base.ql_wrap(fn() raise {
    @solvers1d.Brent::solve_with_bracket(
      solver,
      objective,
      accuracy,
      (saddle_min + saddle_max) / 2.0,
      saddle_min,
      saddle_max,
    )
  })
}

///|
/// C++ protected saddle-point search, exposed for model extensions.
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::findSaddle(
  self : Self[P],
  inverse_probabilities : ArrayView[Double],
  loss_level : Double,
  market_factor : ArrayView[Double],
  accuracy~ : Double = 1.0e-3,
  max_evaluations~ : Int32 = 50,
) -> Double raise @base.QlError {
  self.find_saddle(
    inverse_probabilities,
    loss_level,
    market_factor,
    accuracy~,
    max_evaluations~,
  )
}

///|
/// C++ protected conditional portfolio loss probability.
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::probOverLossPortfCond(
  self : Self[P],
  inverse_probabilities : ArrayView[Double],
  loss : Double,
  market_factor : ArrayView[Double],
) -> Double raise @base.QlError {
  self.prob_over_loss_portfolio_cond(inverse_probabilities, loss, market_factor)
}

///|
/// C++ protected conditional tranche loss probability.
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::probOverLossCond(
  self : Self[P],
  inverse_probabilities : ArrayView[Double],
  tranche_loss_fraction : Double,
  market_factor : ArrayView[Double],
) -> Double raise @base.QlError {
  let basket = self.base.loss_base.basket()
  let portfolio_fraction = self.base.attach_ratio +
    tranche_loss_fraction * (self.base.detach_ratio - self.base.attach_ratio)
  self.prob_over_loss_portfolio_cond(
    inverse_probabilities,
    portfolio_fraction * basket.basketNotional(),
    market_factor,
  )
}

///|
/// C++ protected first-order conditional portfolio tail approximation.
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::probOverLossPortfCond1stOrder(
  self : Self[P],
  inverse_probabilities : ArrayView[Double],
  loss : Double,
  market_factor : ArrayView[Double],
) -> Double raise @base.QlError {
  if loss <= @base.QL_EPSILON {
    return 1.0
  }
  let relative_loss = loss / self.base.remaining_notional
  if relative_loss >= 1.0 - @base.QL_EPSILON {
    return 0.0
  }
  let mut average_recovery = 0.0
  for i in 0..<self.base.remaining_size {
    average_recovery += self.base.copula.conditionalRecoveryInvP(
      inverse_probabilities[i],
      i,
      market_factor,
    )
  }
  average_recovery /= self.base.remaining_size.to_double()
  if relative_loss > 1.0 - average_recovery {
    return 0.0
  }
  let saddle = self.find_saddle(
    inverse_probabilities, relative_loss, market_factor,
  )
  let (base_value, second) = self.base.cum_gen_02_deriv_cond(
    inverse_probabilities, saddle, market_factor,
  )
  if saddle == 0.0 {
    return 0.5
  }
  let exponent = base_value -
    relative_loss * saddle +
    0.5 * saddle * saddle * second
  if exponent.abs() > 700.0 {
    return 0.0
  }
  let tail = @core_math.exp(exponent) *
    @distributions.CumulativeNormalDistribution::new().evaluate(
      -saddle.abs() * second.sqrt(),
    )
  if saddle > 0.0 {
    tail
  } else {
    1.0 - tail
  }
}

///|
/// C++ protected conditional portfolio loss density.
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::probDensityCond(
  self : Self[P],
  inverse_probabilities : ArrayView[Double],
  loss : Double,
  market_factor : ArrayView[Double],
) -> Double raise @base.QlError {
  self.prob_density_cond(inverse_probabilities, loss, market_factor)
}

///|
/// C++ protected conditional name-level loss contributions.
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::splitLossCond(
  self : Self[P],
  inverse_probabilities : ArrayView[Double],
  loss : Double,
  market_factor : ArrayView[Double],
) -> Array[Double] raise @base.QlError {
  self.split_loss_cond(inverse_probabilities, loss, market_factor)
}

///|
/// C++ protected conditional expected portfolio loss.
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::conditionalExpectedLoss(
  self : Self[P],
  inverse_probabilities : ArrayView[Double],
  market_factor : ArrayView[Double],
) -> Double raise @base.QlError {
  let mut expected_loss = 0.0
  for i in 0..<self.base.remaining_size {
    let probability = BinomialLossLatentModel::conditional_default_probability_inv_p(
      self.base.copula,
      inverse_probabilities[i],
      i,
      market_factor,
    )
    let recovery = self.base.copula.conditionalRecoveryInvP(
      inverse_probabilities[i],
      i,
      market_factor,
    )
    expected_loss += probability *
      self.base.remaining_notionals[i] *
      (1.0 - recovery)
  }
  expected_loss
}

///|
/// C++ protected conditional expected tranche loss.
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::conditionalExpectedTrancheLoss(
  self : Self[P],
  inverse_probabilities : ArrayView[Double],
  market_factor : ArrayView[Double],
) -> Double raise @base.QlError {
  self.conditional_expected_tranche_loss(inverse_probabilities, market_factor)
}

///|
/// C++ protected conditional portfolio expected shortfall contribution.
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::expectedShortfallFullPortfolioCond(
  self : Self[P],
  inverse_probabilities : ArrayView[Double],
  loss_level : Double,
  market_factor : ArrayView[Double],
) -> Double raise @base.QlError {
  self.expected_shortfall_full_portfolio_cond(
    inverse_probabilities, loss_level, market_factor,
  )
}

///|
/// C++ protected conditional expected-shortfall allocation by name.
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::expectedShortfallSplitCond(
  self : Self[P],
  inverse_probabilities : ArrayView[Double],
  loss_percentile : Double,
  market_factor : ArrayView[Double],
) -> Array[Double] raise @base.QlError {
  let loss_givens = Array::make(self.base.remaining_size, 0.0)
  let means = Array::make(self.base.remaining_size, 0.0)
  let variances = Array::make(self.base.remaining_size, 0.0)
  let mut total_variance = 0.0
  let mut total_mean = 0.0
  for i in 0..<self.base.remaining_size {
    let recovery = self.base.copula.conditionalRecoveryInvP(
      inverse_probabilities[i],
      i,
      market_factor,
    )
    loss_givens[i] = self.base.remaining_notionals[i] * (1.0 - recovery)
    let probability = BinomialLossLatentModel::conditional_default_probability_inv_p(
      self.base.copula,
      inverse_probabilities[i],
      i,
      market_factor,
    )
    means[i] = loss_givens[i] * probability / self.base.remaining_notionals[i]
    total_mean += loss_givens[i] * probability
    variances[i] = loss_givens[i] *
      loss_givens[i] *
      probability *
      (1.0 - probability) /
      self.base.remaining_notionals[i]
    total_variance += loss_givens[i] *
      loss_givens[i] *
      probability *
      (1.0 - probability)
  }
  for i in 0..<self.base.remaining_size {
    variances[i] /= total_variance
  }
  let standardized = (loss_percentile - total_mean) / total_variance.sqrt()
  let cumulative = @distributions.CumulativeNormalDistribution::new().evaluate(
    standardized,
  )
  let density = @distributions.NormalDistribution::new().evaluate(standardized)
  for i in 0..<self.base.remaining_size {
    means[i] = means[i] * cumulative + variances[i] * density
  }
  means
}

///|
/// C++ protected conditional tranche expected shortfall.
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::expectedShortfallTrancheCond(
  self : Self[P],
  inverse_probabilities : ArrayView[Double],
  loss_percentile : Double,
  percentile : Double,
  market_factor : ArrayView[Double],
) -> Double raise @base.QlError {
  let basket = self.base.loss_base.basket()
  let attachment = basket.attachmentAmount()
  let detachment = basket.detachmentAmount()
  let mut correction = 0.0
  let detachment_tail = self.prob_over_loss_portfolio_cond(
    inverse_probabilities, detachment, market_factor,
  )
  if attachment > @base.QL_EPSILON {
    if loss_percentile < attachment {
      correction = (
          (detachment - 2.0 * attachment) *
          self.prob_over_loss_portfolio_cond(
            inverse_probabilities, loss_percentile, market_factor,
          ) +
          attachment * detachment_tail
        ) /
        (1.0 - percentile)
    } else {
      correction = (
          (percentile - 1.0) * attachment + detachment * detachment_tail
        ) /
        (1.0 - percentile)
    }
  }
  self.expected_shortfall_full_portfolio_cond(
    inverse_probabilities,
    loss_percentile.max(attachment),
    market_factor,
  ) +
  self.expected_shortfall_full_portfolio_cond(
    inverse_probabilities, detachment, market_factor,
  ) -
  correction
}

///|
/// Integrates an unconditional cumulant or one of its derivatives.
fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::integrate_cumulant(
  self : Self[P],
  date : @time.Date,
  saddle : Double,
  derivative : Int32,
) -> Double raise @base.QlError {
  let inverse_probabilities = self.inverse_probabilities(date)
  BinomialLossLatentModel::integrated_expected_value(self.base.copula, fn(
    factors,
  ) raise {
    match derivative {
      0 =>
        self.base.cumulant_generating_cond(
          inverse_probabilities[:],
          saddle,
          factors[:],
        )
      1 =>
        self.base.cum_gen_1st_derivative_cond(
          inverse_probabilities[:],
          saddle,
          factors[:],
        )
      2 =>
        self.base.cum_gen_2nd_derivative_cond(
          inverse_probabilities[:],
          saddle,
          factors[:],
        )
      3 =>
        self.base.cum_gen_3rd_derivative_cond(
          inverse_probabilities[:],
          saddle,
          factors[:],
        )
      _ =>
        self.base.cum_gen_4th_derivative_cond(
          inverse_probabilities[:],
          saddle,
          factors[:],
        )
    }
  })
}

///|
/// C++ protected unconditional cumulant generating function.
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::cumulant_generating(
  self : Self[P],
  date : @time.Date,
  saddle : Double,
) -> Double raise @base.QlError {
  self.integrate_cumulant(date, saddle, 0)
}

///|
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::cum_gen_1st_derivative(
  self : Self[P],
  date : @time.Date,
  saddle : Double,
) -> Double raise @base.QlError {
  self.integrate_cumulant(date, saddle, 1)
}

///|
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::cum_gen_2nd_derivative(
  self : Self[P],
  date : @time.Date,
  saddle : Double,
) -> Double raise @base.QlError {
  self.integrate_cumulant(date, saddle, 2)
}

///|
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::cum_gen_3rd_derivative(
  self : Self[P],
  date : @time.Date,
  saddle : Double,
) -> Double raise @base.QlError {
  self.integrate_cumulant(date, saddle, 3)
}

///|
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::cum_gen_4th_derivative(
  self : Self[P],
  date : @time.Date,
  saddle : Double,
) -> Double raise @base.QlError {
  self.integrate_cumulant(date, saddle, 4)
}

///|
pub struct SaddlePointObjective[P] {
  model : SaddlePointLossModelBase[P]
  inverse_probabilities : Array[Double]
  target : Double
  market_factor : Array[Double]
}

///|
pub fn[P] SaddlePointObjective::new(
  model : SaddlePointLossModelBase[P],
  inverse_probabilities : Array[Double],
  target : Double,
  market_factor : Array[Double],
) -> SaddlePointObjective[P] {
  { model, inverse_probabilities, target, market_factor, }
}

///|
pub impl[P : @experimental_math.LatentCopula] @solvers1d.SolverFunction for SaddlePointObjective[
  P,
] with fn value(self, x) raise {
  self.model.cum_gen_1st_derivative_cond(
    self.inverse_probabilities,
    x,
    self.market_factor,
  ) -
  self.target
}

///|
pub impl[P : @experimental_math.LatentCopula] @solvers1d.SolverFunction for SaddlePointObjective[
  P,
] with fn derivative(self, _x) raise {
  Some(
    self.model.cum_gen_2nd_derivative_cond(
      self.inverse_probabilities,
      _x,
      self.market_factor,
    ),
  )
}

///|
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::probOverLoss(
  self : Self[P],
  date : @time.Date,
  tranche_loss_fraction : Double,
) -> Double raise @base.QlError {
  let basket = self.base.loss_base.basket()
  if tranche_loss_fraction >= basket.detachmentAmount() {
    return 0.0
  }
  let inverse_probabilities = self.inverse_probabilities(date)
  BinomialLossLatentModel::integrated_expected_value(self.base.copula, fn(
    factors,
  ) raise {
    let portfolio_fraction = self.base.attach_ratio +
      tranche_loss_fraction * (self.base.detach_ratio - self.base.attach_ratio)
    self.prob_over_loss_portfolio_cond(
      inverse_probabilities[:],
      portfolio_fraction * basket.basketNotional(),
      factors[:],
    )
  })
}

///|
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::probOverPortfLoss(
  self : Self[P],
  date : @time.Date,
  loss : Double,
) -> Double raise @base.QlError {
  let inverse_probabilities = self.inverse_probabilities(date)
  BinomialLossLatentModel::integrated_expected_value(self.base.copula, fn(
    factors,
  ) raise {
    self.prob_over_loss_portfolio_cond(
      inverse_probabilities[:],
      loss,
      factors[:],
    )
  })
}

///|
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::expectedTrancheLoss(
  self : Self[P],
  date : @time.Date,
) -> Double raise @base.QlError {
  let inverse_probabilities = self.inverse_probabilities(date)
  BinomialLossLatentModel::integrated_expected_value(self.base.copula, fn(
    factors,
  ) raise {
    self.conditional_expected_tranche_loss(inverse_probabilities[:], factors[:])
  })
}

///|
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::probDensity(
  self : Self[P],
  date : @time.Date,
  loss : Double,
) -> Double raise @base.QlError {
  let inverse_probabilities = self.inverse_probabilities(date)
  BinomialLossLatentModel::integrated_expected_value(self.base.copula, fn(
    factors,
  ) raise {
    self.prob_density_cond(inverse_probabilities[:], loss, factors[:])
  })
}

///|
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::splitVaRLevel(
  self : Self[P],
  date : @time.Date,
  loss : Double,
) -> Array[Double] raise @base.QlError {
  let inverse_probabilities = self.inverse_probabilities(date)
  BinomialLossLatentModel::integrated_expected_value_v(self.base.copula, fn(
    factors,
  ) raise {
    self.split_loss_cond(inverse_probabilities[:], loss, factors[:])
  })
}

///|
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::lossDistribution(
  self : Self[P],
  date : @time.Date,
) -> @sorted_map.SortedMap[Double, Double] raise @base.QlError {
  let distribution : @sorted_map.SortedMap[Double, Double] = @sorted_map.SortedMap::new()
  let mut fraction = 1.0 / 500.0
  while fraction < 0.45 {
    distribution.set(
      fraction * self.base.remaining_notional,
      1.0 -
      self.probOverPortfLoss(date, fraction * self.base.remaining_notional),
    )
    fraction += 1.0 / 500.0
  }
  distribution
}

///|
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::percentile(
  self : Self[P],
  date : @time.Date,
  percentile : Double,
) -> Double raise @base.QlError {
  self.percentileBase(self, date, percentile)
}

///|
/// C++ percentile implementation with virtual loss-probability dispatch.
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::percentileBase(
  self : Self[P],
  model : &DefaultLossModel,
  date : @time.Date,
  percentile : Double,
) -> Double raise @base.QlError {
  @base.ql_require(
    percentile >= 0.0 && percentile <= 1.0,
    "Incorrect percentile value.",
  )
  let today = match @observe.Settings::current().evaluation_date() {
    Some(evaluation_date) => evaluation_date
    None => @time.Date::todays_date()
  }
  if date <= today {
    return 0.0
  }
  let basket = self.base.loss_base.basket()
  if percentile <= 1.0 - DefaultLossModel::probOverLoss(model, date, 0.0) {
    return 0.0
  }
  if percentile >= 1.0 - DefaultLossModel::probOverLoss(model, date, 1.0) {
    return basket.remainingTrancheNotional()
  }
  let objective = SaddlePointPercentileObjective::new(model, date, percentile)
  let solver = @solvers1d.Brent::new()
  @solvers1d.Brent::set_max_evaluations(solver, 100)
  @base.ql_wrap(fn() raise {
    @solvers1d.Brent::solve_with_bracket(
      solver,
      objective,
      1.0e-4,
      0.5,
      @base.QL_EPSILON,
      1.0 - @base.QL_EPSILON,
    )
  }) *
  basket.remainingTrancheNotional()
}

///|
pub struct SaddlePointPercentileObjective {
  model : &DefaultLossModel
  date : @time.Date
  target_tail_probability : Double
}

///|
pub fn SaddlePointPercentileObjective::new(
  model : &DefaultLossModel,
  date : @time.Date,
  percentile : Double,
) -> SaddlePointPercentileObjective {
  { model, date, target_tail_probability: 1.0 - percentile, }
}

///|
pub impl @solvers1d.SolverFunction for SaddlePointPercentileObjective with fn value(
  self,
  x,
) raise {
  DefaultLossModel::probOverLoss(self.model, self.date, x) -
  self.target_tail_probability
}

///|
pub impl @solvers1d.SolverFunction for SaddlePointPercentileObjective with fn derivative(
  _self,
  _x,
) raise {
  None
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for SaddlePointLossModel[
  P,
] with fn probOverLoss(self, date, tranche_loss_fraction) raise @base.QlError {
  self.probOverLoss(date, tranche_loss_fraction)
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for SaddlePointLossModel[
  P,
] with fn percentile(self, date, percentile) raise @base.QlError {
  self.percentile(date, percentile)
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for SaddlePointLossModel[
  P,
] with fn expectedTrancheLoss(self, date) raise @base.QlError {
  self.expectedTrancheLoss(date)
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for SaddlePointLossModel[
  P,
] with fn expectedShortfall(self, date, percentile) raise @base.QlError {
  self.expectedShortfall(date, percentile)
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for SaddlePointLossModel[
  P,
] with fn splitVaRLevel(self, date, loss) raise @base.QlError {
  self.splitVaRLevel(date, loss)
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for SaddlePointLossModel[
  P,
] with fn lossDistribution(self, date) raise @base.QlError {
  self.lossDistribution(date)
}

///|
fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::prob_over_loss_portfolio_cond(
  self : Self[P],
  inverse_probabilities : ArrayView[Double],
  loss : Double,
  market_factor : ArrayView[Double],
) -> Double raise @base.QlError {
  if loss <= @base.QL_EPSILON {
    return 1.0
  }
  let relative_loss = loss / self.base.remaining_notional
  if relative_loss >= 1.0 - @base.QL_EPSILON {
    return 0.0
  }
  let mut average_recovery = 0.0
  for i in 0..<self.base.remaining_size {
    average_recovery += self.base.copula.conditionalRecoveryInvP(
      inverse_probabilities[i],
      i,
      market_factor,
    )
  }
  average_recovery /= self.base.remaining_size.to_double()
  if relative_loss > 1.0 - average_recovery {
    return 0.0
  }
  let saddle = self.find_saddle(
    inverse_probabilities, relative_loss, market_factor,
  )
  let (base_value, second, third, fourth) = self.base.cum_gen_0234_deriv_cond(
    inverse_probabilities, saddle, market_factor,
  )
  let saddle2 = saddle * saddle
  let saddle3 = saddle2 * saddle
  let saddle4 = saddle3 * saddle
  let saddle6 = saddle4 * saddle2
  let correction = 1.0 -
    saddle3 * third / 6.0 +
    saddle4 * fourth / 24.0 +
    saddle6 * third * third / 72.0
  let exponent = base_value - relative_loss * saddle + 0.5 * saddle2 * second
  if exponent.abs() > 700.0 {
    return 0.0
  }
  let normal = @distributions.CumulativeNormalDistribution::new()
  let approximation = @core_math.exp(exponent) *
    normal.evaluate(-saddle.abs() * second.sqrt()) *
    correction
  if saddle > 0.0 {
    approximation
  } else if saddle == 0.0 {
    0.5
  } else {
    1.0 - approximation
  }
}

///|
fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::prob_density_cond(
  self : Self[P],
  inverse_probabilities : ArrayView[Double],
  loss : Double,
  market_factor : ArrayView[Double],
) -> Double raise @base.QlError {
  if loss <= @base.QL_EPSILON {
    return 0.0
  }
  let relative_loss = loss / self.base.remaining_notional
  let saddle = self.find_saddle(
    inverse_probabilities, relative_loss, market_factor,
  )
  let (k0, k2, k3, k4) = self.base.cum_gen_0234_deriv_cond(
    inverse_probabilities, saddle, market_factor,
  )
  (1.0 + k4 / (8.0 * k2 * k2) - 5.0 * k3 * k3 / (24.0 * k2 * k2 * k2)) *
  @core_math.exp(k0 - saddle * relative_loss) /
  (2.0 * @base.M_PI * k2).sqrt()
}

///|
fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::split_loss_cond(
  self : Self[P],
  inverse_probabilities : ArrayView[Double],
  loss : Double,
  market_factor : ArrayView[Double],
) -> Array[Double] raise @base.QlError {
  let contributions = Array::make(self.base.remaining_size, 0.0)
  if loss <= @base.QL_EPSILON {
    return contributions
  }
  let saddle = self.find_saddle(
    inverse_probabilities,
    loss / self.base.remaining_notional,
    market_factor,
  )
  for i in 0..<self.base.remaining_size {
    let probability = BinomialLossLatentModel::conditional_default_probability_inv_p(
      self.base.copula,
      inverse_probabilities[i],
      i,
      market_factor,
    )
    let recovery = self.base.copula.conditionalRecoveryInvP(
      inverse_probabilities[i],
      i,
      market_factor,
    )
    let loss_if_default = self.base.remaining_notionals[i] * (1.0 - recovery)
    let weighted_probability = probability *
      @core_math.exp(loss_if_default * saddle / self.base.remaining_notional)
    contributions[i] = loss_if_default *
      weighted_probability /
      (1.0 - probability + weighted_probability)
  }
  contributions
}

///|
fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::conditional_expected_tranche_loss(
  self : Self[P],
  inverse_probabilities : ArrayView[Double],
  market_factor : ArrayView[Double],
) -> Double raise @base.QlError {
  let mut expected_loss = 0.0
  for i in 0..<self.base.remaining_size {
    let probability = BinomialLossLatentModel::conditional_default_probability_inv_p(
      self.base.copula,
      inverse_probabilities[i],
      i,
      market_factor,
    )
    let recovery = self.base.copula.conditionalRecoveryInvP(
      inverse_probabilities[i],
      i,
      market_factor,
    )
    expected_loss += probability *
      self.base.remaining_notionals[i] *
      (1.0 - recovery)
  }
  (expected_loss - self.base.attach_ratio * self.base.remaining_notional)
  .max(0.0)
  .min(
    (self.base.detach_ratio - self.base.attach_ratio) *
    self.base.remaining_notional,
  )
}

///|
fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::expected_shortfall_full_portfolio_cond(
  self : Self[P],
  inverse_probabilities : ArrayView[Double],
  loss_level : Double,
  market_factor : ArrayView[Double],
) -> Double raise @base.QlError {
  let mut expected_loss = 0.0
  for i in 0..<self.base.remaining_size {
    let probability = BinomialLossLatentModel::conditional_default_probability_inv_p(
      self.base.copula,
      inverse_probabilities[i],
      i,
      market_factor,
    )
    let recovery = self.base.copula.conditionalRecoveryInvP(
      inverse_probabilities[i],
      i,
      market_factor,
    )
    expected_loss += probability *
      self.base.remaining_notionals[i] *
      (1.0 - recovery)
  }
  let saddle = self.find_saddle(
    inverse_probabilities,
    loss_level / self.base.remaining_notional,
    market_factor,
  )
  expected_loss *
  self.prob_over_loss_portfolio_cond(
    inverse_probabilities, loss_level, market_factor,
  ) +
  (loss_level - expected_loss) *
  self.prob_density_cond(inverse_probabilities, loss_level, market_factor) /
  saddle
}

///|
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::expectedShortfall(
  self : Self[P],
  date : @time.Date,
  percentile : Double,
) -> Double raise @base.QlError {
  self.expectedShortfallBase(self, date, percentile)
}

///|
/// C++ base shortfall formula, dispatching its percentile call virtually.
pub fn[P : @experimental_math.LatentCopula] SaddlePointLossModel::expectedShortfallBase(
  self : Self[P],
  model : &DefaultLossModel,
  date : @time.Date,
  percentile : Double,
) -> Double raise @base.QlError {
  let loss_percentile = DefaultLossModel::percentile(model, date, percentile)
  let tranche_amount = self.base.loss_base.basket().trancheNotional() *
    (self.base.detach_ratio - self.base.attach_ratio)
  if loss_percentile >= tranche_amount {
    return tranche_amount
  }
  let inverse_probabilities = self.inverse_probabilities(date)
  BinomialLossLatentModel::integrated_expected_value(self.base.copula, fn(
    factors,
  ) raise {
    self.expected_shortfall_full_portfolio_cond(
      inverse_probabilities[:],
      loss_percentile,
      factors[:],
    )
  }) /
  (1.0 - percentile)
}
