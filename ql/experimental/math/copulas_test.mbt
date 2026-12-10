// Ported from QuantLib v1.44 test-suite/copulas.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 LW Osterbrink

///|
fn check_copula_samples(
  theta : Double,
  next : () -> @randomnumbers.Sample[Array[Double]],
  copula : (Double, Double) -> Double raise,
) -> Unit raise {
  let samples = 50000
  let tolerance = 0.01
  let u = Array::make(samples, 0.0)
  let v = Array::make(samples, 0.0)
  let mut mean_u = 0.0
  let mut mean_v = 0.0
  for i in 0..<samples {
    let point = next().value
    assert_eq(point.length(), 2)
    assert_true(
      point[0] >= 0.0 && point[0] <= 1.0 && point[1] >= 0.0 && point[1] <= 1.0,
      msg="sample outside unit square for theta \{theta}",
    )
    u[i] = point[0]
    v[i] = point[1]
    mean_u += point[0]
    mean_v += point[1]
  }
  @testkit.assert_golden(
    mean_u / samples.to_double(),
    0.5,
    atol=tolerance,
    rtol=0.0,
  )
  @testkit.assert_golden(
    mean_v / samples.to_double(),
    0.5,
    atol=tolerance,
    rtol=0.0,
  )
  let grid_points = 4
  let grid_step = 1.0 / (grid_points + 1).to_double()
  for i in 1..<=grid_points {
    for j in 1..<=grid_points {
      let x = grid_step * i.to_double()
      let y = grid_step * j.to_double()
      let mut count = 0
      for k in 0..<samples {
        if u[k] <= x && v[k] <= y {
          count += 1
        }
      }
      @testkit.assert_golden(
        count.to_double() / samples.to_double(),
        copula(x, y),
        atol=tolerance,
        rtol=0.0,
      )
    }
  }
}

///|
test "copulas.cpp::testClaytonCopulaRng" {
  for theta in [0.5, 2.0, 5.0] {
    let generator = @math.ClaytonCopulaRng::new(
      @randomnumbers.MersenneTwisterUniformRng::new(seed=42),
      theta,
    )
    let copula = @copulas.ClaytonCopula::new(theta)
    check_copula_samples(theta, () => generator.next(), (x, y) => {
      copula.call(x, y)
    })
  }
}

///|
test "copulas.cpp::testFarlieGumbelMorgensternCopulaRng" {
  for theta in [-1.0, -0.5, 0.0, 0.5, 1.0] {
    let generator = @math.FarlieGumbelMorgensternCopulaRng::new(
      @randomnumbers.MersenneTwisterUniformRng::new(seed=42),
      theta,
    )
    let copula = @copulas.FarlieGumbelMorgensternCopula::new(theta)
    check_copula_samples(theta, () => generator.next(), (x, y) => {
      copula.call(x, y)
    })
  }
}

///|
test "copulas.cpp::testFrankCopulaRng" {
  for theta in [-5.0, -1.0, 1.0, 5.0] {
    let generator = @math.FrankCopulaRng::new(
      @randomnumbers.MersenneTwisterUniformRng::new(seed=42),
      theta,
    )
    let copula = @copulas.FrankCopula::new(theta)
    check_copula_samples(theta, () => generator.next(), (x, y) => {
      copula.call(x, y)
    })
  }
}

///|
priv struct ReusedCopulaSampleRng {
  sample : @randomnumbers.Sample[Double]
  mut drawn_first : Bool
}

///|
fn ReusedCopulaSampleRng::new() -> ReusedCopulaSampleRng {
  { sample: @randomnumbers.Sample::new(0.0, 0.0), drawn_first: false, }
}

///|
impl @randomnumbers.UniformRng for ReusedCopulaSampleRng with fn next(self) {
  if self.drawn_first {
    self.sample.value = 0.75
    self.sample.weight = 3.0
  } else {
    self.sample.value = 0.25
    self.sample.weight = 2.0
    self.drawn_first = true
  }
  self.sample
}

///|
test "Copula generators preserve the first value and weight when the RNG reuses a sample" {
  let clayton = @math.ClaytonCopulaRng::new(ReusedCopulaSampleRng::new(), 1.0)
  let fgm = @math.FarlieGumbelMorgensternCopulaRng::new(
    ReusedCopulaSampleRng::new(),
    1.0,
  )
  let frank = @math.FrankCopulaRng::new(ReusedCopulaSampleRng::new(), 1.0)
  for sample in [clayton.next(), fgm.next(), frank.next()] {
    assert_eq(sample.value[0], 0.25)
    assert_eq(sample.weight, 6.0)
  }
}
