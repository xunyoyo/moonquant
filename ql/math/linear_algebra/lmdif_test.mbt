///|
test "MINPACK qrfac pivots columns by norm" {
  let a : FixedArray[Double] = [1.0, 2.0, 3.0, 4.0]
  let ipvt : FixedArray[Int32] = [0, 0]
  let rdiag : FixedArray[Double] = [0.0, 0.0]
  let acnorm : FixedArray[Double] = [0.0, 0.0]
  let wa : FixedArray[Double] = [0.0, 0.0]
  @linear_algebra.qrfac(2, 2, a, 2, 1, ipvt, 2, rdiag, acnorm, wa)
  assert_eq(ipvt[0], 1)
  assert_eq(ipvt[1], 0)
  assert_true(rdiag[0].abs() >= rdiag[1].abs())
  assert_true(acnorm[0] < acnorm[1])
}

///|
test "MINPACK qrfac preserves the first of exactly tied column norms" {
  let a : FixedArray[Double] = [1.0, 12.0, 8.0, 9.0]
  let ipvt : FixedArray[Int32] = [0, 0]
  let rdiag : FixedArray[Double] = [0.0, 0.0]
  let acnorm : FixedArray[Double] = [0.0, 0.0]
  let wa : FixedArray[Double] = [0.0, 0.0]
  @linear_algebra.qrfac(2, 2, a, 2, 1, ipvt, 2, rdiag, acnorm, wa)
  assert_eq(ipvt[0], 0)
  assert_eq(ipvt[1], 1)
}

///|
test "MINPACK qrsolv solves a diagonal damped system" {
  let r : FixedArray[Double] = [1.0, 0.0, 0.0, 1.0]
  let ipvt : FixedArray[Int32] = [0, 1]
  let diag : FixedArray[Double] = [1.0, 1.0]
  let qtb : FixedArray[Double] = [2.0, 4.0]
  let x : FixedArray[Double] = [0.0, 0.0]
  let sdiag : FixedArray[Double] = [0.0, 0.0]
  let wa : FixedArray[Double] = [0.0, 0.0]
  @linear_algebra.qrsolv(2, r, 2, ipvt, diag, qtb, x, sdiag, wa)
  assert_true((x[0] - 1.0).abs() < 1.0e-14)
  assert_true((x[1] - 2.0).abs() < 1.0e-14)
  assert_true((sdiag[0] - 2.0.sqrt()).abs() < 1.0e-14)
  assert_true((sdiag[1] - 2.0.sqrt()).abs() < 1.0e-14)
}

///|
test "MINPACK lmdif converges on Rosenbrock residuals" {
  let x : FixedArray[Double] = [-1.2, 1.0]
  let fvec : FixedArray[Double] = [0.0, 0.0]
  let diag : FixedArray[Double] = [0.0, 0.0]
  let info = Ref(0)
  let nfev = Ref(0)
  let fjac : FixedArray[Double] = [0.0, 0.0, 0.0, 0.0]
  let ipvt : FixedArray[Int32] = [0, 0]
  let qtf : FixedArray[Double] = [0.0, 0.0]
  let wa1 : FixedArray[Double] = [0.0, 0.0]
  let wa2 : FixedArray[Double] = [0.0, 0.0]
  let wa3 : FixedArray[Double] = [0.0, 0.0]
  let wa4 : FixedArray[Double] = [0.0, 0.0]
  let residual : @linear_algebra.LmdifCostFunction = fn(
    _m,
    _n,
    x,
    values,
    _iflag,
  ) {
    values[0] = 10.0 * (x[1] - x[0] * x[0])
    values[1] = 1.0 - x[0]
  }
  @linear_algebra.lmdif(
    2,
    2,
    x,
    fvec,
    1.0e-10,
    1.0e-10,
    1.0e-10,
    400,
    0.0,
    diag,
    1,
    100.0,
    0,
    info,
    nfev,
    fjac,
    2,
    ipvt,
    qtf,
    wa1,
    wa2,
    wa3,
    wa4,
    residual,
    None,
  )
  assert_true(info.val >= 1 && info.val <= 4)
  assert_true(nfev.val > 0)
  assert_true((x[0] - 1.0).abs() < 1.0e-5)
  assert_true((x[1] - 1.0).abs() < 1.0e-5)
}

