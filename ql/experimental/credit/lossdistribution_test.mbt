// Ported from QuantLib v1.44 ql/experimental/credit/lossdistribution.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/lossdistribution.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Roland Lichters

///|
test "LossDistBinomial retains zero volume and reports out-of-range loss" {
  let scalar = LossDistBinomial::new(3, 15.0)
  let scalar_result = Ok(scalar.call_with_parameters(2, 10.0, 0.5)) catch {
    error => Err(error)
  }
  assert_true(
    scalar_result is Err(@base.QlError::Requirement("coordinate out of range")),
  )
  assert_eq(scalar.volume(), 0.0)

  let vector = LossDistBinomial::new(3, 15.0)
  let vector_result = Ok(vector.call([10.0, 10.0], [0.5, 0.5])) catch {
    error => Err(error)
  }
  assert_true(
    vector_result is Err(@base.QlError::Requirement("coordinate out of range")),
  )
  assert_eq(vector.volume(), 0.0)

  let through_trait = LossDistBinomial::new(3, 15.0)
  let loss_distribution : &LossDist = through_trait
  let trait_result = Ok(loss_distribution.call([10.0, 10.0], [0.5, 0.5])) catch {
    error => Err(error)
  }
  assert_true(
    trait_result is Err(@base.QlError::Requirement("coordinate out of range")),
  )
  assert_eq(through_trait.volume(), 0.0)

  let within_range = LossDistBinomial::new(3, 25.0)
  let _ = within_range.call_with_parameters(2, 10.0, 0.5)
  assert_eq(within_range.volume(), 0.0)
  assert_eq(within_range.probability()[2], 0.25)
}
