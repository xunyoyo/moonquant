///|
test "PiecewiseBlackVarianceSurface returns adapters between smile dates" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let first = @volatility.FlatSmileSection::with_exercise_time(
    1.0, 0.20, day_counter,
  )
  let second = @volatility.FlatSmileSection::with_exercise_time(
    2.0, 0.30, day_counter,
  )
  let surface = @equityfx.PiecewiseBlackVarianceSurface::new(
    reference_date,
    [reference_date.add_days(365), reference_date.add_days(730)],
    [first, second],
    day_counter~,
  )
  let term_structure : &@equityfx.BlackVolTermStructure = surface

  let time_smile = term_structure.smile_section_time(1.5)
  assert_true(@volatility.SmileSection::volatility(time_smile, 100.0) > 0.0)

  let date_smile = term_structure.smile_section(reference_date.add_days(547))
  assert_true(@volatility.SmileSection::volatility(date_smile, 100.0) > 0.0)
}

///|
test "PiecewiseBlackVarianceSurface preserves the empty default day counter" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let date = reference_date.add_days(365)
  let section_day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let section = @volatility.FlatSmileSection::with_exercise_time(
    1.0, 0.20, section_day_counter,
  )

  let multiple_sections = Ok(
    @equityfx.PiecewiseBlackVarianceSurface::new(reference_date, [date], [
      section,
    ]),
  ) catch {
    error => Err(error)
  }
  assert_true(
    match multiple_sections {
      Ok(_) => false
      Err(_) => true
    },
  )

  let single_section = Ok(
    @equityfx.PiecewiseBlackVarianceSurface::with_single_section(
      reference_date, date, section,
    ),
  ) catch {
    error => Err(error)
  }
  assert_true(
    match single_section {
      Ok(_) => false
      Err(_) => true
    },
  )

  let black_vols = @linear_algebra.Matrix::new(2, 1)
  black_vols.set((0, 0), 0.20)
  black_vols.set((1, 0), 0.25)
  let grid = Ok(
    @equityfx.PiecewiseBlackVarianceSurface::make_from_grid(
      reference_date,
      [date],
      [90.0, 110.0],
      black_vols,
    ),
  ) catch {
    error => Err(error)
  }
  assert_true(
    match grid {
      Ok(_) => false
      Err(_) => true
    },
  )
}
