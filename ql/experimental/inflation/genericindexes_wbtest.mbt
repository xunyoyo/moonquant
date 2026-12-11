// Ported from QuantLib v1.44 ql/experimental/inflation/genericindexes.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Chris Kenyon
// Copyright (C) 2021 Ralf Konrad Eckel

///|
test "generic indexes store period fixings through the Index interface" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2024, 6, 1)))
    let lag = @time.Period::new(1, @time.Months)
    let zero = GenericCPI::new(@time.Monthly, false, lag, Default::default())
    let yoy = YYGenericCPI::new(@time.Monthly, false, lag, Default::default())
    assert_false(yoy.as_yoy_inflation_index().ratio())
    let first = @time.Date::new(2024, 2, 1)
    let last = @time.Date::new(2024, 2, 29)
    let indexes : Array[&@curvebase.Index] = [zero, yoy]
    for index in indexes {
      index.add_fixing(last, 2.0)
      defer index.clear_fixings()
      assert_true(index.has_historical_fixing(first))
      assert_eq(index.past_fixing(first), 2.0)
    }
  })
}
