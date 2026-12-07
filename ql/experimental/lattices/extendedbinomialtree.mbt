// Ported from QuantLib v1.44 ql/experimental/lattices/extendedbinomialtree.hpp.
// Ported from QuantLib v1.44 ql/experimental/lattices/extendedbinomialtree.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2005 StatPro Italia srl
// Copyright (C) 2008 John Maiden

///|
/// Number of branches in the binomial trees.
pub const Branches : Int32 = 2

///|
fn sqrt(value : Double) -> Double {
  value.sqrt()
}

///|
/// Shared state from the protected members of C++ ExtendedBinomialTree.
pub struct ExtendedBinomialTreeBase {
  process : &@processes.StochasticProcess1D
  x0 : Double
  dt : Double
}

///|
pub fn ExtendedBinomialTreeBase::new(
  process : &@processes.StochasticProcess1D,
  end : Double,
  steps : Int32,
) -> ExtendedBinomialTreeBase raise @base.QlError {
  let x0 = process.x0()
  { process, x0, dt: end / steps.to_double(), }
}

///|
/// Protected C++ driftStep helper, exposed for tree implementations.
pub fn ExtendedBinomialTreeBase::drift_step(
  self : ExtendedBinomialTreeBase,
  drift_time : Double,
) -> Double raise @base.QlError {
  self.process.drift(drift_time, self.x0) * self.dt
}

///|
pub fn ExtendedBinomialTreeBase::initial_value(
  self : ExtendedBinomialTreeBase,
) -> Double {
  self.x0
}

///|
pub fn ExtendedBinomialTreeBase::time_step(
  self : ExtendedBinomialTreeBase,
) -> Double {
  self.dt
}

///|
/// Protected C++ treeProcess_ member, exposed for derived tree implementations.
pub fn ExtendedBinomialTreeBase::process(
  self : ExtendedBinomialTreeBase,
) -> &@processes.StochasticProcess1D {
  self.process
}

///|
pub(open) trait ExtendedBinomialTree {
  fn base(Self) -> ExtendedBinomialTreeBase
  fn size(Self, Int32) -> Int32 = _
  fn descendant(Self, Int32, Int32, Int32) -> Int32 = _
  fn underlying(Self, Int32, Int32) -> Double raise @base.QlError
  fn probability(Self, Int32, Int32, Int32) -> Double raise @base.QlError
}

///|
impl ExtendedBinomialTree with fn size(_self, i) {
  i + 1
}

///|
impl ExtendedBinomialTree with fn descendant(_self, _i, index, branch) {
  index + branch
}

///|
/// Shared protected state for C++ ExtendedEqualProbabilitiesBinomialTree.
pub struct ExtendedEqualProbabilitiesBinomialTreeBase {
  tree : ExtendedBinomialTreeBase
  mut up : Double
}

///|
pub fn ExtendedEqualProbabilitiesBinomialTreeBase::new(
  process : &@processes.StochasticProcess1D,
  end : Double,
  steps : Int32,
) -> ExtendedEqualProbabilitiesBinomialTreeBase raise @base.QlError {
  { tree: ExtendedBinomialTreeBase::new(process, end, steps), up: 0.0, }
}

///|
pub fn ExtendedEqualProbabilitiesBinomialTreeBase::tree_base(
  self : ExtendedEqualProbabilitiesBinomialTreeBase,
) -> ExtendedBinomialTreeBase {
  self.tree
}

///|
/// C++ protected up_ state, available to derived tree implementations.
pub fn ExtendedEqualProbabilitiesBinomialTreeBase::set_up(
  self : ExtendedEqualProbabilitiesBinomialTreeBase,
  up : Double,
) -> Unit {
  self.up = up
}

///|
/// Protected C++ up_ state, exposed for derived tree implementations.
pub fn ExtendedEqualProbabilitiesBinomialTreeBase::up(
  self : ExtendedEqualProbabilitiesBinomialTreeBase,
) -> Double {
  self.up
}

///|
pub(open) trait ExtendedEqualProbabilitiesBinomialTree: ExtendedBinomialTree {
  fn equal_probabilities_base(Self) -> ExtendedEqualProbabilitiesBinomialTreeBase
  fn up_step(Self, Double) -> Double raise @base.QlError
  fn underlying(Self, Int32, Int32) -> Double raise @base.QlError = _
  fn probability(Self, Int32, Int32, Int32) -> Double raise @base.QlError = _
}

