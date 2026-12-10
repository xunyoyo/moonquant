///|
test "Recovery quote conventional values and ISDA map match the five defined seniorities" {
  assert_eq(
    @credit.RecoveryRateQuote::conventional_recovery(@credit.SecDom),
    0.65,
  )
  assert_eq(
    @credit.RecoveryRateQuote::conventional_recovery(@credit.SnrFor),
    0.4,
  )
  assert_eq(
    @credit.RecoveryRateQuote::conventional_recovery(@credit.SubLT2),
    0.2,
  )
  assert_eq(
    @credit.RecoveryRateQuote::conventional_recovery(@credit.JrSubT2),
    0.2,
  )
  assert_eq(
    @credit.RecoveryRateQuote::conventional_recovery(@credit.PrefT1),
    0.15,
  )
  let recoveries = @credit.make_isda_conv_map()
  assert_eq(recoveries.get(@credit.SecDom), Some(0.65))
  assert_eq(recoveries.get(@credit.PrefT1), Some(0.15))
  assert_eq(recoveries.get(@credit.NoSeniority), None)
  let no_seniority = Ok(
    @credit.RecoveryRateQuote::conventional_recovery(@credit.NoSeniority),
  ) catch {
    error => Err(error)
  }
  assert_true(
    no_seniority
    is Err(@base.QlError::Failure("no conventional recovery for NoSeniority")),
  )
}

///|
test "Recovery quote only checks the fractional range on construction" {
  let quote = @credit.RecoveryRateQuote::new(
    value=0.25,
    seniority=@credit.SnrFor,
  )
  assert_eq(quote.set_value(value=1.25), 1.0)
  assert_eq(quote.value(), 1.25)
  quote.reset()
  assert_false(quote.is_valid())
  assert_true(quote.seniority() == @credit.NoSeniority)
}
