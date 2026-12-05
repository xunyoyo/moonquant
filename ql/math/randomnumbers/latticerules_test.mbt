///|
fn assert_lattice_rule_checksums(
  rule : Array[Double],
  expected_sum : Double,
  expected_weighted_sum : Double,
) -> Unit raise {
  assert_eq(rule.length(), 3600)
  let mut sum = 0.0
  let mut weighted_sum = 0.0
  for index, value in rule {
    sum += value
    weighted_sum += (index + 1).to_double() * value
  }
  assert_eq(sum, expected_sum)
  assert_eq(weighted_sum, expected_weighted_sum)
}

///|
test "LatticeRule returns all four QuantLib tables" {
  let a = @randomnumbers.LatticeRule::get_rule(
    @randomnumbers.LatticeRuleType::A,
    1024,
  )
  let b = @randomnumbers.LatticeRule::get_rule(
    @randomnumbers.LatticeRuleType::B,
    1024,
  )
  let c = @randomnumbers.LatticeRule::get_rule(
    @randomnumbers.LatticeRuleType::C,
    1024,
  )
  let d = @randomnumbers.LatticeRule::get_rule(
    @randomnumbers.LatticeRuleType::D,
    1024,
  )

  assert_eq(a[0], 1.0)
  assert_eq(a[1], 182667.0)
  assert_eq(a[2], 469891.0)
  assert_eq(b[2], 213731.0)
  assert_eq(c[1], 433461.0)
  assert_eq(d[2], 279195.0)
  assert_lattice_rule_checksums(a, 944917472.0, 1693141906188.0)
  assert_lattice_rule_checksums(b, 934237306.0, 1680207829662.0)
  assert_lattice_rule_checksums(c, 951485578.0, 1718666288604.0)
  assert_lattice_rule_checksums(d, 948065852.0, 1722452541530.0)

  a[0] = 99.0
  assert_eq(
    @randomnumbers.LatticeRule::get_rule(
      @randomnumbers.LatticeRuleType::A,
      1024,
    )[0],
    1.0,
  )
}

///|
test "LatticeRule validates the modulus range" {
  let invalid : Result[Array[Double], @base.QlError] = Ok(
    @randomnumbers.LatticeRule::get_rule(
      @randomnumbers.LatticeRuleType::A,
      1023,
    ),
  ) catch {
    error => Err(error)
  }
  assert_true(
    invalid
    is Err(
      @base.QlError::Requirement(
        "N must be between 2 to 10 and 2 to the 20 for these lattice rules ",
      ),
    ),
  )

  let maximum_supported = @randomnumbers.LatticeRule::get_rule(
    @randomnumbers.LatticeRuleType::D,
    1769945761,
  )
  assert_eq(maximum_supported.length(), 3600)

  let above_maximum : Result[Array[Double], @base.QlError] = Ok(
    @randomnumbers.LatticeRule::get_rule(
      @randomnumbers.LatticeRuleType::D,
      1769945762,
    ),
  ) catch {
    error => Err(error)
  }
  assert_true(above_maximum is Err(@base.QlError::Requirement(_)))
}
