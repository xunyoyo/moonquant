// Ported from QuantLib v1.44 ql/experimental/credit/basket.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/basket.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Roland Lichters
// Copyright (C) 2009, 2014 Jose Aparicio

///|
/// Basket of credit names, notionals, and tranche information.
pub struct Basket {
  priv lazy_base : @observe.LazyObjectBase
  priv notionals_ : Array[Double]
  priv pool_ : Pool
  priv claim_ : &@instruments_credit.Claim
  priv attachment_ratio_ : Double
  priv detachment_ratio_ : Double
  priv basket_notional_ : Double
  priv mut attachment_amount_ : Double
  priv mut detachment_amount_ : Double
  priv mut tranche_notional_ : Double
  priv mut eval_date_settled_loss : Double
  priv mut eval_date_remaining_notional : Double
  priv mut eval_date_attachment_amount : Double
  priv mut eval_date_detachment_amount : Double
  priv mut eval_date_settings_revision : UInt64?
  priv mut eval_date_claim_revision : UInt64
  priv mut eval_date_model_revision : UInt64?
  priv mut computing_eval_date_cache : Bool
  priv mut eval_date_live_list : Array[Int32]
  priv mut eval_date_live_notionals : Array[Double]
  priv mut eval_date_live_names : Array[String]
  priv mut eval_date_live_keys : Array[DefaultProbKey]
  priv ref_date_ : @time.Date
  priv mut loss_model_ : &DefaultLossModel?
}

///|
/// Constructs an empty basket, corresponding to QuantLib's default constructor.
pub fn Basket::empty() -> Basket {
  Basket::initialize(
    Default::default(),
    [],
    Pool::new(),
    @instruments_credit.FaceValueClaim::new(),
    0.0,
    0.0,
  )
}

///|
pub fn Basket::new(
  ref_date : @time.Date,
  names : ArrayView[String],
  notionals : Array[Double],
  pool : Pool,
  attachment_ratio? : Double,
  detachment_ratio? : Double,
  claim? : &@instruments_credit.Claim,
) -> Basket raise @base.QlError {
  let attachment = attachment_ratio.unwrap_or(0.0)
  let detachment = detachment_ratio.unwrap_or(1.0)
  let claim_value = match claim {
    Some(value) => value
    None => @instruments_credit.FaceValueClaim::new()
  }
  @base.ql_require(!notionals.is_empty(), "notionals empty")
  @base.ql_require(
    attachment >= 0.0 && attachment <= detachment && detachment <= 1.0,
    "invalid attachment/detachment ratio",
  )
  @base.ql_require(pool.size() >= 0, "Empty pool pointer.")
  @base.ql_require(
    notionals.length() == pool.size(),
    "unmatched data entry sizes in basket",
  )
  ignore(names)
  @observe.Settings::anchor_evaluation_date()
  let basket = Basket::initialize(
    ref_date, notionals, pool, claim_value, attachment, detachment,
  )
  @observe.Node::register_with(
    @observe.Observable::node(basket),
    @observe.Settings::node(),
  )
  @observe.Node::register_with(
    @observe.Observable::node(basket),
    @observe.Observable::node(claim_value),
  )
  basket.eval_date_settings_revision = Some(
    @observe.Settings::node().changed_at(),
  )
  // v1.44 computes the evaluation-date cache before accumulating inception
  // tranche amounts (K0078). Preserve the initial zero attachment/detachment
  // cache until a notification or calculation refreshes it.
  basket.computeBasket()
  for notional in basket.notionals_ {
    basket.attachment_amount_ += notional * attachment
    basket.detachment_amount_ += notional * detachment
  }
  basket.tranche_notional_ = basket.detachment_amount_ -
    basket.attachment_amount_
  basket
}

///|
fn Basket::initialize(
  ref_date : @time.Date,
  notionals : Array[Double],
  pool : Pool,
  claim : &@instruments_credit.Claim,
  attachment : Double,
  detachment : Double,
) -> Basket {
  let basket_notional = notionals.fold(init=0.0, (sum, notional) => {
    sum + notional
  })
  {
    lazy_base: @observe.LazyObjectBase::new(),
    notionals_: notionals.copy(),
    pool_: pool,
    claim_: claim,
    attachment_ratio_: attachment,
    detachment_ratio_: detachment,
    basket_notional_: basket_notional,
    attachment_amount_: 0.0,
    detachment_amount_: 0.0,
    tranche_notional_: 0.0,
    eval_date_settled_loss: 0.0,
    eval_date_remaining_notional: basket_notional,
    eval_date_attachment_amount: basket_notional * attachment,
    eval_date_detachment_amount: basket_notional * detachment,
    eval_date_settings_revision: None,
    eval_date_claim_revision: 0UL,
    eval_date_model_revision: None,
    computing_eval_date_cache: false,
    eval_date_live_list: [],
    eval_date_live_notionals: [],
    eval_date_live_names: [],
    eval_date_live_keys: [],
    ref_date_: ref_date,
    loss_model_: None,
  }
}

