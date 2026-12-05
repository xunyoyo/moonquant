// Ported from QuantLib v1.44 test-suite/xoshiro256starstar.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2023 Ralf Konrad Eckel
// Reference implementation written in 2018 by David Blackman and Sebastiano Vigna.
// Dedicated to the public domain under CC0 1.0.

///|
// The reference C implementation in the source test stores its state in an array.
fn reference_xoshiro_next(state : FixedArray[UInt64]) -> UInt64 {
  let x = state[1] * 5UL
  let result = ((x << 7) | (x >> 57)) * 9UL
  let t = state[1] << 17
  state[2] = state[2] ^ state[0]
  state[3] = state[3] ^ state[1]
  state[1] = state[1] ^ state[2]
  state[0] = state[0] ^ state[3]
  state[2] = state[2] ^ t
  state[3] = (state[3] << 45) | (state[3] >> 19)
  result
}

///|
test "xoshiro256starstar.cpp::testAgainstReferenceImplementationInC" {
  let seed = 10108360646465513120UL
  let s0 = 18274946675476036270UL
  let s1 = 6043068446171522962UL
  let s2 = 96311065249897859UL
  let s3 = 16504445955133574805UL
  let state : FixedArray[UInt64] = [s0, s1, s2, s3]
  let from_seed = @randomnumbers.Xoshiro256StarStarUniformRng::new(seed~)
  let from_words = @randomnumbers.Xoshiro256StarStarUniformRng::from_state(
    s0, s1, s2, s3,
  )
  for i in 0..<1_000 {
    let expected = reference_xoshiro_next(state)
    let seed_value = from_seed.nextInt64()
    let state_value = from_words.nextInt64()
    assert_eq(seed_value, expected, msg="reference C output at index \{i}")
    assert_eq(
      state_value,
      seed_value,
      msg="explicit state output at index \{i}",
    )
  }
}

///|
test "xoshiro256starstar.cpp::testMeanAndStdDevOfNextReal" {
  let rng = @randomnumbers.Xoshiro256StarStarUniformRng::new(seed=1UL)
  let iterations = 10_000_000
  let mut sum = 0.0
  for i in 0..<iterations {
    let value = rng.nextReal()
    if value <= 0.0 || value >= 1.0 {
      fail("nextReal at index \{i} returned \{value} outside (0, 1)")
    }
    sum += value
  }
  let mean = sum / iterations.to_double()
  @testkit.assert_golden(mean, 0.5, atol=0.005, rtol=0.0)
  // Reproduce the original centered sum on the same fixed-seed sequence.
  let replay = @randomnumbers.Xoshiro256StarStarUniformRng::new(seed=1UL)
  let mut squared_diff = 0.0
  for _ in 0..<iterations {
    let diff = replay.nextReal() - mean
    squared_diff += diff * diff
  }
  let variance = squared_diff / iterations.to_double()
  @testkit.assert_golden(variance, 1.0 / 12.0, atol=0.00005, rtol=0.0)
}

///|
test "xoshiro256starstar.cpp::testAbsenceOfInteractionBetweenInstances" {
  let seed = 16880566536755896171UL
  let rng = @randomnumbers.Xoshiro256StarStarUniformRng::new(seed~)
  for _ in 0..<999 {
    ignore(rng.nextInt64())
  }
  let reference = rng.nextInt64()

  let first = @randomnumbers.Xoshiro256StarStarUniformRng::new(seed~)
  let second = @randomnumbers.Xoshiro256StarStarUniformRng::new(seed~)
  for _ in 0..<1_000 {
    ignore(first.nextInt64())
  }
  for _ in 0..<999 {
    ignore(second.nextInt64())
  }
  assert_eq(second.nextInt64(), reference, msg="sequential use")

  let third = @randomnumbers.Xoshiro256StarStarUniformRng::new(seed~)
  let fourth = @randomnumbers.Xoshiro256StarStarUniformRng::new(seed~)
  for _ in 0..<999 {
    ignore(third.nextInt64())
    ignore(fourth.nextInt64())
  }
  assert_eq(third.nextInt64(), reference, msg="interleaved use, first instance")
  assert_eq(
    fourth.nextInt64(),
    reference,
    msg="interleaved use, second instance",
  )
}
