// Ported from QuantLib v1.44 ql/methods/finitedifferences/tridiagonaloperator.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/tridiagonaloperator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl
// Copyright (C) 2011 Ferdinando Ametrano

///|
/// Callback used by time-dependent tridiagonal operators.
pub(open) trait TimeSetter {
  fn set_time(Self, @base.Time, TridiagonalOperator) -> Unit raise
}

///|
/// Tridiagonal matrix stored as three diagonals.
pub struct TridiagonalOperator {
  priv mut n : Int32
  priv mut diagonal : @linear_algebra.QlArray
  priv mut lower_diagonal : @linear_algebra.QlArray
  priv mut upper_diagonal : @linear_algebra.QlArray
  priv mut temp : @linear_algebra.QlArray
  priv mut time_setter : &TimeSetter?
}

///|
pub fn TridiagonalOperator::new(
  size~ : Int32 = 0,
) -> TridiagonalOperator raise @base.QlError {
  @base.ql_require(
    size == 0 || size >= 2,
    "invalid size (\{size}) for tridiagonal operator (must be null or >= 2)",
  )
  {
    n: size,
    diagonal: @linear_algebra.QlArray::new(size),
    lower_diagonal: @linear_algebra.QlArray::new(
      if size == 0 {
        0
      } else {
        size - 1
      },
    ),
    upper_diagonal: @linear_algebra.QlArray::new(
      if size == 0 {
        0
      } else {
        size - 1
      },
    ),
    temp: @linear_algebra.QlArray::new(size),
    time_setter: None,
  }
}

///|
pub fn TridiagonalOperator::from_diagonals(
  low : @linear_algebra.QlArray,
  mid : @linear_algebra.QlArray,
  high : @linear_algebra.QlArray,
) -> TridiagonalOperator raise @base.QlError {
  let n = mid.length()
  @base.ql_require(
    low.length() == n - 1,
    "low diagonal vector of size \{low.length()} instead of \{n - 1}",
  )
  @base.ql_require(
    high.length() == n - 1,
    "high diagonal vector of size \{high.length()} instead of \{n - 1}",
  )
  {
    n,
    diagonal: mid.copy(),
    lower_diagonal: low.copy(),
    upper_diagonal: high.copy(),
    temp: @linear_algebra.QlArray::new(n),
    time_setter: None,
  }
}

///|
pub fn TridiagonalOperator::size(self : TridiagonalOperator) -> Int32 {
  self.n
}

///|
pub fn TridiagonalOperator::is_time_dependent(
  self : TridiagonalOperator,
) -> Bool {
  self.time_setter is Some(_)
}

///|
pub fn TridiagonalOperator::lower_diagonal(
  self : TridiagonalOperator,
) -> @linear_algebra.QlArray {
  self.lower_diagonal.copy()
}

///|
pub fn TridiagonalOperator::diagonal(
  self : TridiagonalOperator,
) -> @linear_algebra.QlArray {
  self.diagonal.copy()
}

///|
pub fn TridiagonalOperator::upper_diagonal(
  self : TridiagonalOperator,
) -> @linear_algebra.QlArray {
  self.upper_diagonal.copy()
}

///|
/// Installs the callback. This corresponds to the protected C++ timeSetter_ member.
pub fn TridiagonalOperator::set_time_setter(
  self : TridiagonalOperator,
  setter : &TimeSetter,
) -> Unit {
  self.time_setter = Some(setter)
}

///|
pub fn TridiagonalOperator::set_first_row(
  self : TridiagonalOperator,
  val_b : Double,
  val_c : Double,
) -> Unit {
  self.diagonal[0] = val_b
  self.upper_diagonal[0] = val_c
}

///|
pub fn TridiagonalOperator::set_mid_row(
  self : TridiagonalOperator,
  i : Int32,
  val_a : Double,
  val_b : Double,
  val_c : Double,
) -> Unit raise @base.QlError {
  @base.ql_require(
    i >= 1 && i <= self.n - 2,
    "out of range in TridiagonalSystem::setMidRow",
  )
  self.lower_diagonal[i - 1] = val_a
  self.diagonal[i] = val_b
  self.upper_diagonal[i] = val_c
}

///|
pub fn TridiagonalOperator::set_mid_rows(
  self : TridiagonalOperator,
  val_a : Double,
  val_b : Double,
  val_c : Double,
) -> Unit {
  for i = 1; i <= self.n - 2; i = i + 1 {
    self.lower_diagonal[i - 1] = val_a
    self.diagonal[i] = val_b
    self.upper_diagonal[i] = val_c
  }
}

