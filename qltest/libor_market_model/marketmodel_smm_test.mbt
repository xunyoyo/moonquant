// Ported from QuantLib v1.44 test-suite/marketmodel_smm.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Marco Bianchetti
// Copyright (C) 2007 Cristina Duminuco

///|
test "marketmodel_smm.cpp::testMultiStepCoterminalSwapsAndSwaptions" {
  check_multistep_swap_repricing(constant_maturity=false)
}