///|
test "MINPACK lmpar clears damping after accepting the Gauss-Newton step" {
  let x : FixedArray[Double] = [0.0]
  let fvec : FixedArray[Double] = [0.0]
  let diag : FixedArray[Double] = [1.0]
  let info = Ref(0)
  let nfev = Ref(0)
  let fjac : FixedArray[Double] = [0.0]
  let ipvt : FixedArray[Int32] = [0]
  let qtf : FixedArray[Double] = [0.0]
  let wa1 : FixedArray[Double] = [0.0]
  let wa2 : FixedArray[Double] = [0.0]
  let wa3 : FixedArray[Double] = [0.0]
  let wa4 : FixedArray[Double] = [0.0]
  let residual : @linear_algebra.LmdifCostFunction = fn(
    _m,
    _n,
    x,
    values,
    _iflag,
  ) {
    values[0] = x[0] - 1.0
  }
  let jacobian : @linear_algebra.LmdifCostFunction = fn(
    _m,
    _n,
    _x,
    values,
    _iflag,
  ) {
    values[0] = 1.0
  }
  @linear_algebra.lmdif(
    1,
    1,
    x,
    fvec,
    1.0e-10,
    0.9,
    1.0e-10,
    100,
    0.0,
    diag,
    2,
    0.4,
    0,
    info,
    nfev,
    fjac,
    1,
    ipvt,
    qtf,
    wa1,
    wa2,
    wa3,
    wa4,
    residual,
    Some(jacobian),
  )
  assert_eq(info.val, 4)
  assert_eq(nfev.val, 6)
  assert_true((x[0] - 1.0).abs() < 1.0e-14)
}

///|
test "MINPACK fdjac2 keeps perturbed x when callback requests termination" {
  let x : FixedArray[Double] = [2.0]
  let fvec : FixedArray[Double] = [0.0]
  let diag : FixedArray[Double] = [0.0]
  let info = Ref(0)
  let nfev = Ref(0)
  let fjac : FixedArray[Double] = [0.0]
  let ipvt : FixedArray[Int32] = [0]
  let qtf : FixedArray[Double] = [0.0]
  let wa1 : FixedArray[Double] = [0.0]
  let wa2 : FixedArray[Double] = [0.0]
  let wa3 : FixedArray[Double] = [0.0]
  let wa4 : FixedArray[Double] = [0.0]
  let final_x = Ref(0.0)
  let residual : @linear_algebra.LmdifCostFunction = fn(
    _m,
    _n,
    x,
    values,
    iflag,
  ) {
    if iflag.val == 2 {
      values[0] = x[0]
      iflag.val = -7
    } else if iflag.val == 0 {
      final_x.val = x[0]
    } else {
      values[0] = x[0]
    }
  }
  @linear_algebra.lmdif(
    1,
    1,
    x,
    fvec,
    1.0e-10,
    1.0e-10,
    1.0e-10,
    100,
    1.0e-4,
    diag,
    1,
    100.0,
    1,
    info,
    nfev,
    fjac,
    1,
    ipvt,
    qtf,
    wa1,
    wa2,
    wa3,
    wa4,
    residual,
    None,
  )
  assert_eq(info.val, -7)
  assert_eq(nfev.val, 2)
  assert_true((x[0] - 2.02).abs() < 1.0e-14)
  assert_true((final_x.val - 2.02).abs() < 1.0e-14)
  assert_true((wa4[0] - 2.02).abs() < 1.0e-14)
}
