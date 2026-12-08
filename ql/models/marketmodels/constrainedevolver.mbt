// Ported from QuantLib v1.44 ql/models/marketmodels/constrainedevolver.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mark Joshi

///|
pub(open) trait ConstrainedEvolver: MarketModelEvolver {
  fn setConstraintType(Self, ArrayView[Int32], ArrayView[Int32]) -> Unit raise @base.QlError
  fn setThisConstraint(Self, ArrayView[Double], ArrayView[Bool]) -> Unit raise @base.QlError
}
