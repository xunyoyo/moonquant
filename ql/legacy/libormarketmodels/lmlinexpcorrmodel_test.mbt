// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lmlinexpcorrmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Klaus Spanderen

///|
test "linear exponential parameter errors preserve both matrix caches" {
  let model : &@libormarketmodels.LmCorrelationModel = @libormarketmodels.LmLinearExponentialCorrelationModel::new(
    3, 0.5, 0.2,
  )
  let state = @linear_algebra.QlArray::new(0)
  let old_correlation = model.correlation(0.0, state)
  let old_root = model.pseudo_sqrt(0.0, state)
  let models = correlation_model_and_wrappers(model)
  for row in [("rho", 0.2, 0.3), ("beta", 0.4, 0.6)] {
    let (failing_parameter, rho_value, beta_value) = row
    let calls : Array[String] = []
    let rho = correlation_parameter(rho_value, fn() raise {
      calls.push("rho")
      assert_eq(model.params()[0].params()[0], rho_value)
      assert_eq(model.params()[1].params()[0], beta_value)
      assert_true(model.correlation(0.0, state) == old_correlation)
      if failing_parameter == "rho" {
        @base.ql_fail("rho evaluation failed")
      }
      rho_value
    })
    let beta = correlation_parameter(beta_value, fn() raise {
      calls.push("beta")
      assert_eq(model.params()[0].params()[0], rho_value)
      assert_eq(model.params()[1].params()[0], beta_value)
      assert_true(model.correlation(0.0, state) == old_correlation)
      @base.ql_fail("beta evaluation failed")
    })
    let failure = Ok(model.setParams([rho, beta])) catch { error => Err(error) }
    match failure {
      Err(error) =>
        assert_eq(error.message(), "\{failing_parameter} evaluation failed")
      Ok(_) => fail("expected \{failing_parameter} evaluation to fail")
    }
    assert_eq(
      calls,
      if failing_parameter == "rho" {
        ["rho"]
      } else {
        ["rho", "beta"]
      },
    )
    assert_eq(model.params()[0].params()[0], rho_value)
    assert_eq(model.params()[1].params()[0], beta_value)
    for view in models {
      assert_true(view.correlation(0.0, state) == old_correlation)
      assert_true(view.pseudo_sqrt(0.0, state) == old_root)
    }
  }
}

///|
test "linear exponential factorization errors leave the raw correlation visible" {
  let model : &@libormarketmodels.LmCorrelationModel = @libormarketmodels.LmLinearExponentialCorrelationModel::new(
    3, 0.5, 0.2,
  )
  let state = @linear_algebra.QlArray::new(0)
  let old_root = model.pseudo_sqrt(0.0, state)
  let models = correlation_model_and_wrappers(model)
  let rho = correlation_parameter(-0.9, () => -0.9)
  let beta = correlation_parameter(3.0, () => 3.0)
  let failure = Ok(model.setParams([rho, beta])) catch { error => Err(error) }
  match failure {
    Err(error) =>
      assert_true(error.message().starts_with("negative eigenvalue"))
    Ok(_) => fail("expected factorization to reject the raw correlation")
  }
  assert_eq(model.params()[0].call(0.0), -0.9)
  assert_eq(model.params()[1].call(0.0), 3.0)
  let expected = -0.9 + 1.9 * @core_math.exp(-3.0)
  for view in models {
    assert_true(
      (view.correlation_at(0, 1, 0.0, state) - expected).abs() < 1.0e-14,
    )
    assert_true(
      (view.correlation(0.0, state)[(1, 0)] - expected).abs() < 1.0e-14,
    )
    assert_true(view.pseudo_sqrt(0.0, state) == old_root)
  }

  model.setParams([correlation_parameter(0.2, () => 0.2), beta])
  for view in models {
    let root = view.pseudo_sqrt(0.0, state)
    assert_true(root != old_root)
    let reconstructed = root.mul_checked(@linear_algebra.transpose(root))
    assert_true(view.correlation(0.0, state) == reconstructed)
  }
}
