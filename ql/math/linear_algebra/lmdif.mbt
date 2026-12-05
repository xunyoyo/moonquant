// Ported from QuantLib v1.44 `ql/math/optimization/lmdif.hpp` and
// `ql/math/optimization/lmdif.cpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Klaus Spanderen
// Copyright (C) 2015 Peter Caspers
// Copyright (C) 2026 Aaditya Panikath
// Original Fortran version Copyright (C) 1999 University of Chicago.
// C translation Copyright (C) Steve Moshier.
// This is the QuantLib MINPACK namespace mapping.

///|
pub type LmdifCostFunction = (
  Int32,
  Int32,
  FixedArray[Double],
  FixedArray[Double],
  Ref[Int32],
) -> Unit raise

///|
let machep : Double = 1.2e-16

///|
let dwarf : Double = 1.0e-38

///|
fn enorm(n : Int32, x : FixedArray[Double], start : Int32) -> Double {
  let rdwarf = 3.834e-20
  let rgiant = 1.304e19
  let agiant = rgiant / n.to_double()
  let mut s1 = 0.0
  let mut s2 = 0.0
  let mut s3 = 0.0
  let mut x1max = 0.0
  let mut x3max = 0.0
  for i in 0..<n {
    let value = x[start + i].abs()
    if value > rdwarf && value < agiant {
      s2 += value * value
    } else if value > rdwarf {
      if value > x1max {
        let temp = x1max / value
        s1 = 1.0 + s1 * temp * temp
        x1max = value
      } else {
        let temp = value / x1max
        s1 += temp * temp
      }
    } else if value > x3max {
      let temp = x3max / value
      s3 = 1.0 + s3 * temp * temp
      x3max = value
    } else if value != 0.0 {
      let temp = value / x3max
      s3 += temp * temp
    }
  }
  if s1 != 0.0 {
    let temp = s1 + s2 / x1max / x1max
    x1max * temp.sqrt()
  } else if s2 != 0.0 {
    let temp = if s2 >= x3max {
      s2 * (1.0 + x3max / s2 * (x3max * s3))
    } else {
      x3max * (s2 / x3max + x3max * s3)
    }
    temp.sqrt()
  } else {
    x3max * s3.sqrt()
  }
}

///|
fn dmax1(a : Double, b : Double) -> Double {
  if a >= b {
    a
  } else {
    b
  }
}

///|
fn dmin1(a : Double, b : Double) -> Double {
  if a <= b {
    a
  } else {
    b
  }
}

///|
/// Computes a pivoted QR factorization in the column-major buffer `a`.
/// `lda` and `lipvt` are retained from MINPACK. As in the source, `a` uses
/// `m` as its physical column stride. When pivoting is disabled, `ipvt` is
/// not read or written.
pub fn qrfac(
  m : Int32,
  n : Int32,
  a : FixedArray[Double],
  lda : Int32,
  pivot : Int32,
  ipvt : FixedArray[Int32],
  lipvt : Int32,
  rdiag : FixedArray[Double],
  acnorm : FixedArray[Double],
  wa : FixedArray[Double],
) -> Unit {
  let _ = (lda, lipvt)
  for j in 0..<n {
    let norm = enorm(m, a, m * j)
    acnorm[j] = norm
    rdiag[j] = norm
    wa[j] = norm
    if pivot != 0 {
      ipvt[j] = j
    }
  }
  let minmn = if m <= n { m } else { n }
  for j in 0..<minmn {
    if pivot != 0 {
      let mut kmax = j
      for k in j..<n {
        if rdiag[k] > rdiag[kmax] {
          kmax = k
        }
      }
      if kmax != j {
        for i in 0..<m {
          let t = a[i + m * j]
          a[i + m * j] = a[i + m * kmax]
          a[i + m * kmax] = t
        }
        rdiag[kmax] = rdiag[j]
        wa[kmax] = wa[j]
        let t = ipvt[j]
        ipvt[j] = ipvt[kmax]
        ipvt[kmax] = t
      }
    }
    let jj = j + m * j
    let mut ajnorm = enorm(m - j, a, jj)
    if ajnorm != 0.0 {
      if a[jj] < 0.0 {
        ajnorm = -ajnorm
      }
      for i in j..<m {
        a[i + m * j] /= ajnorm
      }
      a[jj] += 1.0
      if j + 1 < n {
        for k in (j + 1)..<n {
          let mut sum = 0.0
          for i in j..<m {
            sum += a[i + m * j] * a[i + m * k]
          }
          let temp = sum / a[jj]
          for i in j..<m {
            a[i + m * k] -= temp * a[i + m * j]
          }
          if pivot != 0 && rdiag[k] != 0.0 {
            let mut temp2 = a[j + m * k] / rdiag[k]
            temp2 = dmax1(0.0, 1.0 - temp2 * temp2)
            rdiag[k] *= temp2.sqrt()
            temp2 = rdiag[k] / wa[k]
            if 0.05 * temp2 * temp2 <= machep {
              rdiag[k] = enorm(m - j - 1, a, j + 1 + m * k)
              wa[k] = rdiag[k]
            }
          }
        }
      }
    }
    rdiag[j] = -ajnorm
  }
}

