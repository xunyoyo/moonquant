// Ported from QuantLib v1.44 ql/math/matrixutilities/sparseilupreconditioner.hpp.
// Ported from QuantLib v1.44 ql/math/matrixutilities/sparseilupreconditioner.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Ralph Schreyer

///|
pub struct SparseILUPreconditioner {
  priv lower : SparseMatrix
  priv upper : SparseMatrix
  priv lower_bands : ArrayView[Int32]
  priv upper_bands : ArrayView[Int32]
}

///|
pub fn SparseILUPreconditioner::new(
  input : SparseMatrix,
  lfil~ : Int32 = 1,
) -> SparseILUPreconditioner raise @base.QlError {
  @base.ql_require(
    input.rows == input.columns,
    "sparse ILU preconditioner works only with square matrices",
  )
  let n = input.rows
  let lower = SparseMatrix::new(n, n)
  let upper = SparseMatrix::new(n, n)
  let levels : Map[(Int32, Int32), Int32] = Map([])
  let lower_bands : Array[Int32] = []
  let upper_bands : Array[Int32] = []
  for i in 0..<n {
    lower.set(i, i, 1.0)
  }
  let limit = lfil + 1
  for ii in 0..<n {
    let work = QlArray::new(n)
    for k in 0..<n {
      work.set(k, input.values.get((ii, k)).unwrap_or(0.0))
    }
    let lev = Array::make(n, 0)
    for i in 0..<n {
      if work[i] > @base.QL_EPSILON || work[i] < -@base.QL_EPSILON {
        lev[i] = 1
      }
    }
    let mut jj = -1
    while jj < ii {
      let mut found = -1
      for k in (jj + 1)..<n {
        if found < 0 && lev[k] != 0 {
          found = k
        }
      }
      if found < 0 {
        jj = ii
      } else {
        jj = found
        if jj < ii {
          let jlev = lev[jj]
          if jlev <= limit {
            let entries : Array[(Int32, Double, Int32)] = []
            let diagonal = sparse_value(upper, jj, jj)
            if diagonal > @base.QL_EPSILON || diagonal < -@base.QL_EPSILON {
              entries.push((jj, diagonal, levels.get((jj, jj)).unwrap_or(0)))
            }
            for band in upper_bands {
              let column = jj + band
              if column < n {
                let value = sparse_value(upper, jj, column)
                if value > @base.QL_EPSILON || value < -@base.QL_EPSILON {
                  entries.push(
                    (column, value, levels.get((jj, column)).unwrap_or(0)),
                  )
                }
              }
            }
            let mut factor = work[jj]
            if entries.length() > 0 {
              factor = factor / entries[0].1
            }
            for (column, value, entry_level) in entries {
              let new_level = entry_level + jlev
              if lev[column] == 0 {
                if new_level <= limit {
                  work.set(column, -factor * value)
                  lev[column] = new_level
                }
              } else {
                work.set(column, work[column] - factor * value)
                lev[column] = if lev[column] < new_level {
                  lev[column]
                } else {
                  new_level
                }
              }
            }
            work.set(jj, factor)
          }
        }
      }
    }
    let lev_non_zero_entries : Array[Int32] = []
    for entry in lev {
      if entry > 0 {
        lev_non_zero_entries.push(entry)
      }
    }
    let mut non_zero_index = 0
    for j in 0..<n {
      let value = work[j]
      if value > @base.QL_EPSILON || value < -@base.QL_EPSILON {
        let entry_level = lev_non_zero_entries[non_zero_index]
        non_zero_index += 1
        if j < ii {
          lower.set(ii, j, value)
          add_sorted_band(lower_bands, ii - j)
        } else {
          upper.set(ii, j, value)
          levels[(ii, j)] = entry_level
          if j > ii {
            add_sorted_band(upper_bands, j - ii)
          }
        }
      }
    }
  }
  { lower, upper, lower_bands: lower_bands[:], upper_bands: upper_bands[:], }
}

///|
fn add_sorted_band(bands : Array[Int32], band : Int32) -> Unit {
  if !bands.contains(band) {
    bands.push(band)
    bands.sort_by((a, b) => a - b)
  }
}

///|
fn sparse_value(matrix : SparseMatrix, row : Int32, column : Int32) -> Double {
  matrix.values.get((row, column)).unwrap_or(0.0)
}

///|
fn sparse_copy(matrix : SparseMatrix) -> SparseMatrix raise @base.QlError {
  let result = SparseMatrix::new(matrix.rows, matrix.columns)
  for (row, column), value in matrix.values {
    result.set(row, column, value)
  }
  result
}

///|
pub fn SparseILUPreconditioner::l(
  self : SparseILUPreconditioner,
) -> SparseMatrix raise @base.QlError {
  sparse_copy(self.lower)
}

///|
pub fn SparseILUPreconditioner::u(
  self : SparseILUPreconditioner,
) -> SparseMatrix raise @base.QlError {
  sparse_copy(self.upper)
}

///|
pub fn SparseILUPreconditioner::apply(
  self : SparseILUPreconditioner,
  b : QlArray,
) -> QlArray raise @base.QlError {
  let n = self.lower.rows
  @base.ql_require(
    b.length() == n,
    "vector and sparse matrix sizes do not match",
  )
  let y = QlArray::new(n)
  for i in 0..<n {
    let mut value = b[i] / sparse_value(self.lower, i, i)
    for band_index = self.lower_bands.length() - 1
        band_index >= 0
        band_index = band_index - 1 {
      let k = i - self.lower_bands[band_index]
      if k >= 0 {
        value = value -
          sparse_value(self.lower, i, k) * y[k] / sparse_value(self.lower, i, i)
      }
    }
    y.set(i, value)
  }
  let x = QlArray::new(n)
  for i = n - 1; i >= 0; i = i - 1 {
    let diagonal = sparse_value(self.upper, i, i)
    let mut value = y[i] / diagonal
    for band in self.upper_bands {
      let column = i + band
      if column < n {
        value = value -
          sparse_value(self.upper, i, column) * x[column] / diagonal
      }
    }
    x.set(i, value)
  }
  x
}
