// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/triplebandlinearop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008 Klaus Spanderen
// Copyright (C) 2014 Johannes Göttker-Schnetmann

///|
test "copy assignment preserves target identity and separates coefficients" {
  let layout = FdmLinearOpLayout::new([2])
  let mesher = UniformGridMesher::new(layout, [(0.0, 1.0)])
  let dst = TripleBandLinearOp::new(0, mesher)
  let src = TripleBandLinearOp::new(0, mesher)
  let dst_base = dst.base()
  let src_base = src.base()
  dst_base.set_diag(0, 1.0)
  dst_base.set_diag(1, 1.0)
  src_base.set_diag(0, 2.0)
  src_base.set_diag(1, 2.0)
  let retained_dst = dst

  dst.assign(src)

  let input = @linear_algebra.QlArray::new(2, fill=1.0)
  let expected = @linear_algebra.QlArray::new(2, fill=2.0)
  assert_true(retained_dst.apply(input) == expected)
  src_base.set_diag(0, 3.0)
  assert_true(retained_dst.apply(input) == expected)
}