///|
pub impl @observe.Observable for Basket with fn node(self) {
  self.lazy_base.node()
}

///|
pub impl @observe.LazyObjectBehavior for Basket with fn base(self) {
  self.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for Basket with fn perform_calculations(
  self,
) raise {
  self.computeBasket()
  let model = match self.loss_model_ {
    Some(model) => model
    None => @base.ql_fail("Basket has no default loss model assigned.")
  }
  bind_default_loss_model(model, self)
}

///|
pub fn Basket::update(self : Basket) -> Unit raise @base.QlError {
  self.computeBasket()
  self.lazy_base.update()
}

///|
fn Basket::today() -> @time.Date raise @base.QlError {
  match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @base.ql_fail("evaluation date not set")
  }
}

///|
pub fn Basket::computeBasket(self : Basket) -> Unit raise @base.QlError {
  self.computing_eval_date_cache = true
  defer {
    self.computing_eval_date_cache = false
  }
  let today = Basket::today()
  let settings_revision = @observe.Settings::node().changed_at()
  let claim_revision = @observe.Observable::node(self.claim_).verify()
  let model_revision = self.loss_model_revision()
  self.eval_date_live_keys = self.remainingDefaultKeys(end_date=today)
  self.eval_date_settled_loss = self.settledLoss(end_date=today)
  self.eval_date_remaining_notional = self.remainingNotional(end_date=today)
  self.eval_date_live_notionals = self.remainingNotionals(end_date=today)
  self.eval_date_live_names = self.remainingNames(end_date=today)
  self.eval_date_attachment_amount = self.remainingAttachmentAmount(
    end_date=today,
  )
  self.eval_date_detachment_amount = self.remainingDetachmentAmount(
    end_date=today,
  )
  self.eval_date_live_list = self.liveList(end_date=today)
  if self.eval_date_settings_revision is Some(_) {
    self.eval_date_settings_revision = Some(settings_revision)
  }
  self.eval_date_claim_revision = claim_revision
  self.eval_date_model_revision = model_revision
}

///|
fn Basket::loss_model_revision(self : Basket) -> UInt64? {
  self.loss_model_.map(model => @observe.Observable::node(model).verify())
}

///|
/// Refresh evaluation-date status on read. This is independent of lazy
/// calculation and freeze state. Sample notifications on read (K0046).
/// Settings publishes changes to its other fields through the same node.
/// These also refresh the cache, while setting the same date is a no-op.
fn Basket::refresh_eval_date_cache(self : Basket) -> Unit raise @base.QlError {
  if self.computing_eval_date_cache {
    return
  }
  let settings_changed = match self.eval_date_settings_revision {
    Some(revision) => @observe.Settings::node().changed_at() > revision
    None => false
  }
  if settings_changed ||
    @observe.Observable::node(self.claim_).verify() >
    self.eval_date_claim_revision ||
    self.loss_model_revision() != self.eval_date_model_revision {
    self.computeBasket()
  }
}

///|
pub fn Basket::size(self : Basket) -> Int32 {
  self.pool_.size()
}

///|
/// Returns a copy of the pool names (K0033).
pub fn Basket::names(self : Basket) -> Array[String] {
  self.pool_.names()
}

///|
/// Returns a copy of the inception notionals (K0033).
pub fn Basket::notionals(self : Basket) -> Array[Double] {
  self.notionals_.copy()
}

///|
pub fn Basket::notional(self : Basket) -> Double {
  self.notionals_.fold(init=0.0, (sum, notional) => sum + notional)
}

///|
pub fn Basket::exposure(
  self : Basket,
  name : String,
  date? : @time.Date,
) -> Double raise @base.QlError {
  ignore(date)
  let pool_names = self.pool_.names()
  let mut total = 0.0
  let mut found = false
  for index in 0..<pool_names.length() {
    if pool_names[index] == name {
      total += self.notionals_[index]
      found = true
    }
  }
  @base.ql_require(found, "Name not in basket.")
  total
}

///|
pub fn Basket::pool(self : Basket) -> Pool {
  self.pool_
}

///|
pub fn Basket::defaultKeys(self : Basket) -> Array[DefaultProbKey] {
  self.pool_.defaultKeys()
}

