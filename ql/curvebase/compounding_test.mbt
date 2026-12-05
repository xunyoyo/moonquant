// Ported from QuantLib v1.44 ql/compounding.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005, 2006, 2007 Ferdinando Ametrano

///|
test "compounding rules keep their names and stream representations" {
  let rules : Array[@curvebase.Compounding] = [
    @curvebase.Simple,
    @curvebase.Compounded,
    @curvebase.Continuous,
    @curvebase.SimpleThenCompounded,
    @curvebase.CompoundedThenSimple,
  ]
  let expected = [
    "Simple", "Compounded", "Continuous", "SimpleThenCompounded", "CompoundedThenSimple",
  ]
  for i, rule in rules {
    assert_eq(Show::to_string(rule), expected[i])
  }
}
