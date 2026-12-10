///|
test "Constant recovery ignores dates and requested seniority" {
  let model = @credit.ConstantRecoveryModel::with_recovery(
    0.4,
    seniority=@credit.SnrFor,
  )
  let seniorities = [
    @credit.SecDom,
    @credit.SnrFor,
    @credit.SubLT2,
    @credit.JrSubT2,
    @credit.PrefT1,
    @credit.NoSeniority,
  ]
  for seniority in seniorities {
    let key = @credit.DefaultProbKey::new([], Default::default(), seniority)
    assert_true(model.applies_to_seniority(seniority))
    assert_eq(
      model.recovery_value(@time.Date::min_date(), default_key=key),
      0.4,
    )
    assert_eq(
      model.recovery_value(@time.Date::max_date(), default_key=key),
      0.4,
    )
  }
  assert_eq(model.recovery_value(Default::default()), 0.4)
  let polymorphic : &@credit.RecoveryRateModel = model
  assert_eq(polymorphic.recovery_value(Default::default()), 0.4)
  for recovery in [0.0, 1.0] {
    assert_eq(
      @credit.ConstantRecoveryModel::with_recovery(recovery).recovery_value(
        Default::default(),
      ),
      recovery,
    )
  }
  let invalid = Ok(@credit.ConstantRecoveryModel::with_recovery(-0.1)) catch {
    error => Err(error)
  }
  assert_true(invalid is Err(@base.QlError::Requirement(_)))
}

///|
test "Constant recovery handle tracks values relinks and explicit updates" {
  let quote = @credit.RecoveryRateQuote::new(value=0.25)
  let handle = @observe.Handle::new(fn(value : @credit.RecoveryRateQuote) {
    @observe.Observable::node(value)
  })
  handle.link_to(Some(quote))
  let model = @credit.ConstantRecoveryModel::new(handle)
  let observer = @observe.Node::new()
  observer.register_with(@observe.Observable::node(model))
  let before = observer.verify()
  ignore(quote.set_value(value=0.5))
  assert_true(observer.verify() > before)
  assert_eq(model.recovery_value(Default::default()), 0.5)
  let before = observer.verify()
  let replacement = @credit.RecoveryRateQuote::new(value=0.75)
  handle.link_to(Some(replacement))
  assert_true(observer.verify() > before)
  assert_eq(model.recovery_value(Default::default()), 0.75)
  let before = observer.verify()
  ignore(quote.set_value(value=0.1))
  assert_eq(observer.verify(), before)
  let before = observer.verify()
  model.update()
  assert_true(observer.verify() > before)
  replacement.reset()
  let invalid = Ok(model.recovery_value(Default::default())) catch {
    error => Err(error)
  }
  assert_true(
    invalid is Err(@base.QlError::Postcondition("invalid Recovery Quote")),
  )
  // set_value preserves the quote's constructor-only range validation.
  ignore(replacement.set_value(value=1.25))
  assert_eq(model.recovery_value(Default::default()), 1.25)
  handle.reset()
  let empty = Ok(model.recovery_value(Default::default())) catch {
    error => Err(error)
  }
  assert_true(empty is Err(@base.QlError::Failure("empty handle")))
}

///|
test "Constant recovery accepts an initially empty handle" {
  let handle = @observe.Handle::new(fn(value : @credit.RecoveryRateQuote) {
    @observe.Observable::node(value)
  })
  let model = @credit.ConstantRecoveryModel::new(handle)
  let empty = Ok(model.recovery_value(Default::default())) catch {
    error => Err(error)
  }
  assert_true(empty is Err(@base.QlError::Failure("empty handle")))
  handle.link_to(Some(@credit.RecoveryRateQuote::new(value=0.3)))
  assert_eq(model.recovery_value(Default::default()), 0.3)
}

///|
struct RecoveryModelProbe {
  base : @credit.RecoveryRateModelBase
}

///|
impl @observe.Observable for RecoveryModelProbe with fn node(self) {
  self.base.node()
}

///|
impl @credit.RecoveryRateModel for RecoveryModelProbe with fn recovery_rate_model_base(
  self,
) {
  self.base
}

///|
impl @credit.RecoveryRateModel for RecoveryModelProbe with fn applies_to_seniority(
  _self,
  seniority,
) {
  seniority == @credit.SnrFor
}

///|
impl @credit.RecoveryRateModel for RecoveryModelProbe with fn recovery_value_impl(
  _self,
  date,
  key,
) raise @base.QlError {
  if key.seniority() == @credit.NoSeniority {
    date.serial_number().to_double()
  } else {
    @base.null()
  }
}

///|
test "Recovery model default wrapper dispatches to derived calculation" {
  let model : &@credit.RecoveryRateModel = RecoveryModelProbe::{
    base: @credit.RecoveryRateModelBase::new(),
  }
  let date = @time.Date::min_date()
  assert_eq(model.recovery_value(date), date.serial_number().to_double())
  let key = @credit.DefaultProbKey::new([], Default::default(), @credit.SnrFor)
  assert_true(@base.is_null(model.recovery_value(date, default_key=key)))
  assert_true(model.applies_to_seniority(@credit.SnrFor))
  assert_false(model.applies_to_seniority(@credit.NoSeniority))
}
