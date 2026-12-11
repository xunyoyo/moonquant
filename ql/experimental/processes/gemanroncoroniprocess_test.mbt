///|
test "Geman-Roncoroni jumps on either side of the midpoint threshold" {
  let process = @processes.GemanRoncoroniProcess::new(
    10.0,
    10.0,
    4.0,
    0.0,
    0.0,
    0.0,
    0.0,
    0.0,
    1.0,
    0.25,
    4.0,
    0.0,
    0.0,
    1.0,
    2.0,
    1.0,
    @core_math.ln(2.0),
  )
  let erased : &@stochastic.StochasticProcess1D = process
  assert_eq(erased.x0(), 10.0)
  assert_eq(erased.diffusion(0.0, 11.0), 2.0)
  let dt = 0.5
  let dw = 0.5
  let sigma = (2.0 * (1.0 - @core_math.exp(-1.0))).sqrt()
  let no_jump = 11.0 + 4.0 * dt + sigma * dw
  let jump_size = -@core_math.ln(0.75)
  let early = @linear_algebra.QlArray::from_iter([0.9, 0.5].iter())
  let late = @linear_algebra.QlArray::from_iter([0.1, 0.5].iter())
  @testkit.assert_golden(
    process.evolve_with_uniforms(0.0, 11.0, dt, dw, early),
    no_jump + jump_size,
    atol=1.0e-13,
    rtol=0.0,
  )
  @testkit.assert_golden(
    process.evolve_with_uniforms(0.0, 11.0, dt, dw, late),
    no_jump,
    atol=1.0e-13,
    rtol=0.0,
  )
  @testkit.assert_golden(
    process.evolve_with_uniforms(0.0, 12.0, dt, dw, late),
    12.0 - jump_size,
    atol=1.0e-13,
    rtol=0.0,
  )
  let rng = @randomnumbers.MersenneTwisterUniformRng::new(seed=57406UL)
  // The deterministic calls above do not initialize or consume the stream.
  for shock in [dw, -0.75] {
    let du = @linear_algebra.QlArray::from_iter(
      [rng.nextReal(), rng.nextReal()].iter(),
    )
    assert_eq(
      erased.evolve(0.0, 11.0, dt, shock),
      process.evolve_with_uniforms(0.0, 11.0, dt, shock, du),
    )
  }
}