///|
/// Solves the damped triangular least-squares system. The input buffers
/// `ipvt`, `diag`, and `qtb` are read only. `r`, `x`, `sdiag`, and `wa` are
/// modified in place, matching the MINPACK routine.
pub fn qrsolv(
  n : Int32,
  r : FixedArray[Double],
  ldr : Int32,
  ipvt : FixedArray[Int32],
  diag : FixedArray[Double],
  qtb : FixedArray[Double],
  x : FixedArray[Double],
  sdiag : FixedArray[Double],
  wa : FixedArray[Double],
) -> Unit {
  for j in 0..<n {
    for i in j..<n {
      r[i + ldr * j] = r[j + ldr * i]
    }
    x[j] = r[j + ldr * j]
    wa[j] = qtb[j]
  }
  for j in 0..<n {
    let l = ipvt[j]
    if diag[l] != 0.0 {
      for k in j..<n {
        sdiag[k] = 0.0
      }
      sdiag[j] = diag[l]
      let mut qtbpj = 0.0
      for k in j..<n {
        if sdiag[k] != 0.0 {
          let kk = k + ldr * k
          let (sin, cos) = if r[kk].abs() < sdiag[k].abs() {
            let cotan = r[kk] / sdiag[k]
            let sine = 0.5 / (0.25 + 0.25 * cotan * cotan).sqrt()
            (sine, sine * cotan)
          } else {
            let tan = sdiag[k] / r[kk]
            let cosine = 0.5 / (0.25 + 0.25 * tan * tan).sqrt()
            (cosine * tan, cosine)
          }
          r[kk] = cos * r[kk] + sin * sdiag[k]
          let temp = cos * wa[k] + sin * qtbpj
          qtbpj = -sin * wa[k] + cos * qtbpj
          wa[k] = temp
          for i in (k + 1)..<n {
            let ik = i + ldr * k
            let temp2 = cos * r[ik] + sin * sdiag[i]
            sdiag[i] = -sin * r[ik] + cos * sdiag[i]
            r[ik] = temp2
          }
        }
      }
    }
    sdiag[j] = r[j + ldr * j]
    r[j + ldr * j] = x[j]
  }
  let mut nsing = n
  for j in 0..<n {
    if sdiag[j] == 0.0 && nsing == n {
      nsing = j
    }
    if nsing < n {
      wa[j] = 0.0
    }
  }
  for k in 0..<nsing {
    let j = nsing - k - 1
    let mut sum = 0.0
    for i in (j + 1)..<nsing {
      sum += r[i + ldr * j] * wa[i]
    }
    wa[j] = (wa[j] - sum) / sdiag[j]
  }
  for j in 0..<n {
    x[ipvt[j]] = wa[j]
  }
}

