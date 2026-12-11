// Ported from QuantLib v1.44 ql/models/shortrate/twofactormodels/g2.hpp.
// Ported from QuantLib v1.44 ql/models/shortrate/twofactormodels/g2.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2004 Mike Parker
// Copyright (C) 2021 Magnus Mencke

///|
test "G2 bond pricing accepts both factor representations and fits the curve" {
  with_g2_evaluation_date(fn() raise {
    let model = @twofactormodels.G2::new(g2_flat_curve(0.03))
    let factors = @linear_algebra.QlArray::from_iter([0.01, -0.005, 1.0].iter())
    let bond = model.discount_bond(1.0, 5.0, factors)
    assert_eq(bond, model.discount_bond_xy(1.0, 5.0, 0.01, -0.005))
    @testkit.assert_golden(
      model.discount_bond_xy(0.0, 5.0, 0.0, 0.0),
      model.discount(5.0),
      atol=1.0e-14,
      rtol=0.0,
    )
    let missing_factor = @linear_algebra.QlArray::from_iter([0.01].iter())
    let result = Ok(model.discount_bond(1.0, 5.0, missing_factor)) catch {
      err => Err(err)
    }
    assert_true(
      result
      is Err(
        @base.QlError::Requirement(
          "g2 model needs two factors to compute discount bond",
        ),
      ),
    )
  })
}

///|
test "G2 exposes the affine bond coefficients to downstream models" {
  with_g2_evaluation_date(fn() raise {
    let model = @twofactormodels.G2::new(g2_flat_curve(0.03))
    let coefficient = model.bond_coefficient(1.0, 5.0)
    let loading = @twofactormodels.bond_loading(0.1, 4.0)
    @testkit.assert_golden(
      loading,
      (1.0 - @math.exp(-0.4)) / 0.1,
      atol=1.0e-14,
      rtol=0.0,
    )
    @testkit.assert_golden(
      coefficient * @math.exp(-loading * 0.01),
      model.discount_bond_xy(1.0, 5.0, 0.01, 0.0),
      atol=1.0e-14,
      rtol=0.0,
    )
  })
}

///|
test "G2 calibration updates new dynamics and preserves existing parameter snapshots" {
  with_g2_evaluation_date(fn() raise {
    let curve = g2_flat_curve(0.03)
    let model = @twofactormodels.G2::new(curve)
    let previous = model.dynamics()
    let previous_rate = previous.short_rate(5.0, 0.0, 0.0)
    let (a, sigma, b, eta, rho) = (0.12, 0.025, 0.31, 0.05, 0.5)
    let params = @linear_algebra.QlArray::from_iter(
      [a, sigma, b, eta, rho].iter(),
    )
    @models.CalibratedModel::set_params(model, params)
    assert_eq(model.a(), a)
    assert_eq(model.sigma(), sigma)
    assert_eq(model.b(), b)
    assert_eq(model.eta(), eta)
    assert_eq(model.rho(), rho)
    let updated = model.dynamics()
    assert_eq(updated.correlation(), rho)
    assert_eq(previous.short_rate(5.0, 0.0, 0.0), previous_rate)
    let expected = reference_phi(curve, 5.0, a, sigma, b, eta, rho)
    @testkit.assert_golden(
      updated.short_rate(5.0, 0.0, 0.0),
      expected,
      atol=1.0e-14,
      rtol=0.0,
    )

    let grid = @lattice.TimeGrid::new(1.0, 4)
    let tree = @shortrate.TwoFactorModel::two_factor_tree(model, grid)
    let root_rate = updated.short_rate(0.0, 0.0, 0.0)
    @testkit.assert_golden(
      tree.discount(0, 0),
      @math.exp(-root_rate * grid.dt(0)),
      atol=1.0e-14,
      rtol=0.0,
    )
  })
}

///|
test "G2 one-payment swaption agrees with the corresponding bond option" {
  with_g2_evaluation_date(fn() raise {
    let curve = g2_flat_curve(0.03)
    let settlement = @curvebase.TermStructure::reference_date(curve.get())
    let model = @twofactormodels.G2::new(curve, a=0.07, b=0.21, rho=-0.35)
    let args = @rates_options.SwaptionArguments::new()
    args.nominal = 100.0
    args.floating_reset_dates = [settlement.add_days(365)]
    args.fixed_pay_dates = [settlement.add_days(730)]
    let fixed_rate = 0.031
    let redemption = 1.0 + fixed_rate
    for
      (swap_type, option_type) in [
        (@swapbase.Payer, @valuation.Put),
        (@swapbase.Receiver, @valuation.Call),
      ] {
      args.swap_type = swap_type
      let expected = args.nominal *
        redemption *
        model.discount_bond_option(option_type, 1.0 / redemption, 1.0, 2.0)
      let integrated = model.swaption(args, fixed_rate, 8.0, 256)
      assert_true(expected > 0.0)
      @testkit.assert_golden(integrated, expected, atol=1.0e-8, rtol=0.0)
    }
  })
}