///|
impl ExtendedEqualProbabilitiesBinomialTree with fn underlying(self, i, index) raise {
  let tree = self.equal_probabilities_base().tree_base()
  let step_time = i.to_double() * tree.time_step()
  let j = 2 * index - i
  tree.initial_value() *
  @core_math.exp(
    i.to_double() * tree.drift_step(step_time) +
    j.to_double() * self.up_step(step_time),
  )
}

///|
impl ExtendedEqualProbabilitiesBinomialTree with fn probability(
  _self,
  _i,
  _index,
  _branch,
) {
  0.5
}

///|
/// Shared protected state for C++ ExtendedEqualJumpsBinomialTree.
pub struct ExtendedEqualJumpsBinomialTreeBase {
  tree : ExtendedBinomialTreeBase
  mut dx : Double
  mut pu : Double
  mut pd : Double
}

///|
pub fn ExtendedEqualJumpsBinomialTreeBase::new(
  process : &@processes.StochasticProcess1D,
  end : Double,
  steps : Int32,
) -> ExtendedEqualJumpsBinomialTreeBase raise @base.QlError {
  {
    tree: ExtendedBinomialTreeBase::new(process, end, steps),
    dx: 0.0,
    pu: 0.0,
    pd: 0.0,
  }
}

///|
pub fn ExtendedEqualJumpsBinomialTreeBase::tree_base(
  self : ExtendedEqualJumpsBinomialTreeBase,
) -> ExtendedBinomialTreeBase {
  self.tree
}

///|
/// C++ protected dx_, pu_, pd_ state, available to derived implementations.
pub fn ExtendedEqualJumpsBinomialTreeBase::set_parameters(
  self : ExtendedEqualJumpsBinomialTreeBase,
  dx : Double,
  pu : Double,
  pd : Double,
) -> Unit {
  self.dx = dx
  self.pu = pu
  self.pd = pd
}

///|
/// Protected C++ dx_, pu_, and pd_ state, exposed to derived implementations.
pub fn ExtendedEqualJumpsBinomialTreeBase::parameters(
  self : ExtendedEqualJumpsBinomialTreeBase,
) -> (Double, Double, Double) {
  (self.dx, self.pu, self.pd)
}

///|
pub(open) trait ExtendedEqualJumpsBinomialTree: ExtendedBinomialTree {
  fn equal_jumps_base(Self) -> ExtendedEqualJumpsBinomialTreeBase
  fn prob_up(Self, Double) -> Double raise @base.QlError
  fn dx_step(Self, Double) -> Double raise @base.QlError
  fn underlying(Self, Int32, Int32) -> Double raise @base.QlError = _
  fn probability(Self, Int32, Int32, Int32) -> Double raise @base.QlError = _
}

///|
impl ExtendedEqualJumpsBinomialTree with fn underlying(self, i, index) raise {
  let tree = self.equal_jumps_base().tree_base()
  let step_time = i.to_double() * tree.time_step()
  let j = 2 * index - i
  tree.initial_value() * @core_math.exp(j.to_double() * self.dx_step(step_time))
}

///|
impl ExtendedEqualJumpsBinomialTree with fn probability(self, i, _index, branch) raise {
  let tree = self.equal_jumps_base().tree_base()
  let up_probability = self.prob_up(i.to_double() * tree.time_step())
  let down_probability = 1.0 - up_probability
  if branch == 1 {
    up_probability
  } else {
    down_probability
  }
}

///|
pub struct ExtendedJarrowRudd {
  equal_base : ExtendedEqualProbabilitiesBinomialTreeBase
}

///|
pub fn ExtendedJarrowRudd::new(
  process : &@processes.StochasticProcess1D,
  end : Double,
  steps : Int32,
  _strike : Double,
) -> ExtendedJarrowRudd raise @base.QlError {
  let equal_base = ExtendedEqualProbabilitiesBinomialTreeBase::new(
    process, end, steps,
  )
  let tree = equal_base.tree_base()
  let up = process.std_deviation(0.0, tree.initial_value(), tree.time_step())
  equal_base.set_up(up)
  { equal_base, }
}