///|
fn lmpar(
  n : Int32,
  r : FixedArray[Double],
  ldr : Int32,
  ipvt : FixedArray[Int32],
  diag : FixedArray[Double],
  qtb : FixedArray[Double],
  delta : Double,
  par : Ref[Double],
  x : FixedArray[Double],
  sdiag : FixedArray[Double],
  wa1 : FixedArray[Double],
  wa2 : FixedArray[Double],
) -> Unit {
  let mut nsing = n
  for j in 0..<n {
    wa1[j] = qtb[j]
    if r[j + ldr * j] == 0.0 && nsing == n {
      nsing = j
    }
    if nsing < n {
      wa1[j] = 0.0
    }
  }
  for k in 0..<nsing {
    let j = nsing - k - 1
    wa1[j] /= r[j + ldr * j]
    let temp = wa1[j]
    for i in 0..<j {
      wa1[i] -= r[i + ldr * j] * temp
    }
  }
  for j in 0..<n {
    x[ipvt[j]] = wa1[j]
  }
  for j in 0..<n {
    wa2[j] = diag[j] * x[j]
  }
  let dxnorm = enorm(n, wa2, 0)
  let mut fp = dxnorm - delta
  if fp <= 0.1 * delta {
    par.val = 0.0
    return
  }
  let mut parl = 0.0
  if nsing >= n {
    for j in 0..<n {
      let l = ipvt[j]
      wa1[j] = diag[l] * (wa2[l] / dxnorm)
    }
    for j in 0..<n {
      let mut sum = 0.0
      for i in 0..<j {
        sum += r[i + ldr * j] * wa1[i]
      }
      wa1[j] = (wa1[j] - sum) / r[j + ldr * j]
    }
    let temp = enorm(n, wa1, 0)
    parl = fp / delta / temp / temp
  }
  for j in 0..<n {
    let mut sum = 0.0
    for i in 0..<=j {
      sum += r[i + ldr * j] * qtb[i]
    }
    wa1[j] = sum / diag[ipvt[j]]
  }
  let gnorm = enorm(n, wa1, 0)
  let mut paru = gnorm / delta
  if paru == 0.0 {
    paru = dwarf / dmin1(delta, 0.1)
  }
  par.val = dmin1(dmax1(par.val, parl), paru)
  if par.val == 0.0 {
    par.val = gnorm / dxnorm
  }
  let mut iter = 0
  let mut done = false
  while !done {
    iter += 1
    if par.val == 0.0 {
      par.val = dmax1(dwarf, 0.001 * paru)
    }
    let temp = par.val.sqrt()
    for j in 0..<n {
      wa1[j] = temp * diag[j]
    }
    qrsolv(n, r, ldr, ipvt, wa1, qtb, x, sdiag, wa2)
    for j in 0..<n {
      wa2[j] = diag[j] * x[j]
    }
    let dxnorm2 = enorm(n, wa2, 0)
    let previous_fp = fp
    fp = dxnorm2 - delta
    if fp.abs() <= 0.1 * delta ||
      (parl == 0.0 && fp <= previous_fp && previous_fp < 0.0) ||
      iter == 10 {
      done = true
    } else {
      for j in 0..<n {
        let l = ipvt[j]
        wa1[j] = diag[l] * (wa2[l] / dxnorm2)
      }
      for j in 0..<n {
        wa1[j] /= sdiag[j]
        let temp2 = wa1[j]
        for i in (j + 1)..<n {
          wa1[i] -= r[i + ldr * j] * temp2
        }
      }
      let norm = enorm(n, wa1, 0)
      let parc = fp / delta / norm / norm
      if fp > 0.0 {
        parl = dmax1(parl, par.val)
      }
      if fp < 0.0 {
        paru = dmin1(paru, par.val)
      }
      par.val = dmax1(parl, par.val + parc)
    }
  }
  if iter == 0 {
    par.val = 0.0
  }
}

///|
fn fdjac2(
  m : Int32,
  n : Int32,
  x : FixedArray[Double],
  fvec : FixedArray[Double],
  fjac : FixedArray[Double],
  iflag : Ref[Int32],
  epsfcn : Double,
  wa : FixedArray[Double],
  fcn : LmdifCostFunction,
) -> Unit raise {
  let eps = dmax1(epsfcn, machep).sqrt()
  for j in 0..<n {
    let temp = x[j]
    let mut h = eps * temp.abs()
    if h == 0.0 {
      h = eps
    }
    x[j] = temp + h
    fcn(m, n, x, wa, iflag)
    if iflag.val < 0 {
      return
    }
    x[j] = temp
    for i in 0..<m {
      fjac[i + m * j] = (wa[i] - fvec[i]) / h
    }
  }
}

