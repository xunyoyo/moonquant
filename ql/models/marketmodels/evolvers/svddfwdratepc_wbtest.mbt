///|
struct SvddMappingModel {
  base : @marketmodels.MarketModelBase
  evolution : @marketmodels.EvolutionDescription
  rates : Int32
  factors : Int32
}

///|
fn SvddMappingModel::new(
  rates~ : Int32 = 2,
  factors~ : Int32 = 2,
) -> Self raise {
  {
    base: @marketmodels.MarketModelBase::new(),
    evolution: @marketmodels.EvolutionDescription::new([0.5, 1.0, 1.5]),
    rates,
    factors,
  }
}

///|
impl @marketmodels.MarketModel for SvddMappingModel with fn base(self) {
  self.base
}

///|
impl @marketmodels.MarketModel for SvddMappingModel with fn evolution(self) {
  self.evolution
}

///|
impl @marketmodels.MarketModel for SvddMappingModel with fn initial_rates(_) {
  [0.04, 0.05]
}

///|
impl @marketmodels.MarketModel for SvddMappingModel with fn displacements(_) {
  [0.01, 0.0]
}

///|
impl @marketmodels.MarketModel for SvddMappingModel with fn number_of_rates(
  self,
) {
  self.rates
}

///|
impl @marketmodels.MarketModel for SvddMappingModel with fn number_of_factors(
  self,
) {
  self.factors
}

///|
impl @marketmodels.MarketModel for SvddMappingModel with fn number_of_steps(
  self,
) {
  self.evolution.number_of_steps()
}

///|
impl @marketmodels.MarketModel for SvddMappingModel with fn pseudo_root(_, _) {
  @linear_algebra.Matrix::from_rows([[0.2, 0.0], [0.2, 0.3]])
}

///|
struct SvddMappingBrownian {
  variates : Array[Double]
  steps : Int32
}

///|
impl @marketmodels.BrownianGenerator for SvddMappingBrownian with fn number_of_factors(
  self,
) {
  self.variates.length()
}

///|
impl @marketmodels.BrownianGenerator for SvddMappingBrownian with fn number_of_steps(
  self,
) {
  self.steps
}

///|
impl @marketmodels.BrownianGenerator for SvddMappingBrownian with fn next_path(
  _,
) {
  1.0
}

///|
impl @marketmodels.BrownianGenerator for SvddMappingBrownian with fn next_step(
  self,
  values,
) {
  for i, variate in self.variates {
    values[i] = variate
  }
  1.0
}

///|
struct SvddMappingFactory(Array[Double])

///|
impl @marketmodels.BrownianGeneratorFactory for SvddMappingFactory with fn create(
  self,
  factors,
  steps,
) {
  assert_eq(factors, self.0.length())
  let generator : SvddMappingBrownian = { steps, variates: self.0, }
  generator
}

///|
struct SvddMappingVol {
  mut received : Array[Double]
  steps : Int32
  sd : Double
  variates : Int32
}

///|
fn SvddMappingVol::new(sd~ : Double = 1.0, variates~ : Int32 = 2) -> Self {
  { received: [], steps: 2, sd, variates, }
}

///|
impl MarketModelVolProcess for SvddMappingVol with fn variates_per_step(self) {
  self.variates
}

///|
impl MarketModelVolProcess for SvddMappingVol with fn number_steps(self) {
  self.steps
}

///|
impl MarketModelVolProcess for SvddMappingVol with fn next_path(self) {
  self.received = []
}

///|
impl MarketModelVolProcess for SvddMappingVol with fn next_step(self, values) {
  self.received = values.to_owned()
  1.0
}

///|
impl MarketModelVolProcess for SvddMappingVol with fn step_sd(self) {
  self.sd
}

///|
impl MarketModelVolProcess for SvddMappingVol with fn state_variables(_) {
  []
}

///|
impl MarketModelVolProcess for SvddMappingVol with fn number_state_variables(_) {
  0
}

///|
test "SVDD partitions Brownian variates using the QuantLib stride" {
  let model = SvddMappingModel::new()
  let factory = SvddMappingFactory([0.1, 0.2, 0.3, 0.4])
  let cases = [
    (2, 2, [0.3, 0.4], [0.1, 0.2]),
    (2, 0, [0.3, 0.4], [0.1, 0.2]),
    (0, 1, [0.1, 0.3], [0.2, 0.4]),
  ]
  for (first, stride, expected_vol, expected_rates) in cases {
    let vol = SvddMappingVol::new()
    let evolver = SVDDFwdRatePc::new(model, factory, vol, first, stride, [2, 2])
    assert_eq(evolver.start_new_path(), 1.0)
    assert_eq(evolver.advance_step(), 1.0)
    assert_eq(vol.received, expected_vol)
    assert_eq(evolver.path.brownians, expected_rates)

    let via_trait : &@marketmodels.MarketModelEvolver = evolver
    assert_eq(via_trait.start_new_path(), 1.0)
    assert_eq(via_trait.advance_step(), 1.0)
    assert_eq(vol.received, expected_vol)
    assert_eq(evolver.path.brownians, expected_rates)
  }
}

