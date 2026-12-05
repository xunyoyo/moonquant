// Ported from QuantLib v1.44 `ql/math/richardsonextrapolation.cpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012 Klaus Spanderen

///|
priv suberror CallbackError {
  OutsideDomain
}

///|
test "RichardsonExtrapolation propagates errors from extrapolation callbacks" {
  let f : (Double) -> Double raise = fn(h) {
    if h < 0.075 {
      raise CallbackError::OutsideDomain
    } else {
      1.0 + h
    }
  }
  let extrapolation = @solvers1d.RichardsonExtrapolation::new(f, 0.1, order=1.0)
  let result = Ok(extrapolation.evaluate_known_order()) catch {
    error => Err(error)
  }
  assert_true(result is Err(CallbackError::OutsideDomain))
}