///|
pub fn Basket::refDate(self : Basket) -> @time.Date {
  self.ref_date_
}

///|
pub fn Basket::attachmentRatio(self : Basket) -> Double {
  self.attachment_ratio_
}

///|
pub fn Basket::detachmentRatio(self : Basket) -> Double {
  self.detachment_ratio_
}

///|
pub fn Basket::basketNotional(self : Basket) -> Double {
  self.basket_notional_
}

///|
pub fn Basket::trancheNotional(self : Basket) -> Double {
  self.tranche_notional_
}

///|
pub fn Basket::attachmentAmount(self : Basket) -> Double {
  self.attachment_amount_
}

///|
pub fn Basket::detachmentAmount(self : Basket) -> Double {
  self.detachment_amount_
}

///|
pub fn Basket::claim(self : Basket) -> &@instruments_credit.Claim {
  self.claim_
}

///|
pub fn Basket::probabilities(
  self : Basket,
  date : @time.Date,
) -> Array[Double] raise @base.QlError {
  let keys = self.defaultKeys()
  let result = []
  let names = self.pool_.names()
  for index in 0..<self.size() {
    let issuer = self.pool_.get(names[index])
    let curve = issuer.defaultProbability(keys[index]).get()
    result.push(
      @credit_ts.DefaultProbabilityTermStructure::default_probability(
        curve, date,
      ),
    )
  }
  result
}

///|
pub fn Basket::settledLoss(
  self : Basket,
  end_date? : @time.Date,
) -> Double raise @base.QlError {
  let date = match end_date {
    Some(date) => date
    None => {
      self.refresh_eval_date_cache()
      return self.eval_date_settled_loss
    }
  }
  @base.ql_require(
    date >= self.ref_date_,
    "Target date lies before basket inception",
  )
  let names = self.pool_.names()
  let keys = self.defaultKeys()
  let mut loss = 0.0
  for index in 0..<self.size() {
    let event = self.pool_
      .get(names[index])
      .defaultedBetween(self.ref_date_, date, keys[index])
    match event {
      Some(value) if DefaultEventBehavior::default_event_base(value).hasSettled() => {
        let event_date = @observe.Event::date(value)
        let recovery = DefaultEventBehavior::recoveryRate(
          value,
          keys[index].seniority(),
        )
        let amount = @instruments_credit.Claim::amount(
          self.claim_,
          event_date,
          self.exposure(names[index], date=event_date),
          recovery,
        )
        loss += amount
      }
      _ => ()
    }
  }
  loss
}

///|
pub fn Basket::cumulatedLoss(
  self : Basket,
  end_date? : @time.Date,
) -> Double raise @base.QlError {
  self.settledLoss(end_date?)
}

///|
pub fn Basket::remainingNotional(
  self : Basket,
  end_date? : @time.Date,
) -> Double raise @base.QlError {
  let date = match end_date {
    Some(date) => date
    None => {
      self.refresh_eval_date_cache()
      return self.eval_date_remaining_notional
    }
  }
  let names = self.pool_.names()
  let keys = self.defaultKeys()
  let mut notional = 0.0
  for index in 0..<self.size() {
    if self.pool_
      .get(names[index])
      .defaultedBetween(self.ref_date_, date, keys[index])
      is None {
      notional += self.notionals_[index]
    }
  }
  notional
}

///|
/// Returns a copy of the cached live indices (K0033).
pub fn Basket::liveList(
  self : Basket,
  end_date? : @time.Date,
) -> Array[Int32] raise @base.QlError {
  let date = match end_date {
    Some(date) => date
    None => {
      self.refresh_eval_date_cache()
      return self.eval_date_live_list.copy()
    }
  }
  let names = self.pool_.names()
  let keys = self.defaultKeys()
  let live = []
  for index in 0..<self.size() {
    if self.pool_
      .get(names[index])
      .defaultedBetween(self.ref_date_, date, keys[index])
      is None {
      live.push(index)
    }
  }
  live
}

///|
/// Returns a copy of the cached live notionals (K0033).
pub fn Basket::remainingNotionals(
  self : Basket,
  end_date? : @time.Date,
) -> Array[Double] raise @base.QlError {
  let date = match end_date {
    Some(date) => date
    None => {
      self.refresh_eval_date_cache()
      return self.eval_date_live_notionals.copy()
    }
  }
  @base.ql_require(
    date >= self.ref_date_,
    "Target date lies before basket inception",
  )
  let alive = self.liveList(end_date=date)
  let result = []
  for index in 0..<alive.length() {
    result.push(self.exposure(self.pool_.names()[index], date~))
  }
  result
}