///|
test "SVDD accumulates the Brownian inner product before scaling it" {
  let model = SvddMappingModel::new()
  let factory = SvddMappingFactory([0.4, 0.8, 0.0, 0.0])
  for sd in [1.0, 5.1] {
    let vol = SvddMappingVol::new(sd~)
    let evolver = SVDDFwdRatePc::new(model, factory, vol, 2, 1, [2, 2])
    // The last forward has zero predictor and corrector drift under the terminal measure.
    let fixed = -0.5 * (0.2 * 0.2 + 0.3 * 0.3)
    let expected_log = @math.ln(0.05) +
      sd * sd * fixed +
      sd * (0.2 * 0.4 + 0.3 * 0.8)
    ignore(evolver.start_new_path())
    ignore(evolver.advance_step())
    assert_eq(evolver.path.log_forwards[1], expected_log)
    assert_eq(evolver.current_state().forward_rate(1), @math.exp(expected_log))

    let via_trait : &@marketmodels.MarketModelEvolver = evolver
    ignore(via_trait.start_new_path())
    ignore(via_trait.advance_step())
    assert_eq(evolver.path.log_forwards[1], expected_log)
    assert_eq(
      via_trait.current_state().forward_rate(1),
      @math.exp(expected_log),
    )
  }
}

///|
test "SVDD rejects a volatility process with zero variates" {
  let model = SvddMappingModel::new()
  let vol = SvddMappingVol::new(variates=0)
  let factory = SvddMappingFactory([0.1, 0.2])
  let result = Ok(SVDDFwdRatePc::new(model, factory, vol, 0, 1, [2, 2])) catch {
    error => Err(error)
  }
  assert_true(
    result
    is Err(
      @base.Requirement(
        "SVDDFwdRatePc::new: variates_per_step must be positive",
      ),
    ),
  )
}

///|
test "SVDD rejects advancing past the final evolution step" {
  let evolver = SVDDFwdRatePc::new(
    SvddMappingModel::new(),
    SvddMappingFactory([0.1, 0.2, 0.3, 0.4]),
    SvddMappingVol::new(),
    0,
    1,
    [2, 2],
  )
  let via_trait : &@marketmodels.MarketModelEvolver = evolver
  ignore(evolver.start_new_path())
  ignore(evolver.advance_step())
  ignore(via_trait.advance_step())
  let message = "SVDDFwdRatePc::advance_step: step 2 exceeds the last evolution step"
  for
    result in [
      Ok(evolver.advance_step()) catch {
        error => Err(error)
      },
      Ok(via_trait.advance_step()) catch {
        error => Err(error)
      },
    ] {
    guard result is Err(@base.Failure(reason)) else {
      fail("expected a step bounds error")
    }
    assert_eq(reason, message)
  }
  assert_eq(evolver.current_step(), 2)
  ignore(via_trait.start_new_path())
  assert_eq(via_trait.advance_step(), 1.0)
}

///|
test "SVDD checks pseudo-root rows before computing fixed drifts" {
  let model = SvddMappingModel::new(rates=3)
  let factory = SvddMappingFactory([0.1, 0.2, 0.3, 0.4])
  let result = Ok(
    SVDDFwdRatePc::new(model, factory, SvddMappingVol::new(), 0, 1, [2, 2]),
  ) catch {
    error => Err(error)
  }
  assert_true(
    result
    is Err(
      @base.Failure(
        "SVDDFwdRatePc::new: pseudo-root at step 0 has 2 rows for 3 rates",
      ),
    ),
  )
}

///|
test "SVDD checks pseudo-root columns before indexing rate Brownians" {
  let model = SvddMappingModel::new(factors=1)
  let evolver = SVDDFwdRatePc::new(
    model,
    SvddMappingFactory([0.1, 0.2, 0.3]),
    SvddMappingVol::new(),
    0,
    1,
    [2, 2],
  )
  let via_trait : &@marketmodels.MarketModelEvolver = evolver
  ignore(evolver.start_new_path())
  let result = Ok(evolver.advance_step()) catch { error => Err(error) }
  assert_true(
    result
    is Err(
      @base.Failure(
        "SVDDFwdRatePc::advance_step: pseudo-root at step 0 is 2x2, expected 2x1",
      ),
    ),
  )
  ignore(via_trait.start_new_path())
  let via_trait_result = Ok(via_trait.advance_step()) catch {
    error => Err(error)
  }
  assert_true(
    via_trait_result
    is Err(
      @base.Failure(
        "SVDDFwdRatePc::advance_step: pseudo-root at step 0 is 2x2, expected 2x1",
      ),
    ),
  )
  assert_eq(via_trait.current_step(), 0)
}
