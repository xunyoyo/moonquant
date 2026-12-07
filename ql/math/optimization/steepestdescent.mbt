// Ported from QuantLib v1.44 ql/math/optimization/steepestdescent.hpp.
// Ported from QuantLib v1.44 ql/math/optimization/steepestdescent.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Nicolas Di Césaré
// Copyright (C) 2009 Frédéric Degraeve

///|
/// Multi-dimensional steepest-descent optimizer.
pub struct SteepestDescent {
  priv base : LineSearchBasedMethodBase
}

///|
/// Creates a steepest-descent optimizer with the supplied line search.
pub fn SteepestDescent::new(
  line_search? : &LineSearch,
) -> SteepestDescent raise {
  let base = match line_search {
    Some(search) => LineSearchBasedMethodBase::new(line_search=search)
    None => LineSearchBasedMethodBase::new()
  }
  { base, }
}

///|
pub impl LineSearchBasedMethodHooks for SteepestDescent with fn base(self) {
  self.base
}

///|
pub impl LineSearchBasedMethodHooks for SteepestDescent with fn get_updated_direction(
  self,
  _problem,
  _old_gradient_norm2,
  _previous_gradient,
) {
  -self.base.line_search().last_gradient()
}

///|
pub impl OptimizationMethod for SteepestDescent with fn minimize(
  self,
  problem,
  end_criteria,
) {
  line_search_based_minimize(self, problem, end_criteria)
}

///|
pub impl LineSearchBasedMethod for SteepestDescent
