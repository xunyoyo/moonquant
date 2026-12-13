///|
test "closed-form ZABR volatilities for beta and gamma equal to one" {
  let model = @zabr.ZabrModel::new(1.0, 0.05, 0.25, 1.0, 0.3, -0.25, 1.0)
  let strikes = [0.04, 0.05, 0.075]
  assert_eq(model.expiry_time(), 1.0)
  assert_eq(model.forward(), 0.05)
  assert_eq(model.alpha(), 0.25)
  assert_eq(model.beta(), 1.0)
  assert_eq(model.nu(), 0.3)
  assert_eq(model.rho(), -0.25)
  assert_eq(model.gamma(), 1.0)
  let lognormal = model.lognormal_volatility_vector(strikes)
  let normal = model.normal_volatility_vector(strikes)
  let local_vol = model.local_volatility_vector(strikes)
  assert_eq(lognormal[1], 0.25)
  assert_eq(normal[1], 0.0125)
  assert_eq(local_vol[1], 0.0125)
  for i in [0, 2] {
    let strike = strikes[i]
    let log_moneyness = @core_math.ln(0.05 / strike)
    let z = 1.2 * log_moneyness
    let j = (1.0 + z * (z + 0.5)).sqrt()
    let distance = @core_math.ln((j + z + 0.25) / 1.25) / 0.3
    assert_true((lognormal[i] - log_moneyness / distance).abs() < 1.0e-14)
    assert_true((normal[i] - (0.05 - strike) / distance).abs() < 1.0e-14)
    assert_true((local_vol[i] - 0.25 * strike * j).abs() < 1.0e-14)
    assert_eq(model.lognormal_volatility(strike), lognormal[i])
    assert_eq(model.normal_volatility(strike), normal[i])
    assert_eq(model.local_volatility(strike), local_vol[i])
  }
  let nonpositive = Ok(model.normal_volatility(0.0)) catch {
    error => Err(error)
  }
  assert_true(nonpositive is Err(@base.Requirement(_)))
}

///|
test "ZABR integrates from the forward in both directions" {
  let model = @zabr.ZabrModel::new(1.0, 0.05, 0.2, 0.0, 0.04, 0.0, 2.0)
  assert_true((model.nu() - 0.2).abs() < 1.0e-15)
  let strikes = [-0.02, 0.01, 0.05, 0.07, 0.12]
  let normal = model.normal_volatility_vector(strikes)
  let local_vol = model.local_volatility_vector(strikes)
  // With gamma=2 and rho=0, u(y)=sin(nu*y)/nu solves the ODE.
  for i, strike in strikes {
    let z = 0.2 * (0.05 - strike)
    let expected_normal = if z == 0.0 {
      0.2
    } else {
      0.2 * z / @core_math.sin(z)
    }
    assert_true((normal[i] - expected_normal).abs() < 1.0e-10)
    assert_true((local_vol[i] - 0.2 / @core_math.cos(z)).abs() < 1.0e-10)
    assert_true((model.normal_volatility(strike) - normal[i]).abs() < 1.0e-10)
    assert_true((model.local_volatility(strike) - local_vol[i]).abs() < 1.0e-10)
  }
  let duplicate = Ok(model.local_volatility_vector([0.04, 0.04])) catch {
    error => Err(error)
  }
  assert_true(duplicate is Err(@base.Requirement(_)))
  let empty = Ok(model.lognormal_volatility_vector([])) catch {
    error => Err(error)
  }
  assert_true(empty is Err(@base.Requirement(_)))
}

///|
test "ZABR finite difference call prices near the constant normal volatility limit" {
  let model = @zabr.ZabrModel::new(0.25, 0.05, 0.005, 0.0, 0.0001, 0.2, 1.0)
  let strikes = [0.048, 0.052]
  let prices = model.fd_price_vector(strikes)
  let pdf = @distributions.NormalDistribution::new()
  let cdf = @distributions.CumulativeNormalDistribution::new()
  for i, strike in strikes {
    let spread = 0.05 - strike
    let d = spread / 0.0025
    let expected = spread * cdf.evaluate(d) + 0.0025 * pdf.evaluate(d)
    assert_true((prices[i] - expected).abs() < 3.0e-6)
    assert_eq(model.fd_price(strike), prices[i])
  }
  let d = (0.05 - strikes[1]) / 0.0025
  let expected = (0.05 - strikes[1]) * cdf.evaluate(d) +
    0.0025 * pdf.evaluate(d)
  assert_true((model.full_fd_price(strikes[1]) - expected).abs() < 5.0e-6)
}
