// Ported from QuantLib v1.44 test-suite/zigguratgaussian.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2024 Ralf Konrad Eckel

///|
test "zigguratgaussian.cpp::testStatisticsOfNextReal" {
  let seed = 42UL
  let uniform_random = @randomnumbers.Xoshiro256StarStarUniformRng::new(seed~)
  let random = ZigguratGaussianRng::new(uniform_random)
  let randoms = @statistics.IncrementalStatistics::new()
  let iterations = 10_000_000
  for _ in 0..<iterations {
    let next = random.next().value
    randoms.add(next)
  }
  let mean = randoms.mean()
  let variance = randoms.variance()
  let skewness = randoms.skewness()
  let kurtosis = randoms.kurtosis()
  assert_true(mean.abs() <= 0.001)
  assert_true((1.0 - variance).abs() <= 0.005)
  assert_true(skewness.abs() <= 0.001)
  assert_true(kurtosis.abs() <= 0.03)
}

///|
test "zigguratgaussian.cpp::testWedgeDrawIsAccepted" {
  let wedge_layer = 1
  let norm_x1 = 3.654152885361008796
  let wedge_x = 3.5
  let fast_path_layer = 200
  let fast_path_u = 0.1
  let scripted = ScriptedRng::new(
    [
      draw_for(wedge_layer, wedge_x / norm_x1),
      draw_for(fast_path_layer, fast_path_u),
    ],
    [0.5],
  )
  let random = ZigguratGaussianRng::new(scripted)
  let sample = random.next().value
  @testkit.assert_golden(sample, wedge_x, atol=1.0e-12, rtol=0.0)
}

///|
test "review::testLayerZeroTailConsumesTwoReals" {
  let scripted = ScriptedRng::new([0xf799ec012eae8000UL], [0.5, 0.5])
  let random = ZigguratGaussianRng::new(scripted)
  let sample = random.next().value
  @testkit.assert_golden(sample, 3.843840400444677, atol=1.0e-12, rtol=0.0)
  assert_true(scripted.real_position == 2)
}

///|
test "review::testLastLayerWedgeConsumesOneReal" {
  let scripted = ScriptedRng::new([0xc0000000000000ffUL], [0.5])
  let random = ZigguratGaussianRng::new(scripted)
  let sample = random.next().value
  @testkit.assert_golden(sample, 0.1076209479566369, atol=1.0e-15, rtol=0.0)
  assert_true(scripted.real_position == 1)
  assert_true(scripted.integer_position == 1)
}

///|
pub struct ScriptedRng {
  integers : Array[UInt64]
  reals : Array[Double]
  mut integer_position : Int32
  mut real_position : Int32
}

///|
fn ScriptedRng::new(
  integers : Array[UInt64],
  reals : Array[Double],
) -> ScriptedRng {
  { integers, reals, integer_position: 0, real_position: 0, }
}

///|
fn ScriptedRng::next_int64(self : ScriptedRng) -> UInt64 {
  let value = self.integers[self.integer_position]
  self.integer_position += 1
  value
}

///|
fn ScriptedRng::next_real(self : ScriptedRng) -> Double {
  let value = self.reals[self.real_position]
  self.real_position += 1
  value
}

///|
pub impl ZigguratUniformRng for ScriptedRng with fn next_int64(self) {
  self.next_int64()
}

///|
pub impl ZigguratUniformRng for ScriptedRng with fn next_real(self) {
  self.next_real()
}

///|
fn draw_for(layer : Int32, u : Double) -> UInt64 {
  let two_pow_53 = 9007199254740992.0
  let bucket = ((u + 1.0) / 2.0 * two_pow_53 - 0.5 + 0.5).to_uint64()
  (bucket << 11) | layer.to_uint64()
}