///|
/// Returns a copy of the cached live names (K0033).
pub fn Basket::remainingNames(
  self : Basket,
  end_date? : @time.Date,
) -> Array[String] raise @base.QlError {
  let date = match end_date {
    Some(date) => date
    None => {
      self.refresh_eval_date_cache()
      return self.eval_date_live_names.copy()
    }
  }
  @base.ql_require(
    date >= self.ref_date_,
    "Target date lies before basket inception",
  )
  let alive = self.liveList(end_date=date)
  let names = self.pool_.names()
  let result = []
  for index in alive {
    result.push(names[index])
  }
  result
}

///|
/// Returns a copy of the cached live keys (K0033).
pub fn Basket::remainingDefaultKeys(
  self : Basket,
  end_date? : @time.Date,
) -> Array[DefaultProbKey] raise @base.QlError {
  let date = match end_date {
    Some(date) => date
    None => {
      self.refresh_eval_date_cache()
      return self.eval_date_live_keys.copy()
    }
  }
  @base.ql_require(
    date >= self.ref_date_,
    "Target date lies before basket inception",
  )
  let alive = self.liveList(end_date=date)
  let keys = self.defaultKeys()
  let result = []
  for index in alive {
    result.push(keys[index])
  }
  result
}

///|
pub fn Basket::remainingSize(
  self : Basket,
  end_date? : @time.Date,
) -> Int32 raise @base.QlError {
  match end_date {
    Some(date) => self.remainingDefaultKeys(end_date=date).length()
    None => {
      self.refresh_eval_date_cache()
      self.eval_date_live_list.length()
    }
  }
}

///|
pub fn Basket::remainingProbabilities(
  self : Basket,
  date : @time.Date,
) -> Array[Double] raise @base.QlError {
  @base.ql_require(
    date >= self.ref_date_,
    "Target date lies before basket inception",
  )
  // Preserve the v1.44 indexing: query the first N pool entries, where N is
  // the count of names live at the evaluation date.
  let live_count = self.liveList().length()
  let names = self.pool_.names()
  let keys = self.defaultKeys()
  let result = []
  for index in 0..<live_count {
    let curve = self.pool_
      .get(names[index])
      .defaultProbability(keys[index])
      .get()
    result.push(
      @credit_ts.DefaultProbabilityTermStructure::default_probability(
        curve,
        date,
        extrapolate=true,
      ),
    )
  }
  result
}

///|
pub fn Basket::remainingAttachmentAmount(
  self : Basket,
  end_date? : @time.Date,
) -> Double raise @base.QlError {
  let date = match end_date {
    Some(date) => date
    None => {
      self.refresh_eval_date_cache()
      return self.eval_date_attachment_amount
    }
  }
  @base.ql_require(
    date >= self.ref_date_,
    "Target date lies before basket inception",
  )
  let loss = self.settledLoss(end_date=date)
  Double::min(
    self.detachment_amount_,
    self.attachment_amount_ + Double::max(0.0, loss - self.attachment_amount_),
  )
}

///|
pub fn Basket::remainingDetachmentAmount(
  self : Basket,
  end_date? : @time.Date,
) -> Double raise @base.QlError {
  let date = match end_date {
    Some(date) => date
    None => {
      self.refresh_eval_date_cache()
      return self.eval_date_detachment_amount
    }
  }
  @base.ql_require(
    date >= self.ref_date_,
    "Target date lies before basket inception",
  )
  self.detachment_amount_
}

///|
pub fn Basket::remainingTrancheNotional(
  self : Basket,
  end_date? : @time.Date,
) -> Double raise @base.QlError {
  self.calculate_basket()
  match end_date {
    None => self.eval_date_detachment_amount - self.eval_date_attachment_amount
    Some(date) =>
      self.remainingDetachmentAmount(end_date=date) -
      self.remainingAttachmentAmount(end_date=date)
  }
}

///|
pub fn Basket::setLossModel(
  self : Basket,
  model : &DefaultLossModel?,
) -> Unit raise @base.QlError {
  let previous_model_revision = self.loss_model_revision()
  let model_notified = previous_model_revision != self.eval_date_model_revision
  if model_notified {
    self.refresh_eval_date_cache()
  }
  match self.loss_model_ {
    Some(old) =>
      ignore(
        @observe.Observable::node(self).unregister_with(
          @observe.Observable::node(old),
        ),
      )
    None => ()
  }
  self.loss_model_ = model
  match model {
    Some(value) =>
      @observe.Node::register_with(
        @observe.Observable::node(self),
        @observe.Observable::node(value),
      )
    None => ()
  }
  // Registration changes the lazy object's revision. Start observing the
  // model at its current revision without rebuilding the basket status.
  self.eval_date_model_revision = self.loss_model_revision()
  self.lazy_base.update()
}

