// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lmconstwrappervolmodel.hpp.
// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lmfixedvolmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006 Klaus Spanderen

///|
test "constant volatility wrapper preserves the two scalar dispatch paths" {
  let values = @linear_algebra.QlArray::from_iter([0.2, 0.3, 0.4].iter())
  let fixed = @libormarketmodels.LmFixedVolatilityModel::new(values, [
    0.0, 1.0, 2.0,
  ])
  let wrapper = @libormarketmodels.LmConstWrapperVolatilityModel::new(fixed)
  let model : &@libormarketmodels.LmVolatilityModel = wrapper
  let state = @linear_algebra.QlArray::new(0)
  assert_eq(wrapper.volatility_at(1, 1.0, state), 0.2)
  assert_eq(model.volatility_at(0, 1.0, state), 0.0)
  assert_eq(model.volatility_at(2, 2.0, state), 0.3)
  let expired = Ok(wrapper.volatility_at(0, 1.0, state)) catch {
    error => Err(error)
  }
  assert_true(expired is Err(@base.Requirement(_)))
}
