///|
test "MarketModelCashRebate::suggested_numeraires_checked reports the source failure" {
  let amounts = @linear_algebra.Matrix::new(0, 1) catch {
    error => fail(error.message())
  }
  let product = MarketModelCashRebate::new(
    @marketmodels.EvolutionDescription::new([0.5, 1.0]),
    [0.5],
    amounts,
    0,
  ) catch {
    error => fail(error.message())
  }
  let result : Result[Array[Int32], @base.QlError] = Ok(
    product.suggested_numeraires_checked(),
  ) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.QlError::Failure("not implemented (yet?)")))
}

///|
test "MarketModelCashRebate owns its contract inputs and returned time data" {
  let evolution = @marketmodels.EvolutionDescription::new([0.5, 1.0])
  let payment_times = [0.5]
  let amounts = @linear_algebra.Matrix::new(1, 1, fill=10.0) catch {
    error => fail(error.message())
  }
  let product = MarketModelCashRebate::new(evolution, payment_times, amounts, 1) catch {
    error => fail(error.message())
  }

  evolution.rate_times[0] = 0.75
  payment_times[0] = 0.75
  amounts.set((0, 0), 20.0)

  let returned_times = product.possible_cash_flow_times()
  returned_times[0] = 0.9
  let returned_evolution = product.evolution()
  returned_evolution.rate_times[0] = 0.9

  assert_eq(product.possible_cash_flow_times(), [0.5])
  assert_eq(product.evolution().rate_times[0], 0.5)

  let state = @curvestates.CoterminalSwapCurveState::new([0.5, 1.0])
  let number_cash_flows = [0]
  let cash_flows = Array::makei(1, _ => {
    Array::makei(1, _ => @marketmodels.CashFlow::new(0, 0.0))
  })
  ignore(
    product.next_time_step(
      state as &@marketmodels.CurveState,
      number_cash_flows,
      cash_flows,
    ),
  )
  assert_eq(cash_flows[0][0].amount(), 10.0)
}
