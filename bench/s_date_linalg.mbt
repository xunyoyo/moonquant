// Scenarios 9-12: calendar arithmetic and dense linear algebra.

///|
fn target_calendar() -> @time.Calendar {
  @time.Calendar::new(implementation=Some(@calendars.TARGET::new()))
}

// Dates are built from serial numbers 36526 + (i % 9000) (2000-01-01 onwards,
// about 24.6 years), TARGET calendar.

///|
fn scenario_date_bizday() -> Scenario raise {
  let cal = target_calendar()
  let n = 1_000_000
  {
    name: "date_bizday",
    units: n,
    reps: 15,
    run: () => {
      let mut count = 0
      for i in 0..<n {
        if cal.is_business_day(@time.Date::from_serial(36526 + i % 9000)) {
          count = count + 1
        }
      }
      count.to_double()
    },
  }
}

///|
fn scenario_date_advance() -> Scenario raise {
  let cal = target_calendar()
  let n = 200_000
  {
    name: "date_advance",
    units: n,
    reps: 15,
    run: () => {
      let mut s = 0.0
      for i in 0..<n {
        let d = cal.advance(
          @time.Date::from_serial(36526 + i % 9000),
          5,
          @time.Days,
        )
        s = s + d.serial_number().to_double()
      }
      s
    },
  }
}

// a(i, j) = ((31 i + 17 j) mod 101) / 101 - 0.5, plus 1.0 on the diagonal.

///|
fn test_matrix(n : Int32) -> @linalg.Matrix raise {
  let m = @linalg.Matrix::new(n, n)
  for i in 0..<n {
    for j in 0..<n {
      let mut v = ((31 * i + 17 * j) % 101).to_double() / 101.0 - 0.5
      if i == j {
        v = v + 1.0
      }
      m.set((i, j), v)
    }
  }
  m
}

///|
fn scenario_linalg_svd() -> Scenario raise {
  let n = 80
  let a = test_matrix(n)
  let units = 20
  {
    name: "linalg_svd",
    units,
    reps: 7,
    run: () => {
      let mut s = 0.0
      for _ in 0..<units {
        let svd = @linalg.SVD::new(a)
        let sv = svd.singularValues()
        for i in 0..<n {
          s = s + sv[i]
        }
      }
      s
    },
  }
}

// SPD matrix  B B^T + n I  with B = test_matrix(n).

///|
fn scenario_linalg_cholesky() -> Scenario raise {
  let n = 200
  let b = test_matrix(n)
  let a = @linalg.Matrix::new(n, n)
  for i in 0..<n {
    for j in 0..<n {
      let mut v = 0.0
      for k in 0..<n {
        v = v + b.at((i, k)) * b.at((j, k))
      }
      if i == j {
        v = v + n.to_double()
      }
      a.set((i, j), v)
    }
  }
  let units = 20
  {
    name: "linalg_cholesky",
    units,
    reps: 15,
    run: () => {
      let mut s = 0.0
      for _ in 0..<units {
        let l = @linalg.cholesky_decomposition(a)
        for i in 0..<n {
          s = s + l.at((i, i))
        }
      }
      s
    },
  }
}
