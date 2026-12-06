// Ported from QuantLib v1.44 ql/experimental/volatility/noarbsabr.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Peter Caspers

///|
test "noarbsabr absorption counts match the QuantLib grid" {
  // The grid axes are T, sigmaI, rho, nu, beta. With forward=1, alpha=sigmaI.
  // Strike is independent of the absorption count.
  assert_eq(sabrabsprob_at(0, 0, 0, 0, 0), 60342U)
  assert_eq(sabrabsprob_at(1, 0, 0, 0, 0), 291274U)
  assert_eq(sabrabsprob_at(2, 0, 0, 0, 0), 515252U)

  assert_eq(sabrabsprob_at(119, 17, 6, 7, 4), 107259U)
  assert_eq(sabrabsprob_at(0, 0, 0, 0, 5), 85U)
  assert_eq(sabrabsprob_at(1, 0, 0, 0, 5), 19562U)

  assert_eq(sabrabsprob_at(117, 17, 6, 7, 9), 41960U)
  assert_eq(sabrabsprob_at(118, 17, 6, 7, 9), 42029U)
  assert_eq(sabrabsprob_at(119, 17, 6, 7, 9), 42100U)
}
