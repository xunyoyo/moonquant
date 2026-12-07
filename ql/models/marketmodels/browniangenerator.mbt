// Ported from QuantLib v1.44 ql/models/marketmodels/browniangenerator.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mark Joshi

///|
pub(open) trait BrownianGenerator {
  fn next_step(Self, Array[Double]) -> Double raise
  fn next_path(Self) -> Double raise
  fn number_of_factors(Self) -> Int32
  fn number_of_steps(Self) -> Int32
}

///|
pub(open) trait BrownianGeneratorFactory {
  fn create(Self, Int32, Int32) -> &BrownianGenerator raise
}
