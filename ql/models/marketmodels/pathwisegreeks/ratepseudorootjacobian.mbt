// Ported from QuantLib v1.44 ql/models/marketmodels/pathwisegreeks/ratepseudorootjacobian.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/pathwisegreeks/ratepseudorootjacobian.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Mark Joshi

///|
pub struct RatePseudoRootJacobianNumerical {
  priv pseudo_root : @linear_algebra.Matrix
  priv alive_index : Int32
  priv taus : Array[Double]
  priv pseudo_bumped : Array[@linear_algebra.Matrix]
  priv displacements : Array[Double]
  priv number_bumps : Int32
  priv drifts_computers : Array[@driftcomputation.LMMDriftCalculator]
  priv factors : Int32
  priv drifts : Array[Double]
  priv bumped_rates : Array[Double]
}

///|
pub fn RatePseudoRootJacobianNumerical::new(
  pseudo_root : @linear_algebra.Matrix,
  alive_index : Int32,
  numeraire : Int32,
  taus : ArrayView[Double],
  pseudo_bumps : ArrayView[@linear_algebra.Matrix],
  displacements : ArrayView[Double],
) -> Self raise @base.QlError {
  let number_rates = taus.length()
  let factors = pseudo_root.columns()
  @base.ql_require(
    pseudo_root.rows() == number_rates,
    "pseudoRoot_.rows()<> taus.size()",
  )
  @base.ql_require(
    displacements.length() == number_rates,
    "displacements_.size()<> taus.size()",
  )
  let drifts = Array::make(number_rates, 0.0)
  @base.ql_require(
    drifts.length() == number_rates,
    "drifts_.size()<> taus.size()",
  )
  let pseudo_bumped = []
  let drifts_computers = []
  for pseudo_bump in pseudo_bumps {
    @base.ql_require(
      pseudo_bump.rows() == number_rates,
      "pseudoBumps[i].rows()<> taus.size()",
    )
    @base.ql_require(
      pseudo_bump.columns() == factors,
      "pseudoBumps[i].columns()<> factors",
    )
    let pseudo = pseudo_root.copy()
    pseudo.add_assign(pseudo_bump)
    pseudo_bumped.push(pseudo)
    drifts_computers.push(
      @driftcomputation.LMMDriftCalculator::new(
        pseudo, displacements, taus, numeraire, alive_index,
      ),
    )
  }
  {
    pseudo_root: pseudo_root.copy(),
    alive_index,
    taus: taus.to_owned(),
    pseudo_bumped,
    displacements: displacements.to_owned(),
    number_bumps: pseudo_bumps.length(),
    drifts_computers,
    factors,
    drifts,
    bumped_rates: Array::make(number_rates, 0.0),
  }
}

///|
pub fn RatePseudoRootJacobianNumerical::getBumps(
  self : Self,
  old_rates : ArrayView[Double],
  _one_step_dfs : ArrayView[Double],
  new_rates : ArrayView[Double],
  gaussians : ArrayView[Double],
  bumps : @linear_algebra.Matrix,
) -> Unit raise @base.QlError {
  let number_rates = self.taus.length()
  @base.ql_require(bumps.rows() == self.number_bumps, "B.rows()<> numberBumps_")
  @base.ql_require(
    bumps.columns() == number_rates,
    "B.columns()<> number of rates",
  )
  for i in 0..<self.number_bumps {
    let pseudo = self.pseudo_bumped[i]
    self.drifts_computers[i].compute_forwards(old_rates, self.drifts)
    for j in 0..<self.alive_index {
      bumps[(i, j)] = 0.0
    }
    for j in self.alive_index..<number_rates {
      let mut bumped_rate = @math.ln(old_rates[j] + self.displacements[j])
      for k in 0..<self.factors {
        bumped_rate += -0.5 * pseudo[(j, k)] * pseudo[(j, k)]
      }
      bumped_rate += self.drifts[j]
      for k in 0..<self.factors {
        bumped_rate += pseudo[(j, k)] * gaussians[k]
      }
      self.bumped_rates[j] = @math.exp(bumped_rate) - self.displacements[j]
      bumps[(i, j)] = self.bumped_rates[j] - new_rates[j]
    }
  }
}

