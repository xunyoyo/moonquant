// Ported from QuantLib v1.44 ql/experimental/credit/defaultlossmodel.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
/// Shared state for loss models. `basket` is the C++ protected basket_ handle.
pub struct DefaultLossModelBase {
  priv basket : @observe.Handle[Basket]
  priv node : @observe.Node
}

///|
pub fn DefaultLossModelBase::new() -> DefaultLossModelBase {
  {
    basket: @observe.Handle::new(@observe.Observable::node),
    node: @observe.Node::new(),
  }
}

///|
pub fn DefaultLossModelBase::node(self : DefaultLossModelBase) -> @observe.Node {
  self.node
}

///|
pub fn DefaultLossModelBase::basket(
  self : DefaultLossModelBase,
) -> Basket raise @base.QlError {
  self.basket.get()
}

///|
pub(open) trait DefaultLossModel: @observe.Observable {
  fn default_loss_model_base(Self) -> DefaultLossModelBase
  fn reset_model(Self) -> Unit raise @base.QlError
  fn basket(Self) -> Basket raise @base.QlError = _
  fn expectedTrancheLoss(Self, @time.Date) -> Double raise @base.QlError = _
  fn probOverLoss(Self, @time.Date, Double) -> Double raise @base.QlError = _
  fn percentile(Self, @time.Date, Double) -> Double raise @base.QlError = _
  fn expectedShortfall(Self, @time.Date, Double) -> Double raise @base.QlError = _
  fn splitVaRLevel(Self, @time.Date, Double) -> Array[Double] raise @base.QlError = _
  fn splitESFLevel(Self, @time.Date, Double) -> Array[Double] raise @base.QlError = _
  fn lossDistribution(Self, @time.Date) -> @sorted_map.SortedMap[Double, Double] raise @base.QlError = _
  fn densityTrancheLoss(Self, @time.Date, Double) -> Double raise @base.QlError = _
  fn probsBeingNthEvent(Self, Int32, @time.Date) -> Array[Double] raise @base.QlError = _
  fn defaultCorrelation(Self, @time.Date, Int32, Int32) -> Double raise @base.QlError = _
  fn probAtLeastNEvents(Self, Int32, @time.Date) -> Double raise @base.QlError = _
  fn expectedRecovery(Self, @time.Date, Int32, DefaultProbKey) -> Double raise @base.QlError = _
}

///|
impl DefaultLossModel with fn basket(self) raise @base.QlError {
  self.default_loss_model_base().basket()
}

///|
// Basket links the model before invoking the model's reset hook.
fn bind_default_loss_model(
  model : &DefaultLossModel,
  basket : Basket,
) -> Unit raise @base.QlError {
  let base = DefaultLossModel::default_loss_model_base(model)
  let already_linked = if base.basket.empty() {
    false
  } else {
    physical_equal(base.basket.get(), basket)
  }
  if !already_linked {
    base.basket.link_to(Some(basket), register_as_observer=false)
    DefaultLossModel::reset_model(model)
  }
}

///|
impl DefaultLossModel with fn expectedTrancheLoss(_self, _date) raise @base.QlError {
  @base.ql_fail("expectedTrancheLoss Not implemented for this model.")
}

///|
impl DefaultLossModel with fn probOverLoss(_self, _date, _loss_fraction) raise @base.QlError {
  @base.ql_fail("probOverLoss Not implemented for this model.")
}

///|
impl DefaultLossModel with fn percentile(_self, _date, _percentile) raise @base.QlError {
  @base.ql_fail("percentile Not implemented for this model.")
}

///|
impl DefaultLossModel with fn expectedShortfall(_self, _date, _percentile) raise @base.QlError {
  @base.ql_fail("eSF Not implemented for this model.")
}

///|
impl DefaultLossModel with fn splitVaRLevel(_self, _date, _loss) raise @base.QlError {
  @base.ql_fail("splitVaRLevel Not implemented for this model.")
}

///|
impl DefaultLossModel with fn splitESFLevel(_self, _date, _loss) raise @base.QlError {
  @base.ql_fail("splitESFLevel Not implemented for this model.")
}

///|
impl DefaultLossModel with fn lossDistribution(_self, _date) raise @base.QlError {
  @base.ql_fail("lossDistribution Not implemented for this model.")
}

///|
impl DefaultLossModel with fn densityTrancheLoss(_self, _date, _loss_fraction) raise @base.QlError {
  @base.ql_fail("densityTrancheLoss Not implemented for this model.")
}

///|
impl DefaultLossModel with fn probsBeingNthEvent(_self, _n, _date) raise @base.QlError {
  @base.ql_fail("probsBeingNthEvent Not implemented for this model.")
}

///|
impl DefaultLossModel with fn defaultCorrelation(_self, _date, _i_name, _j_name) raise @base.QlError {
  @base.ql_fail("defaultCorrelation Not implemented for this model.")
}

///|
impl DefaultLossModel with fn probAtLeastNEvents(_self, _n, _date) raise @base.QlError {
  @base.ql_fail("probAtLeastNEvents Not implemented for this model.")
}

///|
impl DefaultLossModel with fn expectedRecovery(_self, _date, _i_name, _key) raise @base.QlError {
  @base.ql_fail("expected recovery Not implemented for this model.")
}
