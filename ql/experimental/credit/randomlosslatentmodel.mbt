// Ported from QuantLib v1.44 ql/experimental/credit/randomlosslatentmodel.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Jose Aparicio

///|
/// Recovery encoded in the 8-bit recovery field used by RandomLossLM events.
pub fn RandomDefaultEvent::recovery(self : RandomDefaultEvent) -> Double {
  match self.recovery_rate {
    Some(value) => value
    None => 0.0
  }
}

///|
/// Spot recovery simulation model for a latent copula.
pub struct RandomLossLM[P] {
  priv random_base : RandomLMBase
  priv copula : SpotRecoveryLatentModel[P]
  priv mut curves : Array[IssuerProbabilityHandle]
  priv mut horizon_default_probabilities : Array[Double]
}

///|
pub type GaussianRandomLossLM = RandomLossLM[
  @experimental_math.GaussianCopulaPolicy,
]

///|
pub type TRandomLossLM = RandomLossLM[@experimental_math.TCopulaPolicy]

///|
fn random_loss_sobol(
  dimension : Int32,
  seed : UInt64,
) -> &@randomnumbers.UniformRsg raise {
  @randomnumbers.SobolRsg::new(dimension, seed~)
}

///|
pub fn[P : @experimental_math.LatentCopula] RandomLossLM::new(
  copula : SpotRecoveryLatentModel[P],
  simulations~ : Int32 = 0,
  accuracy~ : Double = 1.0e-6,
  seed~ : UInt64 = 2863311530UL,
  make_sequence_generator~ : (Int32, UInt64) -> &@randomnumbers.UniformRsg raise = random_loss_sobol,
) -> Self[P] raise @base.QlError {
  let latent_base = @experimental_math.LatentModelBehavior::base(copula)
  let num_variables = SpotRecoveryLatentModel::factorWeights(copula).length()
  @base.ql_require(
    simulations >= 0,
    "The number of simulations must be nonnegative.",
  )
  @base.ql_require(
    accuracy > 0.0,
    "The time inversion accuracy must be positive.",
  )
  {
    random_base: RandomLMBase::new(
      copula,
      latent_base.n_factors,
      num_variables,
      [],
      simulations,
      accuracy~,
      seed~,
      make_sequence_generator~,
    ),
    copula,
    curves: [],
    horizon_default_probabilities: [],
  }
}

///|
pub impl[P : @experimental_math.LatentCopula] @observe.Observable for RandomLossLM[
  P,
] with fn node(self) {
  self.random_base.loss_base.node()
}

///|
pub impl[P : @experimental_math.LatentCopula] @observe.LazyObjectBehavior for RandomLossLM[
  P,
] with fn base(self) {
  self.random_base.lazy_base
}

///|
pub impl[P : @experimental_math.LatentCopula] @observe.LazyObjectBehavior for RandomLossLM[
  P,
] with fn perform_calculations(self) raise {
  RandomLM::calculate_random_lm(self)
}