///|
pub struct RatePseudoRootJacobian {
  priv pseudo_root : @linear_algebra.Matrix
  priv alive_index : Int32
  priv taus : Array[Double]
  priv pseudo_bumps : Array[@linear_algebra.Matrix]
  priv displacements : Array[Double]
  priv number_bumps : Int32
  priv factors : Int32
  priv all_derivatives : Array[@linear_algebra.Matrix]
  priv e : @linear_algebra.Matrix
  priv ratios : Array[Double]
}

///|
pub fn RatePseudoRootJacobian::new(
  pseudo_root : @linear_algebra.Matrix,
  alive_index : Int32,
  numeraire : Int32,
  taus : ArrayView[Double],
  pseudo_bumps : ArrayView[@linear_algebra.Matrix],
  displacements : ArrayView[Double],
) -> Self raise @base.QlError {
  let number_rates = taus.length()
  let factors = pseudo_root.columns()
  @base.ql_require(
    alive_index == numeraire,
    "we can do only do discretely compounding MM acount so aliveIndex must equal numeraire",
  )
  @base.ql_require(
    pseudo_root.rows() == number_rates,
    "pseudoRoot_.rows()<> taus.size()",
  )
  @base.ql_require(
    displacements.length() == number_rates,
    "displacements_.size()<> taus.size()",
  )
  for pseudo_bump in pseudo_bumps {
    @base.ql_require(
      pseudo_bump.rows() == number_rates,
      "pseudoBumps[i].rows()<> taus.size()",
    )
    @base.ql_require(
      pseudo_bump.columns() == factors,
      "pseudoBumps[i].columns()<> factors",
    )
  }
  {
    pseudo_root: pseudo_root.copy(),
    alive_index,
    taus: taus.to_owned(),
    pseudo_bumps: Array::makei(pseudo_bumps.length(), i => {
      pseudo_bumps[i].copy()
    }),
    displacements: displacements.to_owned(),
    number_bumps: pseudo_bumps.length(),
    factors,
    all_derivatives: Array::makei(number_rates, _ => {
      @linear_algebra.Matrix::new(number_rates, factors)
    }),
    e: @linear_algebra.Matrix::new(number_rates, factors),
    ratios: Array::make(number_rates, 0.0),
  }
}

///|
pub fn RatePseudoRootJacobian::getBumps(
  self : Self,
  old_rates : ArrayView[Double],
  discount_ratios : ArrayView[Double],
  new_rates : ArrayView[Double],
  gaussians : ArrayView[Double],
  bumps : @linear_algebra.Matrix,
) -> Unit raise @base.QlError {
  let number_rates = self.taus.length()
  @base.ql_require(
    bumps.rows() == self.number_bumps,
    "we need B.rows() which is {bumps.rows()} to equal numberBumps_ which is {self.number_bumps}",
  )
  @base.ql_require(
    bumps.columns() == number_rates,
    "we need B.columns() which is {bumps.columns()} to equal numberRates which is {number_rates}",
  )
  for j in self.alive_index..<number_rates {
    self.ratios[j] = (old_rates[j] + self.displacements[j]) *
      discount_ratios[j + 1]
  }
  for f in 0..<self.factors {
    self.e[(self.alive_index, f)] = 0.0
    for j in (self.alive_index + 1)..<number_rates {
      self.e[(j, f)] = self.e[(j - 1, f)] +
        self.ratios[j - 1] * self.pseudo_root[(j - 1, f)]
    }
  }
  for f in 0..<self.factors {
    for j in self.alive_index..<number_rates {
      for k in self.alive_index..<j {
        self.all_derivatives[j][(k, f)] = new_rates[j] *
          self.ratios[k] *
          self.taus[k] *
          self.pseudo_root[(j, f)]
      }
      let mut tmp = 2.0 *
        self.ratios[j] *
        self.taus[j] *
        self.pseudo_root[(j, f)]
      tmp -= self.pseudo_root[(j, f)]
      tmp += self.e[(j, f)] * self.taus[j]
      tmp += gaussians[f]
      tmp *= new_rates[j] + self.displacements[j]
      self.all_derivatives[j][(j, f)] = tmp
      for k in (j + 1)..<number_rates {
        self.all_derivatives[j][(k, f)] = 0.0
      }
    }
  }
  for i in 0..<self.number_bumps {
    for j in 0..<self.alive_index {
      bumps[(i, j)] = 0.0
    }
    for j in self.alive_index..<number_rates {
      let mut sum = 0.0
      for k in self.alive_index..<number_rates {
        for f in 0..<self.factors {
          sum += self.pseudo_bumps[i][(k, f)] * self.all_derivatives[j][(k, f)]
        }
      }
      bumps[(i, j)] = sum
    }
  }
}