///|
pub impl ExtendedBinomialTree for ExtendedJarrowRudd with fn base(self) {
  self.equal_base.tree_base()
}

///|
pub impl ExtendedBinomialTree for ExtendedJarrowRudd with fn underlying(
  self,
  i,
  index,
) raise {
  ExtendedEqualProbabilitiesBinomialTree::underlying(self, i, index)
}

///|
pub impl ExtendedBinomialTree for ExtendedJarrowRudd with fn probability(
  self,
  i,
  index,
  branch,
) raise {
  ExtendedEqualProbabilitiesBinomialTree::probability(self, i, index, branch)
}

///|
pub impl ExtendedEqualProbabilitiesBinomialTree for ExtendedJarrowRudd with fn equal_probabilities_base(
  self,
) {
  self.equal_base
}

///|
pub impl ExtendedEqualProbabilitiesBinomialTree for ExtendedJarrowRudd with fn up_step(
  self,
  step_time,
) raise {
  let tree = self.equal_base.tree_base()
  tree.process.std_deviation(step_time, tree.initial_value(), tree.time_step())
}

///|
pub struct ExtendedCoxRossRubinstein {
  equal_base : ExtendedEqualJumpsBinomialTreeBase
}

///|
pub fn ExtendedCoxRossRubinstein::new(
  process : &@processes.StochasticProcess1D,
  end : Double,
  steps : Int32,
  _strike : Double,
) -> ExtendedCoxRossRubinstein raise @base.QlError {
  let equal_base = ExtendedEqualJumpsBinomialTreeBase::new(process, end, steps)
  let tree = equal_base.tree_base()
  let dx = process.std_deviation(0.0, tree.initial_value(), tree.time_step())
  let pu = 0.5 + 0.5 * tree.drift_step(0.0) / dx
  let pd = 1.0 - pu
  @base.ql_require(pu <= 1.0, "negative probability")
  @base.ql_require(pu >= 0.0, "negative probability")
  equal_base.set_parameters(dx, pu, pd)
  { equal_base, }
}

///|
pub impl ExtendedBinomialTree for ExtendedCoxRossRubinstein with fn base(self) {
  self.equal_base.tree_base()
}

///|
pub impl ExtendedEqualJumpsBinomialTree for ExtendedCoxRossRubinstein with fn equal_jumps_base(
  self,
) {
  self.equal_base
}

///|
pub impl ExtendedEqualJumpsBinomialTree for ExtendedCoxRossRubinstein with fn dx_step(
  self,
  step_time,
) raise {
  let tree = self.equal_base.tree_base()
  tree.process.std_deviation(step_time, tree.initial_value(), tree.time_step())
}

///|
pub impl ExtendedEqualJumpsBinomialTree for ExtendedCoxRossRubinstein with fn prob_up(
  self,
  step_time,
) raise {
  let tree = self.equal_base.tree_base()
  0.5 +
  0.5 *
  tree.drift_step(step_time) /
  ExtendedEqualJumpsBinomialTree::dx_step(self, step_time)
}

///|
pub impl ExtendedBinomialTree for ExtendedCoxRossRubinstein with fn underlying(
  self,
  i,
  index,
) raise {
  ExtendedEqualJumpsBinomialTree::underlying(self, i, index)
}

///|
pub impl ExtendedBinomialTree for ExtendedCoxRossRubinstein with fn probability(
  self,
  i,
  index,
  branch,
) raise {
  ExtendedEqualJumpsBinomialTree::probability(self, i, index, branch)
}

///|
pub struct ExtendedAdditiveEQPBinomialTree {
  equal_base : ExtendedEqualProbabilitiesBinomialTreeBase
}

///|
pub fn ExtendedAdditiveEQPBinomialTree::new(
  process : &@processes.StochasticProcess1D,
  end : Double,
  steps : Int32,
  _strike : Double,
) -> ExtendedAdditiveEQPBinomialTree raise @base.QlError {
  let equal_base = ExtendedEqualProbabilitiesBinomialTreeBase::new(
    process, end, steps,
  )
  let tree = equal_base.tree_base()
  let drift = tree.drift_step(0.0)
  let radicand = 4.0 *
    process.variance(0.0, tree.initial_value(), tree.time_step()) -
    3.0 * drift * drift
  @base.ql_require(
    radicand >= 0.0,
    "drift per step too large for the additive EQP tree: more steps are needed",
  )
  equal_base.set_up(-0.5 * drift + 0.5 * sqrt(radicand))
  { equal_base, }
}