///|
pub fn TridiagonalOperator::set_last_row(
  self : TridiagonalOperator,
  val_a : Double,
  val_b : Double,
) -> Unit {
  self.lower_diagonal[self.n - 2] = val_a
  self.diagonal[self.n - 1] = val_b
}

///|
pub fn TridiagonalOperator::set_time(
  self : TridiagonalOperator,
  time : @base.Time,
) -> Unit raise {
  match self.time_setter {
    Some(setter) => setter.set_time(time, self)
    None => ()
  }
}

///|
pub fn TridiagonalOperator::swap(
  self : TridiagonalOperator,
  other : TridiagonalOperator,
) -> Unit {
  let n = self.n
  let diagonal = self.diagonal
  let lower_diagonal = self.lower_diagonal
  let upper_diagonal = self.upper_diagonal
  let temp = self.temp
  let time_setter = self.time_setter
  self.n = other.n
  self.diagonal = other.diagonal
  self.lower_diagonal = other.lower_diagonal
  self.upper_diagonal = other.upper_diagonal
  self.temp = other.temp
  self.time_setter = other.time_setter
  other.n = n
  other.diagonal = diagonal
  other.lower_diagonal = lower_diagonal
  other.upper_diagonal = upper_diagonal
  other.temp = temp
  other.time_setter = time_setter
}

///|
pub fn TridiagonalOperator::apply_to(
  self : TridiagonalOperator,
  v : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  @base.ql_require(self.n != 0, "uninitialized TridiagonalOperator")
  @base.ql_require(
    v.length() == self.n,
    "vector of the wrong size \{v.length()} instead of \{self.n}",
  )
  let result = @linear_algebra.QlArray::new(self.n)
  for j = 0; j < self.n; j = j + 1 {
    result[j] = self.diagonal[j] * v[j]
  }
  result[0] = result[0] + self.upper_diagonal[0] * v[1]
  for j = 1; j <= self.n - 2; j = j + 1 {
    let neighboring_terms = self.lower_diagonal[j - 1] * v[j - 1] +
      self.upper_diagonal[j] * v[j + 1]
    result[j] = result[j] + neighboring_terms
  }
  result[self.n - 1] = result[self.n - 1] +
    self.lower_diagonal[self.n - 2] * v[self.n - 2]
  result
}

///|
pub fn TridiagonalOperator::solve_for(
  self : TridiagonalOperator,
  rhs : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  let result = @linear_algebra.QlArray::new(rhs.length())
  self.solve_for_into(rhs, result)
  result
}

///|
/// Solves in place when rhs and result refer to the same array.
pub fn TridiagonalOperator::solve_for_into(
  self : TridiagonalOperator,
  rhs : @linear_algebra.QlArray,
  result : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  @base.ql_require(self.n != 0, "uninitialized TridiagonalOperator")
  @base.ql_require(
    rhs.length() == self.n,
    "rhs vector of size \{rhs.length()} instead of \{self.n}",
  )
  @base.ql_require(
    result.length() >= self.n,
    "result vector of size \{result.length()} is smaller than \{self.n}",
  )
  let mut bet = self.diagonal[0]
  @base.ql_require(
    !@math.close(bet, 0.0),
    "diagonal's first element (\{bet}) cannot be close to zero",
  )
  result[0] = rhs[0] / bet
  for j = 1; j <= self.n - 1; j = j + 1 {
    self.temp[j] = self.upper_diagonal[j - 1] / bet
    bet = self.diagonal[j] - self.lower_diagonal[j - 1] * self.temp[j]
    @base.ql_ensure(!@math.close(bet, 0.0), "division by zero")
    result[j] = (rhs[j] - self.lower_diagonal[j - 1] * result[j - 1]) / bet
  }
  for j = self.n - 2; j > 0; j = j - 1 {
    result[j] = result[j] - self.temp[j + 1] * result[j + 1]
  }
  result[0] = result[0] - self.temp[1] * result[1]
}

