///|
test "LIBOR swap floating indexes retain concrete fixing-date conventions" {
  let fixing_dates = [
    @time.Date::new(2024, 7, 30),
    @time.Date::new(2024, 5, 3),
    @time.Date::new(2024, 2, 9),
    @time.Date::new(2024, 7, 2),
  ]
  let chf = @swap.ChfLiborSwapIsdaFix::new(@time.Period::new(5, @time.Years))
  let eur_a = @swap.EurLiborSwapIsdaFixA::new(@time.Period::new(5, @time.Years))
  let eur_b = @swap.EurLiborSwapIsdaFixB::new(@time.Period::new(5, @time.Years))
  let eur_ifr = @swap.EurLiborSwapIfrFix::new(@time.Period::new(5, @time.Years))
  let jpy_am = @swap.JpyLiborSwapIsdaFixAm::new(
    @time.Period::new(5, @time.Years),
  )
  let jpy_pm = @swap.JpyLiborSwapIsdaFixPm::new(
    @time.Period::new(5, @time.Years),
  )
  let usd_am = @swap.UsdLiborSwapIsdaFixAm::new(
    @time.Period::new(5, @time.Years),
  )
  let usd_pm = @swap.UsdLiborSwapIsdaFixPm::new(
    @time.Period::new(5, @time.Years),
  )
  let swaps : Array[&@coupons_swaps.SwapIndex] = [
    chf, eur_a, eur_b, eur_ifr, jpy_am, jpy_pm, usd_am, usd_pm,
  ]
  let dates = [
    fixing_dates[0],
    fixing_dates[1],
    fixing_dates[1],
    fixing_dates[1],
    fixing_dates[2],
    fixing_dates[2],
    fixing_dates[3],
    fixing_dates[3],
  ]
  let reference_indexes : Array[@indexes.IborIndex] = [
    @ibor.CHFLibor::new(@time.Period::new(6, @time.Months)).as_ibor_index(),
    @ibor.EURLibor::new(@time.Period::new(6, @time.Months)).as_ibor_index(),
    @ibor.EURLibor::new(@time.Period::new(6, @time.Months)).as_ibor_index(),
    @ibor.EURLibor::new(@time.Period::new(6, @time.Months)).as_ibor_index(),
    @ibor.JPYLibor::new(@time.Period::new(6, @time.Months)).as_ibor_index(),
    @ibor.JPYLibor::new(@time.Period::new(6, @time.Months)).as_ibor_index(),
    @ibor.USDLibor::new(@time.Period::new(3, @time.Months)).as_ibor_index(),
    @ibor.USDLibor::new(@time.Period::new(3, @time.Months)).as_ibor_index(),
  ]
  for i in 0..<swaps.length() {
    let swap = swaps[i]
    let fixing_date = dates[i]
    guard @coupons_swaps.SwapIndex::iborIndex(swap) is Some(floating_index) else {
      fail("expected a LIBOR floating index")
    }
    assert_eq(
      @indexes.InterestRateIndex::value_date(floating_index, fixing_date),
      @indexes.InterestRateIndex::value_date(reference_indexes[i], fixing_date),
    )
    assert_eq(
      @indexes.InterestRateIndex::maturity_date(
        floating_index,
        @indexes.InterestRateIndex::value_date(floating_index, fixing_date),
      ),
      @indexes.InterestRateIndex::maturity_date(
        reference_indexes[i],
        @indexes.InterestRateIndex::value_date(
          reference_indexes[i],
          fixing_date,
        ),
      ),
    )
  }
}
