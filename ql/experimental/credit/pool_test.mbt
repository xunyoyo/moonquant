///|
test "Pool preserves issuer membership and its default trigger" {
  let pool = @credit.Pool::new()
  let key = @credit.DefaultProbKey::empty()
  let handle : @observe.Handle[&@credit_ts.DefaultProbabilityTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  let issuer = @credit.Issuer::new(probabilities=[(key, handle)])
  assert_eq(pool.size(), 0)
  assert_true(pool.defaultKeys().is_empty())
  pool.setTime("issuer", 3.0)
  assert_false(pool.has("issuer"))
  let time = Ok(pool.getTime("issuer")) catch { error => Err(error) }
  assert_true(time is Err(@base.QlError::Requirement("issuer not found")))

  pool.add("issuer", issuer)
  assert_eq(pool.getTime("issuer"), 0.0)
  pool.setTime("issuer", 4.0)
  pool.add("issuer", @credit.Issuer::new(), contract_trigger=key)
  assert_eq(pool.size(), 1)
  assert_true(pool.get("issuer").defaultProbability(key).empty())
  assert_eq(pool.getTime("issuer"), 4.0)
  let trigger = pool.defaultKey("issuer")
  assert_true(trigger.currency().empty())
  assert_true(trigger.seniority() == @credit.Seniority::senior_sec())
  let events = trigger.event_types()
  guard events is [failure, bankruptcy, restructuring] else {
    fail("expected three events in the default trigger")
  }
  guard failure.as_failure_to_pay() is Some(failure_to_pay) else {
    fail("expected a FailureToPay event")
  }
  assert_true(failure_to_pay.grace_period() == Default::default())
  assert_eq(failure_to_pay.amount_required(), 1.0)
  assert_true(bankruptcy.default_type() == @credit.Bankruptcy)
  assert_true(restructuring.default_type() == @credit.Restructuring)
  assert_true(restructuring.restructuring_type() == @credit.Restructuring::cr())
}

///|
test "Pool returns keys by name and retains them across clear" {
  let pool = @credit.Pool::new()
  let issuer = @credit.Issuer::new()
  let first = @credit.DefaultProbKey::new(
    [],
    Default::default(),
    @credit.SecDom,
  )
  let second = @credit.DefaultProbKey::new(
    [],
    Default::default(),
    @credit.SnrFor,
  )
  let third = @credit.DefaultProbKey::new(
    [],
    Default::default(),
    @credit.SubLT2,
  )
  let fourth = @credit.DefaultProbKey::new(
    [],
    Default::default(),
    @credit.JrSubT2,
  )
  pool.add("z", issuer, contract_trigger=second)
  pool.add("\u{10000}", issuer, contract_trigger=fourth)
  pool.add("aa", issuer, contract_trigger=first)
  pool.add("\u{E000}", issuer, contract_trigger=third)
  let names = pool.names()
  assert_eq(names, ["z", "\u{10000}", "aa", "\u{E000}"])
  names[0] = "other"
  assert_eq(pool.names()[0], "z")
  let keys = pool.defaultKeys()
  assert_true(keys == [first, second, third, fourth])
  keys[0] = fourth
  assert_true(pool.defaultKeys()[0] == first)

  pool.setTime("z", 5.0)
  pool.clear()
  assert_false(pool.has("z"))
  assert_eq(pool.size(), 0)
  assert_true(pool.names().is_empty())
  assert_true(pool.defaultKeys() == [first, second, third, fourth])
  let key = Ok(pool.defaultKey("z")) catch { error => Err(error) }
  let missing_issuer = Ok(pool.get("z")) catch { error => Err(error) }
  assert_true(key is Err(@base.QlError::Requirement("z not found")))
  assert_true(missing_issuer is Err(@base.QlError::Requirement("z not found")))
  pool.add("z", issuer, contract_trigger=third)
  assert_eq(pool.getTime("z"), 0.0)
  assert_true(pool.defaultKey("z") == third)
  assert_true(pool.defaultKeys() == [first, third, third, fourth])
}

///|
test "Pool accepts a North American corporate key with custom terms" {
  let pool = @credit.Pool::new()
  let grace = @time.Period::new(7, @time.Days)
  let corporate_key = @credit.NorthAmericaCorpDefaultKey::new(
    Default::default(),
    @credit.SnrFor,
    grace_failure_to_pay=grace,
    amount_failure=125_000.0,
    restructuring_type=@credit.ModifiedRestructuring,
  )
  pool.add(
    "issuer",
    @credit.Issuer::new(),
    contract_trigger=corporate_key.as_default_prob_key(),
  )
  let key = pool.defaultKey("issuer")
  assert_true(key.seniority() == @credit.SnrFor)
  guard key.event_types() is [failure, _, restructuring] &&
    failure.as_failure_to_pay() is Some(failure_to_pay) else {
    fail("expected the corporate key's FailureToPay and restructuring events")
  }
  assert_true(failure_to_pay.grace_period() == grace)
  assert_eq(failure_to_pay.amount_required(), 125_000.0)
  assert_true(
    restructuring.restructuring_type() == @credit.ModifiedRestructuring,
  )
}
