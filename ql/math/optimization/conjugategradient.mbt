// Ported from QuantLib v1.44 ql/math/optimization/conjugategradient.hpp.
// Ported from QuantLib v1.44 ql/math/optimization/conjugategradient.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano
// Copyright (C) 2001, 2002, 2003 Nicolas Di Césaré
// Copyright (C) 2009 Frédéric Degraeve
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Marco Bianchetti
// Copyright (C) 2007 François du Vignaud

///|
/// Fletcher-Reeves-Polak-Ribiere conjugate-gradient optimizer.
pub struct ConjugateGradient {
  priv base : LineSearchBasedMethodBase
}

///|
/// Creates a conjugate-gradient optimizer with the supplied line search.
pub fn ConjugateGradient::new(
  line_search? : &LineSearch,
) -> ConjugateGradient raise {
  let base = match line_search {
    Some(search) => LineSearchBasedMethodBase::new(line_search=search)
    None => LineSearchBasedMethodBase::new()
  }
  { base, }
}

///|
pub impl LineSearchBasedMethodHooks for ConjugateGradient with fn base(self) {
  self.base
}

///|
pub impl LineSearchBasedMethodHooks for ConjugateGradient with fn get_updated_direction(
  self,
  problem,
  old_gradient_norm2,
  _previous_gradient,
) {
  -self.base.line_search().last_gradient() +
  self.base
  .line_search()
  .search_direction()
  .mul_scalar(problem.gradient_norm_value() / old_gradient_norm2)
}

///|
pub impl OptimizationMethod for ConjugateGradient with fn minimize(
  self,
  problem,
  end_criteria,
) {
  line_search_based_minimize(self, problem, end_criteria)
}

///|
pub impl LineSearchBasedMethod for ConjugateGradient