///|
pub impl[P : @experimental_math.LatentCopula] @observe.LazyObjectBehavior for RandomLossLM[
  P,
] with fn update(self) {
  self.random_base.update()
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for RandomLossLM[
  P,
] with fn default_loss_model_base(self) {
  self.random_base.loss_base
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for RandomLossLM[
  P,
] with fn reset_model(self) raise @base.QlError {
  let basket = self.random_base.loss_base.basket()
  self.copula.resetBasket(basket)
  @base.ql_require(
    2 * basket.size() ==
    SpotRecoveryLatentModel::factorWeights(self.copula).length(),
    "Incompatible basket and model sizes.",
  )
  self.random_base.update()
  let pool = basket.pool()
  let names = pool.names()
  let keys = basket.defaultKeys()
  let curves = []
  for index in 0..<basket.size() {
    curves.push(pool.get(names[index]).defaultProbability(keys[index]))
  }
  let node = self.random_base.lazy_base.node()
  for dependency in self.random_base.curve_nodes {
    ignore(node.unregister_with(dependency))
  }
  self.random_base.curve_nodes = []
  for curve in curves {
    let dependency = @observe.Observable::node(curve)
    node.register_with(dependency)
    self.random_base.curve_nodes.push(dependency)
  }
  self.curves = curves
}

///|
pub impl[P : @experimental_math.LatentCopula] RandomLM for RandomLossLM[P] with fn random_lm_base(
  self,
) {
  self.random_base
}

///|
pub impl[P : @experimental_math.LatentCopula] RandomLM for RandomLossLM[P] with fn init_dates(
  self,
) raise @base.QlError {
  @base.ql_require(
    self.curves.length() == self.basket_size(),
    "RandomLossLM::initDates: missing basket curves.",
  )
  let horizon_date = Basket::today().add_days(RandomLMBase::max_horizon())
  let probabilities = []
  for curve in self.curves {
    probabilities.push(
      @credit_ts.DefaultProbabilityTermStructure::default_probability(
        curve.get(),
        horizon_date,
        extrapolate=true,
      ),
    )
  }
  self.horizon_default_probabilities = probabilities
}

///|
pub impl[P : @experimental_math.LatentCopula] RandomLM for RandomLossLM[P] with fn next_sample(
  self,
  sample,
) raise @base.QlError {
  let latent_copula = self.random_base.copula()
  let events : Array[RandomDefaultEvent] = []
  for name_index, horizon_probability in self.horizon_default_probabilities {
    let latent_default = self.copula.latentVarValue(sample, name_index)
    let default_probability = latent_copula.cumulative_y(
      latent_default, name_index,
    )
    if horizon_probability >= default_probability {
      let curve = self.curves[name_index]
      let root = RandomDefaultRoot::new(curve.handle, default_probability)
      let day = @base.ql_wrap(() => {
        @solvers1d.Brent::new().solve_with_step(
          root,
          self.random_base.accuracy,
          0.0,
          1.0,
        )
      })
      let today = Basket::today()
      let dfts = curve.get()
      let mut event_date = today.add_days(day.to_int())
      let reference_date = @curvebase.TermStructure::reference_date(dfts)
      if event_date < reference_date {
        event_date = reference_date
      }
      let latent_recovery = self.copula.latentRRVarValue(sample, name_index)
      let recovery = self.copula.conditionalRecovery(
        latent_recovery, name_index, event_date,
      )
      let compact_recovery = ((recovery * 256.0 + 0.5).floor().to_int() & 0xFF).to_double() /
        256.0
      events.push(
        RandomDefaultEvent::new(
          name_index & 0x0FFF,
          day.to_int() & 0x0FFF,
          recovery_rate=compact_recovery,
        ),
      )
    }
  }
  self.random_base.events.push(events)
}

///|
pub impl[P : @experimental_math.LatentCopula] RandomLM for RandomLossLM[P] with fn event_recovery(
  _,
  event,
) {
  RandomDefaultEvent::recovery(event)
}

///|
pub fn[P : @experimental_math.LatentCopula] RandomLossLM::basket_size(
  self : Self[P],
) -> Int32 {
  self.random_base.num_lm_vars / 2
}

///|
pub fn[P : @experimental_math.LatentCopula] RandomLossLM::reset(
  self : Self[P],
) -> Unit raise @base.QlError {
  DefaultLossModel::reset_model(self)
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for RandomLossLM[
  P,
] with fn expectedRecovery(self, _date, name, _key) raise @base.QlError {
  ignore(self)
  ignore(name)
  @base.ql_fail("expected recovery Not implemented for this model.")
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for RandomLossLM[
  P,
] with fn splitVaRLevel(self, date, loss) raise @base.QlError {
  RandomLM::random_lm_split_var_level(self, date, loss)
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for RandomLossLM[
  P,
] with fn probAtLeastNEvents(self, n, date) raise @base.QlError {
  RandomLM::random_lm_prob_at_least_n_events(self, n, date)
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for RandomLossLM[
  P,
] with fn probsBeingNthEvent(self, n, date) raise @base.QlError {
  RandomLM::random_lm_probs_being_nth_event(self, n, date)
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for RandomLossLM[
  P,
] with fn defaultCorrelation(self, date, first, second) raise @base.QlError {
  RandomLM::random_lm_default_correlation(self, date, first, second)
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for RandomLossLM[
  P,
] with fn percentile(self, date, percentile) raise @base.QlError {
  RandomLM::random_lm_percentile(self, date, percentile)
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for RandomLossLM[
  P,
] with fn expectedShortfall(self, date, percentile) raise @base.QlError {
  RandomLM::random_lm_expected_shortfall(self, date, percentile)
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for RandomLossLM[
  P,
] with fn lossDistribution(self, date) raise @base.QlError {
  RandomLM::random_lm_loss_distribution(self, date)
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for RandomLossLM[
  P,
] with fn expectedTrancheLoss(self, date) raise @base.QlError {
  RandomLM::random_lm_expected_tranche_loss(self, date)
}
