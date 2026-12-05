// Ported from QuantLib v1.44 ql/utilities/null.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004 StatPro Italia srl
// Copyright (C) 2010 Kakhkhor Abdijalilov

///|
test "Null sentinels preserve the source type categories" {
  let double_null : Double = @base.null()
  let float_null : Float = @base.null()
  let int_null : Int32 = @base.null()
  let int64_null : Int64 = @base.null()
  let uint_null : UInt32 = @base.null()
  let uint64_null : UInt64 = @base.null()

  assert_eq(double_null, 3.4028234663852886e38)
  assert_eq(float_null, 3.4028234663852886e38)
  assert_eq(int_null, 2147483647)
  assert_eq(int64_null, 2147483647L)
  assert_eq(uint_null, 2147483647U)
  assert_eq(uint64_null, 2147483647UL)
}

///|
test "Null sentinel round trips through null and is_null" {
  let double_null : Double = @base.null()
  let float_null : Float = @base.null()
  let int_null : Int32 = @base.null()
  let int64_null : Int64 = @base.null()
  let uint_null : UInt32 = @base.null()
  let uint64_null : UInt64 = @base.null()
  let double_zero : Double = 0.0
  let int_zero : Int32 = 0
  assert_true(@base.is_null(double_null))
  assert_true(@base.is_null(float_null))
  assert_true(@base.is_null(int_null))
  assert_true(@base.is_null(int64_null))
  assert_true(@base.is_null(uint_null))
  assert_true(@base.is_null(uint64_null))
  assert_false(@base.is_null(double_zero))
  assert_false(@base.is_null(int_zero))
}
