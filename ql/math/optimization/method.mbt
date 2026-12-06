// Ported from QuantLib v1.44 ql/math/optimization/method.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007 Ferdinando Ametrano
// Copyright (C) 2001, 2002, 2003 Nicolas Di Césaré
// Copyright (C) 2007 François du Vignaud

///|
pub(open) trait OptimizationMethod {
  fn minimize(Self, Problem, EndCriteria) -> Type raise @base.QlError
}