///|
pub impl ExtendedBinomialTree for ExtendedAdditiveEQPBinomialTree with fn base(
  self,
) {
  self.equal_base.tree_base()
}

///|
pub impl ExtendedEqualProbabilitiesBinomialTree for ExtendedAdditiveEQPBinomialTree with fn equal_probabilities_base(
  self,
) {
  self.equal_base
}

///|
pub impl ExtendedEqualProbabilitiesBinomialTree for ExtendedAdditiveEQPBinomialTree with fn up_step(
  self,
  step_time,
) raise {
  let tree = self.equal_base.tree_base()
  let drift = tree.drift_step(step_time)
  -0.5 * drift +
  0.5 *
  sqrt(
    4.0 *
    tree.process.variance(step_time, tree.initial_value(), tree.time_step()) -
    3.0 * drift * drift,
  )
}

///|
pub impl ExtendedBinomialTree for ExtendedAdditiveEQPBinomialTree with fn underlying(
  self,
  i,
  index,
) raise {
  ExtendedEqualProbabilitiesBinomialTree::underlying(self, i, index)
}

///|
pub impl ExtendedBinomialTree for ExtendedAdditiveEQPBinomialTree with fn probability(
  self,
  i,
  index,
  branch,
) raise {
  ExtendedEqualProbabilitiesBinomialTree::probability(self, i, index, branch)
}

///|
pub struct ExtendedTrigeorgis {
  equal_base : ExtendedEqualJumpsBinomialTreeBase
}

///|
pub fn ExtendedTrigeorgis::new(
  process : &@processes.StochasticProcess1D,
  end : Double,
  steps : Int32,
  _strike : Double,
) -> ExtendedTrigeorgis raise @base.QlError {
  let equal_base = ExtendedEqualJumpsBinomialTreeBase::new(process, end, steps)
  let tree = equal_base.tree_base()
  let drift = tree.drift_step(0.0)
  let dx = sqrt(
    process.variance(0.0, tree.initial_value(), tree.time_step()) +
    drift * drift,
  )
  let pu = 0.5 + 0.5 * drift / dx
  let pd = 1.0 - pu
  @base.ql_require(pu <= 1.0, "negative probability")
  @base.ql_require(pu >= 0.0, "negative probability")
  equal_base.set_parameters(dx, pu, pd)
  { equal_base, }
}

///|
pub impl ExtendedBinomialTree for ExtendedTrigeorgis with fn base(self) {
  self.equal_base.tree_base()
}

///|
pub impl ExtendedEqualJumpsBinomialTree for ExtendedTrigeorgis with fn equal_jumps_base(
  self,
) {
  self.equal_base
}

///|
pub impl ExtendedEqualJumpsBinomialTree for ExtendedTrigeorgis with fn dx_step(
  self,
  step_time,
) raise {
  let tree = self.equal_base.tree_base()
  let drift = tree.drift_step(step_time)
  sqrt(
    tree.process.variance(step_time, tree.initial_value(), tree.time_step()) +
    drift * drift,
  )
}

///|
pub impl ExtendedEqualJumpsBinomialTree for ExtendedTrigeorgis with fn prob_up(
  self,
  step_time,
) raise {
  let tree = self.equal_base.tree_base()
  0.5 +
  0.5 *
  tree.drift_step(step_time) /
  ExtendedEqualJumpsBinomialTree::dx_step(self, step_time)
}

///|
pub impl ExtendedBinomialTree for ExtendedTrigeorgis with fn underlying(
  self,
  i,
  index,
) raise {
  ExtendedEqualJumpsBinomialTree::underlying(self, i, index)
}

///|
pub impl ExtendedBinomialTree for ExtendedTrigeorgis with fn probability(
  self,
  i,
  index,
  branch,
) raise {
  ExtendedEqualJumpsBinomialTree::probability(self, i, index, branch)
}

///|
pub struct ExtendedTianBase {
  tree : ExtendedBinomialTreeBase
  up : Double
  down : Double
  pu : Double
  pd : Double
}

