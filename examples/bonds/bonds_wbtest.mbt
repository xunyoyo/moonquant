// Regression test for the Bonds example. Expected values come from
// QuantLib-Python 1.44 running the same inputs (examples/bonds/reference.py);
// the full comparison table is in REFERENCE.md.

///|
fn check_close(
  label : String,
  actual : Double,
  expected : Double,
  rtol~ : Double = 1.0e-8,
) -> Unit raise {
  let err = if expected == 0.0 {
    (actual - expected).abs()
  } else {
    ((actual - expected) / expected).abs()
  }
  if err > rtol {
    fail("\{label}: actual \{actual}, expected \{expected}, error \{err}")
  }
}

///|
fn check_column(
  name : String,
  c : BondColumn,
  npv : Double,
  clean : Double,
  dirty : Double,
  accrued : Double,
  yield_ : Double,
) -> Unit raise {
  check_close("\{name}.npv", c.npv, npv)
  check_close("\{name}.clean", c.clean_price, clean)
  check_close("\{name}.dirty", c.dirty_price, dirty)
  check_close("\{name}.accrued", c.accrued, accrued)
  check_close("\{name}.yield", c.yield_, yield_)
}

///|
test "bonds example matches QuantLib-Python 1.44" {
  @observe.with_saved_settings(fn() raise {
    let r = compute()
    assert_eq(r.today.serial_number(), 39706)
    assert_eq(r.settlement.serial_number(), 39709)

    // bootstrapped discount factors
    let bond_nodes = [
      (39706, 1.0),
      (40421, 0.95862620399241605),
      (40786, 0.93079741074167155),
      (41517, 0.86165904432516116),
      (43327, 0.68175053076664993),
      (50540, 0.26020000023094225),
    ]
    assert_eq(r.bond_curve_nodes.length(), bond_nodes.length())
    for i, node in bond_nodes {
      assert_eq(r.bond_curve_nodes[i].0.serial_number(), node.0)
      check_close("bondcurve.node \{node.0}", r.bond_curve_nodes[i].1, node.1)
    }
    let depo_swap_nodes = [
      (39708, 1.0),
      (39889, 0.98326577250485891),
      (40438, 0.9435567340645179),
      (40805, 0.90884375387799621),
      (41534, 0.83730581532586335),
      (43360, 0.66302394568044432),
      (45187, 0.52130519199919156),
    ]
    assert_eq(r.depo_swap_curve_nodes.length(), depo_swap_nodes.length())
    for i, node in depo_swap_nodes {
      assert_eq(r.depo_swap_curve_nodes[i].0.serial_number(), node.0)
      check_close(
        "deposwapcurve.node \{node.0}",
        r.depo_swap_curve_nodes[i].1,
        node.1,
      )
    }

    // pricing table
    check_column(
      "zc",
      r.zero_coupon,
      100.91551276513482,
      100.93340563716802,
      100.93340563716802,
      0.0,
      0.029977620240827355,
    )
    check_column(
      "fixed",
      r.fixed,
      107.32255632807389,
      105.78816054641844,
      107.34158520395269,
      1.5534246575342525,
      0.036494581621145758,
    )
    check_column(
      "floating",
      r.floating,
      102.85300063638697,
      101.66290370227703,
      102.87123703561036,
      1.2083333333333335,
      0.022021731375841996,
    )
    assert_true(r.zero_coupon.previous_coupon is None)
    assert_true(r.zero_coupon.next_coupon is None)
    check_close("fixed.prevcoupon", r.fixed.previous_coupon.unwrap(), 0.045)
    check_close("fixed.nextcoupon", r.fixed.next_coupon.unwrap(), 0.045)
    check_close(
      "floating.prevcoupon",
      r.floating.previous_coupon.unwrap(),
      0.027,
    )
    check_close("floating.nextcoupon", r.floating.next_coupon.unwrap(), 0.029)

    // indirect computations
    check_close(
      "floating.yield_to_clean",
      r.yield_to_clean_price,
      101.66290370227711,
    )
    check_close(
      "floating.clean_to_yield",
      r.clean_price_to_yield,
      0.022021731375841996,
    )
  })
}

///|
test "bonds example printed table uses the C++ example layout" {
  assert_eq(fixed_str(107.32255632807389, 2), "107.32")
  assert_eq(fixed_str(0.0, 2), "0.00")
  assert_eq(fixed_str(1.5534246575342525, 2), "1.55")
  assert_eq(fixed_str(-0.004, 2), "0.00")
  assert_eq(rate_str(0.036494581621145758), "3.65 %")
  assert_eq(rate_str(0.027), "2.70 %")
  assert_eq(setw("ZC", 10), "        ZC")
}