///|
pub fn TridiagonalOperator::sor(
  self : TridiagonalOperator,
  rhs : @linear_algebra.QlArray,
  tol : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  @base.ql_require(self.n != 0, "uninitialized TridiagonalOperator")
  @base.ql_require(
    rhs.length() == self.n,
    "rhs vector of size \{rhs.length()} instead of \{self.n}",
  )
  let result = rhs.copy()
  let omega = 1.5
  let mut err = 2.0 * tol
  let mut iteration = 0
  while err > tol {
    @base.ql_require(
      iteration < 100000,
      "tolerance (\{tol}) not reached in \{iteration} iterations. The error still is \{err}",
    )
    let mut correction = omega *
      (
        rhs[0] -
        self.upper_diagonal[0] * result[1] -
        self.diagonal[0] * result[0]
      ) /
      self.diagonal[0]
    err = correction * correction
    result[0] = result[0] + correction
    for i = 1; i < self.n - 1; i = i + 1 {
      correction = omega *
        (
          rhs[i] -
          self.upper_diagonal[i] * result[i + 1] -
          self.diagonal[i] * result[i] -
          self.lower_diagonal[i - 1] * result[i - 1]
        ) /
        self.diagonal[i]
      err = err + correction * correction
      result[i] = result[i] + correction
    }
    let i = self.n - 1
    correction = omega *
      (
        rhs[i] -
        self.diagonal[i] * result[i] -
        self.lower_diagonal[i - 1] * result[i - 1]
      ) /
      self.diagonal[i]
    err = err + correction * correction
    result[i] = result[i] + correction
    iteration = iteration + 1
  }
  result
}

///|
pub fn TridiagonalOperator::identity(
  size : Int32,
) -> TridiagonalOperator raise @base.QlError {
  let lower = @linear_algebra.QlArray::new(size - 1)
  let diagonal = @linear_algebra.QlArray::new(size, fill=1.0)
  let upper = @linear_algebra.QlArray::new(size - 1)
  TridiagonalOperator::from_diagonals(lower, diagonal, upper)
}

///|
/// Returns a value copy, corresponding to unary plus in C++.
pub fn TridiagonalOperator::positive(
  self : TridiagonalOperator,
) -> TridiagonalOperator {
  {
    n: self.n,
    diagonal: self.diagonal.copy(),
    lower_diagonal: self.lower_diagonal.copy(),
    upper_diagonal: self.upper_diagonal.copy(),
    temp: self.temp.copy(),
    time_setter: self.time_setter,
  }
}

///|
/// Scales each diagonal. MoonBit's Mul trait accepts two values of the same
/// type, so the mixed scalar operation is exposed as a named method.
pub fn TridiagonalOperator::mul_scalar(
  self : TridiagonalOperator,
  scalar : Double,
) -> TridiagonalOperator raise @base.QlError {
  let low = self.lower_diagonal.mul_scalar(scalar)
  let mid = self.diagonal.mul_scalar(scalar)
  let high = self.upper_diagonal.mul_scalar(scalar)
  TridiagonalOperator::from_diagonals(low, mid, high)
}

///|
/// Divides each diagonal. MoonBit's Div trait accepts two values of the same
/// type, so the mixed scalar operation is exposed as a named method.
pub fn TridiagonalOperator::div_scalar(
  self : TridiagonalOperator,
  scalar : Double,
) -> TridiagonalOperator raise @base.QlError {
  let low = self.lower_diagonal.div_scalar(scalar)
  let mid = self.diagonal.div_scalar(scalar)
  let high = self.upper_diagonal.div_scalar(scalar)
  TridiagonalOperator::from_diagonals(low, mid, high)
}

///|
pub impl Add for TridiagonalOperator with fn add(self, other) {
  let low = self.lower_diagonal.add_checked(other.lower_diagonal) catch {
    error => abort(error.message())
  }
  let mid = self.diagonal.add_checked(other.diagonal) catch {
    error => abort(error.message())
  }
  let high = self.upper_diagonal.add_checked(other.upper_diagonal) catch {
    error => abort(error.message())
  }
  TridiagonalOperator::from_diagonals(low, mid, high) catch {
    error => abort(error.message())
  }
}

///|
pub impl Sub for TridiagonalOperator with fn sub(self, other) {
  let low = self.lower_diagonal.sub_checked(other.lower_diagonal) catch {
    error => abort(error.message())
  }
  let mid = self.diagonal.sub_checked(other.diagonal) catch {
    error => abort(error.message())
  }
  let high = self.upper_diagonal.sub_checked(other.upper_diagonal) catch {
    error => abort(error.message())
  }
  TridiagonalOperator::from_diagonals(low, mid, high) catch {
    error => abort(error.message())
  }
}

///|
pub impl Neg for TridiagonalOperator with fn neg(self) {
  let low = -self.lower_diagonal
  let mid = -self.diagonal
  let high = -self.upper_diagonal
  TridiagonalOperator::from_diagonals(low, mid, high) catch {
    error => abort(error.message())
  }
}
