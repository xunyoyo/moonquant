///|
test "percentage and fractional tolerances use different units" {
  @testkit.assert_close_fraction(101.0, 100.0, 0.02)
  @testkit.assert_close_percent(101.0, 100.0, 2.0)
  assert_true(
    (Some(@testkit.assert_close_percent(101.0, 100.0, 0.02)) catch {
      _ => None
    })
    is None,
  )
  assert_true(
    (Some(@testkit.assert_close_fraction(80.0, 100.0, 0.21)) catch {
      _ => None
    })
    is None,
  )
  @testkit.assert_close_fraction(0.0, 0.0, 0.0)
  @testkit.assert_golden(1.0e-15, 0.0, atol=1.0e-14, rtol=0.0)
  assert_true(
    (Some(@testkit.assert_golden(101.0, 100.0, atol=0.0, rtol=0.001)) catch {
      _ => None
    })
    is None,
  )
}

///|
test "golden JSON is parsed and decoded" {
  let fixture : Map[String, Double] = @testkit.read_golden_json(
    "{\"price\": 3.5}",
  )
  assert_eq(fixture.get("price"), Some(3.5))
  let invalid : Map[String, Double]? = Some(
    @testkit.read_golden_json("{\"price\": 3.5, \"price\": 4.0}"),
  ) catch {
    _ => None
  }
  assert_true(invalid is None)
}
