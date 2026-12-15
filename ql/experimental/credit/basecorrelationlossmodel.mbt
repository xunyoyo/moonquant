// Ported from QuantLib v1.44 ql/experimental/credit/basecorrelationlossmodel.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Jose Aparicio

///|
/// The four BaseModel_T specializations defined by QuantLib v1.44.
/// The source only specializes Corr2DInt_T = BilinearInterpolation. The
/// interpolation choice remains runtime-configurable here, as it is in the
/// base correlation surface API.
pub(all) enum BaseCorrelationBaseModel {
  GaussianLHP
  GaussianBinomial(@experimental_math.GaussianCopulaInitTraits)
  TBinomial(@experimental_math.TCopulaInitTraits)
  IHGaussPool(Int32)
}

///|
/// Loss model interpolating between equity tranche models at attachment and
/// detachment base correlations.
pub struct BaseCorrelationLossModel {
  priv loss_base : DefaultLossModelBase
  priv correl_ts : @observe.Handle[BaseCorrelationTermStructure]
  priv recoveries : Array[Double]
  priv base_model : BaseCorrelationBaseModel
  priv local_correlation_attach : @quotes.SimpleQuote
  priv local_correlation_detach : @quotes.SimpleQuote
  priv mut basket_attach : Basket?
  priv mut basket_detach : Basket?
  priv mut scalar_model_attach : &DefaultLossModel?
  priv mut scalar_model_detach : &DefaultLossModel?
  priv mut attach_ratio : Double
  priv mut detach_ratio : Double
  priv mut remaining_notional : Double
  priv mut current_basket : Basket?
  priv mut correl_revision : UInt64
  priv mut settings_revision : UInt64
}

///|
/// QuantLib's Gaussian LHP and bilinear specialization. Pass `GaussianLHP` to
/// `BaseCorrelationLossModel::new` with a bilinear correlation surface.
pub type GaussianLHPFlatBCLM = BaseCorrelationLossModel

///|
pub fn BaseCorrelationLossModel::new(
  correl_ts : @observe.Handle[BaseCorrelationTermStructure],
  recoveries : ArrayView[Double],
  base_model : BaseCorrelationBaseModel,
) -> BaseCorrelationLossModel raise @base.QlError {
  let base_model = match base_model {
    GaussianLHP => GaussianLHP
    GaussianBinomial(init_traits) => GaussianBinomial(init_traits)
    TBinomial(init_traits) =>
      TBinomial({ t_orders: init_traits.t_orders.copy(), })
    IHGaussPool(init_traits) => IHGaussPool(init_traits)
  }
  let local_correlation_attach = @quotes.SimpleQuote::new(Some(0.0))
  let local_correlation_detach = @quotes.SimpleQuote::new(Some(0.0))
  let result : BaseCorrelationLossModel = {
    loss_base: DefaultLossModelBase::new(),
    correl_ts,
    recoveries: recoveries.to_owned(),
    base_model,
    local_correlation_attach,
    local_correlation_detach,
    basket_attach: None,
    basket_detach: None,
    scalar_model_attach: None,
    scalar_model_detach: None,
    attach_ratio: 0.0,
    detach_ratio: 0.0,
    remaining_notional: 0.0,
    current_basket: None,
    correl_revision: @observe.Observable::node(correl_ts).verify(),
    settings_revision: @observe.Settings::node().verify(),
  }
  let node = result.loss_base.node()
  node.register_with(@observe.Observable::node(correl_ts))
  node.register_with(@observe.Settings::node())
  result
}

///|
pub impl @observe.Observable for BaseCorrelationLossModel with fn node(self) {
  self.loss_base.node()
}

///|
pub impl DefaultLossModel for BaseCorrelationLossModel with fn default_loss_model_base(
  self,
) {
  self.loss_base
}

///|
pub impl DefaultLossModel for BaseCorrelationLossModel with fn reset_model(self) raise @base.QlError {
  self.reset_model_impl()
}

///|
fn BaseCorrelationLossModel::reset_model_impl(
  self : BaseCorrelationLossModel,
) -> Unit raise @base.QlError {
  let basket = self.loss_base.basket()
  self.current_basket = Some(basket)
  self.remaining_notional = basket.remainingNotional()
  self.attach_ratio = basket.remainingAttachmentAmount() /
    self.remaining_notional
  self.detach_ratio = basket.remainingDetachmentAmount() /
    self.remaining_notional

  self.basket_attach = Some(
    Basket::new(
      basket.refDate(),
      basket.remainingNames(),
      basket.remainingNotionals(),
      basket.pool(),
      attachment_ratio=0.0,
      detachment_ratio=self.attach_ratio,
      claim=basket.claim(),
    ),
  )
  self.basket_detach = Some(
    Basket::new(
      basket.refDate(),
      basket.remainingNames(),
      basket.remainingNotionals(),
      basket.pool(),
      attachment_ratio=0.0,
      detachment_ratio=self.detach_ratio,
      claim=basket.claim(),
    ),
  )
  self.setup_models()
}

