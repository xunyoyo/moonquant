// Ported from QuantLib v1.44 ql/experimental/credit/recursivelossmodel.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009, 2014 Jose Aparicio

///|
test "recursive loss CDF iterator boundaries raise located errors through concrete and trait calls" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    let (basket, latent, horizon) = credit_loss_fixture(
      1, 0.1053605156578263, 0, today, today,
    )
    let model = @credit.RecursiveLossModel::new(latent)
    let erased : &@credit.DefaultLossModel = model
    basket.setLossModel(Some(erased))
    ignore(basket.expectedTrancheLoss(horizon))
    let distribution = model.lossDistribution(horizon)
    assert_eq(distribution.length(), 2)
    assert_true((distribution.get(0.0).unwrap() - 0.9).abs() < 1.0e-8)
    let calls : Array[(() -> Double raise @base.QlError, String)] = [
      (() => model.percentile(horizon, 0.5), "RecursiveLossModel::percentile:"),
      (() => model.percentile(horizon, 1.1), "RecursiveLossModel::percentile:"),
      (
        () => model.expectedShortfall(horizon, 0.5),
        "RecursiveLossModel::expectedShortfall:",
      ),
      (
        () => model.expectedShortfall(horizon, 0.95),
        "RecursiveLossModel::expectedShortfall:",
      ),
      (
        () => @credit.DefaultLossModel::percentile(erased, horizon, 0.5),
        "RecursiveLossModel::percentile:",
      ),
      (
        () => @credit.DefaultLossModel::percentile(erased, horizon, 1.1),
        "RecursiveLossModel::percentile:",
      ),
      (
        () => @credit.DefaultLossModel::expectedShortfall(erased, horizon, 0.5),
        "RecursiveLossModel::expectedShortfall:",
      ),
      (
        () => @credit.DefaultLossModel::expectedShortfall(erased, horizon, 0.95),
        "RecursiveLossModel::expectedShortfall:",
      ),
    ]
    for (call, location) in calls {
      let result = Ok(call()) catch { error => Err(error) }
      guard result is Err(error) else { fail("Expected located QlError") }
      assert_true(error.message().contains(location))
      assert_true(error.message().contains("recursivelossmodel.hpp:"))
    }
    assert_true((model.percentile(horizon, 0.95) - 30.0).abs() < 1.0e-6)
    assert_true((model.percentile(horizon, 0.0) - 0.9).abs() < 1.0e-8)
    assert_true((model.percentile(horizon, 1.0) - 1.0).abs() < 1.0e-8)
    assert_eq(model.expectedShortfall(today, 0.95), 0.0)
  })
}
