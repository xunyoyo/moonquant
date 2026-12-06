// Ported from QuantLib v1.44 ql/math/randomnumbers/burley2020sobolrsg.hpp.
// Ported from QuantLib v1.44 ql/math/randomnumbers/burley2020sobolrsg.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2023 Peter Caspers

///|
test "Burley2020SobolRsg reproduces reference points with default seeds" {
  let rsg = @randomnumbers.Burley2020SobolRsg::new(1)
  assert_eq(rsg.dimension(), 1)
  assert_eq(rsg.lastSequence().value, [0.0])
  let first = rsg.nextInt32Sequence()
  assert_eq(first, [3943431083U])
  first[0] = 0U
  assert_eq(rsg.lastSequence().value, [0.0])
  let sample = rsg.nextSequence()
  let expected = (1403164937.0 + 0.5) / 4294967296.0
  assert_eq(sample.value, [expected])
  assert_eq(sample.weight, 1.0)
  sample.value[0] = 0.0
  assert_eq(rsg.lastSequence().value, [expected])
  assert_eq(rsg.nextInt32Sequence(), [2799152220U])
}

///|
test "Burley2020SobolRsg seek works across coordinate groups and in both directions" {
  let sequential = @randomnumbers.Burley2020SobolRsg::new(5, scramble_seed=71UL)
  let direct = @randomnumbers.Burley2020SobolRsg::new(5, scramble_seed=71UL)
  let first = sequential.nextInt32Sequence()
  for _ in 1..<17 {
    ignore(sequential.nextInt32Sequence())
  }
  let point = sequential.nextInt32Sequence()
  assert_eq(direct.skipTo(17U), point)
  assert_eq(direct.nextInt32Sequence(), point)
  assert_eq(direct.nextInt32Sequence(), sequential.nextInt32Sequence())
  assert_eq(direct.skipTo(0U), first)
  assert_eq(direct.nextInt32Sequence(), first)
}

///|
test "Burley2020SobolRsg signals period exhaustion and wraps the counter" {
  let rsg = @randomnumbers.Burley2020SobolRsg::new(1)
  assert_eq(rsg.skipTo(0xfffffffeU), [1517177711U])
  assert_eq(rsg.nextInt32Sequence(), [1517177711U])
  let exhausted = Ok(rsg.nextInt32Sequence()) catch { error => Err(error) }
  guard exhausted is Err(@base.QlError::Requirement(message)) else {
    fail("expected period exhaustion")
  }
  assert_eq(message, "Burley2020SobolRsg::nextInt32Sequence(): period exceeded")
  assert_eq(rsg.nextInt32Sequence(), [3943431083U])
}