///|
pub struct RatePseudoRootJacobianAllElements {
  priv pseudo_root : @linear_algebra.Matrix
  priv alive_index : Int32
  priv taus : Array[Double]
  priv pseudo_bumps : Array[@linear_algebra.Matrix]
  priv displacements : Array[Double]
  priv factors : Int32
  priv e : @linear_algebra.Matrix
  priv ratios : Array[Double]
}

///|
pub fn RatePseudoRootJacobianAllElements::new(
  pseudo_root : @linear_algebra.Matrix,
  alive_index : Int32,
  numeraire : Int32,
  taus : ArrayView[Double],
  displacements : ArrayView[Double],
) -> Self raise @base.QlError {
  let number_rates = taus.length()
  @base.ql_require(
    alive_index == numeraire,
    "we can do only do discretely compounding MM acount so aliveIndex must equal numeraire",
  )
  @base.ql_require(
    pseudo_root.rows() == number_rates,
    "pseudoRoot_.rows()<> taus.size()",
  )
  @base.ql_require(
    displacements.length() == number_rates,
    "displacements_.size()<> taus.size()",
  )
  {
    pseudo_root: pseudo_root.copy(),
    alive_index,
    taus: taus.to_owned(),
    pseudo_bumps: [],
    displacements: displacements.to_owned(),
    factors: pseudo_root.columns(),
    e: @linear_algebra.Matrix::new(pseudo_root.rows(), pseudo_root.columns()),
    ratios: Array::make(number_rates, 0.0),
  }
}

///|
pub fn RatePseudoRootJacobianAllElements::getBumps(
  self : Self,
  old_rates : ArrayView[Double],
  discount_ratios : ArrayView[Double],
  new_rates : ArrayView[Double],
  gaussians : ArrayView[Double],
  bumps : Array[@linear_algebra.Matrix],
) -> Unit raise @base.QlError {
  let number_rates = self.taus.length()
  @base.ql_require(
    bumps.length() == number_rates,
    "we need B.size() which is {bumps.length()} to equal numberRates which is {number_rates}",
  )
  for bump in bumps {
    @base.ql_require(
      bump.columns() == self.factors && bump.rows() == number_rates,
      "B[j] dimensions must equal numberRates x factors",
    )
  }
  // C++ vector<Matrix> stores each value independently. Detach only aliased
  // slots, preserving the caller's reference to each already independent matrix.
  for j in 0..<number_rates {
    let mut aliases_previous = false
    for i in 0..<j {
      aliases_previous = aliases_previous || physical_equal(bumps[j], bumps[i])
    }
    if aliases_previous {
      bumps[j] = bumps[j].copy()
    }
  }
  for j in self.alive_index..<number_rates {
    self.ratios[j] = (old_rates[j] + self.displacements[j]) *
      discount_ratios[j + 1]
  }
  for f in 0..<self.factors {
    self.e[(self.alive_index, f)] = 0.0
    for j in (self.alive_index + 1)..<number_rates {
      self.e[(j, f)] = self.e[(j - 1, f)] +
        self.ratios[j - 1] * self.pseudo_root[(j - 1, f)]
    }
  }
  for j in 0..<self.alive_index {
    for k in 0..<number_rates {
      for f in 0..<self.factors {
        bumps[j][(k, f)] = 0.0
      }
    }
  }
  for f in 0..<self.factors {
    for j in self.alive_index..<number_rates {
      for k in self.alive_index..<j {
        bumps[j][(k, f)] = new_rates[j] *
          self.ratios[k] *
          self.taus[k] *
          self.pseudo_root[(j, f)]
      }
      let mut tmp = 2.0 *
        self.ratios[j] *
        self.taus[j] *
        self.pseudo_root[(j, f)]
      tmp -= self.pseudo_root[(j, f)]
      tmp += self.e[(j, f)] * self.taus[j]
      tmp += gaussians[f]
      tmp *= new_rates[j] + self.displacements[j]
      bumps[j][(j, f)] = tmp
      for k in 0..<self.alive_index {
        bumps[j][(k, f)] = 0.0
      }
      for k in (j + 1)..<number_rates {
        bumps[j][(k, f)] = 0.0
      }
    }
  }
}
