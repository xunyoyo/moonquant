// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmblackscholesfwdop.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmblackscholesfwdop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012, 2013 Klaus Spanderen
// Copyright (C) 2014 Johannes Göttker-Schnetmann

///|
/// Black-Scholes operator for the Fokker-Planck forward equation.
pub struct FdmBlackScholesFwdOp {
  mesher_ : &@grid.FdmMesher
  r_ts_ : &@yield.YieldTermStructure
  q_ts_ : &@yield.YieldTermStructure
  vol_ts_ : &@equityfx.BlackVolTermStructure
  local_vol_ : &@equityfx.LocalVolTermStructure?
  x_ : @linear_algebra.QlArray
  dx_map_ : @grid.FirstDerivativeOp
  dxx_map_ : @grid.SecondDerivativeOp
  map_t_ : @grid.TripleBandLinearOp
  strike_ : Double
  illegal_local_vol_overwrite_ : Double
  direction_ : Int32
}

///|
pub fn FdmBlackScholesFwdOp::new(
  mesher : &@grid.FdmMesher,
  process : @equity.GeneralizedBlackScholesProcess,
  strike : Double,
  local_vol~ : Bool = false,
  illegal_local_vol_overwrite~ : Double = -1.7976931348623157e308,
  direction~ : Int32 = 0,
) -> FdmBlackScholesFwdOp raise @base.QlError {
  let local_vol_enabled = local_vol
  let local_vol_term = if local_vol_enabled {
    Some(process.local_volatility().get())
  } else {
    None
  }
  {
    mesher_: mesher,
    r_ts_: process.risk_free_rate().get(),
    q_ts_: process.dividend_yield().get(),
    vol_ts_: process.black_volatility().get(),
    local_vol_: local_vol_term,
    x_: if local_vol_enabled {
      mesher.locations(direction).exp()
    } else {
      @linear_algebra.QlArray::new(0)
    },
    dx_map_: @grid.FirstDerivativeOp::new(direction, mesher),
    dxx_map_: @grid.SecondDerivativeOp::new(direction, mesher),
    map_t_: @grid.TripleBandLinearOp::new(direction, mesher),
    strike_: strike,
    illegal_local_vol_overwrite_: illegal_local_vol_overwrite,
    direction_: direction,
  }
}

///|
pub fn FdmBlackScholesFwdOp::size(_self : FdmBlackScholesFwdOp) -> Int32 {
  1
}

///|
pub fn FdmBlackScholesFwdOp::set_time(
  self : FdmBlackScholesFwdOp,
  t1 : Double,
  t2 : Double,
) -> Unit raise @base.QlError {
  let r = @yield.YieldTermStructure::forward_rate_times(
    self.r_ts_,
    t1,
    t2,
    @curvebase.Continuous,
  ).rate()
  let q = @yield.YieldTermStructure::forward_rate_times(
    self.q_ts_,
    t1,
    t2,
    @curvebase.Continuous,
  ).rate()
  match self.local_vol_ {
    Some(local_vol) => {
      let v = @linear_algebra.QlArray::new(self.mesher_.layout().size())
      for i in 0..<v.length() {
        let vol = if self.illegal_local_vol_overwrite_ < 0.0 {
          @equityfx.LocalVolTermStructure::local_vol_time(
            local_vol,
            0.5 * (t1 + t2),
            self.x_[i],
            extrapolate=true,
          )
        } else {
          @equityfx.LocalVolTermStructure::local_vol_time(
            local_vol,
            0.5 * (t1 + t2),
            self.x_[i],
            extrapolate=true,
          ) catch {
            _ => self.illegal_local_vol_overwrite_
          }
        }
        v[i] = vol * vol
      }
      self.map_t_.axpyb(
        @linear_algebra.QlArray::new(1, fill=1.0),
        self.dx_map_.multR(v.mul_scalar(0.5).add_scalar(-r + q)),
        self.dxx_map_.multR(v.mul_scalar(0.5)),
        @linear_algebra.QlArray::new(1, fill=0.0),
      )
    }
    None => {
      let v = @equityfx.BlackVolTermStructure::black_forward_variance_time(
          self.vol_ts_,
          t1,
          t2,
          self.strike_,
        ) /
        (t2 - t1)
      self.map_t_.axpyb(
        @linear_algebra.QlArray::new(1, fill=-r + q + 0.5 * v),
        // QuantLib passes dxMap_ directly; mult by ones yields an exact TripleBandLinearOp copy.
        self.dx_map_.mult(
          @linear_algebra.QlArray::new(self.mesher_.layout().size(), fill=1.0),
        ),
        self.dxx_map_.mult(
          @linear_algebra.QlArray::new(
            self.mesher_.layout().size(),
            fill=0.5 * v,
          ),
        ),
        @linear_algebra.QlArray::new(1, fill=0.0),
      )
    }
  }
}

///|
pub fn FdmBlackScholesFwdOp::apply(
  self : FdmBlackScholesFwdOp,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.map_t_.apply(r)
}

///|
pub fn FdmBlackScholesFwdOp::apply_direction(
  self : FdmBlackScholesFwdOp,
  d : Int32,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  if d == self.direction_ {
    self.map_t_.apply(r)
  } else {
    @linear_algebra.QlArray::new(r.length())
  }
}

///|
pub fn FdmBlackScholesFwdOp::apply_mixed(
  _self : FdmBlackScholesFwdOp,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  @linear_algebra.QlArray::new(r.length())
}

///|
pub fn FdmBlackScholesFwdOp::solve_splitting(
  self : FdmBlackScholesFwdOp,
  d : Int32,
  r : @linear_algebra.QlArray,
  s : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  if d == self.direction_ {
    self.map_t_.solve_splitting(r, s)
  } else {
    r
  }
}

///|
pub fn FdmBlackScholesFwdOp::preconditioner(
  self : FdmBlackScholesFwdOp,
  r : @linear_algebra.QlArray,
  s : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.solve_splitting(self.direction_, r, s)
}

///|
pub fn FdmBlackScholesFwdOp::to_matrix_decomp(
  self : FdmBlackScholesFwdOp,
) -> Array[@linear_algebra.SparseMatrix] raise @base.QlError {
  [self.map_t_.to_matrix()]
}

///|
pub impl @grid.FdmLinearOpComposite for FdmBlackScholesFwdOp with fn size(self) {
  self.size()
}

///|
pub impl @grid.FdmLinearOpComposite for FdmBlackScholesFwdOp with fn set_time(
  self,
  t1,
  t2,
) raise {
  self.set_time(t1, t2)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmBlackScholesFwdOp with fn apply_mixed(
  self,
  r,
) raise {
  self.apply_mixed(r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmBlackScholesFwdOp with fn apply_direction(
  self,
  d,
  r,
) raise {
  self.apply_direction(d, r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmBlackScholesFwdOp with fn solve_splitting(
  self,
  d,
  r,
  s,
) raise {
  self.solve_splitting(d, r, s)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmBlackScholesFwdOp with fn preconditioner(
  self,
  r,
  s,
) raise {
  self.preconditioner(r, s)
}

///|
pub impl @grid.FdmLinearOp for FdmBlackScholesFwdOp with fn apply(self, r) raise {
  self.apply(r)
}

///|
pub impl @grid.FdmLinearOp for FdmBlackScholesFwdOp with fn to_matrix_decomp(
  self,
) raise {
  self.to_matrix_decomp()
}
