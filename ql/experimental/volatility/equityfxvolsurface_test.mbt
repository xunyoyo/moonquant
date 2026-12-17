///|
test "EquityFXVolSurfaceBase maps each C++ constructor to Black volatility state" {
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let fixed = EquityFXVolSurfaceBase::with_reference_date(
    @time.Date::new(2025, 1, 2),
    calendar~,
    day_counter~,
  )
  assert_eq(
    @equityfx.BlackVolTermStructureBase::volatility_base(fixed.black_vol_base()).business_day_convention(),
    @time.Following,
  )
  let moving = EquityFXVolSurfaceBase::with_settlement_days(
    2,
    calendar,
    day_counter~,
  )
  assert_eq(
    @equityfx.BlackVolTermStructureBase::volatility_base(
      moving.black_vol_base(),
    ).business_day_convention(),
    @time.Following,
  )
  let overriding = EquityFXVolSurfaceBase::new(day_counter~)
  assert_eq(
    @equityfx.BlackVolTermStructureBase::volatility_base(
      overriding.black_vol_base(),
    ).business_day_convention(),
    @time.Following,
  )
}

///|
test "InterestRateVolSurfaceBase retains the supplied index" {
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let index = @indexes.IborIndex::new(
    "SurfaceIbor",
    @time.Period::new(6, @time.Months),
    0,
    @currencies.eur_currency(),
    calendar,
    @time.ModifiedFollowing,
    false,
    day_counter,
  )
  let index_trait : &@indexes.InterestRateIndex = index
  let fixed = InterestRateVolSurfaceBase::with_reference_date(
    index_trait,
    @time.Date::new(2025, 1, 2),
    calendar~,
    day_counter~,
  )
  assert_eq(
    @indexes.InterestRateIndex::name(fixed.index()),
    @indexes.InterestRateIndex::name(index_trait),
  )
  let moving = InterestRateVolSurfaceBase::with_settlement_days(
    index_trait,
    2,
    calendar,
    day_counter~,
  )
  assert_eq(
    @indexes.InterestRateIndex::name(moving.index()),
    @indexes.InterestRateIndex::name(index_trait),
  )
  let overriding = InterestRateVolSurfaceBase::new(index_trait, day_counter~)
  assert_eq(
    @indexes.InterestRateIndex::name(overriding.index()),
    @indexes.InterestRateIndex::name(index_trait),
  )
}
