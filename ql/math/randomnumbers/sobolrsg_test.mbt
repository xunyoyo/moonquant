///|
test "SobolRsg generates the initial unit-direction points" {
  let rsg = @randomnumbers.SobolRsg::new(
    2,
    direction_integers=@randomnumbers.DirectionIntegers::Unit,
  )
  assert_eq(rsg.nextSequence().value, [0.5, 0.5])
  assert_eq(rsg.nextSequence().value, [0.75, 0.25])
  assert_eq(rsg.nextSequence().value, [0.25, 0.75])
}

///|
test "SobolRsg skipTo selects the requested sequence point" {
  let rsg = @randomnumbers.SobolRsg::new(
    2,
    direction_integers=@randomnumbers.DirectionIntegers::Unit,
  )
  assert_eq(rsg.skipTo(4U), [0xe0000000U, 0xe0000000U])
  assert_eq(rsg.nextSequence().value, [0.875, 0.875])
}

///|
test "SobolRsg supports natural binary indexing" {
  let rsg = @randomnumbers.SobolRsg::new(
    2,
    direction_integers=@randomnumbers.DirectionIntegers::Unit,
    use_gray_code=false,
  )
  assert_eq(rsg.nextSequence().value, [0.5, 0.5])
  assert_eq(rsg.nextSequence().value, [0.5, 0.5])
  assert_eq(rsg.nextSequence().value, [0.25, 0.75])
}

///|
fn sobol_hash_point(hash : UInt64, point : Array[UInt32]) -> UInt64 {
  point.fold(init=hash, (hash, coordinate) => {
    (hash ^ coordinate.to_uint64()) * 1099511628211UL
  })
}

///|
test "SobolRsg matches QuantLib v1.44 across all schemes at 21200 dimensions" {
  let cases : Array[(@randomnumbers.DirectionIntegers, UInt64, UInt64)] = [
    (Unit, 7059876506543028413UL, 6299138243955668655UL),
    (Jaeckel, 7306372559762777501UL, 5801206902322951619UL),
    (SobolLevitan, 3598703986346329269UL, 701533598948219905UL),
    (SobolLevitanLemieux, 12607046760372198125UL, 1387773775026728695UL),
    (JoeKuoD5, 16015940482348741373UL, 8765242459168866931UL),
    (JoeKuoD6, 14471717640432894005UL, 14240207025561307059UL),
    (JoeKuoD7, 7211543480421267485UL, 8868035963827642297UL),
    (Kuo, 6169589147736571101UL, 6578538144189963367UL),
    (Kuo2, 16712363665603991637UL, 408978679551507921UL),
    (Kuo3, 14711492230216313813UL, 7909047809592886101UL),
  ]
  // Each digest folds the 32-bit coordinates produced by the C++ generator
  // with seed 42. Each power-of-two binary index isolates a direction row.
  for case in cases {
    let (scheme, gray_hash, binary_hash) = case
    for gray in [true, false] {
      let rsg = @randomnumbers.SobolRsg::new(
        21200,
        seed=42UL,
        direction_integers=scheme,
        use_gray_code=gray,
      )
      let mut hash = 14695981039346656037UL
      for _ in 0..<3 {
        hash = sobol_hash_point(hash, rsg.nextInt32Sequence())
      }
      for index in [31U, 51U, 0xabcdeU, 0x80000000U] {
        hash = sobol_hash_point(hash, rsg.skipTo(index))
        hash = sobol_hash_point(hash, rsg.nextInt32Sequence())
      }
      if !gray {
        for bit in 0..<32 {
          hash = sobol_hash_point(hash, rsg.skipTo((1U << bit) - 1U))
        }
      }
      assert_eq(hash, if gray { gray_hash } else { binary_hash })
    }
  }
}

///|
test "SobolRsg keeps real sample snapshots and copies independent" {
  let rsg = @randomnumbers.SobolRsg::new(2)
  assert_eq(rsg.dimension(), 2)
  assert_eq(rsg.lastSequence().value, [0.0, 0.0])
  let sample : @randomnumbers.SobolRsgSample = rsg.nextSequence()
  assert_eq(sample.weight, 1.0)
  sample.value[0] = 0.0
  sample.weight = 0.0
  let copy = rsg.copy()
  let point = rsg.nextInt32Sequence()
  point[0] = 0U
  assert_eq(rsg.lastSequence().value, [0.5, 0.5])
  assert_eq(rsg.lastSequence().weight, 1.0)
  assert_eq(copy.nextSequence().value, [0.75, 0.25])
  assert_eq(rsg.nextSequence().value, [0.25, 0.75])
}

///|
test "SobolRsg reports invalid dimensions and period exhaustion" {
  for dimension in [-1, 0, 21201] {
    let invalid = Ok(@randomnumbers.SobolRsg::new(dimension)) catch {
      error => Err(error)
    }
    assert_true(invalid is Err(@base.QlError::Requirement(_)))
  }
  for gray in [true, false] {
    let rsg = @randomnumbers.SobolRsg::new(1, use_gray_code=gray)
    let _ = rsg.nextInt32Sequence()
    let _ = rsg.skipTo(0xffffffffU)
    let exhausted = Ok(rsg.nextInt32Sequence()) catch { error => Err(error) }
    assert_true(exhausted is Err(@base.QlError::Requirement("period exceeded")))
  }
}