///|
pub struct ExtendedTian {
  tree_base : ExtendedTianBase
}

///|
/// Protected C++ up_, down_, pu_, and pd_ values.
pub fn ExtendedTianBase::parameters(
  self : ExtendedTianBase,
) -> (Double, Double, Double, Double) {
  (self.up, self.down, self.pu, self.pd)
}

///|
pub fn ExtendedTian::new(
  process : &@processes.StochasticProcess1D,
  end : Double,
  steps : Int32,
  _strike : Double,
) -> ExtendedTian raise @base.QlError {
  let tree = ExtendedBinomialTreeBase::new(process, end, steps)
  let q = @core_math.exp(
    process.variance(0.0, tree.initial_value(), tree.time_step()),
  )
  let r = @core_math.exp(tree.drift_step(0.0)) * sqrt(q)
  let root = sqrt(q * q + 2.0 * q - 3.0)
  let up = 0.5 * r * q * (q + 1.0 + root)
  let down = 0.5 * r * q * (q + 1.0 - root)
  let pu = (r - down) / (up - down)
  let pd = 1.0 - pu
  @base.ql_require(pu <= 1.0, "negative probability")
  @base.ql_require(pu >= 0.0, "negative probability")
  { tree_base: { tree, up, down, pu, pd, }, }
}

///|
pub impl ExtendedBinomialTree for ExtendedTian with fn base(self) {
  self.tree_base.tree
}

///|
pub impl ExtendedBinomialTree for ExtendedTian with fn underlying(
  self,
  i,
  index,
) raise {
  let tree = self.tree_base.tree
  let q = @core_math.exp(
    tree.process.variance(
      i.to_double() * tree.time_step(),
      tree.initial_value(),
      tree.time_step(),
    ),
  )
  let r = @core_math.exp(tree.drift_step(i.to_double() * tree.time_step())) *
    sqrt(q)
  let root = sqrt(q * q + 2.0 * q - 3.0)
  let up = 0.5 * r * q * (q + 1.0 + root)
  let down = 0.5 * r * q * (q + 1.0 - root)
  tree.initial_value() *
  @core_math.pow(down, (i - index).to_double()) *
  @core_math.pow(up, index.to_double())
}

///|
pub impl ExtendedBinomialTree for ExtendedTian with fn probability(
  self,
  i,
  _index,
  branch,
) raise {
  let tree = self.tree_base.tree
  let q = @core_math.exp(
    tree.process.variance(
      i.to_double() * tree.time_step(),
      tree.initial_value(),
      tree.time_step(),
    ),
  )
  let r = @core_math.exp(tree.drift_step(i.to_double() * tree.time_step())) *
    sqrt(q)
  let root = sqrt(q * q + 2.0 * q - 3.0)
  let up = 0.5 * r * q * (q + 1.0 + root)
  let down = 0.5 * r * q * (q + 1.0 - root)
  let pu = (r - down) / (up - down)
  if branch == 1 {
    pu
  } else {
    1.0 - pu
  }
}

///|
pub struct ExtendedLeisenReimerBase {
  tree : ExtendedBinomialTreeBase
  end : Double
  odd_steps : Int32
  strike : Double
  up : Double
  down : Double
  pu : Double
  pd : Double
}

///|
pub struct ExtendedLeisenReimer {
  tree_base : ExtendedLeisenReimerBase
}

///|
/// Protected C++ calibration parameters.
pub fn ExtendedLeisenReimerBase::parameters(
  self : ExtendedLeisenReimerBase,
) -> (Double, Double, Double, Double) {
  (self.up, self.down, self.pu, self.pd)
}

///|
/// Protected C++ end time, odd step count, and strike.
pub fn ExtendedLeisenReimerBase::calibration(
  self : ExtendedLeisenReimerBase,
) -> (Double, Int32, Double) {
  (self.end, self.odd_steps, self.strike)
}

