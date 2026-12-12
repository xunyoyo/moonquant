// Reference NPVs from QuantLib-Python 1.44, produced by reference.py with the
// same inputs, engines and seeds as EquityOption.cpp.

///|
struct Expected {
  name : String
  european : Double?
  bermudan : Double?
  american : Double?
  // relative tolerance used for every column of this row
  rtol : Double
}

///|
let expected_rows : Array[Expected] = [
  {
    name: "Black-Scholes",
    european: Some(3.8443077915968398),
    bermudan: None,
    american: None,
    rtol: 1.0e-12,
  },
  {
    name: "Black Vasicek Model",
    european: Some(3.8185774042277814),
    bermudan: None,
    american: None,
    rtol: 1.0e-12,
  },
  {
    name: "Heston semi-analytic",
    european: Some(3.8443063568827243),
    bermudan: None,
    american: None,
    rtol: 1.0e-12,
  },
  {
    name: "Bates semi-analytic",
    european: Some(3.844306356886257),
    bermudan: None,
    american: None,
    rtol: 1.0e-12,
  },
  {
    name: "Barone-Adesi/Whaley",
    european: None,
    bermudan: None,
    american: Some(4.459627613776478),
    rtol: 1.0e-12,
  },
  {
    name: "Bjerksund/Stensland",
    european: None,
    bermudan: None,
    american: Some(4.453064175103183),
    rtol: 1.0e-12,
  },
  {
    name: "Integral",
    european: Some(3.844308774077901),
    bermudan: None,
    american: None,
    rtol: 1.0e-12,
  },
  {
    name: "Finite differences",
    european: Some(3.8443298991007424),
    bermudan: Some(4.360764889945254),
    american: Some(4.48611327264065),
    rtol: 1.0e-12,
  },
  {
    name: "Binomial Jarrow-Rudd",
    european: Some(3.8441316386402535),
    bermudan: Some(4.361173712682995),
    american: Some(4.486552440905257),
    rtol: 1.0e-12,
  },
  {
    name: "Binomial Cox-Ross-Rubinstein",
    european: Some(3.8435044332952364),
    bermudan: Some(4.360861183629239),
    american: Some(4.48641520792798),
    rtol: 1.0e-12,
  },
  {
    name: "Additive equiprobabilities",
    european: Some(3.83691072902465),
    bermudan: Some(4.354454804199524),
    american: Some(4.480097494459692),
    rtol: 1.0e-12,
  },
  {
    name: "Binomial Trigeorgis",
    european: Some(3.843556981971868),
    bermudan: Some(4.360909275428335),
    american: Some(4.486461065154719),
    rtol: 1.0e-12,
  },
  {
    name: "Binomial Tian",
    european: Some(3.8441708054994206),
    bermudan: Some(4.361175558617709),
    american: Some(4.4864131375035),
    rtol: 1.0e-12,
  },
  {
    name: "Binomial Leisen-Reimer",
    european: Some(3.844307579009827),
    bermudan: Some(4.3607126828291465),
    american: Some(4.486075617339901),
    rtol: 1.0e-12,
  },
  {
    name: "Binomial Joshi",
    european: Some(3.8443077916011625),
    bermudan: Some(4.360712857342529),
    american: Some(4.486075780598471),
    rtol: 1.0e-12,
  },
  {
    name: "MC (crude)",
    european: Some(3.8345223686768715),
    bermudan: None,
    american: None,
    rtol: 1.0e-12,
  },
  {
    name: "QMC (Sobol)",
    european: Some(3.8446126458842613),
    bermudan: None,
    american: None,
    rtol: 1.0e-12,
  },
  {
    name: "MC (Longstaff Schwartz)",
    european: None,
    bermudan: None,
    american: Some(4.456934814090726),
    rtol: 1.0e-12,
  },
]

///|
fn rel_diff(actual : Double, expected : Double) -> Double {
  (actual - expected).abs() / expected.abs()
}

///|
fn find_row(rows : Array[Row], name : String) -> Row {
  for row in rows {
    if row.name == name {
      return row
    }
  }
  panic()
}

///|
fn check_cell(
  name : String,
  column : String,
  actual : Double?,
  expected : Double?,
  rtol : Double,
) -> Unit raise {
  match (actual, expected) {
    (None, None) => ()
    (Some(a), Some(e)) => {
      let diff = rel_diff(a, e)
      println(
        "\{name} \{column}: moonquant \{a} reference \{e} rel.diff \{diff}",
      )
      if diff > rtol {
        fail("\{name} \{column}: \{a} vs \{e}, rel.diff \{diff} > \{rtol}")
      }
    }
    _ => fail("\{name} \{column}: N/A mismatch")
  }
}

///|
test "equity option table matches QuantLib-Python 1.44" {
  let rows = compute_rows()
  for e in expected_rows {
    let row = find_row(rows, e.name)
    check_cell(e.name, "European", row.european, e.european, e.rtol)
    check_cell(e.name, "Bermudan", row.bermudan, e.bermudan, e.rtol)
    check_cell(e.name, "American", row.american, e.american, e.rtol)
  }
}

///|
test "engines that are not ported print N/A" {
  let rows = compute_rows()
  for
    name in [
      "QD+ fixed-point (fast)", "QD+ fixed-point (accurate)", "QD+ fixed-point (high precision)",
    ] {
    let row = find_row(rows, name)
    assert_true(row.european is None)
    assert_true(row.bermudan is None)
    assert_true(row.american is None)
  }
}

///|
test "table text layout" {
  let row : Row = {
    name: "Black-Scholes",
    european: Some(3.8443077915968398),
    bermudan: None,
    american: None,
  }
  inspect(
    row.format(),
    content="Black-Scholes                      3.844308      N/A           N/A           ",
  )
  assert_eq(fixed(4.5, 1), "4.5")
  assert_eq(fixed(0.0000004, 6), "0.000000")
  assert_eq(fixed(3.8443077915968398, 6), "3.844308")
}