///|
fn BaseCorrelationLossModel::setup_models(
  self : BaseCorrelationLossModel,
) -> Unit raise @base.QlError {
  let attach_handle : @observe.Handle[&@quotes.Quote] = @quotes.quote_handle(
    self.local_correlation_attach,
  )
  let detach_handle : @observe.Handle[&@quotes.Quote] = @quotes.quote_handle(
    self.local_correlation_detach,
  )
  let (attach_model, detach_model) : (&DefaultLossModel, &DefaultLossModel) = match
    self.base_model {
    GaussianLHP => {
      let attach_model = GaussianLHPLossModel::with_correlation_quote(
        attach_handle,
        self.recoveries,
      )
      let detach_model = GaussianLHPLossModel::with_correlation_quote(
        detach_handle,
        self.recoveries,
      )
      (attach_model, detach_model)
    }
    GaussianBinomial(init_traits) => {
      let attach_latent = ConstantLossLatentmodel::from_market_factor(
        attach_handle,
        self.recoveries,
        @experimental_math.GaussianQuadrature,
        self.recoveries.length(),
        @experimental_math.GaussianCopulaPolicy::new(init_traits~),
      )
      let detach_latent = ConstantLossLatentmodel::from_market_factor(
        detach_handle,
        self.recoveries,
        @experimental_math.GaussianQuadrature,
        self.recoveries.length(),
        @experimental_math.GaussianCopulaPolicy::new(init_traits~),
      )
      let attach_model = BinomialLossModel::new(attach_latent)
      let detach_model = BinomialLossModel::new(detach_latent)
      (attach_model, detach_model)
    }
    TBinomial(init_traits) => {
      let attach_latent = ConstantLossLatentmodel::from_market_factor(
        attach_handle,
        self.recoveries,
        @experimental_math.GaussianQuadrature,
        self.recoveries.length(),
        @experimental_math.TCopulaPolicy::new(init_traits~),
      )
      let detach_latent = ConstantLossLatentmodel::from_market_factor(
        detach_handle,
        self.recoveries,
        @experimental_math.GaussianQuadrature,
        self.recoveries.length(),
        @experimental_math.TCopulaPolicy::new(init_traits~),
      )
      let attach_model = BinomialLossModel::new(attach_latent)
      let detach_model = BinomialLossModel::new(detach_latent)
      (attach_model, detach_model)
    }
    IHGaussPool(init_traits) => {
      // TODO Fix this model, is failing for equity tranches at least, the base
      // model works all right, its the link here.
      let attach_latent = ConstantLossLatentmodel::from_market_factor(
        attach_handle,
        self.recoveries,
        @experimental_math.GaussianQuadrature,
        self.recoveries.length(),
        @experimental_math.GaussianCopulaPolicy::new(init_traits~),
      )
      let detach_latent = ConstantLossLatentmodel::from_market_factor(
        detach_handle,
        self.recoveries,
        @experimental_math.GaussianQuadrature,
        self.recoveries.length(),
        @experimental_math.GaussianCopulaPolicy::new(init_traits~),
      )
      // TODO Allow the sending specific model params, as the number of buckets here.
      let attach_model = InhomogeneousPoolLossModel::new(attach_latent, 500)
      let detach_model = InhomogeneousPoolLossModel::new(detach_latent, 500)
      (attach_model, detach_model)
    }
  }
  self.scalar_model_attach = Some(attach_model)
  self.scalar_model_detach = Some(detach_model)
  self.basket_attach.unwrap().setLossModel(Some(attach_model))
  self.basket_detach.unwrap().setLossModel(Some(detach_model))
}

///|
/// Refresh submodels after a base correlation surface or evaluation date change.
fn BaseCorrelationLossModel::update(
  self : BaseCorrelationLossModel,
) -> Unit raise @base.QlError {
  self.correl_revision = @observe.Observable::node(self.correl_ts).verify()
  self.settings_revision = @observe.Settings::node().verify()
  self.setup_models()
  match self.current_basket {
    Some(basket) => @observe.Observable::node(basket).touch()
    None => ()
  }
}

///|
pub impl DefaultLossModel for BaseCorrelationLossModel with fn expectedTrancheLoss(
  self,
  date,
) raise @base.QlError {
  self.expected_tranche_loss(date)
}

///|
fn BaseCorrelationLossModel::expected_tranche_loss(
  self : BaseCorrelationLossModel,
  date : @time.Date,
) -> Double raise @base.QlError {
  let correl_revision = @observe.Observable::node(self.correl_ts).verify()
  let settings_revision = @observe.Settings::node().verify()
  if correl_revision != self.correl_revision ||
    settings_revision != self.settings_revision {
    self.update()
  }
  let correl_k1 = self.correl_ts.get().correlation(date, self.attach_ratio)
  let correl_k2 = self.correl_ts.get().correlation(date, self.detach_ratio)
  self.local_correlation_attach.set_value(correl_k1)
  let exp_loss_k1 = self.basket_attach.unwrap().expectedTrancheLoss(date)
  self.local_correlation_detach.set_value(correl_k2)
  let exp_loss_k2 = self.basket_detach.unwrap().expectedTrancheLoss(date)
  exp_loss_k2 - exp_loss_k1
}