///|
pub fn ExtendedLeisenReimer::new(
  process : &@processes.StochasticProcess1D,
  end : Double,
  steps : Int32,
  strike : Double,
) -> ExtendedLeisenReimer raise @base.QlError {
  let odd_steps = if steps % 2 != 0 { steps } else { steps + 1 }
  let tree = ExtendedBinomialTreeBase::new(process, end, odd_steps)
  @base.ql_require(strike > 0.0, "strike must be positive")
  let variance = process.variance(0.0, tree.initial_value(), end)
  let ermqdt = @core_math.exp(
    tree.drift_step(0.0) + 0.5 * variance / odd_steps.to_double(),
  )
  let d2 = (
      @core_math.ln(tree.initial_value() / strike) +
      tree.drift_step(0.0) * odd_steps.to_double()
    ) /
    sqrt(variance)
  let pu = @distributions.peizer_pratt_method2_inversion(
    d2,
    odd_steps.to_uint64(),
  )
  @base.ql_require(pu > 0.0 && pu < 1.0, "invalid up probability")
  let pd = 1.0 - pu
  let pdash = @distributions.peizer_pratt_method2_inversion(
    d2 + sqrt(variance),
    odd_steps.to_uint64(),
  )
  let up = ermqdt * pdash / pu
  let down = (ermqdt - pu * up) / (1.0 - pu)
  { tree_base: { tree, end, odd_steps, strike, up, down, pu, pd, }, }
}

///|
pub impl ExtendedBinomialTree for ExtendedLeisenReimer with fn base(self) {
  self.tree_base.tree
}

///|
pub impl ExtendedBinomialTree for ExtendedLeisenReimer with fn underlying(
  self,
  i,
  index,
) raise {
  let base = self.tree_base
  let tree = base.tree
  let step_time = i.to_double() * tree.time_step()
  let variance = tree.process.variance(
    step_time,
    tree.initial_value(),
    base.end,
  )
  let ermqdt = @core_math.exp(
    tree.drift_step(step_time) + 0.5 * variance / base.odd_steps.to_double(),
  )
  let d2 = (
      @core_math.ln(tree.initial_value() / base.strike) +
      tree.drift_step(step_time) * base.odd_steps.to_double()
    ) /
    sqrt(variance)
  let pu = @distributions.peizer_pratt_method2_inversion(
    d2,
    base.odd_steps.to_uint64(),
  )
  let pdash = @distributions.peizer_pratt_method2_inversion(
    d2 + sqrt(variance),
    base.odd_steps.to_uint64(),
  )
  let up = ermqdt * pdash / pu
  let down = (ermqdt - pu * up) / (1.0 - pu)
  tree.initial_value() *
  @core_math.pow(down, (i - index).to_double()) *
  @core_math.pow(up, index.to_double())
}

///|
pub impl ExtendedBinomialTree for ExtendedLeisenReimer with fn probability(
  self,
  i,
  _index,
  branch,
) raise {
  let base = self.tree_base
  let tree = base.tree
  let step_time = i.to_double() * tree.time_step()
  let variance = tree.process.variance(
    step_time,
    tree.initial_value(),
    base.end,
  )
  let d2 = (
      @core_math.ln(tree.initial_value() / base.strike) +
      tree.drift_step(step_time) * base.odd_steps.to_double()
    ) /
    sqrt(variance)
  let pu = @distributions.peizer_pratt_method2_inversion(
    d2,
    base.odd_steps.to_uint64(),
  )
  if branch == 1 {
    pu
  } else {
    1.0 - pu
  }
}

///|
pub struct ExtendedJoshi4Base {
  tree : ExtendedBinomialTreeBase
  end : Double
  odd_steps : Int32
  strike : Double
  up : Double
  down : Double
  pu : Double
  pd : Double
}

///|
pub struct ExtendedJoshi4 {
  tree_base : ExtendedJoshi4Base
}

///|
/// Protected C++ calibration parameters.
pub fn ExtendedJoshi4Base::parameters(
  self : ExtendedJoshi4Base,
) -> (Double, Double, Double, Double) {
  (self.up, self.down, self.pu, self.pd)
}

///|
/// Protected C++ end time, odd step count, and strike.
pub fn ExtendedJoshi4Base::calibration(
  self : ExtendedJoshi4Base,
) -> (Double, Int32, Double) {
  (self.end, self.odd_steps, self.strike)
}

