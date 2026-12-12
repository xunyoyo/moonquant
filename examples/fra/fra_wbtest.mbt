// Whitebox tests for the FRA example.  Reference values come from
// QuantLib-Python 1.44 run on the same inputs as FRA.cpp, see REFERENCE.md.

///|
fn check_close(
  name : String,
  actual : Double,
  expected : Double,
  rtol~ : Double = 1.0e-8,
) -> Unit raise {
  let diff = (actual - expected).abs()
  if diff > rtol * expected.abs() {
    fail("\{name}: actual \{actual}, expected \{expected}, diff \{diff}")
  }
}

///|
/// Values that are zero up to floating-point noise (FRA.cpp's "should be
/// zero" lines).  QuantLib-Python 1.44 gives the same noise (|x| < 7e-13).
fn check_zero(name : String, actual : Double) -> Unit raise {
  if actual.abs() > 1.0e-10 {
    fail("\{name}: expected zero, got \{actual}")
  }
}

///|
// (months to start, strike, forward rate, market quote); amount and NPV are
// zero up to noise
let reference_before : Array[(Int32, Double, Double, Double)] = [
  (1, 0.03, 0.02999999999999496, 0.03),
  (2, 0.031, 0.03099999999997371, 0.031),
  (3, 0.032, 0.031999999999979184, 0.032),
  (6, 0.033, 0.03300000000000071, 0.033),
  (9, 0.034, 0.0340000000000005, 0.034),
]

///|
// (months to start, strike, forward rate, market quote, amount, NPV) after
// the 100 bp shift; the strike is the original quote.
let reference_after : Array[(Int32, Double, Double, Double, Double, Double)] = [
  (1, 0.03, 0.04000000000003788, 0.04, 0.2529696436437187, 0.2520763430674034),
  (
    2, 0.031, 0.04100000000000273, 0.041, 0.2529056661865812, 0.25120596697395564,
  ),
  (3, 0.032, 0.04200000000001323, 0.042, 0.2582786551928408, 0.2556651888182518),
  (
    6, 0.033, 0.04300000000287528, 0.043, 0.2527778083789955, 0.24750569147819074,
  ),
  (
    9, 0.034, 0.044000000000000136, 0.044, 0.24999725277744533, 0.24215123635854696,
  ),
]

///|
let reference_nodes_before : Array[(String, Double)] = [
  ("May 25th, 2006", 1.0),
  ("September 26th, 2006", 0.9897588775766242),
  ("October 25th, 2006", 0.987128601766435),
  ("November 27th, 2006", 0.9841683902492803),
  ("February 27th, 2007", 0.9759379799516876),
  ("May 28th, 2007", 0.9677101388529821),
]

///|
let reference_nodes_after : Array[(String, Double)] = [
  ("May 25th, 2006", 1.0),
  ("September 26th, 2006", 0.9863856902600159),
  ("October 25th, 2006", 0.9829798707673844),
  ("November 27th, 2006", 0.9791432763239242),
  ("February 27th, 2007", 0.9685005315927104),
  ("May 28th, 2007", 0.9579609350447885),
]

///|
fn check_nodes(
  label : String,
  nodes : Array[(@time.Date, Double)],
  expected : Array[(String, Double)],
) -> Unit raise {
  assert_eq(nodes.length(), expected.length())
  for i in 0..<nodes.length() {
    assert_eq(Show::to_string(nodes[i].0), expected[i].0)
    check_close("\{label} node \{i}", nodes[i].1, expected[i].1)
  }
}

///|
test "fra example: dates" {
  @observe.with_saved_settings(() => {
    let res = compute()
    assert_eq(Show::to_string(res.today.weekday()), "Tuesday")
    assert_eq(Show::to_string(res.today), "May 23rd, 2006")
    assert_eq(Show::to_string(res.settlement.weekday()), "Thursday")
    assert_eq(Show::to_string(res.settlement), "May 25th, 2006")
  })
}

///|
test "fra example: fair FRAs have zero NPV" {
  @observe.with_saved_settings(() => {
    let res = compute()
    assert_eq(res.before_shift.length(), 5)
    for i in 0..<5 {
      let r = res.before_shift[i]
      let (months, strike, fwd, quote) = reference_before[i]
      assert_eq(r.months_to_start, months)
      check_close("strike \{months}", r.strike, strike)
      check_close("forward \{months}", r.forward_rate.rate(), fwd)
      check_close("quote \{months}", r.market_quote, quote)
      // the forward rate reproduces the market quote
      check_close("fwd vs quote \{months}", r.forward_rate.rate(), quote)
      check_zero("amount \{months}", r.amount)
      check_zero("npv \{months}", r.npv)
      assert_eq(r.forward_rate.day_counter().name(), "Actual/360")
      assert_true(r.forward_rate.compounding() == Simple)
    }
    check_nodes("before", res.nodes_before_shift, reference_nodes_before)
  })
}

///|
test "fra example: shifted quotes give positive NPV" {
  @observe.with_saved_settings(() => {
    let res = compute()
    assert_eq(res.after_shift.length(), 5)
    for i in 0..<5 {
      let r = res.after_shift[i]
      let (months, strike, fwd, quote, amount, npv) = reference_after[i]
      assert_eq(r.months_to_start, months)
      check_close("strike \{months}", r.strike, strike)
      check_close("forward \{months}", r.forward_rate.rate(), fwd)
      check_close("quote \{months}", r.market_quote, quote)
      check_close("amount \{months}", r.amount, amount)
      check_close("npv \{months}", r.npv, npv)
      assert_true(r.amount > 0.0)
      assert_true(r.npv > 0.0)
    }
    check_nodes("after", res.nodes_after_shift, reference_nodes_after)
  })
}

///|
test "fra example: C++ stream formatting helpers" {
  assert_eq(fmt_rate(0.03), "3.000000 %")
  assert_eq(fmt_rate(0.0341), "3.410000 %")
  assert_eq(fmt_g(0.0), "0")
  assert_eq(fmt_g(0.25), "0.25")
  assert_eq(fmt_g(0.2529696436437187), "0.25297")
  assert_eq(fmt_g(0.2520763430674034), "0.252076")
  assert_eq(fmt_g(100.0), "100")
  assert_eq(fmt_g(1234567.0), "1.23457e+06")
  assert_eq(fmt_g(0.0001), "0.0001")
  assert_eq(fmt_g(0.00001), "1e-05")
  assert_eq(fmt_g(-1.2776011733095494e-13), "-1.2776e-13")
  assert_eq(fmt_g(1.76521644598281e-14), "1.76522e-14")
  assert_eq(fmt_g(999999.7), "1e+06")
}
