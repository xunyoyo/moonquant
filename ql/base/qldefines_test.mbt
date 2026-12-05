// Ported from QuantLib v1.44 ql/qldefines.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2007 StatPro Italia srl
// Copyright (C) 2015 CompatibL

///|
test "qldefines numeric limits" {
  assert_eq(@base.QL_MIN_INTEGER, -2147483648)
  assert_eq(@base.QL_MAX_INTEGER, 2147483647)
  assert_eq(@base.QL_MIN_REAL, -@base.QL_MAX_REAL)
  assert_true(@base.QL_MIN_POSITIVE_REAL > 0.0)
  assert_eq(@base.QL_EPSILON, 2.220446049250313e-16)
  assert_true(1.0 + @base.QL_EPSILON > 1.0)
}