///|
pub fn ExtendedJoshi4Base::compute_up_prob(
  _self : ExtendedJoshi4Base,
  k : Double,
  dj : Double,
) -> Double {
  let alpha = dj / sqrt(8.0)
  let alpha2 = alpha * alpha
  let alpha3 = alpha * alpha2
  let alpha5 = alpha3 * alpha2
  let alpha7 = alpha5 * alpha2
  let beta = -0.375 * alpha - alpha3
  let gamma = 5.0 / 6.0 * alpha5 + 13.0 / 12.0 * alpha3 + 25.0 / 128.0 * alpha
  let delta = -0.1025 * alpha - 0.9285 * alpha3 - 1.43 * alpha5 - 0.5 * alpha7
  let rootk = sqrt(k)
  0.5 +
  alpha / rootk +
  beta / (k * rootk) +
  gamma / (k * k * rootk) +
  delta / (k * k * k * rootk)
}

///|
pub fn ExtendedJoshi4::new(
  process : &@processes.StochasticProcess1D,
  end : Double,
  steps : Int32,
  strike : Double,
) -> ExtendedJoshi4 raise @base.QlError {
  let odd_steps = if steps % 2 != 0 { steps } else { steps + 1 }
  let tree = ExtendedBinomialTreeBase::new(process, end, odd_steps)
  @base.ql_require(strike > 0.0, "strike must be positive")
  let variance = process.variance(0.0, tree.initial_value(), end)
  let ermqdt = @core_math.exp(
    tree.drift_step(0.0) + 0.5 * variance / odd_steps.to_double(),
  )
  let d2 = (
      @core_math.ln(tree.initial_value() / strike) +
      tree.drift_step(0.0) * odd_steps.to_double()
    ) /
    sqrt(variance)
  let base : ExtendedJoshi4Base = {
    tree,
    end,
    odd_steps,
    strike,
    up: 0.0,
    down: 0.0,
    pu: 0.0,
    pd: 0.0,
  }
  let k = (odd_steps - 1).to_double() / 2.0
  let pu = base.compute_up_prob(k, d2)
  @base.ql_require(pu > 0.0 && pu < 1.0, "invalid up probability")
  let pd = 1.0 - pu
  let pdash = base.compute_up_prob(k, d2 + sqrt(variance))
  let up = ermqdt * pdash / pu
  let down = (ermqdt - pu * up) / (1.0 - pu)
  { tree_base: { tree, end, odd_steps, strike, up, down, pu, pd, }, }
}

///|
pub impl ExtendedBinomialTree for ExtendedJoshi4 with fn base(self) {
  self.tree_base.tree
}

///|
pub impl ExtendedBinomialTree for ExtendedJoshi4 with fn underlying(
  self,
  i,
  index,
) raise {
  let base = self.tree_base
  let tree = base.tree
  let step_time = i.to_double() * tree.time_step()
  let variance = tree.process.variance(
    step_time,
    tree.initial_value(),
    base.end,
  )
  let ermqdt = @core_math.exp(
    tree.drift_step(step_time) + 0.5 * variance / base.odd_steps.to_double(),
  )
  let d2 = (
      @core_math.ln(tree.initial_value() / base.strike) +
      tree.drift_step(step_time) * base.odd_steps.to_double()
    ) /
    sqrt(variance)
  let k = (base.odd_steps - 1).to_double() / 2.0
  let pu = base.compute_up_prob(k, d2)
  let pdash = base.compute_up_prob(k, d2 + sqrt(variance))
  let up = ermqdt * pdash / pu
  let down = (ermqdt - pu * up) / (1.0 - pu)
  tree.initial_value() *
  @core_math.pow(down, (i - index).to_double()) *
  @core_math.pow(up, index.to_double())
}

///|
pub impl ExtendedBinomialTree for ExtendedJoshi4 with fn probability(
  self,
  i,
  _index,
  branch,
) raise {
  let base = self.tree_base
  let tree = base.tree
  let step_time = i.to_double() * tree.time_step()
  let variance = tree.process.variance(
    step_time,
    tree.initial_value(),
    base.end,
  )
  let d2 = (
      @core_math.ln(tree.initial_value() / base.strike) +
      tree.drift_step(step_time) * base.odd_steps.to_double()
    ) /
    sqrt(variance)
  let pu = base.compute_up_prob((base.odd_steps - 1).to_double() / 2.0, d2)
  if branch == 1 {
    pu
  } else {
    1.0 - pu
  }
}
