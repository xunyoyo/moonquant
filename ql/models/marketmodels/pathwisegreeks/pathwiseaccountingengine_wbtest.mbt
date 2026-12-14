// Ported from QuantLib v1.44 ql/models/marketmodels/pathwiseaccountingengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Mark Joshi

///|
test "outer pathwise vegas combine elementary sensitivities in source order" {
  let bump = @linear_algebra.Matrix::new(2, 2)
  bump[(0, 0)] = 1.0
  bump[(0, 1)] = 2.0
  bump[(1, 0)] = 3.0
  bump[(1, 1)] = 4.0
  let means = []
  let errors = [9.0, 9.0, 9.0, 17.0, 99.0]
  combine_elementary_vegas(
    means,
    errors,
    [100.0, 2.0, 3.0, 10.0, 20.0, 30.0, 40.0],
    [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0],
    [[bump]],
    1,
    2,
    1,
    2,
  )
  assert_eq(means, [100.0, 2.0, 3.0, 300.0])
  assert_eq(errors, [1.0, 2.0, 3.0, 17.0])
}

///|
priv struct PathwiseTestBrownian {
  factors : Int32
  steps : Int32
}

///|
impl @marketmodels.BrownianGenerator for PathwiseTestBrownian with fn number_of_factors(
  self,
) {
  self.factors
}

///|
impl @marketmodels.BrownianGenerator for PathwiseTestBrownian with fn number_of_steps(
  self,
) {
  self.steps
}

///|
impl @marketmodels.BrownianGenerator for PathwiseTestBrownian with fn next_path(
  _,
) {
  1.0
}

///|
impl @marketmodels.BrownianGenerator for PathwiseTestBrownian with fn next_step(
  _,
  brownians,
) {
  brownians.fill(0.0)
  1.0
}

///|
priv struct PathwiseTestBrownianFactory {}

///|
impl @marketmodels.BrownianGeneratorFactory for PathwiseTestBrownianFactory with fn create(
  _,
  factors,
  steps,
) {
  PathwiseTestBrownian::{ factors, steps, }
}

///|
test "Vega batch entry points resize and reuse output buffers" {
  let evolution = @marketmodels.EvolutionDescription::new([0.5, 1.0, 1.5])
  let model = BumpTestModel::{
    evolution,
    base: @marketmodels.MarketModelBase::new(),
  }
  let numeraires = @marketmodels.moneyMarketMeasure(evolution)
  let factory = PathwiseTestBrownianFactory::{ }
  let evolver = @evolvers.LogNormalFwdRateEuler::new(model, factory, numeraires)
  let rebate = MarketModelPathwiseCashRebate::new(
    evolution,
    [0.5, 1.0],
    @linear_algebra.Matrix::from_rows([[8.0, 0.0]]),
    1,
  )
  let bump = @linear_algebra.Matrix::new(2, 2)
  let bumps = [[bump], [bump]]
  let vega = PathwiseVegasAccountingEngine::new(
    evolver, rebate, model, bumps, 1.0,
  )
  let outer = PathwiseVegasOuterAccountingEngine::new(
    evolver, rebate, model, bumps, 1.0,
  )
  let means = [99.0]
  let errors = [99.0, 99.0, 99.0, 17.0]
  outer.multiplePathValues(means, errors, 1)
  assert_eq(means, [8.0, 0.0, 0.0, 0.0])
  assert_eq(errors, [0.0, 0.0, 0.0, 17.0])
  errors.clear()
  outer.multiplePathValues(means, errors, 1)
  assert_eq(errors, [0.0, 0.0, 0.0, 0.0])

  means.resize(12, 99.0)
  errors.resize(11, 99.0)
  errors[3] = 17.0
  outer.multiplePathValuesElementary(means, errors, 1)
  let expected_elementary = Array::make(11, 0.0)
  expected_elementary[0] = 8.0
  assert_eq(means, expected_elementary)
  assert_eq(errors, Array::make(11, 0.0))

  errors[3] = 17.0
  vega.multiplePathValues(means, errors, 1)
  assert_eq(means, [8.0, 0.0, 0.0, 0.0])
  assert_eq(errors, [0.0, 0.0, 0.0, 0.0])

  errors[3] = 17.0
  outer.multiplePathValues(means, errors, 0)
  for value in means {
    assert_true(value.is_nan())
  }
  assert_true(errors[0].is_nan())
  assert_true(errors[1].is_nan())
  assert_true(errors[2].is_nan())
  assert_eq(errors[3], 17.0)
}

///|
test "cash-flow slots retain independent amount and derivative buffers" {
  let cash_flows = make_pathwise_cash_flow_slots(2, 1)
  cash_flows[0].amount[0] = 10.0
  cash_flows[0].amount[1] = 1.0
  cash_flows[1].amount[0] = 20.0
  cash_flows[1].amount[1] = 2.0
  assert_eq(cash_flows[0].amount, [10.0, 1.0])
  assert_eq(cash_flows[1].amount, [20.0, 2.0])
}

///|
test "ordinary path delta output converts out-of-range result indices to QlError" {
  let values = Array::make(4, 0.0)
  set_pathwise_value(values, 3, 7.0)
  assert_eq(values[3], 7.0)
  let rejected = Ok(set_pathwise_value(values, 4, 8.0)) catch {
    error => Err(error)
  }
  assert_true(
    rejected
    is Err(
      @base.QlError::Requirement(
        "ql/models/marketmodels/pathwiseaccountingengine.cpp:302-306: delta result index is outside the result buffer",
      ),
    ),
  )
}