///|
fn Basket::loss_model(self : Basket) -> &DefaultLossModel raise @base.QlError {
  match self.loss_model_ {
    Some(model) => model
    None => @base.ql_fail("Basket has no default loss model assigned.")
  }
}

///|
fn Basket::calculate_basket(self : Basket) -> Unit raise @base.QlError {
  self.refresh_eval_date_cache()
  @base.ql_wrap(fn() raise { @observe.LazyObjectBehavior::calculate(self) })
}

///|
pub fn Basket::expectedTrancheLoss(
  self : Basket,
  date : @time.Date,
) -> Double raise @base.QlError {
  self.calculate_basket()
  self.cumulatedLoss() +
  DefaultLossModel::expectedTrancheLoss(self.loss_model(), date)
}

///|
pub fn Basket::probOverLoss(
  self : Basket,
  date : @time.Date,
  loss_fraction : Double,
) -> Double raise @base.QlError {
  self.calculate_basket()
  if self.eval_date_remaining_notional == 0.0 {
    return 1.0
  }
  let portfolio_loss = self.attachment_amount_ +
    (self.detachment_amount_ - self.attachment_amount_) * loss_fraction
  let model_loss = (portfolio_loss - self.eval_date_attachment_amount) /
    (self.detachment_amount_ - self.eval_date_attachment_amount)
  if portfolio_loss < 0.0 {
    return 1.0
  }
  DefaultLossModel::probOverLoss(self.loss_model(), date, model_loss)
}

///|
pub fn Basket::percentile(
  self : Basket,
  date : @time.Date,
  probability : Double,
) -> Double raise @base.QlError {
  self.calculate_basket()
  DefaultLossModel::percentile(self.loss_model(), date, probability)
}

///|
pub fn Basket::expectedShortfall(
  self : Basket,
  date : @time.Date,
  probability : Double,
) -> Double raise @base.QlError {
  self.calculate_basket()
  DefaultLossModel::expectedShortfall(self.loss_model(), date, probability)
}

///|
pub fn Basket::splitVaRLevel(
  self : Basket,
  date : @time.Date,
  loss : Double,
) -> Array[Double] raise @base.QlError {
  self.calculate_basket()
  DefaultLossModel::splitVaRLevel(self.loss_model(), date, loss)
}

///|
pub fn Basket::lossDistribution(
  self : Basket,
  date : @time.Date,
) -> @sorted_map.SortedMap[Double, Double] raise @base.QlError {
  self.calculate_basket()
  DefaultLossModel::lossDistribution(self.loss_model(), date)
}

///|
pub fn Basket::densityTrancheLoss(
  self : Basket,
  date : @time.Date,
  loss_fraction : Double,
) -> Double raise @base.QlError {
  self.calculate_basket()
  DefaultLossModel::densityTrancheLoss(self.loss_model(), date, loss_fraction)
}

///|
pub fn Basket::defaultCorrelation(
  self : Basket,
  date : @time.Date,
  i_name : Int32,
  j_name : Int32,
) -> Double raise @base.QlError {
  self.calculate_basket()
  DefaultLossModel::defaultCorrelation(self.loss_model(), date, i_name, j_name)
}

///|
pub fn Basket::probsBeingNthEvent(
  self : Basket,
  n : Int32,
  date : @time.Date,
) -> Array[Double] raise @base.QlError {
  let already_defaulted = self.pool_.size() - self.remainingNames().length()
  if already_defaulted >= n {
    return Array::make(self.remainingNames().length(), 0.0)
  }
  self.calculate_basket()
  DefaultLossModel::probsBeingNthEvent(
    self.loss_model(),
    n - already_defaulted,
    date,
  )
}

///|
pub fn Basket::probAtLeastNEvents(
  self : Basket,
  n : Int32,
  date : @time.Date,
) -> Double raise @base.QlError {
  self.calculate_basket()
  DefaultLossModel::probAtLeastNEvents(self.loss_model(), n, date)
}

///|
pub fn Basket::recoveryRate(
  self : Basket,
  date : @time.Date,
  i_name : Int32,
) -> Double raise @base.QlError {
  self.calculate_basket()
  let keys = self.defaultKeys()
  DefaultLossModel::expectedRecovery(
    self.loss_model(),
    date,
    i_name,
    keys[i_name],
  )
}