///|
/// Minimizes the sum of squared residuals using the MINPACK
/// Levenberg-Marquardt algorithm. The `fcn` and optional `jac_fcn` callbacks
/// may mutate their output buffers and `iflag`, and any raised error
/// propagates to the caller.
pub fn lmdif(
  m : Int32,
  n : Int32,
  x : FixedArray[Double],
  fvec : FixedArray[Double],
  ftol : Double,
  xtol : Double,
  gtol : Double,
  maxfev : Int32,
  epsfcn : Double,
  diag : FixedArray[Double],
  mode : Int32,
  factor : Double,
  nprint : Int32,
  info : Ref[Int32],
  nfev : Ref[Int32],
  fjac : FixedArray[Double],
  ldfjac : Int32,
  ipvt : FixedArray[Int32],
  qtf : FixedArray[Double],
  wa1 : FixedArray[Double],
  wa2 : FixedArray[Double],
  wa3 : FixedArray[Double],
  wa4 : FixedArray[Double],
  fcn : LmdifCostFunction,
  jac_fcn : LmdifCostFunction?,
) -> Unit raise {
  info.val = 0
  nfev.val = 0
  if n <= 0 ||
    m < n ||
    ldfjac < m ||
    ftol < 0.0 ||
    xtol < 0.0 ||
    gtol < 0.0 ||
    maxfev <= 0 ||
    factor <= 0.0 {
    if nprint > 0 {
      let iflag = Ref(0)
      fcn(m, n, x, fvec, iflag)
    }
    return
  }
  if mode == 2 {
    for j in 0..<n {
      if diag[j] <= 0.0 {
        if nprint > 0 {
          let iflag = Ref(0)
          fcn(m, n, x, fvec, iflag)
        }
        return
      }
    }
  }
  let iflag = Ref(1)
  fcn(m, n, x, fvec, iflag)
  nfev.val = 1
  if iflag.val < 0 {
    info.val = iflag.val
    if nprint > 0 {
      iflag.val = 0
      fcn(m, n, x, fvec, iflag)
    }
    return
  }
  let mut fnorm = enorm(m, fvec, 0)
  let par = Ref(0.0)
  let mut iter = 1
  let mut delta = 0.0
  let mut xnorm = 0.0
  let mut gnorm = 0.0
  let mut finished = false
  while !finished {
    iflag.val = 2
    match jac_fcn {
      Some(jac) => jac(m, n, x, fjac, iflag)
      None => fdjac2(m, n, x, fvec, fjac, iflag, epsfcn, wa4, fcn)
    }
    nfev.val += n
    if iflag.val < 0 {
      info.val = iflag.val
      finished = true
    } else {
      if nprint > 0 && (iter - 1) % nprint == 0 {
        iflag.val = 0
        fcn(m, n, x, fvec, iflag)
        if iflag.val < 0 {
          info.val = iflag.val
          finished = true
        }
      }
      if !finished {
        qrfac(m, n, fjac, ldfjac, 1, ipvt, n, wa1, wa2, wa3)
        if iter == 1 {
          if mode != 2 {
            for j in 0..<n {
              diag[j] = if wa2[j] == 0.0 { 1.0 } else { wa2[j] }
            }
          }
          for j in 0..<n {
            wa3[j] = diag[j] * x[j]
          }
          xnorm = enorm(n, wa3, 0)
          delta = if factor * xnorm == 0.0 { factor } else { factor * xnorm }
        }
        for i in 0..<m {
          wa4[i] = fvec[i]
        }
        for j in 0..<n {
          let jj = j + m * j
          let temp3 = fjac[jj]
          if temp3 != 0.0 {
            let mut sum = 0.0
            for i in j..<m {
              sum += fjac[i + m * j] * wa4[i]
            }
            let temp = -sum / temp3
            for i in j..<m {
              wa4[i] += fjac[i + m * j] * temp
            }
          }
          fjac[jj] = wa1[j]
          qtf[j] = wa4[j]
        }
        gnorm = 0.0
        if fnorm != 0.0 {
          for j in 0..<n {
            let l = ipvt[j]
            if wa2[l] != 0.0 {
              let mut sum = 0.0
              for i in 0..<=j {
                sum += fjac[i + m * j] * (qtf[i] / fnorm)
              }
              gnorm = dmax1(gnorm, (sum / wa2[l]).abs())
            }
          }
        }
        if gnorm <= gtol {
          info.val = 4
          finished = true
        }
        if !finished {
          if mode != 2 {
            for j in 0..<n {
              diag[j] = dmax1(diag[j], wa2[j])
            }
          }
          let mut inner = true
          while inner && !finished {
            lmpar(
              n, fjac, ldfjac, ipvt, diag, qtf, delta, par, wa1, wa2, wa3, wa4,
            )
            for j in 0..<n {
              wa1[j] = -wa1[j]
              wa2[j] = x[j] + wa1[j]
              wa3[j] = diag[j] * wa1[j]
            }
            let pnorm = enorm(n, wa3, 0)
            if iter == 1 {
              delta = dmin1(delta, pnorm)
            }
            iflag.val = 1
            fcn(m, n, wa2, wa4, iflag)
            nfev.val += 1
            if iflag.val < 0 {
              info.val = iflag.val
              finished = true
            } else {
              let fnorm1 = enorm(m, wa4, 0)
              let actred = if 0.1 * fnorm1 < fnorm {
                let t = fnorm1 / fnorm
                1.0 - t * t
              } else {
                -1.0
              }
              for j in 0..<n {
                wa3[j] = 0.0
                let l = ipvt[j]
                let temp = wa1[l]
                for i in 0..<=j {
                  wa3[i] += fjac[i + m * j] * temp
                }
              }
              let temp1 = enorm(n, wa3, 0) / fnorm
              let temp2 = par.val.sqrt() * pnorm / fnorm
              let prered = temp1 * temp1 + temp2 * temp2 / 0.5
              let dirder = -(temp1 * temp1 + temp2 * temp2)
              let ratio = if prered != 0.0 { actred / prered } else { 0.0 }
              if ratio <= 0.25 {
                let mut temp = if actred >= 0.0 {
                  0.5
                } else {
                  0.5 * dirder / (dirder + 0.5 * actred)
                }
                if 0.1 * fnorm1 >= fnorm || temp < 0.1 {
                  temp = 0.1
                }
                delta = temp * dmin1(delta, pnorm / 0.1)
                par.val /= temp
              } else if par.val == 0.0 || ratio >= 0.75 {
                delta = pnorm / 0.5
                par.val *= 0.5
              }
              if ratio >= 1.0e-4 {
                for j in 0..<n {
                  x[j] = wa2[j]
                  wa2[j] = diag[j] * x[j]
                }
                for i in 0..<m {
                  fvec[i] = wa4[i]
                }
                xnorm = enorm(n, wa2, 0)
                fnorm = fnorm1
                iter += 1
              }
              if actred.abs() <= ftol && prered <= ftol && 0.5 * ratio <= 1.0 {
                info.val = 1
              }
              if delta <= xtol * xnorm {
                info.val = 2
              }
              if actred.abs() <= ftol &&
                prered <= ftol &&
                0.5 * ratio <= 1.0 &&
                info.val == 2 {
                info.val = 3
              }
              if info.val != 0 {
                finished = true
              }
              if !finished {
                if nfev.val >= maxfev {
                  info.val = 5
                }
                if actred.abs() <= machep &&
                  prered <= machep &&
                  0.5 * ratio <= 1.0 {
                  info.val = 6
                }
                if delta <= machep * xnorm {
                  info.val = 7
                }
                if gnorm <= machep {
                  info.val = 8
                }
                if info.val != 0 {
                  finished = true
                }
              }
              if ratio >= 1.0e-4 {
                inner = false
              }
            }
          }
        }
      }
    }
  }
  if nprint > 0 {
    iflag.val = 0
    fcn(m, n, x, fvec, iflag)
  }
}
