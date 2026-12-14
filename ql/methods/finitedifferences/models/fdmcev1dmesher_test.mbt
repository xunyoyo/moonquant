// Supplemental tests for the CEV finite-difference mesher.

///|
test "CEV uniform grid uses scaled terminal quantiles and boundary spacings" {
  let mesher = @models.FdmCEV1dMesher::new(5, 1.0, 1.0, 2.0, 1.0)
  let density = @models.CEVRNDCalculator::new(1.0, 1.0, 2.0)
  let lower = density.invcdf(0.0001, 1.0) / 1.5
  let upper = 1.5 * density.invcdf(1.0 - 0.0001, 1.0)
  let spacing = (upper - lower) / 4.0
  assert_eq(mesher.size(), 5)
  assert_eq(mesher.location(4), upper)
  assert_true(@base.is_null(mesher.dminus(0)))
  assert_true(@base.is_null(mesher.dplus(4)))
  for i in 0..<4 {
    assert_eq(mesher.location(i), lower + i.to_double() * spacing)
    assert_eq(mesher.dplus(i), spacing)
    assert_eq(mesher.dminus(i + 1), spacing)
  }
  let composite = @grid.FdmMesherComposite::one(mesher)
  assert_eq(composite.get_fdm1d_meshers()[0].locations(), mesher.locations())
}

///|
test "CEV absorbing boundary uses epsilon for negative beta and zero otherwise" {
  for (beta, lower) in [(-0.5, @base.QL_EPSILON), (0.5, 0.0)] {
    let mesher = @models.FdmCEV1dMesher::new(5, 1.0, 1.0, beta, 1.0)
    assert_eq(mesher.location(0), lower)
    assert_true(mesher.location(4) > 1.0)
  }
}

///|
test "CEV uses concentration only for points within its bounds" {
  let uniform = @models.FdmCEV1dMesher::new(7, 1.0, 1.0, 0.5, 1.0)
  let upper = uniform.location(6)
  let outside = @models.FdmCEV1dMesher::new(
    7,
    1.0,
    1.0,
    0.5,
    1.0,
    c_point=(upper + 1.0, 0.0),
  )
  assert_eq(outside.locations(), uniform.locations())
  // The interval endpoints are eligible concentration points as well.
  for point in [0.0, 1.0, upper] {
    let concentrated = @models.FdmCEV1dMesher::new(
      7,
      1.0,
      1.0,
      0.5,
      1.0,
      c_point=(point, 0.1),
    )
    let helper = @grid.Concentrating1dMesher::new(
      0.0,
      upper,
      7,
      c_point=point,
      density=0.1,
    )
    let locations = concentrated.locations()
    assert_true(locations != uniform.locations())
    assert_eq(locations, @grid.Fdm1dMesher::locations(helper))
    for i in 0..<7 {
      assert_eq(concentrated.dplus(i), @grid.Fdm1dMesher::dplus(helper, i))
      assert_eq(concentrated.dminus(i), @grid.Fdm1dMesher::dminus(helper, i))
    }
  }
}

///|
test "CEV rejects empty grids for both spacing modes" {
  for point in [1.0, 1.0e10] {
    let result = Ok(
      @models.FdmCEV1dMesher::new(0, 1.0, 1.0, 0.5, 1.0, c_point=(point, 0.1)),
    ) catch {
      error => Err(error)
    }
    assert_true(
      result
      is Err(@base.Requirement("FdmCEV1dMesher requires a positive grid size")),
    )
  }
}
