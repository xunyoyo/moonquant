///|
test "KlugeExtOU diffusion reports the upstream out-of-bounds write" {
  let kluge_ou = @processes.ExtendedOrnsteinUhlenbeckProcess::new(
    0.7,
    0.3,
    0.9,
    _ => 0.2,
  )
  let kluge = @processes.ExtOUWithJumpsProcess::new(
    kluge_ou, 0.1, 1.0, 2.0, 3.0,
  )
  let ou = @processes.ExtendedOrnsteinUhlenbeckProcess::new(0.5, 0.2, 0.4, _ => {
    0.1
  })
  let process : &@stochastic.StochasticProcess = @processes.KlugeExtOUProcess::new(
    0.5, kluge, ou,
  )
  let state = process.initial_values()
  let result = Ok(process.diffusion(0.0, state)) catch { error => Err(error) }
  assert_true(
    result
    is Err(
      @base.Failure(
        "ql/experimental/processes/klugeextouprocess.cpp:70: diffusion matrix row 3 out of bounds (3 rows)",
      ),
    ),
  )
}
