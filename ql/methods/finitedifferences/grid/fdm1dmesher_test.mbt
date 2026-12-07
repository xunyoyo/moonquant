// Ported from QuantLib v1.44 ql/methods/finitedifferences/meshers/fdm1dmesher.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008 Klaus Spanderen

///|
test "fdm one-dimensional base mesher initializes grid data to zero" {
  let mesher = Fdm1dMesherBase::new(3)
  assert_eq(mesher.size(), 3)
  assert_eq(mesher.locations(), [0.0, 0.0, 0.0])
  for index in 0..<mesher.size() {
    assert_eq(mesher.location(index), 0.0)
    assert_eq(mesher.dplus(index), 0.0)
    assert_eq(mesher.dminus(index), 0.0)
  }
  let view = mesher as &Fdm1dMesher
  let locations = view.locations()
  locations[0] = 1.0
  assert_eq(view.location(0), 0.0)
}
