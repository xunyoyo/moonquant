// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lmexpcorrmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006 Klaus Spanderen

///|
priv struct CorrelationParameterProbe {
  evaluate : () -> Double raise
}

///|
impl @models.ParameterImpl for CorrelationParameterProbe with fn value(
  self,
  _params,
  _time,
) raise {
  (self.evaluate)()
}

///|
fn correlation_parameter(
  marker : Double,
  evaluate : () -> Double raise,
) -> @models.Parameter raise {
  let probe : CorrelationParameterProbe = { evaluate, }
  let parameter = @models.Parameter::with_implementation(
    1,
    Some(probe),
    @optimization.NoConstraint::new(),
  )
  parameter.set_param(0, marker)
  parameter
}

///|
fn correlation_model_and_wrappers(
  model : &@libormarketmodels.LmCorrelationModel,
) -> Array[&@libormarketmodels.LmCorrelationModel] {
  let wrapper = @libormarketmodels.LmConstWrapperCorrelationModel::new(model)
  let nested = @libormarketmodels.LmConstWrapperCorrelationModel::new(wrapper)
  [model, wrapper, nested]
}

///|
test "exponential correlation installs parameters before evaluating them" {
  let model : &@libormarketmodels.LmCorrelationModel = @libormarketmodels.LmExponentialCorrelationModel::new(
    3, 0.2,
  )
  let state = @linear_algebra.QlArray::new(0)
  let old_correlation = model.correlation(0.0, state)
  let old_root = model.pseudo_sqrt(0.0, state)
  let models = correlation_model_and_wrappers(model)
  let rho = correlation_parameter(0.8, fn() raise {
    assert_eq(model.params()[0].params()[0], 0.8)
    assert_true(model.correlation(0.0, state) == old_correlation)
    assert_true(model.pseudo_sqrt(0.0, state) == old_root)
    @base.ql_fail("rho evaluation failed")
  })
  let failure = Ok(model.setParams([rho])) catch { error => Err(error) }
  match failure {
    Err(error) => assert_eq(error.message(), "rho evaluation failed")
    Ok(_) => fail("expected rho evaluation to fail")
  }
  assert_eq(model.params()[0].params()[0], 0.8)
  for view in models {
    assert_true(view.correlation(0.0, state) == old_correlation)
    assert_true(view.pseudo_sqrt(0.0, state) == old_root)
  }

  model.setParams([correlation_parameter(0.8, () => 0.8)])
  for view in models {
    assert_eq(view.correlation_at(0, 1, 0.0, state), @core_math.exp(-0.8))
    assert_true(view.pseudo_sqrt(0.0, state) != old_root)
  }
}
