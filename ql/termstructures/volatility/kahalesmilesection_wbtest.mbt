///|
test "kahalesmilesection::callPriceHelpers" {
  let intrinsic_with_adjustment = KahaleCFunction::new(100.0, 0.0, 0.1, 2.0)
  assert_true((intrinsic_with_adjustment.call(90.0) - 21.0).abs() < 1.0e-12)
  let exponential = KahaleCFunction::exponential(2.0, @core_math.ln(4.0))
  assert_true(
    (exponential.call(3.0) - 4.0 * @core_math.exp(-6.0)).abs() < 1.0e-12,
  )
}

///|
fn kahale_interpolation_regression_source() -> InterpolatedSmileSection raise @base.QlError {
  let strikes = [80.0, 90.0, 100.0, 110.0, 120.0, 130.0]
  let call_prices = [35.0, 28.1, 22.5, 17.0, 14.3, 12.3]
  let std_devs = []
  for i in 0..<strikes.length() {
    let std_dev = @formulas.black_formula_implied_std_dev(
      @valuation.OptionType::Call,
      strikes[i],
      100.0,
      call_prices[i],
    ) catch {
      _ =>
        @base.ql_fail(
          "test quote could not be converted to a Black standard deviation",
        )
    }
    std_devs.push(std_dev)
  }
  InterpolatedSmileSection::new(1.0, strikes, std_devs, 100.0)
}

///|
test "kahalesmilesection::retriesFailedIntervalAtSameLeftPoint" {
  let source = kahale_interpolation_regression_source()
  let section = KahaleSmileSection::new(
    source,
    interpolate=true,
    exponential_extrapolation=true,
    moneyness_grid=[0.8, 0.9, 1.0, 1.1, 1.2, 1.3],
  )
  assert_true(
    (SmileSection::option_price(section, 100.0, option_type=Call) - 22.5).abs() <
    1.0e-10,
  )
}

///|
test "kahalesmilesection::hasIndependentObservableNode" {
  let source = kahale_interpolation_regression_source()
  let section = KahaleSmileSection::new(
    source,
    interpolate=true,
    exponential_extrapolation=true,
    moneyness_grid=[0.8, 0.9, 1.0, 1.1, 1.2, 1.3],
  )
  let source_node = @observe.Observable::node(source)
  let section_node = @observe.Observable::node(section)
  assert_false(physical_equal(source_node, section_node))
  let downstream = @observe.Node::new()
  downstream.register_with(source_node)
  downstream.register_with(section_node)
  assert_eq(downstream.unregister_with(section_node), 1)
  assert_eq(downstream.unregister_with(source_node), 1)
}
