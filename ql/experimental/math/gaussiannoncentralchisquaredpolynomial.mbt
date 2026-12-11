// Ported from QuantLib v1.44 ql/experimental/math/gaussiannoncentralchisquaredpolynomial.hpp.
// Ported from QuantLib v1.44 ql/experimental/math/gaussiannoncentralchisquaredpolynomial.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2016 Klaus Spanderen

///|
pub struct GaussNonCentralChiSquaredPolynomial {
  priv nu : Double
  priv lambda : Double
  priv base : @integrals.MomentBasedGaussianPolynomial[Double]
}

///|
pub fn GaussNonCentralChiSquaredPolynomial::new(
  nu : Double,
  lambda : Double,
) -> GaussNonCentralChiSquaredPolynomial {
  {
    nu,
    lambda,
    base: @integrals.MomentBasedGaussianPolynomial::new(
      order => noncentral_chi_square_moment(nu, lambda, order),
      x => try! noncentral_chi_square_pdf(nu, lambda, x),
    ),
  }
}

///|
fn noncentral_chi_square_moment(
  nu : Double,
  lambda : Double,
  order : Int32,
) -> Double raise @base.QlError {
  // Keep each expanded QuantLib expression and its left-to-right additions
  // and multiplications. Rounding changes propagate through the quadrature
  // recurrence and can change the sign of its beta coefficients.
  match order {
    0 => 1.0 + 0.0 * (lambda + nu)
    1 => lambda + nu
    2 =>
      @core_math.pow(lambda, 2.0) + 2.0 * lambda * (2.0 + nu) + nu * (2.0 + nu)
    3 =>
      @core_math.pow(lambda, 3.0) +
      3.0 * @core_math.pow(lambda, 2.0) * (4.0 + nu) +
      3.0 * lambda * (8.0 + 6.0 * nu + @core_math.pow(nu, 2.0)) +
      nu * (8.0 + 6.0 * nu + @core_math.pow(nu, 2.0))
    4 =>
      @core_math.pow(lambda, 4.0) +
      4.0 * @core_math.pow(lambda, 3.0) * (6.0 + nu) +
      6.0 *
      @core_math.pow(lambda, 2.0) *
      (24.0 + 10.0 * nu + @core_math.pow(nu, 2.0)) +
      4.0 *
      lambda *
      (
        48.0 +
        44.0 * nu +
        12.0 * @core_math.pow(nu, 2.0) +
        @core_math.pow(nu, 3.0)
      ) +
      nu *
      (
        48.0 +
        44.0 * nu +
        12.0 * @core_math.pow(nu, 2.0) +
        @core_math.pow(nu, 3.0)
      )
    5 =>
      @core_math.pow(lambda, 5.0) +
      5.0 * @core_math.pow(lambda, 4.0) * (8.0 + nu) +
      10.0 *
      @core_math.pow(lambda, 3.0) *
      (48.0 + 14.0 * nu + @core_math.pow(nu, 2.0)) +
      10.0 *
      @core_math.pow(lambda, 2.0) *
      (
        192.0 +
        104.0 * nu +
        18.0 * @core_math.pow(nu, 2.0) +
        @core_math.pow(nu, 3.0)
      ) +
      5.0 *
      lambda *
      (
        384.0 +
        400.0 * nu +
        140.0 * @core_math.pow(nu, 2.0) +
        20.0 * @core_math.pow(nu, 3.0) +
        @core_math.pow(nu, 4.0)
      ) +
      nu *
      (
        384.0 +
        400.0 * nu +
        140.0 * @core_math.pow(nu, 2.0) +
        20.0 * @core_math.pow(nu, 3.0) +
        @core_math.pow(nu, 4.0)
      )
    6 =>
      @core_math.pow(lambda, 6.0) +
      6.0 * @core_math.pow(lambda, 5.0) * (10.0 + nu) +
      15.0 *
      @core_math.pow(lambda, 4.0) *
      (80.0 + 18.0 * nu + @core_math.pow(nu, 2.0)) +
      20.0 *
      @core_math.pow(lambda, 3.0) *
      (
        480.0 +
        188.0 * nu +
        24.0 * @core_math.pow(nu, 2.0) +
        @core_math.pow(nu, 3.0)
      ) +
      15.0 *
      @core_math.pow(lambda, 2.0) *
      (
        1920.0 +
        1232.0 * nu +
        284.0 * @core_math.pow(nu, 2.0) +
        28.0 * @core_math.pow(nu, 3.0) +
        @core_math.pow(nu, 4.0)
      ) +
      6.0 *
      lambda *
      (
        3840.0 +
        4384.0 * nu +
        1800.0 * @core_math.pow(nu, 2.0) +
        340.0 * @core_math.pow(nu, 3.0) +
        30.0 * @core_math.pow(nu, 4.0) +
        @core_math.pow(nu, 5.0)
      ) +
      nu *
      (
        3840.0 +
        4384.0 * nu +
        1800.0 * @core_math.pow(nu, 2.0) +
        340.0 * @core_math.pow(nu, 3.0) +
        30.0 * @core_math.pow(nu, 4.0) +
        @core_math.pow(nu, 5.0)
      )
    7 =>
      @core_math.pow(lambda, 7.0) +
      7.0 * @core_math.pow(lambda, 6.0) * (12.0 + nu) +
      21.0 *
      @core_math.pow(lambda, 5.0) *
      (120.0 + 22.0 * nu + @core_math.pow(nu, 2.0)) +
      35.0 *
      @core_math.pow(lambda, 4.0) *
      (
        960.0 +
        296.0 * nu +
        30.0 * @core_math.pow(nu, 2.0) +
        @core_math.pow(nu, 3.0)
      ) +
      35.0 *
      @core_math.pow(lambda, 3.0) *
      (
        5760.0 +
        2736.0 * nu +
        476.0 * @core_math.pow(nu, 2.0) +
        36.0 * @core_math.pow(nu, 3.0) +
        @core_math.pow(nu, 4.0)
      ) +
      21.0 *
      @core_math.pow(lambda, 2.0) *
      (
        23040.0 +
        16704.0 * nu +
        4640.0 * @core_math.pow(nu, 2.0) +
        620.0 * @core_math.pow(nu, 3.0) +
        40.0 * @core_math.pow(nu, 4.0) +
        @core_math.pow(nu, 5.0)
      ) +
      7.0 *
      lambda *
      (
        46080.0 +
        56448.0 * nu +
        25984.0 * @core_math.pow(nu, 2.0) +
        5880.0 * @core_math.pow(nu, 3.0) +
        700.0 * @core_math.pow(nu, 4.0) +
        42.0 * @core_math.pow(nu, 5.0) +
        @core_math.pow(nu, 6.0)
      ) +
      nu *
      (
        46080.0 +
        56448.0 * nu +
        25984.0 * @core_math.pow(nu, 2.0) +
        5880.0 * @core_math.pow(nu, 3.0) +
        700.0 * @core_math.pow(nu, 4.0) +
        42.0 * @core_math.pow(nu, 5.0) +
        @core_math.pow(nu, 6.0)
      )
    8 =>
      @core_math.pow(lambda, 8.0) +
      8.0 * @core_math.pow(lambda, 7.0) * (14.0 + nu) +
      28.0 *
      @core_math.pow(lambda, 6.0) *
      (168.0 + 26.0 * nu + @core_math.pow(nu, 2.0)) +
      56.0 *
      @core_math.pow(lambda, 5.0) *
      (
        1680.0 +
        428.0 * nu +
        36.0 * @core_math.pow(nu, 2.0) +
        @core_math.pow(nu, 3.0)
      ) +
      70.0 *
      @core_math.pow(lambda, 4.0) *
      (
        13440.0 +
        5104.0 * nu +
        716.0 * @core_math.pow(nu, 2.0) +
        44.0 * @core_math.pow(nu, 3.0) +
        @core_math.pow(nu, 4.0)
      ) +
      56.0 *
      @core_math.pow(lambda, 3.0) *
      (
        80640.0 +
        44064.0 * nu +
        9400.0 * @core_math.pow(nu, 2.0) +
        980.0 * @core_math.pow(nu, 3.0) +
        50.0 * @core_math.pow(nu, 4.0) +
        @core_math.pow(nu, 5.0)
      ) +
      28.0 *
      @core_math.pow(lambda, 2.0) *
      (
        322560.0 +
        256896.0 * nu +
        81664.0 * @core_math.pow(nu, 2.0) +
        13320.0 * @core_math.pow(nu, 3.0) +
        1180.0 * @core_math.pow(nu, 4.0) +
        54.0 * @core_math.pow(nu, 5.0) +
        @core_math.pow(nu, 6.0)
      ) +
      8.0 *
      lambda *
      (
        645120.0 +
        836352.0 * nu +
        420224.0 * @core_math.pow(nu, 2.0) +
        108304.0 * @core_math.pow(nu, 3.0) +
        15680.0 * @core_math.pow(nu, 4.0) +
        1288.0 * @core_math.pow(nu, 5.0) +
        56.0 * @core_math.pow(nu, 6.0) +
        @core_math.pow(nu, 7.0)
      ) +
      nu *
      (
        645120.0 +
        836352.0 * nu +
        420224.0 * @core_math.pow(nu, 2.0) +
        108304.0 * @core_math.pow(nu, 3.0) +
        15680.0 * @core_math.pow(nu, 4.0) +
        1288.0 * @core_math.pow(nu, 5.0) +
        56.0 * @core_math.pow(nu, 6.0) +
        @core_math.pow(nu, 7.0)
      )
    9 =>
      @core_math.pow(lambda, 9.0) +
      9.0 * @core_math.pow(lambda, 8.0) * (16.0 + nu) +
      36.0 *
      @core_math.pow(lambda, 7.0) *
      (224.0 + 30.0 * nu + @core_math.pow(nu, 2.0)) +
      84.0 *
      @core_math.pow(lambda, 6.0) *
      (
        2688.0 +
        584.0 * nu +
        42.0 * @core_math.pow(nu, 2.0) +
        @core_math.pow(nu, 3.0)
      ) +
      126.0 *
      @core_math.pow(lambda, 5.0) *
      (
        26880.0 +
        8528.0 * nu +
        1004.0 * @core_math.pow(nu, 2.0) +
        52.0 * @core_math.pow(nu, 3.0) +
        @core_math.pow(nu, 4.0)
      ) +
      126.0 *
      @core_math.pow(lambda, 4.0) *
      (
        215040.0 +
        95104.0 * nu +
        16560.0 * @core_math.pow(nu, 2.0) +
        1420.0 * @core_math.pow(nu, 3.0) +
        60.0 * @core_math.pow(nu, 4.0) +
        @core_math.pow(nu, 5.0)
      ) +
      84.0 *
      @core_math.pow(lambda, 3.0) *
      (
        1290240.0 +
        785664.0 * nu +
        194464.0 * @core_math.pow(nu, 2.0) +
        25080.0 * @core_math.pow(nu, 3.0) +
        1780.0 * @core_math.pow(nu, 4.0) +
        66.0 * @core_math.pow(nu, 5.0) +
        @core_math.pow(nu, 6.0)
      ) +
      36.0 *
      @core_math.pow(lambda, 2.0) *
      (
        5160960.0 +
        4432896.0 * nu +
        1563520.0 * @core_math.pow(nu, 2.0) +
        294784.0 * @core_math.pow(nu, 3.0) +
        32200.0 * @core_math.pow(nu, 4.0) +
        2044.0 * @core_math.pow(nu, 5.0) +
        70.0 * @core_math.pow(nu, 6.0) +
        @core_math.pow(nu, 7.0)
      ) +
      9.0 *
      lambda *
      (
        10321920.0 +
        14026752.0 * nu +
        7559936.0 * @core_math.pow(nu, 2.0) +
        2153088.0 * @core_math.pow(nu, 3.0) +
        359184.0 * @core_math.pow(nu, 4.0) +
        36288.0 * @core_math.pow(nu, 5.0) +
        2184.0 * @core_math.pow(nu, 6.0) +
        72.0 * @core_math.pow(nu, 7.0) +
        @core_math.pow(nu, 8.0)
      ) +
      nu *
      (
        10321920.0 +
        14026752.0 * nu +
        7559936.0 * @core_math.pow(nu, 2.0) +
        2153088.0 * @core_math.pow(nu, 3.0) +
        359184.0 * @core_math.pow(nu, 4.0) +
        36288.0 * @core_math.pow(nu, 5.0) +
        2184.0 * @core_math.pow(nu, 6.0) +
        72.0 * @core_math.pow(nu, 7.0) +
        @core_math.pow(nu, 8.0)
      )
    10 =>
      @core_math.pow(lambda, 10.0) +
      10.0 * @core_math.pow(lambda, 9.0) * (18.0 + nu) +
      45.0 *
      @core_math.pow(lambda, 8.0) *
      (288.0 + 34.0 * nu + @core_math.pow(nu, 2.0)) +
      120.0 *
      @core_math.pow(lambda, 7.0) *
      (
        4032.0 +
        764.0 * nu +
        48.0 * @core_math.pow(nu, 2.0) +
        @core_math.pow(nu, 3.0)
      ) +
      210.0 *
      @core_math.pow(lambda, 6.0) *
      (
        48384.0 +
        13200.0 * nu +
        1340.0 * @core_math.pow(nu, 2.0) +
        60.0 * @core_math.pow(nu, 3.0) +
        @core_math.pow(nu, 4.0)
      ) +
      252.0 *
      @core_math.pow(lambda, 5.0) *
      (
        483840.0 +
        180384.0 * nu +
        26600.0 * @core_math.pow(nu, 2.0) +
        1940.0 * @core_math.pow(nu, 3.0) +
        70.0 * @core_math.pow(nu, 4.0) +
        @core_math.pow(nu, 5.0)
      ) +
      210.0 *
      @core_math.pow(lambda, 4.0) *
      (
        3870720.0 +
        1926912.0 * nu +
        393184.0 * @core_math.pow(nu, 2.0) +
        42120.0 * @core_math.pow(nu, 3.0) +
        2500.0 * @core_math.pow(nu, 4.0) +
        78.0 * @core_math.pow(nu, 5.0) +
        @core_math.pow(nu, 6.0)
      ) +
      120.0 *
      @core_math.pow(lambda, 3.0) *
      (
        23224320.0 +
        15432192.0 * nu +
        4286016.0 * @core_math.pow(nu, 2.0) +
        645904.0 * @core_math.pow(nu, 3.0) +
        57120.0 * @core_math.pow(nu, 4.0) +
        2968.0 * @core_math.pow(nu, 5.0) +
        84.0 * @core_math.pow(nu, 6.0) +
        @core_math.pow(nu, 7.0)
      ) +
      45.0 *
      @core_math.pow(lambda, 2.0) *
      (
        92897280.0 +
        84953088.0 * nu +
        32576256.0 * @core_math.pow(nu, 2.0) +
        6869632.0 * @core_math.pow(nu, 3.0) +
        874384.0 * @core_math.pow(nu, 4.0) +
        68992.0 * @core_math.pow(nu, 5.0) +
        3304.0 * @core_math.pow(nu, 6.0) +
        88.0 * @core_math.pow(nu, 7.0) +
        @core_math.pow(nu, 8.0)
      ) +
      10.0 *
      lambda *
      (
        185794560.0 +
        262803456.0 * nu +
        150105600.0 * @core_math.pow(nu, 2.0) +
        46315520.0 * @core_math.pow(nu, 3.0) +
        8618400.0 * @core_math.pow(nu, 4.0) +
        1012368.0 * @core_math.pow(nu, 5.0) +
        75600.0 * @core_math.pow(nu, 6.0) +
        3480.0 * @core_math.pow(nu, 7.0) +
        90.0 * @core_math.pow(nu, 8.0) +
        @core_math.pow(nu, 9.0)
      ) +
      nu *
      (
        185794560.0 +
        262803456.0 * nu +
        150105600.0 * @core_math.pow(nu, 2.0) +
        46315520.0 * @core_math.pow(nu, 3.0) +
        8618400.0 * @core_math.pow(nu, 4.0) +
        1012368.0 * @core_math.pow(nu, 5.0) +
        75600.0 * @core_math.pow(nu, 6.0) +
        3480.0 * @core_math.pow(nu, 7.0) +
        90.0 * @core_math.pow(nu, 8.0) +
        @core_math.pow(nu, 9.0)
      )
    11 =>
      @core_math.pow(lambda, 11.0) +
      11.0 * @core_math.pow(lambda, 10.0) * (20.0 + nu) +
      55.0 *
      @core_math.pow(lambda, 9.0) *
      (360.0 + 38.0 * nu + @core_math.pow(nu, 2.0)) +
      165.0 *
      @core_math.pow(lambda, 8.0) *
      (
        5760.0 +
        968.0 * nu +
        54.0 * @core_math.pow(nu, 2.0) +
        @core_math.pow(nu, 3.0)
      ) +
      330.0 *
      @core_math.pow(lambda, 7.0) *
      (
        80640.0 +
        19312.0 * nu +
        1724.0 * @core_math.pow(nu, 2.0) +
        68.0 * @core_math.pow(nu, 3.0) +
        @core_math.pow(nu, 4.0)
      ) +
      462.0 *
      @core_math.pow(lambda, 6.0) *
      (
        967680.0 +
        312384.0 * nu +
        40000.0 * @core_math.pow(nu, 2.0) +
        2540.0 * @core_math.pow(nu, 3.0) +
        80.0 * @core_math.pow(nu, 4.0) +
        @core_math.pow(nu, 5.0)
      ) +
      462.0 *
      @core_math.pow(lambda, 5.0) *
      (
        9676800.0 +
        4091520.0 * nu +
        712384.0 * @core_math.pow(nu, 2.0) +
        65400.0 * @core_math.pow(nu, 3.0) +
        3340.0 * @core_math.pow(nu, 4.0) +
        90.0 * @core_math.pow(nu, 5.0) +
        @core_math.pow(nu, 6.0)
      ) +
      330.0 *
      @core_math.pow(lambda, 4.0) *
      (
        77414400.0 +
        42408960.0 * nu +
        9790592.0 * @core_math.pow(nu, 2.0) +
        1235584.0 * @core_math.pow(nu, 3.0) +
        92120.0 * @core_math.pow(nu, 4.0) +
        4060.0 * @core_math.pow(nu, 5.0) +
        98.0 * @core_math.pow(nu, 6.0) +
        @core_math.pow(nu, 7.0)
      ) +
      165.0 *
      @core_math.pow(lambda, 3.0) *
      (
        464486400.0 +
        331868160.0 * nu +
        101152512.0 * @core_math.pow(nu, 2.0) +
        17204096.0 * @core_math.pow(nu, 3.0) +
        1788304.0 * @core_math.pow(nu, 4.0) +
        116480.0 * @core_math.pow(nu, 5.0) +
        4648.0 * @core_math.pow(nu, 6.0) +
        104.0 * @core_math.pow(nu, 7.0) +
        @core_math.pow(nu, 8.0)
      ) +
      55.0 *
      @core_math.pow(lambda, 2.0) *
      (
        1857945600.0 +
        1791959040.0 * nu +
        736478208.0 * @core_math.pow(nu, 2.0) +
        169968896.0 * @core_math.pow(nu, 3.0) +
        24357312.0 * @core_math.pow(nu, 4.0) +
        2254224.0 * @core_math.pow(nu, 5.0) +
        135072.0 * @core_math.pow(nu, 6.0) +
        5064.0 * @core_math.pow(nu, 7.0) +
        108.0 * @core_math.pow(nu, 8.0) +
        @core_math.pow(nu, 9.0)
      ) +
      11.0 *
      lambda *
      (
        3715891200.0 +
        5441863680.0 * nu +
        3264915456.0 * @core_math.pow(nu, 2.0) +
        1076416000.0 * @core_math.pow(nu, 3.0) +
        218683520.0 * @core_math.pow(nu, 4.0) +
        28865760.0 * @core_math.pow(nu, 5.0) +
        2524368.0 * @core_math.pow(nu, 6.0) +
        145200.0 * @core_math.pow(nu, 7.0) +
        5280.0 * @core_math.pow(nu, 8.0) +
        110.0 * @core_math.pow(nu, 9.0) +
        @core_math.pow(nu, 10.0)
      ) +
      nu *
      (
        3715891200.0 +
        5441863680.0 * nu +
        3264915456.0 * @core_math.pow(nu, 2.0) +
        1076416000.0 * @core_math.pow(nu, 3.0) +
        218683520.0 * @core_math.pow(nu, 4.0) +
        28865760.0 * @core_math.pow(nu, 5.0) +
        2524368.0 * @core_math.pow(nu, 6.0) +
        145200.0 * @core_math.pow(nu, 7.0) +
        5280.0 * @core_math.pow(nu, 8.0) +
        110.0 * @core_math.pow(nu, 9.0) +
        @core_math.pow(nu, 10.0)
      )
    12 =>
      @core_math.pow(lambda, 12.0) +
      12.0 * @core_math.pow(lambda, 11.0) * (22.0 + nu) +
      66.0 *
      @core_math.pow(lambda, 10.0) *
      (440.0 + 42.0 * nu + @core_math.pow(nu, 2.0)) +
      220.0 *
      @core_math.pow(lambda, 9.0) *
      (
        7920.0 +
        1196.0 * nu +
        60.0 * @core_math.pow(nu, 2.0) +
        @core_math.pow(nu, 3.0)
      ) +
      495.0 *
      @core_math.pow(lambda, 8.0) *
      (
        126720.0 +
        27056.0 * nu +
        2156.0 * @core_math.pow(nu, 2.0) +
        76.0 * @core_math.pow(nu, 3.0) +
        @core_math.pow(nu, 4.0)
      ) +
      792.0 *
      @core_math.pow(lambda, 7.0) *
      (
        1774080.0 +
        505504.0 * nu +
        57240.0 * @core_math.pow(nu, 2.0) +
        3220.0 * @core_math.pow(nu, 3.0) +
        90.0 * @core_math.pow(nu, 4.0) +
        @core_math.pow(nu, 5.0)
      ) +
      924.0 *
      @core_math.pow(lambda, 6.0) *
      (
        21288960.0 +
        7840128.0 * nu +
        1192384.0 * @core_math.pow(nu, 2.0) +
        95880.0 * @core_math.pow(nu, 3.0) +
        4300.0 * @core_math.pow(nu, 4.0) +
        102.0 * @core_math.pow(nu, 5.0) +
        @core_math.pow(nu, 6.0)
      ) +
      792.0 *
      @core_math.pow(lambda, 5.0) *
      (
        212889600.0 +
        99690240.0 * nu +
        19763968.0 * @core_math.pow(nu, 2.0) +
        2151184.0 * @core_math.pow(nu, 3.0) +
        138880.0 * @core_math.pow(nu, 4.0) +
        5320.0 * @core_math.pow(nu, 5.0) +
        112.0 * @core_math.pow(nu, 6.0) +
        @core_math.pow(nu, 7.0)
      ) +
      495.0 *
      @core_math.pow(lambda, 4.0) *
      (
        1703116800.0 +
        1010411520.0 * nu +
        257801984.0 * @core_math.pow(nu, 2.0) +
        36973440.0 * @core_math.pow(nu, 3.0) +
        3262224.0 * @core_math.pow(nu, 4.0) +
        181440.0 * @core_math.pow(nu, 5.0) +
        6216.0 * @core_math.pow(nu, 6.0) +
        120.0 * @core_math.pow(nu, 7.0) +
        @core_math.pow(nu, 8.0)
      ) +
      220.0 *
      @core_math.pow(lambda, 3.0) *
      (
        10218700800.0 +
        7765585920.0 * nu +
        2557223424.0 * @core_math.pow(nu, 2.0) +
        479642624.0 * @core_math.pow(nu, 3.0) +
        56546784.0 * @core_math.pow(nu, 4.0) +
        4350864.0 * @core_math.pow(nu, 5.0) +
        218736.0 * @core_math.pow(nu, 6.0) +
        6936.0 * @core_math.pow(nu, 7.0) +
        126.0 * @core_math.pow(nu, 8.0) +
        @core_math.pow(nu, 9.0)
      ) +
      66.0 *
      @core_math.pow(lambda, 2.0) *
      (
        40874803200.0 +
        41281044480.0 * nu +
        17994479616.0 * @core_math.pow(nu, 2.0) +
        4475793920.0 * @core_math.pow(nu, 3.0) +
        705829760.0 * @core_math.pow(nu, 4.0) +
        73950240.0 * @core_math.pow(nu, 5.0) +
        5225808.0 * @core_math.pow(nu, 6.0) +
        246480.0 * @core_math.pow(nu, 7.0) +
        7440.0 * @core_math.pow(nu, 8.0) +
        130.0 * @core_math.pow(nu, 9.0) +
        @core_math.pow(nu, 10.0)
      ) +
      12.0 *
      lambda *
      (
        81749606400.0 +
        123436892160.0 * nu +
        77270003712.0 * @core_math.pow(nu, 2.0) +
        26946067456.0 * @core_math.pow(nu, 3.0) +
        5887453440.0 * @core_math.pow(nu, 4.0) +
        853730240.0 * @core_math.pow(nu, 5.0) +
        84401856.0 * @core_math.pow(nu, 6.0) +
        5718768.0 * @core_math.pow(nu, 7.0) +
        261360.0 * @core_math.pow(nu, 8.0) +
        7700.0 * @core_math.pow(nu, 9.0) +
        132.0 * @core_math.pow(nu, 10.0) +
        @core_math.pow(nu, 11.0)
      ) +
      nu *
      (
        81749606400.0 +
        123436892160.0 * nu +
        77270003712.0 * @core_math.pow(nu, 2.0) +
        26946067456.0 * @core_math.pow(nu, 3.0) +
        5887453440.0 * @core_math.pow(nu, 4.0) +
        853730240.0 * @core_math.pow(nu, 5.0) +
        84401856.0 * @core_math.pow(nu, 6.0) +
        5718768.0 * @core_math.pow(nu, 7.0) +
        261360.0 * @core_math.pow(nu, 8.0) +
        7700.0 * @core_math.pow(nu, 9.0) +
        132.0 * @core_math.pow(nu, 10.0) +
        @core_math.pow(nu, 11.0)
      )
    13 =>
      @core_math.pow(lambda, 13.0) +
      13.0 * @core_math.pow(lambda, 12.0) * (24.0 + nu) +
      78.0 *
      @core_math.pow(lambda, 11.0) *
      (528.0 + 46.0 * nu + @core_math.pow(nu, 2.0)) +
      286.0 *
      @core_math.pow(lambda, 10.0) *
      (
        10560.0 +
        1448.0 * nu +
        66.0 * @core_math.pow(nu, 2.0) +
        @core_math.pow(nu, 3.0)
      ) +
      715.0 *
      @core_math.pow(lambda, 9.0) *
      (
        190080.0 +
        36624.0 * nu +
        2636.0 * @core_math.pow(nu, 2.0) +
        84.0 * @core_math.pow(nu, 3.0) +
        @core_math.pow(nu, 4.0)
      ) +
      1287.0 *
      @core_math.pow(lambda, 8.0) *
      (
        3041280.0 +
        776064.0 * nu +
        78800.0 * @core_math.pow(nu, 2.0) +
        3980.0 * @core_math.pow(nu, 3.0) +
        100.0 * @core_math.pow(nu, 4.0) +
        @core_math.pow(nu, 5.0)
      ) +
      1716.0 *
      @core_math.pow(lambda, 7.0) *
      (
        42577920.0 +
        13906176.0 * nu +
        1879264.0 * @core_math.pow(nu, 2.0) +
        134520.0 * @core_math.pow(nu, 3.0) +
        5380.0 * @core_math.pow(nu, 4.0) +
        114.0 * @core_math.pow(nu, 5.0) +
        @core_math.pow(nu, 6.0)
      ) +
      1716.0 *
      @core_math.pow(lambda, 6.0) *
      (
        510935040.0 +
        209452032.0 * nu +
        36457344.0 * @core_math.pow(nu, 2.0) +
        3493504.0 * @core_math.pow(nu, 3.0) +
        199080.0 * @core_math.pow(nu, 4.0) +
        6748.0 * @core_math.pow(nu, 5.0) +
        126.0 * @core_math.pow(nu, 6.0) +
        @core_math.pow(nu, 7.0)
      ) +
      1287.0 *
      @core_math.pow(lambda, 5.0) *
      (
        5109350400.0 +
        2605455360.0 * nu +
        574025472.0 * @core_math.pow(nu, 2.0) +
        71392384.0 * @core_math.pow(nu, 3.0) +
        5484304.0 * @core_math.pow(nu, 4.0) +
        266560.0 * @core_math.pow(nu, 5.0) +
        8008.0 * @core_math.pow(nu, 6.0) +
        136.0 * @core_math.pow(nu, 7.0) +
        @core_math.pow(nu, 8.0)
      ) +
      715.0 *
      @core_math.pow(lambda, 4.0) *
      (
        40874803200.0 +
        25952993280.0 * nu +
        7197659136.0 * @core_math.pow(nu, 2.0) +
        1145164544.0 * @core_math.pow(nu, 3.0) +
        115266816.0 * @core_math.pow(nu, 4.0) +
        7616784.0 * @core_math.pow(nu, 5.0) +
        330624.0 * @core_math.pow(nu, 6.0) +
        9096.0 * @core_math.pow(nu, 7.0) +
        144.0 * @core_math.pow(nu, 8.0) +
        @core_math.pow(nu, 9.0)
      ) +
      286.0 *
      @core_math.pow(lambda, 3.0) *
      (
        245248819200.0 +
        196592762880.0 * nu +
        69138948096.0 * @core_math.pow(nu, 2.0) +
        14068646400.0 * @core_math.pow(nu, 3.0) +
        1836765440.0 * @core_math.pow(nu, 4.0) +
        160967520.0 * @core_math.pow(nu, 5.0) +
        9600528.0 * @core_math.pow(nu, 6.0) +
        385200.0 * @core_math.pow(nu, 7.0) +
        9960.0 * @core_math.pow(nu, 8.0) +
        150.0 * @core_math.pow(nu, 9.0) +
        @core_math.pow(nu, 10.0)
      ) +
      78.0 *
      @core_math.pow(lambda, 2.0) *
      (
        980995276800.0 +
        1031619870720.0 * nu +
        473148555264.0 * @core_math.pow(nu, 2.0) +
        125413533696.0 * @core_math.pow(nu, 3.0) +
        21415708160.0 * @core_math.pow(nu, 4.0) +
        2480635520.0 * @core_math.pow(nu, 5.0) +
        199369632.0 * @core_math.pow(nu, 6.0) +
        11141328.0 * @core_math.pow(nu, 7.0) +
        425040.0 * @core_math.pow(nu, 8.0) +
        10560.0 * @core_math.pow(nu, 9.0) +
        154.0 * @core_math.pow(nu, 10.0) +
        @core_math.pow(nu, 11.0)
      ) +
      13.0 *
      lambda *
      (
        1961990553600.0 +
        3044235018240.0 * nu +
        1977916981248.0 * @core_math.pow(nu, 2.0) +
        723975622656.0 * @core_math.pow(nu, 3.0) +
        168244950016.0 * @core_math.pow(nu, 4.0) +
        26376979200.0 * @core_math.pow(nu, 5.0) +
        2879374784.0 * @core_math.pow(nu, 6.0) +
        221652288.0 * @core_math.pow(nu, 7.0) +
        11991408.0 * @core_math.pow(nu, 8.0) +
        446160.0 * @core_math.pow(nu, 9.0) +
        10868.0 * @core_math.pow(nu, 10.0) +
        156.0 * @core_math.pow(nu, 11.0) +
        @core_math.pow(nu, 12.0)
      ) +
      nu *
      (
        1961990553600.0 +
        3044235018240.0 * nu +
        1977916981248.0 * @core_math.pow(nu, 2.0) +
        723975622656.0 * @core_math.pow(nu, 3.0) +
        168244950016.0 * @core_math.pow(nu, 4.0) +
        26376979200.0 * @core_math.pow(nu, 5.0) +
        2879374784.0 * @core_math.pow(nu, 6.0) +
        221652288.0 * @core_math.pow(nu, 7.0) +
        11991408.0 * @core_math.pow(nu, 8.0) +
        446160.0 * @core_math.pow(nu, 9.0) +
        10868.0 * @core_math.pow(nu, 10.0) +
        156.0 * @core_math.pow(nu, 11.0) +
        @core_math.pow(nu, 12.0)
      )
    14 =>
      @core_math.pow(lambda, 14.0) +
      14.0 * @core_math.pow(lambda, 13.0) * (26.0 + nu) +
      91.0 *
      @core_math.pow(lambda, 12.0) *
      (624.0 + 50.0 * nu + @core_math.pow(nu, 2.0)) +
      364.0 *
      @core_math.pow(lambda, 11.0) *
      (
        13728.0 +
        1724.0 * nu +
        72.0 * @core_math.pow(nu, 2.0) +
        @core_math.pow(nu, 3.0)
      ) +
      1001.0 *
      @core_math.pow(lambda, 10.0) *
      (
        274560.0 +
        48208.0 * nu +
        3164.0 * @core_math.pow(nu, 2.0) +
        92.0 * @core_math.pow(nu, 3.0) +
        @core_math.pow(nu, 4.0)
      ) +
      2002.0 *
      @core_math.pow(lambda, 9.0) *
      (
        4942080.0 +
        1142304.0 * nu +
        105160.0 * @core_math.pow(nu, 2.0) +
        4820.0 * @core_math.pow(nu, 3.0) +
        110.0 * @core_math.pow(nu, 4.0) +
        @core_math.pow(nu, 5.0)
      ) +
      3003.0 *
      @core_math.pow(lambda, 8.0) *
      (
        79073280.0 +
        23218944.0 * nu +
        2824864.0 * @core_math.pow(nu, 2.0) +
        182280.0 * @core_math.pow(nu, 3.0) +
        6580.0 * @core_math.pow(nu, 4.0) +
        126.0 * @core_math.pow(nu, 5.0) +
        @core_math.pow(nu, 6.0)
      ) +
      3432.0 *
      @core_math.pow(lambda, 7.0) *
      (
        1107025920.0 +
        404138496.0 * nu +
        62767040.0 * @core_math.pow(nu, 2.0) +
        5376784.0 * @core_math.pow(nu, 3.0) +
        274400.0 * @core_math.pow(nu, 4.0) +
        8344.0 * @core_math.pow(nu, 5.0) +
        140.0 * @core_math.pow(nu, 6.0) +
        @core_math.pow(nu, 7.0)
      ) +
      3003.0 *
      @core_math.pow(lambda, 6.0) *
      (
        13284311040.0 +
        5956687872.0 * nu +
        1157342976.0 * @core_math.pow(nu, 2.0) +
        127288448.0 * @core_math.pow(nu, 3.0) +
        8669584.0 * @core_math.pow(nu, 4.0) +
        374528.0 * @core_math.pow(nu, 5.0) +
        10024.0 * @core_math.pow(nu, 6.0) +
        152.0 * @core_math.pow(nu, 7.0) +
        @core_math.pow(nu, 8.0)
      ) +
      2002.0 *
      @core_math.pow(lambda, 5.0) *
      (
        132843110400.0 +
        72851189760.0 * nu +
        17530117632.0 * @core_math.pow(nu, 2.0) +
        2430227456.0 * @core_math.pow(nu, 3.0) +
        213984288.0 * @core_math.pow(nu, 4.0) +
        12414864.0 * @core_math.pow(nu, 5.0) +
        474768.0 * @core_math.pow(nu, 6.0) +
        11544.0 * @core_math.pow(nu, 7.0) +
        162.0 * @core_math.pow(nu, 8.0) +
        @core_math.pow(nu, 9.0)
      ) +
      1001.0 *
      @core_math.pow(lambda, 4.0) *
      (
        1062744883200.0 +
        715652628480.0 * nu +
        213092130816.0 * @core_math.pow(nu, 2.0) +
        36971937280.0 * @core_math.pow(nu, 3.0) +
        4142101760.0 * @core_math.pow(nu, 4.0) +
        313303200.0 * @core_math.pow(nu, 5.0) +
        16213008.0 * @core_math.pow(nu, 6.0) +
        567120.0 * @core_math.pow(nu, 7.0) +
        12840.0 * @core_math.pow(nu, 8.0) +
        170.0 * @core_math.pow(nu, 9.0) +
        @core_math.pow(nu, 10.0)
      ) +
      364.0 *
      @core_math.pow(lambda, 3.0) *
      (
        6376469299200.0 +
        5356660654080.0 * nu +
        1994205413376.0 * @core_math.pow(nu, 2.0) +
        434923754496.0 * @core_math.pow(nu, 3.0) +
        61824547840.0 * @core_math.pow(nu, 4.0) +
        6021920960.0 * @core_math.pow(nu, 5.0) +
        410581248.0 * @core_math.pow(nu, 6.0) +
        19615728.0 * @core_math.pow(nu, 7.0) +
        644160.0 * @core_math.pow(nu, 8.0) +
        13860.0 * @core_math.pow(nu, 9.0) +
        176.0 * @core_math.pow(nu, 10.0) +
        @core_math.pow(nu, 11.0)
      ) +
      91.0 *
      @core_math.pow(lambda, 2.0) *
      (
        25505877196800.0 +
        27803111915520.0 * nu +
        13333482307584.0 * @core_math.pow(nu, 2.0) +
        3733900431360.0 * @core_math.pow(nu, 3.0) +
        682221945856.0 * @core_math.pow(nu, 4.0) +
        85912231680.0 * @core_math.pow(nu, 5.0) +
        7664245952.0 * @core_math.pow(nu, 6.0) +
        489044160.0 * @core_math.pow(nu, 7.0) +
        22192368.0 * @core_math.pow(nu, 8.0) +
        699600.0 * @core_math.pow(nu, 9.0) +
        14564.0 * @core_math.pow(nu, 10.0) +
        180.0 * @core_math.pow(nu, 11.0) +
        @core_math.pow(nu, 12.0)
      ) +
      14.0 *
      lambda *
      (
        51011754393600.0 +
        81112101027840.0 * nu +
        54470076530688.0 * @core_math.pow(nu, 2.0) +
        20801283170304.0 * @core_math.pow(nu, 3.0) +
        5098344323072.0 * @core_math.pow(nu, 4.0) +
        854046409216.0 * @core_math.pow(nu, 5.0) +
        101240723584.0 * @core_math.pow(nu, 6.0) +
        8642334272.0 * @core_math.pow(nu, 7.0) +
        533428896.0 * @core_math.pow(nu, 8.0) +
        23591568.0 * @core_math.pow(nu, 9.0) +
        728728.0 * @core_math.pow(nu, 10.0) +
        14924.0 * @core_math.pow(nu, 11.0) +
        182.0 * @core_math.pow(nu, 12.0) +
        @core_math.pow(nu, 13.0)
      ) +
      nu *
      (
        51011754393600.0 +
        81112101027840.0 * nu +
        54470076530688.0 * @core_math.pow(nu, 2.0) +
        20801283170304.0 * @core_math.pow(nu, 3.0) +
        5098344323072.0 * @core_math.pow(nu, 4.0) +
        854046409216.0 * @core_math.pow(nu, 5.0) +
        101240723584.0 * @core_math.pow(nu, 6.0) +
        8642334272.0 * @core_math.pow(nu, 7.0) +
        533428896.0 * @core_math.pow(nu, 8.0) +
        23591568.0 * @core_math.pow(nu, 9.0) +
        728728.0 * @core_math.pow(nu, 10.0) +
        14924.0 * @core_math.pow(nu, 11.0) +
        182.0 * @core_math.pow(nu, 12.0) +
        @core_math.pow(nu, 13.0)
      )
    15 =>
      @core_math.pow(lambda, 15.0) +
      15.0 * @core_math.pow(lambda, 14.0) * (28.0 + nu) +
      105.0 *
      @core_math.pow(lambda, 13.0) *
      (728.0 + 54.0 * nu + @core_math.pow(nu, 2.0)) +
      455.0 *
      @core_math.pow(lambda, 12.0) *
      (
        17472.0 +
        2024.0 * nu +
        78.0 * @core_math.pow(nu, 2.0) +
        @core_math.pow(nu, 3.0)
      ) +
      1365.0 *
      @core_math.pow(lambda, 11.0) *
      (
        384384.0 +
        62000.0 * nu +
        3740.0 * @core_math.pow(nu, 2.0) +
        100.0 * @core_math.pow(nu, 3.0) +
        @core_math.pow(nu, 4.0)
      ) +
      3003.0 *
      @core_math.pow(lambda, 10.0) *
      (
        7687680.0 +
        1624384.0 * nu +
        136800.0 * @core_math.pow(nu, 2.0) +
        5740.0 * @core_math.pow(nu, 3.0) +
        120.0 * @core_math.pow(nu, 4.0) +
        @core_math.pow(nu, 5.0)
      ) +
      5005.0 *
      @core_math.pow(lambda, 9.0) *
      (
        138378240.0 +
        36926592.0 * nu +
        4086784.0 * @core_math.pow(nu, 2.0) +
        240120.0 * @core_math.pow(nu, 3.0) +
        7900.0 * @core_math.pow(nu, 4.0) +
        138.0 * @core_math.pow(nu, 5.0) +
        @core_math.pow(nu, 6.0)
      ) +
      6435.0 *
      @core_math.pow(lambda, 8.0) *
      (
        2214051840.0 +
        729203712.0 * nu +
        102315136.0 * @core_math.pow(nu, 2.0) +
        7928704.0 * @core_math.pow(nu, 3.0) +
        366520.0 * @core_math.pow(nu, 4.0) +
        10108.0 * @core_math.pow(nu, 5.0) +
        154.0 * @core_math.pow(nu, 6.0) +
        @core_math.pow(nu, 7.0)
      ) +
      6435.0 *
      @core_math.pow(lambda, 7.0) *
      (
        30996725760.0 +
        12422903808.0 * nu +
        2161615616.0 * @core_math.pow(nu, 2.0) +
        213316992.0 * @core_math.pow(nu, 3.0) +
        13059984.0 * @core_math.pow(nu, 4.0) +
        508032.0 * @core_math.pow(nu, 5.0) +
        12264.0 * @core_math.pow(nu, 6.0) +
        168.0 * @core_math.pow(nu, 7.0) +
        @core_math.pow(nu, 8.0)
      ) +
      5005.0 *
      @core_math.pow(lambda, 6.0) *
      (
        371960709120.0 +
        180071571456.0 * nu +
        38362291200.0 * @core_math.pow(nu, 2.0) +
        4721419520.0 * @core_math.pow(nu, 3.0) +
        370036800.0 * @core_math.pow(nu, 4.0) +
        19156368.0 * @core_math.pow(nu, 5.0) +
        655200.0 * @core_math.pow(nu, 6.0) +
        14280.0 * @core_math.pow(nu, 7.0) +
        180.0 * @core_math.pow(nu, 8.0) +
        @core_math.pow(nu, 9.0)
      ) +
      3003.0 *
      @core_math.pow(lambda, 5.0) *
      (
        3719607091200.0 +
        2172676423680.0 * nu +
        563694483456.0 * @core_math.pow(nu, 2.0) +
        85576486400.0 * @core_math.pow(nu, 3.0) +
        8421787520.0 * @core_math.pow(nu, 4.0) +
        561600480.0 * @core_math.pow(nu, 5.0) +
        25708368.0 * @core_math.pow(nu, 6.0) +
        798000.0 * @core_math.pow(nu, 7.0) +
        16080.0 * @core_math.pow(nu, 8.0) +
        190.0 * @core_math.pow(nu, 9.0) +
        @core_math.pow(nu, 10.0)
      ) +
      1365.0 *
      @core_math.pow(lambda, 4.0) *
      (
        29756856729600.0 +
        21101018480640.0 * nu +
        6682232291328.0 * @core_math.pow(nu, 2.0) +
        1248306374656.0 * @core_math.pow(nu, 3.0) +
        152950786560.0 * @core_math.pow(nu, 4.0) +
        12914591360.0 * @core_math.pow(nu, 5.0) +
        767267424.0 * @core_math.pow(nu, 6.0) +
        32092368.0 * @core_math.pow(nu, 7.0) +
        926640.0 * @core_math.pow(nu, 8.0) +
        17600.0 * @core_math.pow(nu, 9.0) +
        198.0 * @core_math.pow(nu, 10.0) +
        @core_math.pow(nu, 11.0)
      ) +
      455.0 *
      @core_math.pow(lambda, 3.0) *
      (
        178541140377600.0 +
        156362967613440.0 * nu +
        61194412228608.0 * @core_math.pow(nu, 2.0) +
        14172070539264.0 * @core_math.pow(nu, 3.0) +
        2166011094016.0 * @core_math.pow(nu, 4.0) +
        230438334720.0 * @core_math.pow(nu, 5.0) +
        17518195904.0 * @core_math.pow(nu, 6.0) +
        959821632.0 * @core_math.pow(nu, 7.0) +
        37652208.0 * @core_math.pow(nu, 8.0) +
        1032240.0 * @core_math.pow(nu, 9.0) +
        18788.0 * @core_math.pow(nu, 10.0) +
        204.0 * @core_math.pow(nu, 11.0) +
        @core_math.pow(nu, 12.0)
      ) +
      105.0 *
      @core_math.pow(lambda, 2.0) *
      (
        714164561510400.0 +
        803993010831360.0 * nu +
        401140616527872.0 * @core_math.pow(nu, 2.0) +
        117882694385664.0 * @core_math.pow(nu, 3.0) +
        22836114915328.0 * @core_math.pow(nu, 4.0) +
        3087764432896.0 * @core_math.pow(nu, 5.0) +
        300511118336.0 * @core_math.pow(nu, 6.0) +
        21357482432.0 * @core_math.pow(nu, 7.0) +
        1110430464.0 * @core_math.pow(nu, 8.0) +
        41781168.0 * @core_math.pow(nu, 9.0) +
        1107392.0 * @core_math.pow(nu, 10.0) +
        19604.0 * @core_math.pow(nu, 11.0) +
        208.0 * @core_math.pow(nu, 12.0) +
        @core_math.pow(nu, 13.0)
      ) +
      15.0 *
      lambda *
      (
        1428329123020800.0 +
        2322150583173120.0 * nu +
        1606274243887104.0 * @core_math.pow(nu, 2.0) +
        636906005299200.0 * @core_math.pow(nu, 3.0) +
        163554924216320.0 * @core_math.pow(nu, 4.0) +
        29011643781120.0 * @core_math.pow(nu, 5.0) +
        3688786669568.0 * @core_math.pow(nu, 6.0) +
        343226083200.0 * @core_math.pow(nu, 7.0) +
        23578343360.0 * @core_math.pow(nu, 8.0) +
        1193992800.0 * @core_math.pow(nu, 9.0) +
        43995952.0 * @core_math.pow(nu, 10.0) +
        1146600.0 * @core_math.pow(nu, 11.0) +
        20020.0 * @core_math.pow(nu, 12.0) +
        210.0 * @core_math.pow(nu, 13.0) +
        @core_math.pow(nu, 14.0)
      ) +
      nu *
      (
        1428329123020800.0 +
        2322150583173120.0 * nu +
        1606274243887104.0 * @core_math.pow(nu, 2.0) +
        636906005299200.0 * @core_math.pow(nu, 3.0) +
        163554924216320.0 * @core_math.pow(nu, 4.0) +
        29011643781120.0 * @core_math.pow(nu, 5.0) +
        3688786669568.0 * @core_math.pow(nu, 6.0) +
        343226083200.0 * @core_math.pow(nu, 7.0) +
        23578343360.0 * @core_math.pow(nu, 8.0) +
        1193992800.0 * @core_math.pow(nu, 9.0) +
        43995952.0 * @core_math.pow(nu, 10.0) +
        1146600.0 * @core_math.pow(nu, 11.0) +
        20020.0 * @core_math.pow(nu, 12.0) +
        210.0 * @core_math.pow(nu, 13.0) +
        @core_math.pow(nu, 14.0)
      )
    16 =>
      @core_math.pow(lambda, 16.0) +
      16.0 * @core_math.pow(lambda, 15.0) * (30.0 + nu) +
      120.0 *
      @core_math.pow(lambda, 14.0) *
      (840.0 + 58.0 * nu + @core_math.pow(nu, 2.0)) +
      560.0 *
      @core_math.pow(lambda, 13.0) *
      (
        21840.0 +
        2348.0 * nu +
        84.0 * @core_math.pow(nu, 2.0) +
        @core_math.pow(nu, 3.0)
      ) +
      1820.0 *
      @core_math.pow(lambda, 12.0) *
      (
        524160.0 +
        78192.0 * nu +
        4364.0 * @core_math.pow(nu, 2.0) +
        108.0 * @core_math.pow(nu, 3.0) +
        @core_math.pow(nu, 4.0)
      ) +
      4368.0 *
      @core_math.pow(lambda, 11.0) *
      (
        11531520.0 +
        2244384.0 * nu +
        174200.0 * @core_math.pow(nu, 2.0) +
        6740.0 * @core_math.pow(nu, 3.0) +
        130.0 * @core_math.pow(nu, 4.0) +
        @core_math.pow(nu, 5.0)
      ) +
      8008.0 *
      @core_math.pow(lambda, 10.0) *
      (
        230630400.0 +
        56419200.0 * nu +
        5728384.0 * @core_math.pow(nu, 2.0) +
        309000.0 * @core_math.pow(nu, 3.0) +
        9340.0 * @core_math.pow(nu, 4.0) +
        150.0 * @core_math.pow(nu, 5.0) +
        @core_math.pow(nu, 6.0)
      ) +
      11440.0 *
      @core_math.pow(lambda, 9.0) *
      (
        4151347200.0 +
        1246176000.0 * nu +
        159530112.0 * @core_math.pow(nu, 2.0) +
        11290384.0 * @core_math.pow(nu, 3.0) +
        477120.0 * @core_math.pow(nu, 4.0) +
        12040.0 * @core_math.pow(nu, 5.0) +
        168.0 * @core_math.pow(nu, 6.0) +
        @core_math.pow(nu, 7.0)
      ) +
      12870.0 *
      @core_math.pow(lambda, 8.0) *
      (
        66421555200.0 +
        24090163200.0 * nu +
        3798657792.0 * @core_math.pow(nu, 2.0) +
        340176256.0 * @core_math.pow(nu, 3.0) +
        18924304.0 * @core_math.pow(nu, 4.0) +
        669760.0 * @core_math.pow(nu, 5.0) +
        14728.0 * @core_math.pow(nu, 6.0) +
        184.0 * @core_math.pow(nu, 7.0) +
        @core_math.pow(nu, 8.0)
      ) +
      11440.0 *
      @core_math.pow(lambda, 7.0) *
      (
        929901772800.0 +
        403683840000.0 * nu +
        77271372288.0 * @core_math.pow(nu, 2.0) +
        8561125376.0 * @core_math.pow(nu, 3.0) +
        605116512.0 * @core_math.pow(nu, 4.0) +
        28300944.0 * @core_math.pow(nu, 5.0) +
        875952.0 * @core_math.pow(nu, 6.0) +
        17304.0 * @core_math.pow(nu, 7.0) +
        198.0 * @core_math.pow(nu, 8.0) +
        @core_math.pow(nu, 9.0)
      ) +
      8008.0 *
      @core_math.pow(lambda, 6.0) *
      (
        11158821273600.0 +
        5774107852800.0 * nu +
        1330940307456.0 * @core_math.pow(nu, 2.0) +
        180004876800.0 * @core_math.pow(nu, 3.0) +
        15822523520.0 * @core_math.pow(nu, 4.0) +
        944727840.0 * @core_math.pow(nu, 5.0) +
        38812368.0 * @core_math.pow(nu, 6.0) +
        1083600.0 * @core_math.pow(nu, 7.0) +
        19680.0 * @core_math.pow(nu, 8.0) +
        210.0 * @core_math.pow(nu, 9.0) +
        @core_math.pow(nu, 10.0)
      ) +
      4368.0 *
      @core_math.pow(lambda, 5.0) *
      (
        111588212736000.0 +
        68899899801600.0 * nu +
        19083510927360.0 * @core_math.pow(nu, 2.0) +
        3130989075456.0 * @core_math.pow(nu, 3.0) +
        338230112000.0 * @core_math.pow(nu, 4.0) +
        25269801920.0 * @core_math.pow(nu, 5.0) +
        1332851520.0 * @core_math.pow(nu, 6.0) +
        49648368.0 * @core_math.pow(nu, 7.0) +
        1280400.0 * @core_math.pow(nu, 8.0) +
        21780.0 * @core_math.pow(nu, 9.0) +
        220.0 * @core_math.pow(nu, 10.0) +
        @core_math.pow(nu, 11.0)
      ) +
      1820.0 *
      @core_math.pow(lambda, 4.0) *
      (
        892705701888000.0 +
        662787411148800.0 * nu +
        221567987220480.0 * @core_math.pow(nu, 2.0) +
        44131423531008.0 * @core_math.pow(nu, 3.0) +
        5836829971456.0 * @core_math.pow(nu, 4.0) +
        540388527360.0 * @core_math.pow(nu, 5.0) +
        35932614080.0 * @core_math.pow(nu, 6.0) +
        1730038464.0 * @core_math.pow(nu, 7.0) +
        59891568.0 * @core_math.pow(nu, 8.0) +
        1454640.0 * @core_math.pow(nu, 9.0) +
        23540.0 * @core_math.pow(nu, 10.0) +
        228.0 * @core_math.pow(nu, 11.0) +
        @core_math.pow(nu, 12.0)
      ) +
      560.0 *
      @core_math.pow(lambda, 3.0) *
      (
        5356234211328000.0 +
        4869430168780800.0 * nu +
        1992195334471680.0 * @core_math.pow(nu, 2.0) +
        486356528406528.0 * @core_math.pow(nu, 3.0) +
        79152403359744.0 * @core_math.pow(nu, 4.0) +
        9079161135616.0 * @core_math.pow(nu, 5.0) +
        755984211840.0 * @core_math.pow(nu, 6.0) +
        46312844864.0 * @core_math.pow(nu, 7.0) +
        2089387872.0 * @core_math.pow(nu, 8.0) +
        68619408.0 * @core_math.pow(nu, 9.0) +
        1595880.0 * @core_math.pow(nu, 10.0) +
        24908.0 * @core_math.pow(nu, 11.0) +
        234.0 * @core_math.pow(nu, 12.0) +
        @core_math.pow(nu, 13.0)
      ) +
      120.0 *
      @core_math.pow(lambda, 2.0) *
      (
        21424936845312000.0 +
        24833954886451200.0 * nu +
        12838211506667520.0 * @core_math.pow(nu, 2.0) +
        3937621448097792.0 * @core_math.pow(nu, 3.0) +
        802966141845504.0 * @core_math.pow(nu, 4.0) +
        115469047902208.0 * @core_math.pow(nu, 5.0) +
        12103097982976.0 * @core_math.pow(nu, 6.0) +
        941235591296.0 * @core_math.pow(nu, 7.0) +
        54670396352.0 * @core_math.pow(nu, 8.0) +
        2363865504.0 * @core_math.pow(nu, 9.0) +
        75002928.0 * @core_math.pow(nu, 10.0) +
        1695512.0 * @core_math.pow(nu, 11.0) +
        25844.0 * @core_math.pow(nu, 12.0) +
        238.0 * @core_math.pow(nu, 13.0) +
        @core_math.pow(nu, 14.0)
      ) +
      16.0 *
      lambda *
      (
        42849873690624000.0 +
        71092846618214400.0 * nu +
        50510377899786240.0 * @core_math.pow(nu, 2.0) +
        20713454402863104.0 * @core_math.pow(nu, 3.0) +
        5543553731788800.0 * @core_math.pow(nu, 4.0) +
        1033904237649920.0 * @core_math.pow(nu, 5.0) +
        139675243868160.0 * @core_math.pow(nu, 6.0) +
        13985569165568.0 * @core_math.pow(nu, 7.0) +
        1050576384000.0 * @core_math.pow(nu, 8.0) +
        59398127360.0 * @core_math.pow(nu, 9.0) +
        2513871360.0 * @core_math.pow(nu, 10.0) +
        78393952.0 * @core_math.pow(nu, 11.0) +
        1747200.0 * @core_math.pow(nu, 12.0) +
        26320.0 * @core_math.pow(nu, 13.0) +
        240.0 * @core_math.pow(nu, 14.0) +
        @core_math.pow(nu, 15.0)
      ) +
      nu *
      (
        42849873690624000.0 +
        71092846618214400.0 * nu +
        50510377899786240.0 * @core_math.pow(nu, 2.0) +
        20713454402863104.0 * @core_math.pow(nu, 3.0) +
        5543553731788800.0 * @core_math.pow(nu, 4.0) +
        1033904237649920.0 * @core_math.pow(nu, 5.0) +
        139675243868160.0 * @core_math.pow(nu, 6.0) +
        13985569165568.0 * @core_math.pow(nu, 7.0) +
        1050576384000.0 * @core_math.pow(nu, 8.0) +
        59398127360.0 * @core_math.pow(nu, 9.0) +
        2513871360.0 * @core_math.pow(nu, 10.0) +
        78393952.0 * @core_math.pow(nu, 11.0) +
        1747200.0 * @core_math.pow(nu, 12.0) +
        26320.0 * @core_math.pow(nu, 13.0) +
        240.0 * @core_math.pow(nu, 14.0) +
        @core_math.pow(nu, 15.0)
      )
    17 =>
      @core_math.pow(lambda, 17.0) +
      17.0 * @core_math.pow(lambda, 16.0) * (32.0 + nu) +
      136.0 *
      @core_math.pow(lambda, 15.0) *
      (960.0 + 62.0 * nu + @core_math.pow(nu, 2.0)) +
      680.0 *
      @core_math.pow(lambda, 14.0) *
      (
        26880.0 +
        2696.0 * nu +
        90.0 * @core_math.pow(nu, 2.0) +
        @core_math.pow(nu, 3.0)
      ) +
      2380.0 *
      @core_math.pow(lambda, 13.0) *
      (
        698880.0 +
        96976.0 * nu +
        5036.0 * @core_math.pow(nu, 2.0) +
        116.0 * @core_math.pow(nu, 3.0) +
        @core_math.pow(nu, 4.0)
      ) +
      6188.0 *
      @core_math.pow(lambda, 12.0) *
      (
        16773120.0 +
        3026304.0 * nu +
        217840.0 * @core_math.pow(nu, 2.0) +
        7820.0 * @core_math.pow(nu, 3.0) +
        140.0 * @core_math.pow(nu, 4.0) +
        @core_math.pow(nu, 5.0)
      ) +
      12376.0 *
      @core_math.pow(lambda, 11.0) *
      (
        369008640.0 +
        83351808.0 * nu +
        7818784.0 * @core_math.pow(nu, 2.0) +
        389880.0 * @core_math.pow(nu, 3.0) +
        10900.0 * @core_math.pow(nu, 4.0) +
        162.0 * @core_math.pow(nu, 5.0) +
        @core_math.pow(nu, 6.0)
      ) +
      19448.0 *
      @core_math.pow(lambda, 10.0) *
      (
        7380172800.0 +
        2036044800.0 * nu +
        239727488.0 * @core_math.pow(nu, 2.0) +
        15616384.0 * @core_math.pow(nu, 3.0) +
        607880.0 * @core_math.pow(nu, 4.0) +
        14140.0 * @core_math.pow(nu, 5.0) +
        182.0 * @core_math.pow(nu, 6.0) +
        @core_math.pow(nu, 7.0)
      ) +
      24310.0 *
      @core_math.pow(lambda, 9.0) *
      (
        132843110400.0 +
        44028979200.0 * nu +
        6351139584.0 * @core_math.pow(nu, 2.0) +
        520822400.0 * @core_math.pow(nu, 3.0) +
        26558224.0 * @core_math.pow(nu, 4.0) +
        862400.0 * @core_math.pow(nu, 5.0) +
        17416.0 * @core_math.pow(nu, 6.0) +
        200.0 * @core_math.pow(nu, 7.0) +
        @core_math.pow(nu, 8.0)
      ) +
      24310.0 *
      @core_math.pow(lambda, 8.0) *
      (
        2125489766400.0 +
        837306777600.0 * nu +
        145647212544.0 * @core_math.pow(nu, 2.0) +
        14684297984.0 * @core_math.pow(nu, 3.0) +
        945753984.0 * @core_math.pow(nu, 4.0) +
        40356624.0 * @core_math.pow(nu, 5.0) +
        1141056.0 * @core_math.pow(nu, 6.0) +
        20616.0 * @core_math.pow(nu, 7.0) +
        216.0 * @core_math.pow(nu, 8.0) +
        @core_math.pow(nu, 9.0)
      ) +
      19448.0 *
      @core_math.pow(lambda, 7.0) *
      (
        29756856729600.0 +
        13847784652800.0 * nu +
        2876367753216.0 * @core_math.pow(nu, 2.0) +
        351227384320.0 * @core_math.pow(nu, 3.0) +
        27924853760.0 * @core_math.pow(nu, 4.0) +
        1510746720.0 * @core_math.pow(nu, 5.0) +
        56331408.0 * @core_math.pow(nu, 6.0) +
        1429680.0 * @core_math.pow(nu, 7.0) +
        23640.0 * @core_math.pow(nu, 8.0) +
        230.0 * @core_math.pow(nu, 9.0) +
        @core_math.pow(nu, 10.0)
      ) +
      12376.0 *
      @core_math.pow(lambda, 6.0) *
      (
        357082280755200.0 +
        195930272563200.0 * nu +
        48364197691392.0 * @core_math.pow(nu, 2.0) +
        7091096365056.0 * @core_math.pow(nu, 3.0) +
        686325629440.0 * @core_math.pow(nu, 4.0) +
        46053814400.0 * @core_math.pow(nu, 5.0) +
        2186723616.0 * @core_math.pow(nu, 6.0) +
        73487568.0 * @core_math.pow(nu, 7.0) +
        1713360.0 * @core_math.pow(nu, 8.0) +
        26400.0 * @core_math.pow(nu, 9.0) +
        242.0 * @core_math.pow(nu, 10.0) +
        @core_math.pow(nu, 11.0)
      ) +
      6188.0 *
      @core_math.pow(lambda, 5.0) *
      (
        3570822807552000.0 +
        2316385006387200.0 * nu +
        679572249477120.0 * @core_math.pow(nu, 2.0) +
        119275161341952.0 * @core_math.pow(nu, 3.0) +
        13954352659456.0 * @core_math.pow(nu, 4.0) +
        1146863773440.0 * @core_math.pow(nu, 5.0) +
        67921050560.0 * @core_math.pow(nu, 6.0) +
        2921599296.0 * @core_math.pow(nu, 7.0) +
        90621168.0 * @core_math.pow(nu, 8.0) +
        1977360.0 * @core_math.pow(nu, 9.0) +
        28820.0 * @core_math.pow(nu, 10.0) +
        252.0 * @core_math.pow(nu, 11.0) +
        @core_math.pow(nu, 12.0)
      ) +
      2380.0 *
      @core_math.pow(lambda, 4.0) *
      (
        28566582460416000.0 +
        22101902858649600.0 * nu +
        7752963002204160.0 * @core_math.pow(nu, 2.0) +
        1633773540212736.0 * @core_math.pow(nu, 3.0) +
        230909982617600.0 * @core_math.pow(nu, 4.0) +
        23129262846976.0 * @core_math.pow(nu, 5.0) +
        1690232177920.0 * @core_math.pow(nu, 6.0) +
        91293844928.0 * @core_math.pow(nu, 7.0) +
        3646568640.0 * @core_math.pow(nu, 8.0) +
        106440048.0 * @core_math.pow(nu, 9.0) +
        2207920.0 * @core_math.pow(nu, 10.0) +
        30836.0 * @core_math.pow(nu, 11.0) +
        260.0 * @core_math.pow(nu, 12.0) +
        @core_math.pow(nu, 13.0)
      ) +
      680.0 *
      @core_math.pow(lambda, 3.0) *
      (
        171399494762496000.0 +
        161177999612313600.0 * nu +
        68619680871874560.0 * @core_math.pow(nu, 2.0) +
        17555604243480576.0 * @core_math.pow(nu, 3.0) +
        3019233435918336.0 * @core_math.pow(nu, 4.0) +
        369685559699456.0 * @core_math.pow(nu, 5.0) +
        33270655914496.0 * @core_math.pow(nu, 6.0) +
        2237995247488.0 * @core_math.pow(nu, 7.0) +
        113173256768.0 * @core_math.pow(nu, 8.0) +
        4285208928.0 * @core_math.pow(nu, 9.0) +
        119687568.0 * @core_math.pow(nu, 10.0) +
        2392936.0 * @core_math.pow(nu, 11.0) +
        32396.0 * @core_math.pow(nu, 12.0) +
        266.0 * @core_math.pow(nu, 13.0) +
        @core_math.pow(nu, 14.0)
      ) +
      136.0 *
      @core_math.pow(lambda, 2.0) *
      (
        685597979049984000.0 +
        816111493211750400.0 * nu +
        435656723099811840.0 * @core_math.pow(nu, 2.0) +
        138842097845796864.0 * @core_math.pow(nu, 3.0) +
        29632537987153920.0 * @core_math.pow(nu, 4.0) +
        4497975674716160.0 * @core_math.pow(nu, 5.0) +
        502768183357440.0 * @core_math.pow(nu, 6.0) +
        42222636904448.0 * @core_math.pow(nu, 7.0) +
        2690688274560.0 * @core_math.pow(nu, 8.0) +
        130314092480.0 * @core_math.pow(nu, 9.0) +
        4763959200.0 * @core_math.pow(nu, 10.0) +
        129259312.0 * @core_math.pow(nu, 11.0) +
        2522520.0 * @core_math.pow(nu, 12.0) +
        33460.0 * @core_math.pow(nu, 13.0) +
        270.0 * @core_math.pow(nu, 14.0) +
        @core_math.pow(nu, 15.0)
      ) +
      17.0 *
      lambda *
      (
        1371195958099968000.0 +
        2317820965473484800.0 * nu +
        1687424939411374080.0 * @core_math.pow(nu, 2.0) +
        713340918791405568.0 * @core_math.pow(nu, 3.0) +
        198107173820104704.0 * @core_math.pow(nu, 4.0) +
        38628489336586240.0 * @core_math.pow(nu, 5.0) +
        5503512041431040.0 * @core_math.pow(nu, 6.0) +
        587213457166336.0 * @core_math.pow(nu, 7.0) +
        47604013453568.0 * @core_math.pow(nu, 8.0) +
        2951316459520.0 * @core_math.pow(nu, 9.0) +
        139842010880.0 * @core_math.pow(nu, 10.0) +
        5022477824.0 * @core_math.pow(nu, 11.0) +
        134304352.0 * @core_math.pow(nu, 12.0) +
        2589440.0 * @core_math.pow(nu, 13.0) +
        34000.0 * @core_math.pow(nu, 14.0) +
        272.0 * @core_math.pow(nu, 15.0) +
        @core_math.pow(nu, 16.0)
      ) +
      nu *
      (
        1371195958099968000.0 +
        2317820965473484800.0 * nu +
        1687424939411374080.0 * @core_math.pow(nu, 2.0) +
        713340918791405568.0 * @core_math.pow(nu, 3.0) +
        198107173820104704.0 * @core_math.pow(nu, 4.0) +
        38628489336586240.0 * @core_math.pow(nu, 5.0) +
        5503512041431040.0 * @core_math.pow(nu, 6.0) +
        587213457166336.0 * @core_math.pow(nu, 7.0) +
        47604013453568.0 * @core_math.pow(nu, 8.0) +
        2951316459520.0 * @core_math.pow(nu, 9.0) +
        139842010880.0 * @core_math.pow(nu, 10.0) +
        5022477824.0 * @core_math.pow(nu, 11.0) +
        134304352.0 * @core_math.pow(nu, 12.0) +
        2589440.0 * @core_math.pow(nu, 13.0) +
        34000.0 * @core_math.pow(nu, 14.0) +
        272.0 * @core_math.pow(nu, 15.0) +
        @core_math.pow(nu, 16.0)
      )
    18 =>
      @core_math.pow(lambda, 18.0) +
      18.0 * @core_math.pow(lambda, 17.0) * (34.0 + nu) +
      153.0 *
      @core_math.pow(lambda, 16.0) *
      (1088.0 + 66.0 * nu + @core_math.pow(nu, 2.0)) +
      816.0 *
      @core_math.pow(lambda, 15.0) *
      (
        32640.0 +
        3068.0 * nu +
        96.0 * @core_math.pow(nu, 2.0) +
        @core_math.pow(nu, 3.0)
      ) +
      3060.0 *
      @core_math.pow(lambda, 14.0) *
      (
        913920.0 +
        118544.0 * nu +
        5756.0 * @core_math.pow(nu, 2.0) +
        124.0 * @core_math.pow(nu, 3.0) +
        @core_math.pow(nu, 4.0)
      ) +
      8568.0 *
      @core_math.pow(lambda, 13.0) *
      (
        23761920.0 +
        3996064.0 * nu +
        268200.0 * @core_math.pow(nu, 2.0) +
        8980.0 * @core_math.pow(nu, 3.0) +
        150.0 * @core_math.pow(nu, 4.0) +
        @core_math.pow(nu, 5.0)
      ) +
      18564.0 *
      @core_math.pow(lambda, 12.0) *
      (
        570286080.0 +
        119667456.0 * nu +
        10432864.0 * @core_math.pow(nu, 2.0) +
        483720.0 * @core_math.pow(nu, 3.0) +
        12580.0 * @core_math.pow(nu, 4.0) +
        174.0 * @core_math.pow(nu, 5.0) +
        @core_math.pow(nu, 6.0)
      ) +
      31824.0 *
      @core_math.pow(lambda, 11.0) *
      (
        12546293760.0 +
        3202970112.0 * nu +
        349190464.0 * @core_math.pow(nu, 2.0) +
        21074704.0 * @core_math.pow(nu, 3.0) +
        760480.0 * @core_math.pow(nu, 4.0) +
        16408.0 * @core_math.pow(nu, 5.0) +
        196.0 * @core_math.pow(nu, 6.0) +
        @core_math.pow(nu, 7.0)
      ) +
      43758.0 *
      @core_math.pow(lambda, 10.0) *
      (
        250925875200.0 +
        76605696000.0 * nu +
        10186779392.0 * @core_math.pow(nu, 2.0) +
        770684544.0 * @core_math.pow(nu, 3.0) +
        36284304.0 * @core_math.pow(nu, 4.0) +
        1088640.0 * @core_math.pow(nu, 5.0) +
        20328.0 * @core_math.pow(nu, 6.0) +
        216.0 * @core_math.pow(nu, 7.0) +
        @core_math.pow(nu, 8.0)
      ) +
      48620.0 *
      @core_math.pow(lambda, 9.0) *
      (
        4516665753600.0 +
        1629828403200.0 * nu +
        259967725056.0 * @core_math.pow(nu, 2.0) +
        24059101184.0 * @core_math.pow(nu, 3.0) +
        1423802016.0 * @core_math.pow(nu, 4.0) +
        55879824.0 * @core_math.pow(nu, 5.0) +
        1454544.0 * @core_math.pow(nu, 6.0) +
        24216.0 * @core_math.pow(nu, 7.0) +
        234.0 * @core_math.pow(nu, 8.0) +
        @core_math.pow(nu, 9.0)
      ) +
      43758.0 *
      @core_math.pow(lambda, 8.0) *
      (
        72266652057600.0 +
        30593920204800.0 * nu +
        5789312004096.0 * @core_math.pow(nu, 2.0) +
        644913344000.0 * @core_math.pow(nu, 3.0) +
        46839933440.0 * @core_math.pow(nu, 4.0) +
        2317879200.0 * @core_math.pow(nu, 5.0) +
        79152528.0 * @core_math.pow(nu, 6.0) +
        1842000.0 * @core_math.pow(nu, 7.0) +
        27960.0 * @core_math.pow(nu, 8.0) +
        250.0 * @core_math.pow(nu, 9.0) +
        @core_math.pow(nu, 10.0)
      ) +
      31824.0 *
      @core_math.pow(lambda, 7.0) *
      (
        1011733128806400.0 +
        500581534924800.0 * nu +
        111644288262144.0 * @core_math.pow(nu, 2.0) +
        14818098820096.0 * @core_math.pow(nu, 3.0) +
        1300672412160.0 * @core_math.pow(nu, 4.0) +
        79290242240.0 * @core_math.pow(nu, 5.0) +
        3426014592.0 * @core_math.pow(nu, 6.0) +
        104940528.0 * @core_math.pow(nu, 7.0) +
        2233440.0 * @core_math.pow(nu, 8.0) +
        31460.0 * @core_math.pow(nu, 9.0) +
        264.0 * @core_math.pow(nu, 10.0) +
        @core_math.pow(nu, 11.0)
      ) +
      18564.0 *
      @core_math.pow(lambda, 6.0) *
      (
        12140797545676800.0 +
        7018711547904000.0 * nu +
        1840312994070528.0 * @core_math.pow(nu, 2.0) +
        289461474103296.0 * @core_math.pow(nu, 3.0) +
        30426167766016.0 * @core_math.pow(nu, 4.0) +
        2252155319040.0 * @core_math.pow(nu, 5.0) +
        120402417344.0 * @core_math.pow(nu, 6.0) +
        4685300928.0 * @core_math.pow(nu, 7.0) +
        131741808.0 * @core_math.pow(nu, 8.0) +
        2610960.0 * @core_math.pow(nu, 9.0) +
        34628.0 * @core_math.pow(nu, 10.0) +
        276.0 * @core_math.pow(nu, 11.0) +
        @core_math.pow(nu, 12.0)
      ) +
      8568.0 *
      @core_math.pow(lambda, 5.0) *
      (
        121407975456768000.0 +
        82327913024716800.0 * nu +
        25421841488609280.0 * @core_math.pow(nu, 2.0) +
        4734927735103488.0 * @core_math.pow(nu, 3.0) +
        593723151763456.0 * @core_math.pow(nu, 4.0) +
        52947720956416.0 * @core_math.pow(nu, 5.0) +
        3456179492480.0 * @core_math.pow(nu, 6.0) +
        167255426624.0 * @core_math.pow(nu, 7.0) +
        6002719008.0 * @core_math.pow(nu, 8.0) +
        157851408.0 * @core_math.pow(nu, 9.0) +
        2957240.0 * @core_math.pow(nu, 10.0) +
        37388.0 * @core_math.pow(nu, 11.0) +
        286.0 * @core_math.pow(nu, 12.0) +
        @core_math.pow(nu, 13.0)
      ) +
      3060.0 *
      @core_math.pow(lambda, 4.0) *
      (
        971263803654144000.0 +
        780031279654502400.0 * nu +
        285702644933591040.0 * @core_math.pow(nu, 2.0) +
        63301263369437184.0 * @core_math.pow(nu, 3.0) +
        9484712949211136.0 * @core_math.pow(nu, 4.0) +
        1017304919414784.0 * @core_math.pow(nu, 5.0) +
        80597156896256.0 * @core_math.pow(nu, 6.0) +
        4794222905472.0 * @core_math.pow(nu, 7.0) +
        215277178688.0 * @core_math.pow(nu, 8.0) +
        7265530272.0 * @core_math.pow(nu, 9.0) +
        181509328.0 * @core_math.pow(nu, 10.0) +
        3256344.0 * @core_math.pow(nu, 11.0) +
        39676.0 * @core_math.pow(nu, 12.0) +
        294.0 * @core_math.pow(nu, 13.0) +
        @core_math.pow(nu, 14.0)
      ) +
      816.0 *
      @core_math.pow(lambda, 3.0) *
      (
        5827582821924864000.0 +
        5651451481581158400.0 * nu +
        2494247149256048640.0 * @core_math.pow(nu, 2.0) +
        665510225150214144.0 * @core_math.pow(nu, 3.0) +
        120209541064704000.0 * @core_math.pow(nu, 4.0) +
        15588542465699840.0 * @core_math.pow(nu, 5.0) +
        1500887860792320.0 * @core_math.pow(nu, 6.0) +
        109362494329088.0 * @core_math.pow(nu, 7.0) +
        6085885977600.0 * @core_math.pow(nu, 8.0) +
        258870360320.0 * @core_math.pow(nu, 9.0) +
        8354586240.0 * @core_math.pow(nu, 10.0) +
        201047392.0 * @core_math.pow(nu, 11.0) +
        3494400.0 * @core_math.pow(nu, 12.0) +
        41440.0 * @core_math.pow(nu, 13.0) +
        300.0 * @core_math.pow(nu, 14.0) +
        @core_math.pow(nu, 15.0)
      ) +
      153.0 *
      @core_math.pow(lambda, 2.0) *
      (
        23310331287699456000.0 +
        28433388748249497600.0 * nu +
        15628440078605352960.0 * @core_math.pow(nu, 2.0) +
        5156288049856905216.0 * @core_math.pow(nu, 3.0) +
        1146348389409030144.0 * @core_math.pow(nu, 4.0) +
        182563710927503360.0 * @core_math.pow(nu, 5.0) +
        21592093908869120.0 * @core_math.pow(nu, 6.0) +
        1938337838108672.0 * @core_math.pow(nu, 7.0) +
        133706038239488.0 * @core_math.pow(nu, 8.0) +
        7121367418880.0 * @core_math.pow(nu, 9.0) +
        292288705280.0 * @core_math.pow(nu, 10.0) +
        9158775808.0 * @core_math.pow(nu, 11.0) +
        215024992.0 * @core_math.pow(nu, 12.0) +
        3660160.0 * @core_math.pow(nu, 13.0) +
        42640.0 * @core_math.pow(nu, 14.0) +
        304.0 * @core_math.pow(nu, 15.0) +
        @core_math.pow(nu, 16.0)
      ) +
      18.0 *
      lambda *
      (
        46620662575398912000.0 +
        80177108784198451200.0 * nu +
        59690268905460203520.0 * @core_math.pow(nu, 2.0) +
        25941016178319163392.0 * @core_math.pow(nu, 3.0) +
        7448984828674965504.0 * @core_math.pow(nu, 4.0) +
        1511475811264036864.0 * @core_math.pow(nu, 5.0) +
        225747898745241600.0 * @core_math.pow(nu, 6.0) +
        25468769585086464.0 * @core_math.pow(nu, 7.0) +
        2205749914587648.0 * @core_math.pow(nu, 8.0) +
        147948773077248.0 * @core_math.pow(nu, 9.0) +
        7705944829440.0 * @core_math.pow(nu, 10.0) +
        310606256896.0 * @core_math.pow(nu, 11.0) +
        9588825792.0 * @core_math.pow(nu, 12.0) +
        222345312.0 * @core_math.pow(nu, 13.0) +
        3745440.0 * @core_math.pow(nu, 14.0) +
        43248.0 * @core_math.pow(nu, 15.0) +
        306.0 * @core_math.pow(nu, 16.0) +
        @core_math.pow(nu, 17.0)
      ) +
      nu *
      (
        46620662575398912000.0 +
        80177108784198451200.0 * nu +
        59690268905460203520.0 * @core_math.pow(nu, 2.0) +
        25941016178319163392.0 * @core_math.pow(nu, 3.0) +
        7448984828674965504.0 * @core_math.pow(nu, 4.0) +
        1511475811264036864.0 * @core_math.pow(nu, 5.0) +
        225747898745241600.0 * @core_math.pow(nu, 6.0) +
        25468769585086464.0 * @core_math.pow(nu, 7.0) +
        2205749914587648.0 * @core_math.pow(nu, 8.0) +
        147948773077248.0 * @core_math.pow(nu, 9.0) +
        7705944829440.0 * @core_math.pow(nu, 10.0) +
        310606256896.0 * @core_math.pow(nu, 11.0) +
        9588825792.0 * @core_math.pow(nu, 12.0) +
        222345312.0 * @core_math.pow(nu, 13.0) +
        3745440.0 * @core_math.pow(nu, 14.0) +
        43248.0 * @core_math.pow(nu, 15.0) +
        306.0 * @core_math.pow(nu, 16.0) +
        @core_math.pow(nu, 17.0)
      )
    19 =>
      @core_math.pow(lambda, 19.0) +
      19.0 * @core_math.pow(lambda, 18.0) * (36.0 + nu) +
      171.0 *
      @core_math.pow(lambda, 17.0) *
      (1224.0 + 70.0 * nu + @core_math.pow(nu, 2.0)) +
      969.0 *
      @core_math.pow(lambda, 16.0) *
      (
        39168.0 +
        3464.0 * nu +
        102.0 * @core_math.pow(nu, 2.0) +
        @core_math.pow(nu, 3.0)
      ) +
      3876.0 *
      @core_math.pow(lambda, 15.0) *
      (
        1175040.0 +
        143088.0 * nu +
        6524.0 * @core_math.pow(nu, 2.0) +
        132.0 * @core_math.pow(nu, 3.0) +
        @core_math.pow(nu, 4.0)
      ) +
      11628.0 *
      @core_math.pow(lambda, 14.0) *
      (
        32901120.0 +
        5181504.0 * nu +
        325760.0 * @core_math.pow(nu, 2.0) +
        10220.0 * @core_math.pow(nu, 3.0) +
        160.0 * @core_math.pow(nu, 4.0) +
        @core_math.pow(nu, 5.0)
      ) +
      27132.0 *
      @core_math.pow(lambda, 13.0) *
      (
        855429120.0 +
        167620224.0 * nu +
        13651264.0 * @core_math.pow(nu, 2.0) +
        591480.0 * @core_math.pow(nu, 3.0) +
        14380.0 * @core_math.pow(nu, 4.0) +
        186.0 * @core_math.pow(nu, 5.0) +
        @core_math.pow(nu, 6.0)
      ) +
      50388.0 *
      @core_math.pow(lambda, 12.0) *
      (
        20530298880.0 +
        4878314496.0 * nu +
        495250560.0 * @core_math.pow(nu, 2.0) +
        27846784.0 * @core_math.pow(nu, 3.0) +
        936600.0 * @core_math.pow(nu, 4.0) +
        18844.0 * @core_math.pow(nu, 5.0) +
        210.0 * @core_math.pow(nu, 6.0) +
        @core_math.pow(nu, 7.0)
      ) +
      75582.0 *
      @core_math.pow(lambda, 11.0) *
      (
        451666575360.0 +
        127853217792.0 * nu +
        15773826816.0 * @core_math.pow(nu, 2.0) +
        1107879808.0 * @core_math.pow(nu, 3.0) +
        48451984.0 * @core_math.pow(nu, 4.0) +
        1351168.0 * @core_math.pow(nu, 5.0) +
        23464.0 * @core_math.pow(nu, 6.0) +
        232.0 * @core_math.pow(nu, 7.0) +
        @core_math.pow(nu, 8.0)
      ) +
      92378.0 *
      @core_math.pow(lambda, 10.0) *
      (
        9033331507200.0 +
        3008730931200.0 * nu +
        443329754112.0 * @core_math.pow(nu, 2.0) +
        37931422976.0 * @core_math.pow(nu, 3.0) +
        2076919488.0 * @core_math.pow(nu, 4.0) +
        75475344.0 * @core_math.pow(nu, 5.0) +
        1820448.0 * @core_math.pow(nu, 6.0) +
        28104.0 * @core_math.pow(nu, 7.0) +
        252.0 * @core_math.pow(nu, 8.0) +
        @core_math.pow(nu, 9.0)
      ) +
      92378.0 *
      @core_math.pow(lambda, 9.0) *
      (
        162599967129600.0 +
        63190488268800.0 * nu +
        10988666505216.0 * @core_math.pow(nu, 2.0) +
        1126095367680.0 * @core_math.pow(nu, 3.0) +
        75315973760.0 * @core_math.pow(nu, 4.0) +
        3435475680.0 * @core_math.pow(nu, 5.0) +
        108243408.0 * @core_math.pow(nu, 6.0) +
        2326320.0 * @core_math.pow(nu, 7.0) +
        32640.0 * @core_math.pow(nu, 8.0) +
        270.0 * @core_math.pow(nu, 9.0) +
        @core_math.pow(nu, 10.0)
      ) +
      75582.0 *
      @core_math.pow(lambda, 8.0) *
      (
        2601599474073600.0 +
        1173647779430400.0 * nu +
        239009152352256.0 * @core_math.pow(nu, 2.0) +
        29006192388096.0 * @core_math.pow(nu, 3.0) +
        2331150947840.0 * @core_math.pow(nu, 4.0) +
        130283584640.0 * @core_math.pow(nu, 5.0) +
        5167370208.0 * @core_math.pow(nu, 6.0) +
        145464528.0 * @core_math.pow(nu, 7.0) +
        2848560.0 * @core_math.pow(nu, 8.0) +
        36960.0 * @core_math.pow(nu, 9.0) +
        286.0 * @core_math.pow(nu, 10.0) +
        @core_math.pow(nu, 11.0)
      ) +
      50388.0 *
      @core_math.pow(lambda, 7.0) *
      (
        36422392637030400.0 +
        19032668386099200.0 * nu +
        4519775912361984.0 * @core_math.pow(nu, 2.0) +
        645095845785600.0 * @core_math.pow(nu, 3.0) +
        61642305657856.0 * @core_math.pow(nu, 4.0) +
        4155121132800.0 * @core_math.pow(nu, 5.0) +
        202626767552.0 * @core_math.pow(nu, 6.0) +
        7203873600.0 * @core_math.pow(nu, 7.0) +
        185344368.0 * @core_math.pow(nu, 8.0) +
        3366000.0 * @core_math.pow(nu, 9.0) +
        40964.0 * @core_math.pow(nu, 10.0) +
        300.0 * @core_math.pow(nu, 11.0) +
        @core_math.pow(nu, 12.0)
      ) +
      27132.0 *
      @core_math.pow(lambda, 6.0) *
      (
        437068711644364800.0 +
        264814413270220800.0 * nu +
        73269979334443008.0 * @core_math.pow(nu, 2.0) +
        12260926061789184.0 * @core_math.pow(nu, 3.0) +
        1384803513679872.0 * @core_math.pow(nu, 4.0) +
        111503759251456.0 * @core_math.pow(nu, 5.0) +
        6586642343424.0 * @core_math.pow(nu, 6.0) +
        289073250752.0 * @core_math.pow(nu, 7.0) +
        9428006016.0 * @core_math.pow(nu, 8.0) +
        225736368.0 * @core_math.pow(nu, 9.0) +
        3857568.0 * @core_math.pow(nu, 10.0) +
        44564.0 * @core_math.pow(nu, 11.0) +
        312.0 * @core_math.pow(nu, 12.0) +
        @core_math.pow(nu, 13.0)
      ) +
      11628.0 *
      @core_math.pow(lambda, 5.0) *
      (
        4370687116443648000.0 +
        3085212844346572800.0 * nu +
        997514206614650880.0 * @core_math.pow(nu, 2.0) +
        195879239952334848.0 * @core_math.pow(nu, 3.0) +
        26108961198587904.0 * @core_math.pow(nu, 4.0) +
        2499841106194432.0 * @core_math.pow(nu, 5.0) +
        177370182685696.0 * @core_math.pow(nu, 6.0) +
        9477374850944.0 * @core_math.pow(nu, 7.0) +
        383353310912.0 * @core_math.pow(nu, 8.0) +
        11685369696.0 * @core_math.pow(nu, 9.0) +
        264312048.0 * @core_math.pow(nu, 10.0) +
        4303208.0 * @core_math.pow(nu, 11.0) +
        47684.0 * @core_math.pow(nu, 12.0) +
        322.0 * @core_math.pow(nu, 13.0) +
        @core_math.pow(nu, 14.0)
      ) +
      3876.0 *
      @core_math.pow(lambda, 4.0) *
      (
        34965496931549184000.0 +
        29052389871216230400.0 * nu +
        11065326497263779840.0 * @core_math.pow(nu, 2.0) +
        2564548126233329664.0 * @core_math.pow(nu, 3.0) +
        404750929541038080.0 * @core_math.pow(nu, 4.0) +
        46107690048143360.0 * @core_math.pow(nu, 5.0) +
        3918802567680000.0 * @core_math.pow(nu, 6.0) +
        253189181493248.0 * @core_math.pow(nu, 7.0) +
        12544201338240.0 * @core_math.pow(nu, 8.0) +
        476836268480.0 * @core_math.pow(nu, 9.0) +
        13799866080.0 * @core_math.pow(nu, 10.0) +
        298737712.0 * @core_math.pow(nu, 11.0) +
        4684680.0 * @core_math.pow(nu, 12.0) +
        50260.0 * @core_math.pow(nu, 13.0) +
        330.0 * @core_math.pow(nu, 14.0) +
        @core_math.pow(nu, 15.0)
      ) +
      969.0 *
      @core_math.pow(lambda, 3.0) *
      (
        209792981589295104000.0 +
        209279836158846566400.0 * nu +
        95444348854798909440.0 * @core_math.pow(nu, 2.0) +
        26452615254663757824.0 * @core_math.pow(nu, 3.0) +
        4993053703479558144.0 * @core_math.pow(nu, 4.0) +
        681397069829898240.0 * @core_math.pow(nu, 5.0) +
        69620505454223360.0 * @core_math.pow(nu, 6.0) +
        5437937656639488.0 * @core_math.pow(nu, 7.0) +
        328454389522688.0 * @core_math.pow(nu, 8.0) +
        15405218949120.0 * @core_math.pow(nu, 9.0) +
        559635464960.0 * @core_math.pow(nu, 10.0) +
        15592292352.0 * @core_math.pow(nu, 11.0) +
        326845792.0 * @core_math.pow(nu, 12.0) +
        4986240.0 * @core_math.pow(nu, 13.0) +
        52240.0 * @core_math.pow(nu, 14.0) +
        336.0 * @core_math.pow(nu, 15.0) +
        @core_math.pow(nu, 16.0)
      ) +
      171.0 *
      @core_math.pow(lambda, 2.0) *
      (
        839171926357180416000.0 +
        1046912326224681369600.0 * nu +
        591057231578042204160.0 * @core_math.pow(nu, 2.0) +
        201254809873453940736.0 * @core_math.pow(nu, 3.0) +
        46424830068581990400.0 * @core_math.pow(nu, 4.0) +
        7718641982799151104.0 * @core_math.pow(nu, 5.0) +
        959879091646791680.0 * @core_math.pow(nu, 6.0) +
        91372256080781312.0 * @core_math.pow(nu, 7.0) +
        6751755214730240.0 * @core_math.pow(nu, 8.0) +
        390075265319168.0 * @core_math.pow(nu, 9.0) +
        17643760808960.0 * @core_math.pow(nu, 10.0) +
        622004634368.0 * @core_math.pow(nu, 11.0) +
        16899675520.0 * @core_math.pow(nu, 12.0) +
        346790752.0 * @core_math.pow(nu, 13.0) +
        5195200.0 * @core_math.pow(nu, 14.0) +
        53584.0 * @core_math.pow(nu, 15.0) +
        340.0 * @core_math.pow(nu, 16.0) +
        @core_math.pow(nu, 17.0)
      ) +
      19.0 *
      lambda *
      (
        1678343852714360832000.0 +
        2932996578806543155200.0 * nu +
        2229026789380765777920.0 * @core_math.pow(nu, 2.0) +
        993566851324950085632.0 * @core_math.pow(nu, 3.0) +
        294104470010617921536.0 * @core_math.pow(nu, 4.0) +
        61862114034180292608.0 * @core_math.pow(nu, 5.0) +
        9638400166092734464.0 * @core_math.pow(nu, 6.0) +
        1142623603808354304.0 * @core_math.pow(nu, 7.0) +
        104875766510241792.0 * @core_math.pow(nu, 8.0) +
        7531905745368576.0 * @core_math.pow(nu, 9.0) +
        425362786937088.0 * @core_math.pow(nu, 10.0) +
        18887770077696.0 * @core_math.pow(nu, 11.0) +
        655803985408.0 * @core_math.pow(nu, 12.0) +
        17593257024.0 * @core_math.pow(nu, 13.0) +
        357181152.0 * @core_math.pow(nu, 14.0) +
        5302368.0 * @core_math.pow(nu, 15.0) +
        54264.0 * @core_math.pow(nu, 16.0) +
        342.0 * @core_math.pow(nu, 17.0) +
        @core_math.pow(nu, 18.0)
      ) +
      nu *
      (
        1678343852714360832000.0 +
        2932996578806543155200.0 * nu +
        2229026789380765777920.0 * @core_math.pow(nu, 2.0) +
        993566851324950085632.0 * @core_math.pow(nu, 3.0) +
        294104470010617921536.0 * @core_math.pow(nu, 4.0) +
        61862114034180292608.0 * @core_math.pow(nu, 5.0) +
        9638400166092734464.0 * @core_math.pow(nu, 6.0) +
        1142623603808354304.0 * @core_math.pow(nu, 7.0) +
        104875766510241792.0 * @core_math.pow(nu, 8.0) +
        7531905745368576.0 * @core_math.pow(nu, 9.0) +
        425362786937088.0 * @core_math.pow(nu, 10.0) +
        18887770077696.0 * @core_math.pow(nu, 11.0) +
        655803985408.0 * @core_math.pow(nu, 12.0) +
        17593257024.0 * @core_math.pow(nu, 13.0) +
        357181152.0 * @core_math.pow(nu, 14.0) +
        5302368.0 * @core_math.pow(nu, 15.0) +
        54264.0 * @core_math.pow(nu, 16.0) +
        342.0 * @core_math.pow(nu, 17.0) +
        @core_math.pow(nu, 18.0)
      )
    20 =>
      @core_math.pow(lambda, 20.0) +
      20.0 * @core_math.pow(lambda, 19.0) * (38.0 + nu) +
      190.0 *
      @core_math.pow(lambda, 18.0) *
      (1368.0 + 74.0 * nu + @core_math.pow(nu, 2.0)) +
      1140.0 *
      @core_math.pow(lambda, 17.0) *
      (
        46512.0 +
        3884.0 * nu +
        108.0 * @core_math.pow(nu, 2.0) +
        @core_math.pow(nu, 3.0)
      ) +
      4845.0 *
      @core_math.pow(lambda, 16.0) *
      (
        1488384.0 +
        170800.0 * nu +
        7340.0 * @core_math.pow(nu, 2.0) +
        140.0 * @core_math.pow(nu, 3.0) +
        @core_math.pow(nu, 4.0)
      ) +
      15504.0 *
      @core_math.pow(lambda, 15.0) *
      (
        44651520.0 +
        6612384.0 * nu +
        391000.0 * @core_math.pow(nu, 2.0) +
        11540.0 * @core_math.pow(nu, 3.0) +
        170.0 * @core_math.pow(nu, 4.0) +
        @core_math.pow(nu, 5.0)
      ) +
      38760.0 *
      @core_math.pow(lambda, 14.0) *
      (
        1250242560.0 +
        229798272.0 * nu +
        17560384.0 * @core_math.pow(nu, 2.0) +
        714120.0 * @core_math.pow(nu, 3.0) +
        16300.0 * @core_math.pow(nu, 4.0) +
        198.0 * @core_math.pow(nu, 5.0) +
        @core_math.pow(nu, 6.0)
      ) +
      77520.0 *
      @core_math.pow(lambda, 13.0) *
      (
        32506306560.0 +
        7224997632.0 * nu +
        686368256.0 * @core_math.pow(nu, 2.0) +
        36127504.0 * @core_math.pow(nu, 3.0) +
        1137920.0 * @core_math.pow(nu, 4.0) +
        21448.0 * @core_math.pow(nu, 5.0) +
        224.0 * @core_math.pow(nu, 6.0) +
        @core_math.pow(nu, 7.0)
      ) +
      125970.0 *
      @core_math.pow(lambda, 12.0) *
      (
        780151357440.0 +
        205906249728.0 * nu +
        23697835776.0 * @core_math.pow(nu, 2.0) +
        1553428352.0 * @core_math.pow(nu, 3.0) +
        63437584.0 * @core_math.pow(nu, 4.0) +
        1652672.0 * @core_math.pow(nu, 5.0) +
        26824.0 * @core_math.pow(nu, 6.0) +
        248.0 * @core_math.pow(nu, 7.0) +
        @core_math.pow(nu, 8.0)
      ) +
      167960.0 *
      @core_math.pow(lambda, 11.0) *
      (
        17163329863680.0 +
        5310088851456.0 * nu +
        727258636800.0 * @core_math.pow(nu, 2.0) +
        57873259520.0 * @core_math.pow(nu, 3.0) +
        2949055200.0 * @core_math.pow(nu, 4.0) +
        99796368.0 * @core_math.pow(nu, 5.0) +
        2242800.0 * @core_math.pow(nu, 6.0) +
        32280.0 * @core_math.pow(nu, 7.0) +
        270.0 * @core_math.pow(nu, 8.0) +
        @core_math.pow(nu, 9.0)
      ) +
      184756.0 *
      @core_math.pow(lambda, 10.0) *
      (
        343266597273600.0 +
        123365106892800.0 * nu +
        19855261587456.0 * @core_math.pow(nu, 2.0) +
        1884723827200.0 * @core_math.pow(nu, 3.0) +
        116854363520.0 * @core_math.pow(nu, 4.0) +
        4944982560.0 * @core_math.pow(nu, 5.0) +
        144652368.0 * @core_math.pow(nu, 6.0) +
        2888400.0 * @core_math.pow(nu, 7.0) +
        37680.0 * @core_math.pow(nu, 8.0) +
        290.0 * @core_math.pow(nu, 9.0) +
        @core_math.pow(nu, 10.0)
      ) +
      167960.0 *
      @core_math.pow(lambda, 9.0) *
      (
        6178798750924800.0 +
        2563838521344000.0 * nu +
        480759815467008.0 * @core_math.pow(nu, 2.0) +
        53780290477056.0 * @core_math.pow(nu, 3.0) +
        3988102370560.0 * @core_math.pow(nu, 4.0) +
        205864049600.0 * @core_math.pow(nu, 5.0) +
        7548725184.0 * @core_math.pow(nu, 6.0) +
        196643568.0 * @core_math.pow(nu, 7.0) +
        3566640.0 * @core_math.pow(nu, 8.0) +
        42900.0 * @core_math.pow(nu, 9.0) +
        308.0 * @core_math.pow(nu, 10.0) +
        @core_math.pow(nu, 11.0)
      ) +
      125970.0 *
      @core_math.pow(lambda, 8.0) *
      (
        98860780014796800.0 +
        47200215092428800.0 * nu +
        10255995568816128.0 * @core_math.pow(nu, 2.0) +
        1341244463099904.0 * @core_math.pow(nu, 3.0) +
        117589928406016.0 * @core_math.pow(nu, 4.0) +
        7281927164160.0 * @core_math.pow(nu, 5.0) +
        326643652544.0 * @core_math.pow(nu, 6.0) +
        10695022272.0 * @core_math.pow(nu, 7.0) +
        253709808.0 * @core_math.pow(nu, 8.0) +
        4253040.0 * @core_math.pow(nu, 9.0) +
        47828.0 * @core_math.pow(nu, 10.0) +
        324.0 * @core_math.pow(nu, 11.0) +
        @core_math.pow(nu, 12.0)
      ) +
      77520.0 *
      @core_math.pow(lambda, 7.0) *
      (
        1384050920207155200.0 +
        759663791308800000.0 * nu +
        190784153055854592.0 * @core_math.pow(nu, 2.0) +
        29033418052214784.0 * @core_math.pow(nu, 3.0) +
        2987503460784128.0 * @core_math.pow(nu, 4.0) +
        219536908704256.0 * @core_math.pow(nu, 5.0) +
        11854938299776.0 * @core_math.pow(nu, 6.0) +
        476373964352.0 * @core_math.pow(nu, 7.0) +
        14246959584.0 * @core_math.pow(nu, 8.0) +
        313252368.0 * @core_math.pow(nu, 9.0) +
        4922632.0 * @core_math.pow(nu, 10.0) +
        52364.0 * @core_math.pow(nu, 11.0) +
        338.0 * @core_math.pow(nu, 12.0) +
        @core_math.pow(nu, 13.0)
      ) +
      38760.0 *
      @core_math.pow(lambda, 6.0) *
      (
        16608611042485862400.0 +
        10500016415912755200.0 * nu +
        3049073627979055104.0 * @core_math.pow(nu, 2.0) +
        539185169682432000.0 * @core_math.pow(nu, 3.0) +
        64883459581624320.0 * @core_math.pow(nu, 4.0) +
        5621946365235200.0 * @core_math.pow(nu, 5.0) +
        361796168301568.0 * @core_math.pow(nu, 6.0) +
        17571425872000.0 * @core_math.pow(nu, 7.0) +
        647337479360.0 * @core_math.pow(nu, 8.0) +
        18005988000.0 * @core_math.pow(nu, 9.0) +
        372323952.0 * @core_math.pow(nu, 10.0) +
        5551000.0 * @core_math.pow(nu, 11.0) +
        56420.0 * @core_math.pow(nu, 12.0) +
        350.0 * @core_math.pow(nu, 13.0) +
        @core_math.pow(nu, 14.0)
      ) +
      15504.0 *
      @core_math.pow(lambda, 5.0) *
      (
        166086110424858624000.0 +
        121608775201613414400.0 * nu +
        40990752695703306240.0 * @core_math.pow(nu, 2.0) +
        8440925324803375104.0 * @core_math.pow(nu, 3.0) +
        1188019765498675200.0 * @core_math.pow(nu, 4.0) +
        121102923233976320.0 * @core_math.pow(nu, 5.0) +
        9239908048250880.0 * @core_math.pow(nu, 6.0) +
        537510427021568.0 * @core_math.pow(nu, 7.0) +
        24044800665600.0 * @core_math.pow(nu, 8.0) +
        827397359360.0 * @core_math.pow(nu, 9.0) +
        21729227520.0 * @core_math.pow(nu, 10.0) +
        427833952.0 * @core_math.pow(nu, 11.0) +
        6115200.0 * @core_math.pow(nu, 12.0) +
        59920.0 * @core_math.pow(nu, 13.0) +
        360.0 * @core_math.pow(nu, 14.0) +
        @core_math.pow(nu, 15.0)
      ) +
      4845.0 *
      @core_math.pow(lambda, 4.0) *
      (
        1328688883398868992000.0 +
        1138956312037765939200.0 * nu +
        449534796767239864320.0 * @core_math.pow(nu, 2.0) +
        108518155294130307072.0 * @core_math.pow(nu, 3.0) +
        17945083448792776704.0 * @core_math.pow(nu, 4.0) +
        2156843151370485760.0 * @core_math.pow(nu, 5.0) +
        195022187619983360.0 * @core_math.pow(nu, 6.0) +
        13539991464423424.0 * @core_math.pow(nu, 7.0) +
        729868832346368.0 * @core_math.pow(nu, 8.0) +
        30663979540480.0 * @core_math.pow(nu, 9.0) +
        1001231179520.0 * @core_math.pow(nu, 10.0) +
        25151899136.0 * @core_math.pow(nu, 11.0) +
        476755552.0 * @core_math.pow(nu, 12.0) +
        6594560.0 * @core_math.pow(nu, 13.0) +
        62800.0 * @core_math.pow(nu, 14.0) +
        368.0 * @core_math.pow(nu, 15.0) +
        @core_math.pow(nu, 16.0)
      ) +
      1140.0 *
      @core_math.pow(lambda, 3.0) *
      (
        7972133300393213952000.0 +
        8162426755625464627200.0 * nu +
        3836165092641205125120.0 * @core_math.pow(nu, 2.0) +
        1100643728532021706752.0 * @core_math.pow(nu, 3.0) +
        216188655986886967296.0 * @core_math.pow(nu, 4.0) +
        30886142357015691264.0 * @core_math.pow(nu, 5.0) +
        3326976277090385920.0 * @core_math.pow(nu, 6.0) +
        276262136406523904.0 * @core_math.pow(nu, 7.0) +
        17919204458501632.0 * @core_math.pow(nu, 8.0) +
        913852709589248.0 * @core_math.pow(nu, 9.0) +
        36671366617600.0 * @core_math.pow(nu, 10.0) +
        1152142574336.0 * @core_math.pow(nu, 11.0) +
        28012432448.0 * @core_math.pow(nu, 12.0) +
        516322912.0 * @core_math.pow(nu, 13.0) +
        6971360.0 * @core_math.pow(nu, 14.0) +
        65008.0 * @core_math.pow(nu, 15.0) +
        374.0 * @core_math.pow(nu, 16.0) +
        @core_math.pow(nu, 17.0)
      ) +
      190.0 *
      @core_math.pow(lambda, 2.0) *
      (
        31888533201572855808000.0 +
        40621840322895072460800.0 * nu +
        23507087126190285127680.0 * @core_math.pow(nu, 2.0) +
        8238740006769291952128.0 * @core_math.pow(nu, 3.0) +
        1965398352479569575936.0 * @core_math.pow(nu, 4.0) +
        339733225414949732352.0 * @core_math.pow(nu, 5.0) +
        44194047465377234944.0 * @core_math.pow(nu, 6.0) +
        4432024822716481536.0 * @core_math.pow(nu, 7.0) +
        347938954240530432.0 * @core_math.pow(nu, 8.0) +
        21574615296858624.0 * @core_math.pow(nu, 9.0) +
        1060538176059648.0 * @core_math.pow(nu, 10.0) +
        41279936914944.0 * @core_math.pow(nu, 11.0) +
        1264192304128.0 * @core_math.pow(nu, 12.0) +
        30077724096.0 * @core_math.pow(nu, 13.0) +
        544208352.0 * @core_math.pow(nu, 14.0) +
        7231392.0 * @core_math.pow(nu, 15.0) +
        66504.0 * @core_math.pow(nu, 16.0) +
        378.0 * @core_math.pow(nu, 17.0) +
        @core_math.pow(nu, 18.0)
      ) +
      20.0 *
      lambda *
      (
        63777066403145711616000.0 +
        113132213847363000729600.0 * nu +
        87636014575275642716160.0 * @core_math.pow(nu, 2.0) +
        39984567139728869031936.0 * @core_math.pow(nu, 3.0) +
        12169536711728431104000.0 * @core_math.pow(nu, 4.0) +
        2644864803309469040640.0 * @core_math.pow(nu, 5.0) +
        428121320345704202240.0 * @core_math.pow(nu, 6.0) +
        53058097110810198016.0 * @core_math.pow(nu, 7.0) +
        5127902731197542400.0 * @core_math.pow(nu, 8.0) +
        391088184834247680.0 * @core_math.pow(nu, 9.0) +
        23695691648977920.0 * @core_math.pow(nu, 10.0) +
        1143098049889536.0 * @core_math.pow(nu, 11.0) +
        43808321523200.0 * @core_math.pow(nu, 12.0) +
        1324347752320.0 * @core_math.pow(nu, 13.0) +
        31166140800.0 * @core_math.pow(nu, 14.0) +
        558671136.0 * @core_math.pow(nu, 15.0) +
        7364400.0 * @core_math.pow(nu, 16.0) +
        67260.0 * @core_math.pow(nu, 17.0) +
        380.0 * @core_math.pow(nu, 18.0) +
        @core_math.pow(nu, 19.0)
      ) +
      nu *
      (
        63777066403145711616000.0 +
        113132213847363000729600.0 * nu +
        87636014575275642716160.0 * @core_math.pow(nu, 2.0) +
        39984567139728869031936.0 * @core_math.pow(nu, 3.0) +
        12169536711728431104000.0 * @core_math.pow(nu, 4.0) +
        2644864803309469040640.0 * @core_math.pow(nu, 5.0) +
        428121320345704202240.0 * @core_math.pow(nu, 6.0) +
        53058097110810198016.0 * @core_math.pow(nu, 7.0) +
        5127902731197542400.0 * @core_math.pow(nu, 8.0) +
        391088184834247680.0 * @core_math.pow(nu, 9.0) +
        23695691648977920.0 * @core_math.pow(nu, 10.0) +
        1143098049889536.0 * @core_math.pow(nu, 11.0) +
        43808321523200.0 * @core_math.pow(nu, 12.0) +
        1324347752320.0 * @core_math.pow(nu, 13.0) +
        31166140800.0 * @core_math.pow(nu, 14.0) +
        558671136.0 * @core_math.pow(nu, 15.0) +
        7364400.0 * @core_math.pow(nu, 16.0) +
        67260.0 * @core_math.pow(nu, 17.0) +
        380.0 * @core_math.pow(nu, 18.0) +
        @core_math.pow(nu, 19.0)
      )
    21 =>
      @core_math.pow(lambda, 21.0) +
      21.0 * @core_math.pow(lambda, 20.0) * (40.0 + nu) +
      210.0 *
      @core_math.pow(lambda, 19.0) *
      (1520.0 + 78.0 * nu + @core_math.pow(nu, 2.0)) +
      1330.0 *
      @core_math.pow(lambda, 18.0) *
      (
        54720.0 +
        4328.0 * nu +
        114.0 * @core_math.pow(nu, 2.0) +
        @core_math.pow(nu, 3.0)
      ) +
      5985.0 *
      @core_math.pow(lambda, 17.0) *
      (
        1860480.0 +
        201872.0 * nu +
        8204.0 * @core_math.pow(nu, 2.0) +
        148.0 * @core_math.pow(nu, 3.0) +
        @core_math.pow(nu, 4.0)
      ) +
      20349.0 *
      @core_math.pow(lambda, 16.0) *
      (
        59535360.0 +
        8320384.0 * nu +
        464400.0 * @core_math.pow(nu, 2.0) +
        12940.0 * @core_math.pow(nu, 3.0) +
        180.0 * @core_math.pow(nu, 4.0) +
        @core_math.pow(nu, 5.0)
      ) +
      54264.0 *
      @core_math.pow(lambda, 15.0) *
      (
        1786060800.0 +
        309146880.0 * nu +
        22252384.0 * @core_math.pow(nu, 2.0) +
        852600.0 * @core_math.pow(nu, 3.0) +
        18340.0 * @core_math.pow(nu, 4.0) +
        210.0 * @core_math.pow(nu, 5.0) +
        @core_math.pow(nu, 6.0)
      ) +
      116280.0 *
      @core_math.pow(lambda, 14.0) *
      (
        50009702400.0 +
        10442173440.0 * nu +
        932213632.0 * @core_math.pow(nu, 2.0) +
        46125184.0 * @core_math.pow(nu, 3.0) +
        1366120.0 * @core_math.pow(nu, 4.0) +
        24220.0 * @core_math.pow(nu, 5.0) +
        238.0 * @core_math.pow(nu, 6.0) +
        @core_math.pow(nu, 7.0)
      ) +
      203490.0 *
      @core_math.pow(lambda, 13.0) *
      (
        1300252262400.0 +
        321506211840.0 * nu +
        34679727872.0 * @core_math.pow(nu, 2.0) +
        2131468416.0 * @core_math.pow(nu, 3.0) +
        81644304.0 * @core_math.pow(nu, 4.0) +
        1995840.0 * @core_math.pow(nu, 5.0) +
        30408.0 * @core_math.pow(nu, 6.0) +
        264.0 * @core_math.pow(nu, 7.0) +
        @core_math.pow(nu, 8.0)
      ) +
      293930.0 *
      @core_math.pow(lambda, 12.0) *
      (
        31206054297600.0 +
        9016401346560.0 * nu +
        1153819680768.0 * @core_math.pow(nu, 2.0) +
        85834969856.0 * @core_math.pow(nu, 3.0) +
        4090931712.0 * @core_math.pow(nu, 4.0) +
        129544464.0 * @core_math.pow(nu, 5.0) +
        2725632.0 * @core_math.pow(nu, 6.0) +
        36744.0 * @core_math.pow(nu, 7.0) +
        288.0 * @core_math.pow(nu, 8.0) +
        @core_math.pow(nu, 9.0)
      ) +
      352716.0 *
      @core_math.pow(lambda, 11.0) *
      (
        686533194547200.0 +
        229566883921920.0 * nu +
        34400434323456.0 * @core_math.pow(nu, 2.0) +
        3042189017600.0 * @core_math.pow(nu, 3.0) +
        175835467520.0 * @core_math.pow(nu, 4.0) +
        6940909920.0 * @core_math.pow(nu, 5.0) +
        189508368.0 * @core_math.pow(nu, 6.0) +
        3534000.0 * @core_math.pow(nu, 7.0) +
        43080.0 * @core_math.pow(nu, 8.0) +
        310.0 * @core_math.pow(nu, 9.0) +
        @core_math.pow(nu, 10.0)
      ) +
      352716.0 *
      @core_math.pow(lambda, 10.0) *
      (
        13730663890944000.0 +
        5277870872985600.0 * nu +
        917575570391040.0 * @core_math.pow(nu, 2.0) +
        95244214675456.0 * @core_math.pow(nu, 3.0) +
        6558898368000.0 * @core_math.pow(nu, 4.0) +
        314653665920.0 * @core_math.pow(nu, 5.0) +
        10731077280.0 * @core_math.pow(nu, 6.0) +
        260188368.0 * @core_math.pow(nu, 7.0) +
        4395600.0 * @core_math.pow(nu, 8.0) +
        49280.0 * @core_math.pow(nu, 9.0) +
        330.0 * @core_math.pow(nu, 10.0) +
        @core_math.pow(nu, 11.0)
      ) +
      293930.0 *
      @core_math.pow(lambda, 9.0) *
      (
        247151950036992000.0 +
        108732339604684800.0 * nu +
        21794231140024320.0 * @core_math.pow(nu, 2.0) +
        2631971434549248.0 * @core_math.pow(nu, 3.0) +
        213304385299456.0 * @core_math.pow(nu, 4.0) +
        12222664354560.0 * @core_math.pow(nu, 5.0) +
        507813056960.0 * @core_math.pow(nu, 6.0) +
        15414467904.0 * @core_math.pow(nu, 7.0) +
        339309168.0 * @core_math.pow(nu, 8.0) +
        5282640.0 * @core_math.pow(nu, 9.0) +
        55220.0 * @core_math.pow(nu, 10.0) +
        348.0 * @core_math.pow(nu, 11.0) +
        @core_math.pow(nu, 12.0)
      ) +
      203490.0 *
      @core_math.pow(lambda, 8.0) *
      (
        3954431200591872000.0 +
        1986869383711948800.0 * nu +
        457440037845073920.0 * @core_math.pow(nu, 2.0) +
        63905774092812288.0 * @core_math.pow(nu, 3.0) +
        6044841599340544.0 * @core_math.pow(nu, 4.0) +
        408867014972416.0 * @core_math.pow(nu, 5.0) +
        20347673265920.0 * @core_math.pow(nu, 6.0) +
        754444543424.0 * @core_math.pow(nu, 7.0) +
        20843414592.0 * @core_math.pow(nu, 8.0) +
        423831408.0 * @core_math.pow(nu, 9.0) +
        6166160.0 * @core_math.pow(nu, 10.0) +
        60788.0 * @core_math.pow(nu, 11.0) +
        364.0 * @core_math.pow(nu, 12.0) +
        @core_math.pow(nu, 13.0)
      ) +
      116280.0 *
      @core_math.pow(lambda, 7.0) *
      (
        55362036808286208000.0 +
        31770602572559155200.0 * nu +
        8391029913542983680.0 * @core_math.pow(nu, 2.0) +
        1352120875144445952.0 * @core_math.pow(nu, 3.0) +
        148533556483579904.0 * @core_math.pow(nu, 4.0) +
        11768979808954368.0 * @core_math.pow(nu, 5.0) +
        693734440695296.0 * @core_math.pow(nu, 6.0) +
        30909896873856.0 * @core_math.pow(nu, 7.0) +
        1046252347712.0 * @core_math.pow(nu, 8.0) +
        26777054304.0 * @core_math.pow(nu, 9.0) +
        510157648.0 * @core_math.pow(nu, 10.0) +
        7017192.0 * @core_math.pow(nu, 11.0) +
        65884.0 * @core_math.pow(nu, 12.0) +
        378.0 * @core_math.pow(nu, 13.0) +
        @core_math.pow(nu, 14.0)
      ) +
      54264.0 *
      @core_math.pow(lambda, 6.0) *
      (
        664344441699434496000.0 +
        436609267678996070400.0 * nu +
        132462961535074959360.0 * @core_math.pow(nu, 2.0) +
        24616480415276335104.0 * @core_math.pow(nu, 3.0) +
        3134523552947404800.0 * @core_math.pow(nu, 4.0) +
        289761314191032320.0 * @core_math.pow(nu, 5.0) +
        20093793097297920.0 * @core_math.pow(nu, 6.0) +
        1064653203181568.0 * @core_math.pow(nu, 7.0) +
        43464925046400.0 * @core_math.pow(nu, 8.0) +
        1367576999360.0 * @core_math.pow(nu, 9.0) +
        32898946080.0 * @core_math.pow(nu, 10.0) +
        594363952.0 * @core_math.pow(nu, 11.0) +
        7807800.0 * @core_math.pow(nu, 12.0) +
        70420.0 * @core_math.pow(nu, 13.0) +
        390.0 * @core_math.pow(nu, 14.0) +
        @core_math.pow(nu, 15.0)
      ) +
      20349.0 *
      @core_math.pow(lambda, 5.0) *
      (
        6643444416994344960000.0 +
        5030437118489395200000.0 * nu +
        1761238883029745664000.0 * @core_math.pow(nu, 2.0) +
        378627765687838310400.0 * @core_math.pow(nu, 3.0) +
        55961715944750383104.0 * @core_math.pow(nu, 4.0) +
        6032136694857728000.0 * @core_math.pow(nu, 5.0) +
        490699245164011520.0 * @core_math.pow(nu, 6.0) +
        30740325129113600.0 * @core_math.pow(nu, 7.0) +
        1499302453645568.0 * @core_math.pow(nu, 8.0) +
        57140695040000.0 * @core_math.pow(nu, 9.0) +
        1696566460160.0 * @core_math.pow(nu, 10.0) +
        38842585600.0 * @core_math.pow(nu, 11.0) +
        672441952.0 * @core_math.pow(nu, 12.0) +
        8512000.0 * @core_math.pow(nu, 13.0) +
        74320.0 * @core_math.pow(nu, 14.0) +
        400.0 * @core_math.pow(nu, 15.0) +
        @core_math.pow(nu, 16.0)
      ) +
      5985.0 *
      @core_math.pow(lambda, 4.0) *
      (
        53147555335954759680000.0 +
        46886941364909506560000.0 * nu +
        19120348182727360512000.0 * @core_math.pow(nu, 2.0) +
        4790261008532452147200.0 * @core_math.pow(nu, 3.0) +
        826321493245841375232.0 * @core_math.pow(nu, 4.0) +
        104218809503612207104.0 * @core_math.pow(nu, 5.0) +
        9957730656169820160.0 * @core_math.pow(nu, 6.0) +
        736621846196920320.0 * @core_math.pow(nu, 7.0) +
        42734744758278144.0 * @core_math.pow(nu, 8.0) +
        1956428013965568.0 * @core_math.pow(nu, 9.0) +
        70713226721280.0 * @core_math.pow(nu, 10.0) +
        2007307144960.0 * @core_math.pow(nu, 11.0) +
        44222121216.0 * @core_math.pow(nu, 12.0) +
        740537952.0 * @core_math.pow(nu, 13.0) +
        9106560.0 * @core_math.pow(nu, 14.0) +
        77520.0 * @core_math.pow(nu, 15.0) +
        408.0 * @core_math.pow(nu, 16.0) +
        @core_math.pow(nu, 17.0)
      ) +
      1330.0 *
      @core_math.pow(lambda, 3.0) *
      (
        318885332015728558080000.0 +
        334469203525411799040000.0 * nu +
        161609030461273669632000.0 * @core_math.pow(nu, 2.0) +
        47861914233922073395200.0 * @core_math.pow(nu, 3.0) +
        9748189968007500398592.0 * @core_math.pow(nu, 4.0) +
        1451634350267514617856.0 * @core_math.pow(nu, 5.0) +
        163965193440631128064.0 * @core_math.pow(nu, 6.0) +
        14377461733351342080.0 * @core_math.pow(nu, 7.0) +
        993030314746589184.0 * @core_math.pow(nu, 8.0) +
        54473312842071552.0 * @core_math.pow(nu, 9.0) +
        2380707374293248.0 * @core_math.pow(nu, 10.0) +
        82757069591040.0 * @core_math.pow(nu, 11.0) +
        2272639872256.0 * @core_math.pow(nu, 12.0) +
        48665348928.0 * @core_math.pow(nu, 13.0) +
        795177312.0 * @core_math.pow(nu, 14.0) +
        9571680.0 * @core_math.pow(nu, 15.0) +
        79968.0 * @core_math.pow(nu, 16.0) +
        414.0 * @core_math.pow(nu, 17.0) +
        @core_math.pow(nu, 18.0)
      ) +
      210.0 *
      @core_math.pow(lambda, 2.0) *
      (
        1275541328062914232320000.0 +
        1656762146117375754240000.0 * nu +
        980905325370506477568000.0 * @core_math.pow(nu, 2.0) +
        353056687396961963212800.0 * @core_math.pow(nu, 3.0) +
        86854674105952074989568.0 * @core_math.pow(nu, 4.0) +
        15554727369077558870016.0 * @core_math.pow(nu, 5.0) +
        2107495124030039130112.0 * @core_math.pow(nu, 6.0) +
        221475040374036496384.0 * @core_math.pow(nu, 7.0) +
        18349582992337698816.0 * @core_math.pow(nu, 8.0) +
        1210923566114875392.0 * @core_math.pow(nu, 9.0) +
        63996142339244544.0 * @core_math.pow(nu, 10.0) +
        2711735652657408.0 * @core_math.pow(nu, 11.0) +
        91847629080064.0 * @core_math.pow(nu, 12.0) +
        2467301267968.0 * @core_math.pow(nu, 13.0) +
        51846058176.0 * @core_math.pow(nu, 14.0) +
        833464032.0 * @core_math.pow(nu, 15.0) +
        9891552.0 * @core_math.pow(nu, 16.0) +
        81624.0 * @core_math.pow(nu, 17.0) +
        418.0 * @core_math.pow(nu, 18.0) +
        @core_math.pow(nu, 19.0)
      ) +
      21.0 *
      lambda *
      (
        2551082656125828464640000.0 +
        4589065620297665740800000.0 * nu +
        3618572796858388709376000.0 * @core_math.pow(nu, 2.0) +
        1687018700164430403993600.0 * @core_math.pow(nu, 3.0) +
        526766035608866113191936.0 * @core_math.pow(nu, 4.0) +
        117964128844107192729600.0 * @core_math.pow(nu, 5.0) +
        19769717617137637130240.0 * @core_math.pow(nu, 6.0) +
        2550445204778112122880.0 * @core_math.pow(nu, 7.0) +
        258174206358711894016.0 * @core_math.pow(nu, 8.0) +
        20771430124567449600.0 * @core_math.pow(nu, 9.0) +
        1338915850793364480.0 * @core_math.pow(nu, 10.0) +
        69419613644559360.0 * @core_math.pow(nu, 11.0) +
        2895430910817536.0 * @core_math.pow(nu, 12.0) +
        96782231616000.0 * @core_math.pow(nu, 13.0) +
        2570993384320.0 * @core_math.pow(nu, 14.0) +
        53512986240.0 * @core_math.pow(nu, 15.0) +
        853247136.0 * @core_math.pow(nu, 16.0) +
        10054800.0 * @core_math.pow(nu, 17.0) +
        82460.0 * @core_math.pow(nu, 18.0) +
        420.0 * @core_math.pow(nu, 19.0) +
        @core_math.pow(nu, 20.0)
      ) +
      nu *
      (
        2551082656125828464640000.0 +
        4589065620297665740800000.0 * nu +
        3618572796858388709376000.0 * @core_math.pow(nu, 2.0) +
        1687018700164430403993600.0 * @core_math.pow(nu, 3.0) +
        526766035608866113191936.0 * @core_math.pow(nu, 4.0) +
        117964128844107192729600.0 * @core_math.pow(nu, 5.0) +
        19769717617137637130240.0 * @core_math.pow(nu, 6.0) +
        2550445204778112122880.0 * @core_math.pow(nu, 7.0) +
        258174206358711894016.0 * @core_math.pow(nu, 8.0) +
        20771430124567449600.0 * @core_math.pow(nu, 9.0) +
        1338915850793364480.0 * @core_math.pow(nu, 10.0) +
        69419613644559360.0 * @core_math.pow(nu, 11.0) +
        2895430910817536.0 * @core_math.pow(nu, 12.0) +
        96782231616000.0 * @core_math.pow(nu, 13.0) +
        2570993384320.0 * @core_math.pow(nu, 14.0) +
        53512986240.0 * @core_math.pow(nu, 15.0) +
        853247136.0 * @core_math.pow(nu, 16.0) +
        10054800.0 * @core_math.pow(nu, 17.0) +
        82460.0 * @core_math.pow(nu, 18.0) +
        420.0 * @core_math.pow(nu, 19.0) +
        @core_math.pow(nu, 20.0)
      )
    22 =>
      @core_math.pow(lambda, 22.0) +
      22.0 * @core_math.pow(lambda, 21.0) * (42.0 + nu) +
      231.0 *
      @core_math.pow(lambda, 20.0) *
      (1680.0 + 82.0 * nu + @core_math.pow(nu, 2.0)) +
      1540.0 *
      @core_math.pow(lambda, 19.0) *
      (
        63840.0 +
        4796.0 * nu +
        120.0 * @core_math.pow(nu, 2.0) +
        @core_math.pow(nu, 3.0)
      ) +
      7315.0 *
      @core_math.pow(lambda, 18.0) *
      (
        2298240.0 +
        236496.0 * nu +
        9116.0 * @core_math.pow(nu, 2.0) +
        156.0 * @core_math.pow(nu, 3.0) +
        @core_math.pow(nu, 4.0)
      ) +
      26334.0 *
      @core_math.pow(lambda, 17.0) *
      (
        78140160.0 +
        10339104.0 * nu +
        546440.0 * @core_math.pow(nu, 2.0) +
        14420.0 * @core_math.pow(nu, 3.0) +
        190.0 * @core_math.pow(nu, 4.0) +
        @core_math.pow(nu, 5.0)
      ) +
      74613.0 *
      @core_math.pow(lambda, 16.0) *
      (
        2500485120.0 +
        408991488.0 * nu +
        27825184.0 * @core_math.pow(nu, 2.0) +
        1007880.0 * @core_math.pow(nu, 3.0) +
        20500.0 * @core_math.pow(nu, 4.0) +
        222.0 * @core_math.pow(nu, 5.0) +
        @core_math.pow(nu, 6.0)
      ) +
      170544.0 *
      @core_math.pow(lambda, 15.0) *
      (
        75014553600.0 +
        14770229760.0 * nu +
        1243747008.0 * @core_math.pow(nu, 2.0) +
        58061584.0 * @core_math.pow(nu, 3.0) +
        1622880.0 * @core_math.pow(nu, 4.0) +
        27160.0 * @core_math.pow(nu, 5.0) +
        252.0 * @core_math.pow(nu, 6.0) +
        @core_math.pow(nu, 7.0)
      ) +
      319770.0 *
      @core_math.pow(lambda, 14.0) *
      (
        2100407500800.0 +
        488580986880.0 * nu +
        49595145984.0 * @core_math.pow(nu, 2.0) +
        2869471360.0 * @core_math.pow(nu, 3.0) +
        103502224.0 * @core_math.pow(nu, 4.0) +
        2383360.0 * @core_math.pow(nu, 5.0) +
        34216.0 * @core_math.pow(nu, 6.0) +
        280.0 * @core_math.pow(nu, 7.0) +
        @core_math.pow(nu, 8.0)
      ) +
      497420.0 *
      @core_math.pow(lambda, 13.0) *
      (
        54610595020800.0 +
        14803513159680.0 * nu +
        1778054782464.0 * @core_math.pow(nu, 2.0) +
        124201401344.0 * @core_math.pow(nu, 3.0) +
        5560529184.0 * @core_math.pow(nu, 4.0) +
        165469584.0 * @core_math.pow(nu, 5.0) +
        3272976.0 * @core_math.pow(nu, 6.0) +
        41496.0 * @core_math.pow(nu, 7.0) +
        306.0 * @core_math.pow(nu, 8.0) +
        @core_math.pow(nu, 9.0)
      ) +
      646646.0 *
      @core_math.pow(lambda, 12.0) *
      (
        1310654280499200.0 +
        409894910853120.0 * nu +
        57476827938816.0 * @core_math.pow(nu, 2.0) +
        4758888414720.0 * @core_math.pow(nu, 3.0) +
        257654101760.0 * @core_math.pow(nu, 4.0) +
        9531799200.0 * @core_math.pow(nu, 5.0) +
        244021008.0 * @core_math.pow(nu, 6.0) +
        4268880.0 * @core_math.pow(nu, 7.0) +
        48840.0 * @core_math.pow(nu, 8.0) +
        330.0 * @core_math.pow(nu, 9.0) +
        @core_math.pow(nu, 10.0)
      ) +
      705432.0 *
      @core_math.pow(lambda, 11.0) *
      (
        28834394170982400.0 +
        10328342319267840.0 * nu +
        1674385125507072.0 * @core_math.pow(nu, 2.0) +
        162172373062656.0 * @core_math.pow(nu, 3.0) +
        10427278653440.0 * @core_math.pow(nu, 4.0) +
        467353684160.0 * @core_math.pow(nu, 5.0) +
        14900261376.0 * @core_math.pow(nu, 6.0) +
        337936368.0 * @core_math.pow(nu, 7.0) +
        5343360.0 * @core_math.pow(nu, 8.0) +
        56100.0 * @core_math.pow(nu, 9.0) +
        352.0 * @core_math.pow(nu, 10.0) +
        @core_math.pow(nu, 11.0)
      ) +
      646646.0 *
      @core_math.pow(lambda, 10.0) *
      (
        576687883419648000.0 +
        235401240556339200.0 * nu +
        43816044829409280.0 * @core_math.pow(nu, 2.0) +
        4917832586760192.0 * @core_math.pow(nu, 3.0) +
        370717946131456.0 * @core_math.pow(nu, 4.0) +
        19774352336640.0 * @core_math.pow(nu, 5.0) +
        765358911680.0 * @core_math.pow(nu, 6.0) +
        21658988736.0 * @core_math.pow(nu, 7.0) +
        444803568.0 * @core_math.pow(nu, 8.0) +
        6465360.0 * @core_math.pow(nu, 9.0) +
        63140.0 * @core_math.pow(nu, 10.0) +
        372.0 * @core_math.pow(nu, 11.0) +
        @core_math.pow(nu, 12.0)
      ) +
      497420.0 *
      @core_math.pow(lambda, 9.0) *
      (
        10380381901553664000.0 +
        4813910213433753600.0 * nu +
        1024090047485706240.0 * @core_math.pow(nu, 2.0) +
        132337031391092736.0 * @core_math.pow(nu, 3.0) +
        11590755617126400.0 * @core_math.pow(nu, 4.0) +
        726656288190976.0 * @core_math.pow(nu, 5.0) +
        33550812746880.0 * @core_math.pow(nu, 6.0) +
        1155220708928.0 * @core_math.pow(nu, 7.0) +
        29665452960.0 * @core_math.pow(nu, 8.0) +
        561180048.0 * @core_math.pow(nu, 9.0) +
        7601880.0 * @core_math.pow(nu, 10.0) +
        69836.0 * @core_math.pow(nu, 11.0) +
        390.0 * @core_math.pow(nu, 12.0) +
        @core_math.pow(nu, 13.0)
      ) +
      319770.0 *
      @core_math.pow(lambda, 8.0) *
      (
        166086110424858624000.0 +
        87402945316493721600.0 * nu +
        21199350973205053440.0 * @core_math.pow(nu, 2.0) +
        3141482549743190016.0 * @core_math.pow(nu, 3.0) +
        317789121265115136.0 * @core_math.pow(nu, 4.0) +
        23217256228182016.0 * @core_math.pow(nu, 5.0) +
        1263469292141056.0 * @core_math.pow(nu, 6.0) +
        52034344089728.0 * @core_math.pow(nu, 7.0) +
        1629867956288.0 * @core_math.pow(nu, 8.0) +
        38644333728.0 * @core_math.pow(nu, 9.0) +
        682810128.0 * @core_math.pow(nu, 10.0) +
        8719256.0 * @core_math.pow(nu, 11.0) +
        76076.0 * @core_math.pow(nu, 12.0) +
        406.0 * @core_math.pow(nu, 13.0) +
        @core_math.pow(nu, 14.0)
      ) +
      170544.0 *
      @core_math.pow(lambda, 7.0) *
      (
        2325205545948020736000.0 +
        1389727344855770726400.0 * nu +
        384193858941364469760.0 * @core_math.pow(nu, 2.0) +
        65180106669609713664.0 * @core_math.pow(nu, 3.0) +
        7590530247454801920.0 * @core_math.pow(nu, 4.0) +
        642830708459663360.0 * @core_math.pow(nu, 5.0) +
        40905826318156800.0 * @core_math.pow(nu, 6.0) +
        1991950109397248.0 * @core_math.pow(nu, 7.0) +
        74852495477760.0 * @core_math.pow(nu, 8.0) +
        2170888628480.0 * @core_math.pow(nu, 9.0) +
        48203675520.0 * @core_math.pow(nu, 10.0) +
        804879712.0 * @core_math.pow(nu, 11.0) +
        9784320.0 * @core_math.pow(nu, 12.0) +
        81760.0 * @core_math.pow(nu, 13.0) +
        420.0 * @core_math.pow(nu, 14.0) +
        @core_math.pow(nu, 15.0)
      ) +
      74613.0 *
      @core_math.pow(lambda, 6.0) *
      (
        27902466551376248832000.0 +
        19001933684217269452800.0 * nu +
        6000053652152144363520.0 * @core_math.pow(nu, 2.0) +
        1166355138976681033728.0 * @core_math.pow(nu, 3.0) +
        156266469639067336704.0 * @core_math.pow(nu, 4.0) +
        15304498748970762240.0 * @core_math.pow(nu, 5.0) +
        1133700624277544960.0 * @core_math.pow(nu, 6.0) +
        64809227630923776.0 * @core_math.pow(nu, 7.0) +
        2890180055130368.0 * @core_math.pow(nu, 8.0) +
        100903159019520.0 * @core_math.pow(nu, 9.0) +
        2749332734720.0 * @core_math.pow(nu, 10.0) +
        57862232064.0 * @core_math.pow(nu, 11.0) +
        922291552.0 * @core_math.pow(nu, 12.0) +
        10765440.0 * @core_math.pow(nu, 13.0) +
        86800.0 * @core_math.pow(nu, 14.0) +
        432.0 * @core_math.pow(nu, 15.0) +
        @core_math.pow(nu, 16.0)
      ) +
      26334.0 *
      @core_math.pow(lambda, 5.0) *
      (
        279024665513762488320000.0 +
        217921803393548943360000.0 * nu +
        79002470205738713088000.0 * @core_math.pow(nu, 2.0) +
        17663605041918954700800.0 * @core_math.pow(nu, 3.0) +
        2729019835367354400768.0 * @core_math.pow(nu, 4.0) +
        309311457128774959104.0 * @core_math.pow(nu, 5.0) +
        26641504991746211840.0 * @core_math.pow(nu, 6.0) +
        1781792900586782720.0 * @core_math.pow(nu, 7.0) +
        93711028182227456.0 * @core_math.pow(nu, 8.0) +
        3899211645325568.0 * @core_math.pow(nu, 9.0) +
        128396486366720.0 * @core_math.pow(nu, 10.0) +
        3327955055360.0 * @core_math.pow(nu, 11.0) +
        67085147584.0 * @core_math.pow(nu, 12.0) +
        1029945952.0 * @core_math.pow(nu, 13.0) +
        11633440.0 * @core_math.pow(nu, 14.0) +
        91120.0 * @core_math.pow(nu, 15.0) +
        442.0 * @core_math.pow(nu, 16.0) +
        @core_math.pow(nu, 17.0)
      ) +
      7315.0 *
      @core_math.pow(lambda, 4.0) *
      (
        2232197324110099906560000.0 +
        2022399092662154035200000.0 * nu +
        849941565039458648064000.0 * @core_math.pow(nu, 2.0) +
        220311310541090350694400.0 * @core_math.pow(nu, 3.0) +
        39495763724857789906944.0 * @core_math.pow(nu, 4.0) +
        5203511492397554073600.0 * @core_math.pow(nu, 5.0) +
        522443497062744653824.0 * @core_math.pow(nu, 6.0) +
        40895848196440473600.0 * @core_math.pow(nu, 7.0) +
        2531481126044602368.0 * @core_math.pow(nu, 8.0) +
        124904721344832000.0 * @core_math.pow(nu, 9.0) +
        4926383536259328.0 * @core_math.pow(nu, 10.0) +
        155020126809600.0 * @core_math.pow(nu, 11.0) +
        3864636236032.0 * @core_math.pow(nu, 12.0) +
        75324715200.0 * @core_math.pow(nu, 13.0) +
        1123013472.0 * @core_math.pow(nu, 14.0) +
        12362400.0 * @core_math.pow(nu, 15.0) +
        94656.0 * @core_math.pow(nu, 16.0) +
        450.0 * @core_math.pow(nu, 17.0) +
        @core_math.pow(nu, 18.0)
      ) +
      1540.0 *
      @core_math.pow(lambda, 3.0) *
      (
        13393183944660599439360000.0 +
        14366591880083024117760000.0 * nu +
        7122048482898905923584000.0 * @core_math.pow(nu, 2.0) +
        2171809428286000752230400.0 * @core_math.pow(nu, 3.0) +
        457285892890237090136064.0 * @core_math.pow(nu, 4.0) +
        70716832679243114348544.0 * @core_math.pow(nu, 5.0) +
        8338172474774021996544.0 * @core_math.pow(nu, 6.0) +
        767818586241387495424.0 * @core_math.pow(nu, 7.0) +
        56084734952708087808.0 * @core_math.pow(nu, 8.0) +
        3280909454113594368.0 * @core_math.pow(nu, 9.0) +
        154463022562387968.0 * @core_math.pow(nu, 10.0) +
        5856504297116928.0 * @core_math.pow(nu, 11.0) +
        178207944225792.0 * @core_math.pow(nu, 12.0) +
        4316584527232.0 * @core_math.pow(nu, 13.0) +
        82062796032.0 * @core_math.pow(nu, 14.0) +
        1197187872.0 * @core_math.pow(nu, 15.0) +
        12930336.0 * @core_math.pow(nu, 16.0) +
        97356.0 * @core_math.pow(nu, 17.0) +
        456.0 * @core_math.pow(nu, 18.0) +
        @core_math.pow(nu, 19.0)
      ) +
      231.0 *
      @core_math.pow(lambda, 2.0) *
      (
        53572735778642397757440000.0 +
        70859551464992695910400000.0 * nu +
        42854785811678647812096000.0 * @core_math.pow(nu, 2.0) +
        15809286196042908932505600.0 * @core_math.pow(nu, 3.0) +
        4000952999846949112774656.0 * @core_math.pow(nu, 4.0) +
        740153223607209547530240.0 * @core_math.pow(nu, 5.0) +
        104069522578339202334720.0 * @core_math.pow(nu, 6.0) +
        11409446819739571978240.0 * @core_math.pow(nu, 7.0) +
        992157526052219846656.0 * @core_math.pow(nu, 8.0) +
        69208372769162465280.0 * @core_math.pow(nu, 9.0) +
        3898761544363146240.0 * @core_math.pow(nu, 10.0) +
        177889039750855680.0 * @core_math.pow(nu, 11.0) +
        6569336074020096.0 * @core_math.pow(nu, 12.0) +
        195474282334720.0 * @core_math.pow(nu, 13.0) +
        4644835711360.0 * @core_math.pow(nu, 14.0) +
        86851547520.0 * @core_math.pow(nu, 15.0) +
        1248909216.0 * @core_math.pow(nu, 16.0) +
        13319760.0 * @core_math.pow(nu, 17.0) +
        99180.0 * @core_math.pow(nu, 18.0) +
        460.0 * @core_math.pow(nu, 19.0) +
        @core_math.pow(nu, 20.0)
      ) +
      22.0 *
      lambda *
      (
        107145471557284795514880000.0 +
        195291838708627789578240000.0 * nu +
        156569123088349991534592000.0 * @core_math.pow(nu, 2.0) +
        74473358203764465677107200.0 * @core_math.pow(nu, 3.0) +
        23811192195736807158054912.0 * @core_math.pow(nu, 4.0) +
        5481259447061368207835136.0 * @core_math.pow(nu, 5.0) +
        948292268763887952199680.0 * @core_math.pow(nu, 6.0) +
        126888416217818346291200.0 * @core_math.pow(nu, 7.0) +
        13393761871844011671552.0 * @core_math.pow(nu, 8.0) +
        1130574271590544777216.0 * @core_math.pow(nu, 9.0) +
        77005895857888757760.0 * @core_math.pow(nu, 10.0) +
        4254539623864857600.0 * @core_math.pow(nu, 11.0) +
        191027711898895872.0 * @core_math.pow(nu, 12.0) +
        6960284638689536.0 * @core_math.pow(nu, 13.0) +
        204763953757440.0 * @core_math.pow(nu, 14.0) +
        4818538806400.0 * @core_math.pow(nu, 15.0) +
        89349365952.0 * @core_math.pow(nu, 16.0) +
        1275548736.0 * @core_math.pow(nu, 17.0) +
        13518120.0 * @core_math.pow(nu, 18.0) +
        100100.0 * @core_math.pow(nu, 19.0) +
        462.0 * @core_math.pow(nu, 20.0) +
        @core_math.pow(nu, 21.0)
      ) +
      nu *
      (
        107145471557284795514880000.0 +
        195291838708627789578240000.0 * nu +
        156569123088349991534592000.0 * @core_math.pow(nu, 2.0) +
        74473358203764465677107200.0 * @core_math.pow(nu, 3.0) +
        23811192195736807158054912.0 * @core_math.pow(nu, 4.0) +
        5481259447061368207835136.0 * @core_math.pow(nu, 5.0) +
        948292268763887952199680.0 * @core_math.pow(nu, 6.0) +
        126888416217818346291200.0 * @core_math.pow(nu, 7.0) +
        13393761871844011671552.0 * @core_math.pow(nu, 8.0) +
        1130574271590544777216.0 * @core_math.pow(nu, 9.0) +
        77005895857888757760.0 * @core_math.pow(nu, 10.0) +
        4254539623864857600.0 * @core_math.pow(nu, 11.0) +
        191027711898895872.0 * @core_math.pow(nu, 12.0) +
        6960284638689536.0 * @core_math.pow(nu, 13.0) +
        204763953757440.0 * @core_math.pow(nu, 14.0) +
        4818538806400.0 * @core_math.pow(nu, 15.0) +
        89349365952.0 * @core_math.pow(nu, 16.0) +
        1275548736.0 * @core_math.pow(nu, 17.0) +
        13518120.0 * @core_math.pow(nu, 18.0) +
        100100.0 * @core_math.pow(nu, 19.0) +
        462.0 * @core_math.pow(nu, 20.0) +
        @core_math.pow(nu, 21.0)
      )
    23 =>
      @core_math.pow(lambda, 23.0) +
      23.0 * @core_math.pow(lambda, 22.0) * (44.0 + nu) +
      253.0 *
      @core_math.pow(lambda, 21.0) *
      (1848.0 + 86.0 * nu + @core_math.pow(nu, 2.0)) +
      1771.0 *
      @core_math.pow(lambda, 20.0) *
      (
        73920.0 +
        5288.0 * nu +
        126.0 * @core_math.pow(nu, 2.0) +
        @core_math.pow(nu, 3.0)
      ) +
      8855.0 *
      @core_math.pow(lambda, 19.0) *
      (
        2808960.0 +
        274864.0 * nu +
        10076.0 * @core_math.pow(nu, 2.0) +
        164.0 * @core_math.pow(nu, 3.0) +
        @core_math.pow(nu, 4.0)
      ) +
      33649.0 *
      @core_math.pow(lambda, 18.0) *
      (
        101122560.0 +
        12704064.0 * nu +
        637600.0 * @core_math.pow(nu, 2.0) +
        15980.0 * @core_math.pow(nu, 3.0) +
        200.0 * @core_math.pow(nu, 4.0) +
        @core_math.pow(nu, 5.0)
      ) +
      100947.0 *
      @core_math.pow(lambda, 17.0) *
      (
        3438167040.0 +
        533060736.0 * nu +
        34382464.0 * @core_math.pow(nu, 2.0) +
        1180920.0 * @core_math.pow(nu, 3.0) +
        22780.0 * @core_math.pow(nu, 4.0) +
        234.0 * @core_math.pow(nu, 5.0) +
        @core_math.pow(nu, 6.0)
      ) +
      245157.0 *
      @core_math.pow(lambda, 16.0) *
      (
        110021345280.0 +
        20496110592.0 * nu +
        1633299584.0 * @core_math.pow(nu, 2.0) +
        72171904.0 * @core_math.pow(nu, 3.0) +
        1909880.0 * @core_math.pow(nu, 4.0) +
        30268.0 * @core_math.pow(nu, 5.0) +
        266.0 * @core_math.pow(nu, 6.0) +
        @core_math.pow(nu, 7.0)
      ) +
      490314.0 *
      @core_math.pow(lambda, 15.0) *
      (
        3300640358400.0 +
        724904663040.0 * nu +
        69495098112.0 * @core_math.pow(nu, 2.0) +
        3798456704.0 * @core_math.pow(nu, 3.0) +
        129468304.0 * @core_math.pow(nu, 4.0) +
        2817920.0 * @core_math.pow(nu, 5.0) +
        38248.0 * @core_math.pow(nu, 6.0) +
        296.0 * @core_math.pow(nu, 7.0) +
        @core_math.pow(nu, 8.0)
      ) +
      817190.0 *
      @core_math.pow(lambda, 14.0) *
      (
        92417930035200.0 +
        23597970923520.0 * nu +
        2670767410176.0 * @core_math.pow(nu, 2.0) +
        175851885824.0 * @core_math.pow(nu, 3.0) +
        7423569216.0 * @core_math.pow(nu, 4.0) +
        208370064.0 * @core_math.pow(nu, 5.0) +
        3888864.0 * @core_math.pow(nu, 6.0) +
        46536.0 * @core_math.pow(nu, 7.0) +
        324.0 * @core_math.pow(nu, 8.0) +
        @core_math.pow(nu, 9.0)
      ) +
      1144066.0 *
      @core_math.pow(lambda, 13.0) *
      (
        2402866180915200.0 +
        705965174046720.0 * nu +
        93037923588096.0 * @core_math.pow(nu, 2.0) +
        7242916441600.0 * @core_math.pow(nu, 3.0) +
        368864685440.0 * @core_math.pow(nu, 4.0) +
        12841190880.0 * @core_math.pow(nu, 5.0) +
        309480528.0 * @core_math.pow(nu, 6.0) +
        5098800.0 * @core_math.pow(nu, 7.0) +
        54960.0 * @core_math.pow(nu, 8.0) +
        350.0 * @core_math.pow(nu, 9.0) +
        @core_math.pow(nu, 10.0)
      ) +
      1352078.0 *
      @core_math.pow(lambda, 12.0) *
      (
        57668788341964800.0 +
        19346030358036480.0 * nu +
        2938875340161024.0 * @core_math.pow(nu, 2.0) +
        266867918186496.0 * @core_math.pow(nu, 3.0) +
        16095668892160.0 * @core_math.pow(nu, 4.0) +
        677053266560.0 * @core_math.pow(nu, 5.0) +
        20268723552.0 * @core_math.pow(nu, 6.0) +
        431851728.0 * @core_math.pow(nu, 7.0) +
        6417840.0 * @core_math.pow(nu, 8.0) +
        63360.0 * @core_math.pow(nu, 9.0) +
        374.0 * @core_math.pow(nu, 10.0) +
        @core_math.pow(nu, 11.0)
      ) +
      1352078.0 *
      @core_math.pow(lambda, 11.0) *
      (
        1268713343523225600.0 +
        483281456218767360.0 * nu +
        84001287841579008.0 * @core_math.pow(nu, 2.0) +
        8809969540263936.0 * @core_math.pow(nu, 3.0) +
        620972633814016.0 * @core_math.pow(nu, 4.0) +
        30990840756480.0 * @core_math.pow(nu, 5.0) +
        1122965184704.0 * @core_math.pow(nu, 6.0) +
        29769461568.0 * @core_math.pow(nu, 7.0) +
        573044208.0 * @core_math.pow(nu, 8.0) +
        7811760.0 * @core_math.pow(nu, 9.0) +
        71588.0 * @core_math.pow(nu, 10.0) +
        396.0 * @core_math.pow(nu, 11.0) +
        @core_math.pow(nu, 12.0)
      ) +
      1144066.0 *
      @core_math.pow(lambda, 10.0) *
      (
        25374266870464512000.0 +
        10934342467898572800.0 * nu +
        2163307213050347520.0 * @core_math.pow(nu, 2.0) +
        260200678646857728.0 * @core_math.pow(nu, 3.0) +
        21229422216544256.0 * @core_math.pow(nu, 4.0) +
        1240789448943616.0 * @core_math.pow(nu, 5.0) +
        53450144450560.0 * @core_math.pow(nu, 6.0) +
        1718354416064.0 * @core_math.pow(nu, 7.0) +
        41230345728.0 * @core_math.pow(nu, 8.0) +
        729279408.0 * @core_math.pow(nu, 9.0) +
        9243520.0 * @core_math.pow(nu, 10.0) +
        79508.0 * @core_math.pow(nu, 11.0) +
        416.0 * @core_math.pow(nu, 12.0) +
        @core_math.pow(nu, 13.0)
      ) +
      817190.0 *
      @core_math.pow(lambda, 9.0) *
      (
        456736803668361216000.0 +
        222192431292638822400.0 * nu +
        49873872302804828160.0 * @core_math.pow(nu, 2.0) +
        6846919428693786624.0 * @core_math.pow(nu, 3.0) +
        642330278544654336.0 * @core_math.pow(nu, 4.0) +
        43563632297529344.0 * @core_math.pow(nu, 5.0) +
        2202892049053696.0 * @core_math.pow(nu, 6.0) +
        84380523939712.0 * @core_math.pow(nu, 7.0) +
        2460500639168.0 * @core_math.pow(nu, 8.0) +
        54357375072.0 * @core_math.pow(nu, 9.0) +
        895662768.0 * @core_math.pow(nu, 10.0) +
        10674664.0 * @core_math.pow(nu, 11.0) +
        86996.0 * @core_math.pow(nu, 12.0) +
        434.0 * @core_math.pow(nu, 13.0) +
        @core_math.pow(nu, 14.0)
      ) +
      490314.0 *
      @core_math.pow(lambda, 8.0) *
      (
        7307788858693779456000.0 +
        4011815704350582374400.0 * nu +
        1020174388137516072960.0 * @core_math.pow(nu, 2.0) +
        159424583161905414144.0 * @core_math.pow(nu, 3.0) +
        17124203885408256000.0 * @core_math.pow(nu, 4.0) +
        1339348395305123840.0 * @core_math.pow(nu, 5.0) +
        78809905082388480.0 * @core_math.pow(nu, 6.0) +
        3552980432089088.0 * @core_math.pow(nu, 7.0) +
        123748534166400.0 * @core_math.pow(nu, 8.0) +
        3330218640320.0 * @core_math.pow(nu, 9.0) +
        68687979360.0 * @core_math.pow(nu, 10.0) +
        1066457392.0 * @core_math.pow(nu, 11.0) +
        12066600.0 * @core_math.pow(nu, 12.0) +
        93940.0 * @core_math.pow(nu, 13.0) +
        450.0 * @core_math.pow(nu, 14.0) +
        @core_math.pow(nu, 15.0)
      ) +
      245157.0 *
      @core_math.pow(lambda, 7.0) *
      (
        102309044021712912384000.0 +
        63473208719601932697600.0 * nu +
        18294257138275807395840.0 * @core_math.pow(nu, 2.0) +
        3252118552404191870976.0 * @core_math.pow(nu, 3.0) +
        399163437557620998144.0 * @core_math.pow(nu, 4.0) +
        35875081419679989760.0 * @core_math.pow(nu, 5.0) +
        2442687066458562560.0 * @core_math.pow(nu, 6.0) +
        128551631131635712.0 * @core_math.pow(nu, 7.0) +
        5285459910418688.0 * @core_math.pow(nu, 8.0) +
        170371595130880.0 * @core_math.pow(nu, 9.0) +
        4291850351360.0 * @core_math.pow(nu, 10.0) +
        83618382848.0 * @core_math.pow(nu, 11.0) +
        1235389792.0 * @core_math.pow(nu, 12.0) +
        13381760.0 * @core_math.pow(nu, 13.0) +
        100240.0 * @core_math.pow(nu, 14.0) +
        464.0 * @core_math.pow(nu, 15.0) +
        @core_math.pow(nu, 16.0)
      ) +
      100947.0 *
      @core_math.pow(lambda, 6.0) *
      (
        1227708528260554948608000.0 +
        863987548656936104755200.0 * nu +
        283004294378911621447680.0 * @core_math.pow(nu, 2.0) +
        57319679767126109847552.0 * @core_math.pow(nu, 3.0) +
        8042079803095643848704.0 * @core_math.pow(nu, 4.0) +
        829664414593780875264.0 * @core_math.pow(nu, 5.0) +
        65187326217182740480.0 * @core_math.pow(nu, 6.0) +
        3985306640038191104.0 * @core_math.pow(nu, 7.0) +
        191977150056659968.0 * @core_math.pow(nu, 8.0) +
        7329919051989248.0 * @core_math.pow(nu, 9.0) +
        221873799347200.0 * @core_math.pow(nu, 10.0) +
        5295270945536.0 * @core_math.pow(nu, 11.0) +
        98443060352.0 * @core_math.pow(nu, 12.0) +
        1395970912.0 * @core_math.pow(nu, 13.0) +
        14584640.0 * @core_math.pow(nu, 14.0) +
        105808.0 * @core_math.pow(nu, 15.0) +
        476.0 * @core_math.pow(nu, 16.0) +
        @core_math.pow(nu, 17.0)
      ) +
      33649.0 *
      @core_math.pow(lambda, 5.0) *
      (
        12277085282605549486080000.0 +
        9867584014829915996160000.0 * nu +
        3694030492446052319232000.0 * @core_math.pow(nu, 2.0) +
        856201092050172719923200.0 * @core_math.pow(nu, 3.0) +
        137740477798082548334592.0 * @core_math.pow(nu, 4.0) +
        16338723949033452601344.0 * @core_math.pow(nu, 5.0) +
        1481537676765608280064.0 * @core_math.pow(nu, 6.0) +
        105040392617564651520.0 * @core_math.pow(nu, 7.0) +
        5905078140604790784.0 * @core_math.pow(nu, 8.0) +
        265276340576552448.0 * @core_math.pow(nu, 9.0) +
        9548657045461248.0 * @core_math.pow(nu, 10.0) +
        274826508802560.0 * @core_math.pow(nu, 11.0) +
        6279701549056.0 * @core_math.pow(nu, 12.0) +
        112402769472.0 * @core_math.pow(nu, 13.0) +
        1541817312.0 * @core_math.pow(nu, 14.0) +
        15642720.0 * @core_math.pow(nu, 15.0) +
        110568.0 * @core_math.pow(nu, 16.0) +
        486.0 * @core_math.pow(nu, 17.0) +
        @core_math.pow(nu, 18.0)
      ) +
      8855.0 *
      @core_math.pow(lambda, 4.0) *
      (
        98216682260844395888640000.0 +
        91217757401244877455360000.0 * nu +
        39419827954398334550016000.0 * @core_math.pow(nu, 2.0) +
        10543639228847434078617600.0 * @core_math.pow(nu, 3.0) +
        1958124914434833106599936.0 * @core_math.pow(nu, 4.0) +
        268450269390350169145344.0 * @core_math.pow(nu, 5.0) +
        28191025363158318841856.0 * @core_math.pow(nu, 6.0) +
        2321860817706125492224.0 * @core_math.pow(nu, 7.0) +
        152281017742402977792.0 * @core_math.pow(nu, 8.0) +
        8027288865217210368.0 * @core_math.pow(nu, 9.0) +
        341665596940242432.0 * @core_math.pow(nu, 10.0) +
        11747269115881728.0 * @core_math.pow(nu, 11.0) +
        325064121195008.0 * @core_math.pow(nu, 12.0) +
        7178923704832.0 * @core_math.pow(nu, 13.0) +
        124737307968.0 * @core_math.pow(nu, 14.0) +
        1666959072.0 * @core_math.pow(nu, 15.0) +
        16527264.0 * @core_math.pow(nu, 16.0) +
        114456.0 * @core_math.pow(nu, 17.0) +
        494.0 * @core_math.pow(nu, 18.0) +
        @core_math.pow(nu, 19.0)
      ) +
      1771.0 *
      @core_math.pow(lambda, 3.0) *
      (
        589300093565066375331840000.0 +
        645523226668313660620800000.0 * nu +
        327736725127634884755456000.0 * @core_math.pow(nu, 2.0) +
        102681663327482939021721600.0 * @core_math.pow(nu, 3.0) +
        22292388715456432718217216.0 * @core_math.pow(nu, 4.0) +
        3568826530776934121472000.0 * @core_math.pow(nu, 5.0) +
        437596421569300082196480.0 * @core_math.pow(nu, 6.0) +
        42122190269395071795200.0 * @core_math.pow(nu, 7.0) +
        3235546924160543358976.0 * @core_math.pow(nu, 8.0) +
        200444750933706240000.0 * @core_math.pow(nu, 9.0) +
        10077282446858664960.0 * @core_math.pow(nu, 10.0) +
        412149211635532800.0 * @core_math.pow(nu, 11.0) +
        13697653843051776.0 * @core_math.pow(nu, 12.0) +
        368137663424000.0 * @core_math.pow(nu, 13.0) +
        7927347552640.0 * @core_math.pow(nu, 14.0) +
        134739062400.0 * @core_math.pow(nu, 15.0) +
        1766122656.0 * @core_math.pow(nu, 16.0) +
        17214000.0 * @core_math.pow(nu, 17.0) +
        117420.0 * @core_math.pow(nu, 18.0) +
        500.0 * @core_math.pow(nu, 19.0) +
        @core_math.pow(nu, 20.0)
      ) +
      253.0 *
      @core_math.pow(lambda, 2.0) *
      (
        2357200374260265501327360000.0 +
        3171393000238321017815040000.0 * nu +
        1956470127178853199642624000.0 * @core_math.pow(nu, 2.0) +
        738463378437566640842342400.0 * @core_math.pow(nu, 3.0) +
        191851218189308669894590464.0 * @core_math.pow(nu, 4.0) +
        36567694838564169204105216.0 * @core_math.pow(nu, 5.0) +
        5319212217054134450257920.0 * @core_math.pow(nu, 6.0) +
        606085182646880369377280.0 * @core_math.pow(nu, 7.0) +
        55064377966037245231104.0 * @core_math.pow(nu, 8.0) +
        4037325927895368318976.0 * @core_math.pow(nu, 9.0) +
        240753880721140899840.0 * @core_math.pow(nu, 10.0) +
        11725879293400796160.0 * @core_math.pow(nu, 11.0) +
        466939827007739904.0 * @core_math.pow(nu, 12.0) +
        15170204496747776.0 * @core_math.pow(nu, 13.0) +
        399847053634560.0 * @core_math.pow(nu, 14.0) +
        8466303802240.0 * @core_math.pow(nu, 15.0) +
        141803553024.0 * @core_math.pow(nu, 16.0) +
        1834978656.0 * @core_math.pow(nu, 17.0) +
        17683680.0 * @core_math.pow(nu, 18.0) +
        119420.0 * @core_math.pow(nu, 19.0) +
        504.0 * @core_math.pow(nu, 20.0) +
        @core_math.pow(nu, 21.0)
      ) +
      23.0 *
      lambda *
      (
        4714400748520531002654720000.0 +
        8699986374736907536957440000.0 * nu +
        7084333254596027417100288000.0 * @core_math.pow(nu, 2.0) +
        3433396884053986481327308800.0 * @core_math.pow(nu, 3.0) +
        1122165814816183980631523328.0 * @core_math.pow(nu, 4.0) +
        264986607866437008302800896.0 * @core_math.pow(nu, 5.0) +
        47206119272672438104621056.0 * @core_math.pow(nu, 6.0) +
        6531382582347895189012480.0 * @core_math.pow(nu, 7.0) +
        716213938578954859839488.0 * @core_math.pow(nu, 8.0) +
        63139029821827981869056.0 * @core_math.pow(nu, 9.0) +
        4518833689337650118656.0 * @core_math.pow(nu, 10.0) +
        264205639307942492160.0 * @core_math.pow(nu, 11.0) +
        12659758947416275968.0 * @core_math.pow(nu, 12.0) +
        497280236001235456.0 * @core_math.pow(nu, 13.0) +
        15969898604016896.0 * @core_math.pow(nu, 14.0) +
        416779661239040.0 * @core_math.pow(nu, 15.0) +
        8749910908288.0 * @core_math.pow(nu, 16.0) +
        145473510336.0 * @core_math.pow(nu, 17.0) +
        1870346016.0 * @core_math.pow(nu, 18.0) +
        17922520.0 * @core_math.pow(nu, 19.0) +
        120428.0 * @core_math.pow(nu, 20.0) +
        506.0 * @core_math.pow(nu, 21.0) +
        @core_math.pow(nu, 22.0)
      ) +
      nu *
      (
        4714400748520531002654720000.0 +
        8699986374736907536957440000.0 * nu +
        7084333254596027417100288000.0 * @core_math.pow(nu, 2.0) +
        3433396884053986481327308800.0 * @core_math.pow(nu, 3.0) +
        1122165814816183980631523328.0 * @core_math.pow(nu, 4.0) +
        264986607866437008302800896.0 * @core_math.pow(nu, 5.0) +
        47206119272672438104621056.0 * @core_math.pow(nu, 6.0) +
        6531382582347895189012480.0 * @core_math.pow(nu, 7.0) +
        716213938578954859839488.0 * @core_math.pow(nu, 8.0) +
        63139029821827981869056.0 * @core_math.pow(nu, 9.0) +
        4518833689337650118656.0 * @core_math.pow(nu, 10.0) +
        264205639307942492160.0 * @core_math.pow(nu, 11.0) +
        12659758947416275968.0 * @core_math.pow(nu, 12.0) +
        497280236001235456.0 * @core_math.pow(nu, 13.0) +
        15969898604016896.0 * @core_math.pow(nu, 14.0) +
        416779661239040.0 * @core_math.pow(nu, 15.0) +
        8749910908288.0 * @core_math.pow(nu, 16.0) +
        145473510336.0 * @core_math.pow(nu, 17.0) +
        1870346016.0 * @core_math.pow(nu, 18.0) +
        17922520.0 * @core_math.pow(nu, 19.0) +
        120428.0 * @core_math.pow(nu, 20.0) +
        506.0 * @core_math.pow(nu, 21.0) +
        @core_math.pow(nu, 22.0)
      )
    24 =>
      @core_math.pow(lambda, 24.0) +
      24.0 * @core_math.pow(lambda, 23.0) * (46.0 + nu) +
      276.0 *
      @core_math.pow(lambda, 22.0) *
      (2024.0 + 90.0 * nu + @core_math.pow(nu, 2.0)) +
      2024.0 *
      @core_math.pow(lambda, 21.0) *
      (
        85008.0 +
        5804.0 * nu +
        132.0 * @core_math.pow(nu, 2.0) +
        @core_math.pow(nu, 3.0)
      ) +
      10626.0 *
      @core_math.pow(lambda, 20.0) *
      (
        3400320.0 +
        317168.0 * nu +
        11084.0 * @core_math.pow(nu, 2.0) +
        172.0 * @core_math.pow(nu, 3.0) +
        @core_math.pow(nu, 4.0)
      ) +
      42504.0 *
      @core_math.pow(lambda, 19.0) *
      (
        129212160.0 +
        15452704.0 * nu +
        738360.0 * @core_math.pow(nu, 2.0) +
        17620.0 * @core_math.pow(nu, 3.0) +
        210.0 * @core_math.pow(nu, 4.0) +
        @core_math.pow(nu, 5.0)
      ) +
      134596.0 *
      @core_math.pow(lambda, 18.0) *
      (
        4651637760.0 +
        685509504.0 * nu +
        42033664.0 * @core_math.pow(nu, 2.0) +
        1372680.0 * @core_math.pow(nu, 3.0) +
        25180.0 * @core_math.pow(nu, 4.0) +
        246.0 * @core_math.pow(nu, 5.0) +
        @core_math.pow(nu, 6.0)
      ) +
      346104.0 *
      @core_math.pow(lambda, 17.0) *
      (
        158155683840.0 +
        27958960896.0 * nu +
        2114654080.0 * @core_math.pow(nu, 2.0) +
        88704784.0 * @core_math.pow(nu, 3.0) +
        2228800.0 * @core_math.pow(nu, 4.0) +
        33544.0 * @core_math.pow(nu, 5.0) +
        280.0 * @core_math.pow(nu, 6.0) +
        @core_math.pow(nu, 7.0)
      ) +
      735471.0 *
      @core_math.pow(lambda, 16.0) *
      (
        5060981882880.0 +
        1052842432512.0 * nu +
        95627891456.0 * @core_math.pow(nu, 2.0) +
        4953207168.0 * @core_math.pow(nu, 3.0) +
        160026384.0 * @core_math.pow(nu, 4.0) +
        3302208.0 * @core_math.pow(nu, 5.0) +
        42504.0 * @core_math.pow(nu, 6.0) +
        312.0 * @core_math.pow(nu, 7.0) +
        @core_math.pow(nu, 8.0)
      ) +
      1307504.0 *
      @core_math.pow(lambda, 15.0) *
      (
        151829456486400.0 +
        36646254858240.0 * nu +
        3921679176192.0 * @core_math.pow(nu, 2.0) +
        244224106496.0 * @core_math.pow(nu, 3.0) +
        9753998688.0 * @core_math.pow(nu, 4.0) +
        259092624.0 * @core_math.pow(nu, 5.0) +
        4577328.0 * @core_math.pow(nu, 6.0) +
        51864.0 * @core_math.pow(nu, 7.0) +
        342.0 * @core_math.pow(nu, 8.0) +
        @core_math.pow(nu, 9.0)
      ) +
      1961256.0 *
      @core_math.pow(lambda, 14.0) *
      (
        4251224781619200.0 +
        1177924592517120.0 * nu +
        146453271791616.0 * @core_math.pow(nu, 2.0) +
        10759954158080.0 * @core_math.pow(nu, 3.0) +
        517336069760.0 * @core_math.pow(nu, 4.0) +
        17008592160.0 * @core_math.pow(nu, 5.0) +
        387257808.0 * @core_math.pow(nu, 6.0) +
        6029520.0 * @core_math.pow(nu, 7.0) +
        61440.0 * @core_math.pow(nu, 8.0) +
        370.0 * @core_math.pow(nu, 9.0) +
        @core_math.pow(nu, 10.0)
      ) +
      2496144.0 *
      @core_math.pow(lambda, 13.0) *
      (
        110531844322099200.0 +
        34877264187064320.0 * nu +
        4985709659099136.0 * @core_math.pow(nu, 2.0) +
        426212079901696.0 * @core_math.pow(nu, 3.0) +
        24210691971840.0 * @core_math.pow(nu, 4.0) +
        959559465920.0 * @core_math.pow(nu, 5.0) +
        27077295168.0 * @core_math.pow(nu, 6.0) +
        544025328.0 * @core_math.pow(nu, 7.0) +
        7626960.0 * @core_math.pow(nu, 8.0) +
        71060.0 * @core_math.pow(nu, 9.0) +
        396.0 * @core_math.pow(nu, 10.0) +
        @core_math.pow(nu, 11.0)
      ) +
      2704156.0 *
      @core_math.pow(lambda, 12.0) *
      (
        2652764263730380800.0 +
        947586184811642880.0 * nu +
        154534296005443584.0 * @core_math.pow(nu, 2.0) +
        15214799576739840.0 * @core_math.pow(nu, 3.0) +
        1007268687225856.0 * @core_math.pow(nu, 4.0) +
        47240119153920.0 * @core_math.pow(nu, 5.0) +
        1609414549952.0 * @core_math.pow(nu, 6.0) +
        40133903040.0 * @core_math.pow(nu, 7.0) +
        727072368.0 * @core_math.pow(nu, 8.0) +
        9332400.0 * @core_math.pow(nu, 9.0) +
        80564.0 * @core_math.pow(nu, 10.0) +
        420.0 * @core_math.pow(nu, 11.0) +
        @core_math.pow(nu, 12.0)
      ) +
      2496144.0 *
      @core_math.pow(lambda, 11.0) *
      (
        58360813802068377600.0 +
        23499660329586524160.0 * nu +
        4347340696931401728.0 * @core_math.pow(nu, 2.0) +
        489259886693720064.0 * @core_math.pow(nu, 3.0) +
        37374710695708672.0 * @core_math.pow(nu, 4.0) +
        2046551308612096.0 * @core_math.pow(nu, 5.0) +
        82647239252864.0 * @core_math.pow(nu, 6.0) +
        2492360416832.0 * @core_math.pow(nu, 7.0) +
        56129495136.0 * @core_math.pow(nu, 8.0) +
        932385168.0 * @core_math.pow(nu, 9.0) +
        11104808.0 * @core_math.pow(nu, 10.0) +
        89804.0 * @core_math.pow(nu, 11.0) +
        442.0 * @core_math.pow(nu, 12.0) +
        @core_math.pow(nu, 13.0)
      ) +
      1961256.0 *
      @core_math.pow(lambda, 10.0) *
      (
        1167216276041367552000.0 +
        528354020393798860800.0 * nu +
        110446474268214558720.0 * @core_math.pow(nu, 2.0) +
        14132538430805803008.0 * @core_math.pow(nu, 3.0) +
        1236754100607893504.0 * @core_math.pow(nu, 4.0) +
        78305736867950592.0 * @core_math.pow(nu, 5.0) +
        3699496093669376.0 * @core_math.pow(nu, 6.0) +
        132494447589504.0 * @core_math.pow(nu, 7.0) +
        3614950319552.0 * @core_math.pow(nu, 8.0) +
        74777198496.0 * @core_math.pow(nu, 9.0) +
        1154481328.0 * @core_math.pow(nu, 10.0) +
        12900888.0 * @core_math.pow(nu, 11.0) +
        98644.0 * @core_math.pow(nu, 12.0) +
        462.0 * @core_math.pow(nu, 13.0) +
        @core_math.pow(nu, 14.0)
      ) +
      1307504.0 *
      @core_math.pow(lambda, 9.0) *
      (
        21009892968744615936000.0 +
        10677588643129747046400.0 * nu +
        2516390557221660917760.0 * @core_math.pow(nu, 2.0) +
        364832166022719012864.0 * @core_math.pow(nu, 3.0) +
        36394112241747886080.0 * @core_math.pow(nu, 4.0) +
        2646257364231004160.0 * @core_math.pow(nu, 5.0) +
        144896666553999360.0 * @core_math.pow(nu, 6.0) +
        6084396150280448.0 * @core_math.pow(nu, 7.0) +
        197563553341440.0 * @core_math.pow(nu, 8.0) +
        4960939892480.0 * @core_math.pow(nu, 9.0) +
        95557862400.0 * @core_math.pow(nu, 10.0) +
        1386697312.0 * @core_math.pow(nu, 11.0) +
        14676480.0 * @core_math.pow(nu, 12.0) +
        106960.0 * @core_math.pow(nu, 13.0) +
        480.0 * @core_math.pow(nu, 14.0) +
        @core_math.pow(nu, 15.0)
      ) +
      735471.0 *
      @core_math.pow(lambda, 8.0) *
      (
        336158287499913854976000.0 +
        191851311258820568678400.0 * nu +
        50939837558676321730560.0 * @core_math.pow(nu, 2.0) +
        8353705213585165123584.0 * @core_math.pow(nu, 3.0) +
        947137961890685190144.0 * @core_math.pow(nu, 4.0) +
        78734230069443952640.0 * @core_math.pow(nu, 5.0) +
        4964604029094993920.0 * @core_math.pow(nu, 6.0) +
        242247004958486528.0 * @core_math.pow(nu, 7.0) +
        9245413003743488.0 * @core_math.pow(nu, 8.0) +
        276938591621120.0 * @core_math.pow(nu, 9.0) +
        6489865690880.0 * @core_math.pow(nu, 10.0) +
        117745019392.0 * @core_math.pow(nu, 11.0) +
        1621520992.0 * @core_math.pow(nu, 12.0) +
        16387840.0 * @core_math.pow(nu, 13.0) +
        114640.0 * @core_math.pow(nu, 14.0) +
        496.0 * @core_math.pow(nu, 15.0) +
        @core_math.pow(nu, 16.0)
      ) +
      346104.0 *
      @core_math.pow(lambda, 7.0) *
      (
        4706216024998793969664000.0 +
        3022076645123401816473600.0 * nu +
        905009037080289072906240.0 * @core_math.pow(nu, 2.0) +
        167891710548868633460736.0 * @core_math.pow(nu, 3.0) +
        21613636680054757785600.0 * @core_math.pow(nu, 4.0) +
        2049417182862900527104.0 * @core_math.pow(nu, 5.0) +
        148238686476773867520.0 * @core_math.pow(nu, 6.0) +
        8356062098513805312.0 * @core_math.pow(nu, 7.0) +
        371682787010895360.0 * @core_math.pow(nu, 8.0) +
        13122553286439168.0 * @core_math.pow(nu, 9.0) +
        367796711293440.0 * @core_math.pow(nu, 10.0) +
        8138295962368.0 * @core_math.pow(nu, 11.0) +
        140446313280.0 * @core_math.pow(nu, 12.0) +
        1850950752.0 * @core_math.pow(nu, 13.0) +
        17992800.0 * @core_math.pow(nu, 14.0) +
        121584.0 * @core_math.pow(nu, 15.0) +
        510.0 * @core_math.pow(nu, 16.0) +
        @core_math.pow(nu, 17.0)
      ) +
      134596.0 *
      @core_math.pow(lambda, 6.0) *
      (
        56474592299985527635968000.0 +
        40971135766479615767347200.0 * nu +
        13882185090086870691348480.0 * @core_math.pow(nu, 2.0) +
        2919709563666712674435072.0 * @core_math.pow(nu, 3.0) +
        427255350709525726887936.0 * @core_math.pow(nu, 4.0) +
        46206642874409564110848.0 * @core_math.pow(nu, 5.0) +
        3828281420584186937344.0 * @core_math.pow(nu, 6.0) +
        248511431658939531264.0 * @core_math.pow(nu, 7.0) +
        12816255542644549632.0 * @core_math.pow(nu, 8.0) +
        529153426448165376.0 * @core_math.pow(nu, 9.0) +
        17536113821960448.0 * @core_math.pow(nu, 10.0) +
        465456262841856.0 * @core_math.pow(nu, 11.0) +
        9823651721728.0 * @core_math.pow(nu, 12.0) +
        162657722304.0 * @core_math.pow(nu, 13.0) +
        2066864352.0 * @core_math.pow(nu, 14.0) +
        19451808.0 * @core_math.pow(nu, 15.0) +
        127704.0 * @core_math.pow(nu, 16.0) +
        522.0 * @core_math.pow(nu, 17.0) +
        @core_math.pow(nu, 18.0)
      ) +
      42504.0 *
      @core_math.pow(lambda, 5.0) *
      (
        564745922999855276359680000.0 +
        466185949964781685309440000.0 * nu +
        179792986667348322680832000.0 * @core_math.pow(nu, 2.0) +
        43079280726753997435699200.0 * @core_math.pow(nu, 3.0) +
        7192263070761969943314432.0 * @core_math.pow(nu, 4.0) +
        889321779453621367996416.0 * @core_math.pow(nu, 5.0) +
        84489457080251433484288.0 * @core_math.pow(nu, 6.0) +
        6313395737173582249984.0 * @core_math.pow(nu, 7.0) +
        376673987085385027584.0 * @core_math.pow(nu, 8.0) +
        18107789807126203392.0 * @core_math.pow(nu, 9.0) +
        704514564667769856.0 * @core_math.pow(nu, 10.0) +
        22190676450379008.0 * @core_math.pow(nu, 11.0) +
        563692780059136.0 * @core_math.pow(nu, 12.0) +
        11450228944768.0 * @core_math.pow(nu, 13.0) +
        183326365824.0 * @core_math.pow(nu, 14.0) +
        2261382432.0 * @core_math.pow(nu, 15.0) +
        20728848.0 * @core_math.pow(nu, 16.0) +
        132924.0 * @core_math.pow(nu, 17.0) +
        532.0 * @core_math.pow(nu, 18.0) +
        @core_math.pow(nu, 19.0)
      ) +
      10626.0 *
      @core_math.pow(lambda, 4.0) *
      (
        4517967383998842210877440000.0 +
        4294233522718108758835200000.0 * nu +
        1904529843303568266756096000.0 * @core_math.pow(nu, 2.0) +
        524427232481380302166425600.0 * @core_math.pow(nu, 3.0) +
        100617385292849756982214656.0 * @core_math.pow(nu, 4.0) +
        14306837306390940887285760.0 * @core_math.pow(nu, 5.0) +
        1565237436095632835870720.0 * @core_math.pow(nu, 6.0) +
        134996622977640091484160.0 * @core_math.pow(nu, 7.0) +
        9326787633856662470656.0 * @core_math.pow(nu, 8.0) +
        521536305542394654720.0 * @core_math.pow(nu, 9.0) +
        23743906324468362240.0 * @core_math.pow(nu, 10.0) +
        882039976270801920.0 * @core_math.pow(nu, 11.0) +
        26700218690852096.0 * @core_math.pow(nu, 12.0) +
        655294611617280.0 * @core_math.pow(nu, 13.0) +
        12916839871360.0 * @core_math.pow(nu, 14.0) +
        201417425280.0 * @core_math.pow(nu, 15.0) +
        2427213216.0 * @core_math.pow(nu, 16.0) +
        21792240.0 * @core_math.pow(nu, 17.0) +
        137180.0 * @core_math.pow(nu, 18.0) +
        540.0 * @core_math.pow(nu, 19.0) +
        @core_math.pow(nu, 20.0)
      ) +
      2024.0 *
      @core_math.pow(lambda, 3.0) *
      (
        27107804303993053265264640000.0 +
        30283368520307494763888640000.0 * nu +
        15721412582539518359371776000.0 * @core_math.pow(nu, 2.0) +
        5051093238191850079754649600.0 * @core_math.pow(nu, 3.0) +
        1128131544238478844059713536.0 * @core_math.pow(nu, 4.0) +
        186458409131195402305929216.0 * @core_math.pow(nu, 5.0) +
        23698261922964737902510080.0 * @core_math.pow(nu, 6.0) +
        2375217173961473384775680.0 * @core_math.pow(nu, 7.0) +
        190957348780780066308096.0 * @core_math.pow(nu, 8.0) +
        12456005467111030398976.0 * @core_math.pow(nu, 9.0) +
        663999743489204828160.0 * @core_math.pow(nu, 10.0) +
        29036146182093173760.0 * @core_math.pow(nu, 11.0) +
        1042241288415914496.0 * @core_math.pow(nu, 12.0) +
        30631986360555776.0 * @core_math.pow(nu, 13.0) +
        732795650845440.0 * @core_math.pow(nu, 14.0) +
        14125344423040.0 * @core_math.pow(nu, 15.0) +
        215980704576.0 * @core_math.pow(nu, 16.0) +
        2557966656.0 * @core_math.pow(nu, 17.0) +
        22615320.0 * @core_math.pow(nu, 18.0) +
        140420.0 * @core_math.pow(nu, 19.0) +
        546.0 * @core_math.pow(nu, 20.0) +
        @core_math.pow(nu, 21.0)
      ) +
      276.0 *
      @core_math.pow(lambda, 2.0) *
      (
        108431217215972213061058560000.0 +
        148241278385223032320819200000.0 * nu +
        93169018850465568201375744000.0 * @core_math.pow(nu, 2.0) +
        35925785535306918678390374400.0 * @core_math.pow(nu, 3.0) +
        9563619415145765455993503744.0 * @core_math.pow(nu, 4.0) +
        1873965180763260453283430400.0 * @core_math.pow(nu, 5.0) +
        281251456823054353915969536.0 * @core_math.pow(nu, 6.0) +
        33199130618810631441612800.0 * @core_math.pow(nu, 7.0) +
        3139046569084593650008064.0 * @core_math.pow(nu, 8.0) +
        240781370649224187904000.0 * @core_math.pow(nu, 9.0) +
        15112004441067849711616.0 * @core_math.pow(nu, 10.0) +
        780144328217577523200.0 * @core_math.pow(nu, 11.0) +
        33205111335756831744.0 * @core_math.pow(nu, 12.0) +
        1164769233858137600.0 * @core_math.pow(nu, 13.0) +
        33563168963937536.0 * @core_math.pow(nu, 14.0) +
        789297028537600.0 * @core_math.pow(nu, 15.0) +
        14989267241344.0 * @core_math.pow(nu, 16.0) +
        226212571200.0 * @core_math.pow(nu, 17.0) +
        2648427936.0 * @core_math.pow(nu, 18.0) +
        23177000.0 * @core_math.pow(nu, 19.0) +
        142604.0 * @core_math.pow(nu, 20.0) +
        550.0 * @core_math.pow(nu, 21.0) +
        @core_math.pow(nu, 22.0)
      ) +
      24.0 *
      lambda *
      (
        216862434431944426122117120000.0 +
        404913773986418277702696960000.0 * nu +
        334579316086154168723570688000.0 * @core_math.pow(nu, 2.0) +
        165020589921079405558156492800.0 * @core_math.pow(nu, 3.0) +
        55053024365598449590377381888.0 * @core_math.pow(nu, 4.0) +
        13311549776672286362560364544.0 * @core_math.pow(nu, 5.0) +
        2436468094409369161115369472.0 * @core_math.pow(nu, 6.0) +
        347649718060675616799195136.0 * @core_math.pow(nu, 7.0) +
        39477223756979818741628928.0 * @core_math.pow(nu, 8.0) +
        3620609310383042025816064.0 * @core_math.pow(nu, 9.0) +
        271005379531359887327232.0 * @core_math.pow(nu, 10.0) +
        16672293097503004758016.0 * @core_math.pow(nu, 11.0) +
        846554550889091186688.0 * @core_math.pow(nu, 12.0) +
        35534649803473106944.0 * @core_math.pow(nu, 13.0) +
        1231895571786012672.0 * @core_math.pow(nu, 14.0) +
        35141763021012736.0 * @core_math.pow(nu, 15.0) +
        819275563020288.0 * @core_math.pow(nu, 16.0) +
        15441692383744.0 * @core_math.pow(nu, 17.0) +
        231509427072.0 * @core_math.pow(nu, 18.0) +
        2694781936.0 * @core_math.pow(nu, 19.0) +
        23462208.0 * @core_math.pow(nu, 20.0) +
        143704.0 * @core_math.pow(nu, 21.0) +
        552.0 * @core_math.pow(nu, 22.0) +
        @core_math.pow(nu, 23.0)
      ) +
      nu *
      (
        216862434431944426122117120000.0 +
        404913773986418277702696960000.0 * nu +
        334579316086154168723570688000.0 * @core_math.pow(nu, 2.0) +
        165020589921079405558156492800.0 * @core_math.pow(nu, 3.0) +
        55053024365598449590377381888.0 * @core_math.pow(nu, 4.0) +
        13311549776672286362560364544.0 * @core_math.pow(nu, 5.0) +
        2436468094409369161115369472.0 * @core_math.pow(nu, 6.0) +
        347649718060675616799195136.0 * @core_math.pow(nu, 7.0) +
        39477223756979818741628928.0 * @core_math.pow(nu, 8.0) +
        3620609310383042025816064.0 * @core_math.pow(nu, 9.0) +
        271005379531359887327232.0 * @core_math.pow(nu, 10.0) +
        16672293097503004758016.0 * @core_math.pow(nu, 11.0) +
        846554550889091186688.0 * @core_math.pow(nu, 12.0) +
        35534649803473106944.0 * @core_math.pow(nu, 13.0) +
        1231895571786012672.0 * @core_math.pow(nu, 14.0) +
        35141763021012736.0 * @core_math.pow(nu, 15.0) +
        819275563020288.0 * @core_math.pow(nu, 16.0) +
        15441692383744.0 * @core_math.pow(nu, 17.0) +
        231509427072.0 * @core_math.pow(nu, 18.0) +
        2694781936.0 * @core_math.pow(nu, 19.0) +
        23462208.0 * @core_math.pow(nu, 20.0) +
        143704.0 * @core_math.pow(nu, 21.0) +
        552.0 * @core_math.pow(nu, 22.0) +
        @core_math.pow(nu, 23.0)
      )
    25 =>
      @core_math.pow(lambda, 25.0) +
      25.0 * @core_math.pow(lambda, 24.0) * (48.0 + nu) +
      300.0 *
      @core_math.pow(lambda, 23.0) *
      (2208.0 + 94.0 * nu + @core_math.pow(nu, 2.0)) +
      2300.0 *
      @core_math.pow(lambda, 22.0) *
      (
        97152.0 +
        6344.0 * nu +
        138.0 * @core_math.pow(nu, 2.0) +
        @core_math.pow(nu, 3.0)
      ) +
      12650.0 *
      @core_math.pow(lambda, 21.0) *
      (
        4080384.0 +
        363600.0 * nu +
        12140.0 * @core_math.pow(nu, 2.0) +
        180.0 * @core_math.pow(nu, 3.0) +
        @core_math.pow(nu, 4.0)
      ) +
      53130.0 *
      @core_math.pow(lambda, 20.0) *
      (
        163215360.0 +
        18624384.0 * nu +
        849200.0 * @core_math.pow(nu, 2.0) +
        19340.0 * @core_math.pow(nu, 3.0) +
        220.0 * @core_math.pow(nu, 4.0) +
        @core_math.pow(nu, 5.0)
      ) +
      177100.0 *
      @core_math.pow(lambda, 19.0) *
      (
        6202183680.0 +
        870941952.0 * nu +
        50893984.0 * @core_math.pow(nu, 2.0) +
        1584120.0 * @core_math.pow(nu, 3.0) +
        27700.0 * @core_math.pow(nu, 4.0) +
        258.0 * @core_math.pow(nu, 5.0) +
        @core_math.pow(nu, 6.0)
      ) +
      480700.0 *
      @core_math.pow(lambda, 18.0) *
      (
        223278612480.0 +
        37556093952.0 * nu +
        2703125376.0 * @core_math.pow(nu, 2.0) +
        107922304.0 * @core_math.pow(nu, 3.0) +
        2581320.0 * @core_math.pow(nu, 4.0) +
        36988.0 * @core_math.pow(nu, 5.0) +
        294.0 * @core_math.pow(nu, 6.0) +
        @core_math.pow(nu, 7.0)
      ) +
      1081575.0 *
      @core_math.pow(lambda, 17.0) *
      (
        7591472824320.0 +
        1500185806848.0 * nu +
        129462356736.0 * @core_math.pow(nu, 2.0) +
        6372483712.0 * @core_math.pow(nu, 3.0) +
        195687184.0 * @core_math.pow(nu, 4.0) +
        3838912.0 * @core_math.pow(nu, 5.0) +
        46984.0 * @core_math.pow(nu, 6.0) +
        328.0 * @core_math.pow(nu, 7.0) +
        @core_math.pow(nu, 8.0)
      ) +
      2042975.0 *
      @core_math.pow(lambda, 16.0) *
      (
        242927130378240.0 +
        55597418643456.0 * nu +
        5642981222400.0 * @core_math.pow(nu, 2.0) +
        333381835520.0 * @core_math.pow(nu, 3.0) +
        12634473600.0 * @core_math.pow(nu, 4.0) +
        318532368.0 * @core_math.pow(nu, 5.0) +
        5342400.0 * @core_math.pow(nu, 6.0) +
        57480.0 * @core_math.pow(nu, 7.0) +
        360.0 * @core_math.pow(nu, 8.0) +
        @core_math.pow(nu, 9.0)
      ) +
      3268760.0 *
      @core_math.pow(lambda, 15.0) *
      (
        7287813911347200.0 +
        1910849689681920.0 * nu +
        224886855315456.0 * @core_math.pow(nu, 2.0) +
        15644436288000.0 * @core_math.pow(nu, 3.0) +
        712416043520.0 * @core_math.pow(nu, 4.0) +
        22190444640.0 * @core_math.pow(nu, 5.0) +
        478804368.0 * @core_math.pow(nu, 6.0) +
        7066800.0 * @core_math.pow(nu, 7.0) +
        68280.0 * @core_math.pow(nu, 8.0) +
        390.0 * @core_math.pow(nu, 9.0) +
        @core_math.pow(nu, 10.0)
      ) +
      4457400.0 *
      @core_math.pow(lambda, 14.0) *
      (
        204058789517721600.0 +
        60791605222440960.0 * nu +
        8207681638514688.0 * @core_math.pow(nu, 2.0) +
        662931071379456.0 * @core_math.pow(nu, 3.0) +
        35592085506560.0 * @core_math.pow(nu, 4.0) +
        1333748493440.0 * @core_math.pow(nu, 5.0) +
        35596966944.0 * @core_math.pow(nu, 6.0) +
        676674768.0 * @core_math.pow(nu, 7.0) +
        8978640.0 * @core_math.pow(nu, 8.0) +
        79200.0 * @core_math.pow(nu, 9.0) +
        418.0 * @core_math.pow(nu, 10.0) +
        @core_math.pow(nu, 11.0)
      ) +
      5200300.0 *
      @core_math.pow(lambda, 13.0) *
      (
        5305528527460761600.0 +
        1784640525301186560.0 * nu +
        274191327823822848.0 * @core_math.pow(nu, 2.0) +
        25443889494380544.0 * @core_math.pow(nu, 3.0) +
        1588325294550016.0 * @core_math.pow(nu, 4.0) +
        70269546336000.0 * @core_math.pow(nu, 5.0) +
        2259269633984.0 * @core_math.pow(nu, 6.0) +
        53190510912.0 * @core_math.pow(nu, 7.0) +
        910119408.0 * @core_math.pow(nu, 8.0) +
        11037840.0 * @core_math.pow(nu, 9.0) +
        90068.0 * @core_math.pow(nu, 10.0) +
        444.0 * @core_math.pow(nu, 11.0) +
        @core_math.pow(nu, 12.0)
      ) +
      5200300.0 *
      @core_math.pow(lambda, 12.0) *
      (
        127332684659058278400.0 +
        48136901134689239040.0 * nu +
        8365232393072934912.0 * @core_math.pow(nu, 2.0) +
        884844675688955904.0 * @core_math.pow(nu, 3.0) +
        63563696563580928.0 * @core_math.pow(nu, 4.0) +
        3274794406614016.0 * @core_math.pow(nu, 5.0) +
        124492017551616.0 * @core_math.pow(nu, 6.0) +
        3535841895872.0 * @core_math.pow(nu, 7.0) +
        75033376704.0 * @core_math.pow(nu, 8.0) +
        1175027568.0 * @core_math.pow(nu, 9.0) +
        13199472.0 * @core_math.pow(nu, 10.0) +
        100724.0 * @core_math.pow(nu, 11.0) +
        468.0 * @core_math.pow(nu, 12.0) +
        @core_math.pow(nu, 13.0)
      ) +
      4457400.0 *
      @core_math.pow(lambda, 11.0) *
      (
        2801319062499282124800.0 +
        1186344509622221537280.0 * nu +
        232172013782293807104.0 * @core_math.pow(nu, 2.0) +
        27831815258229964800.0 * @core_math.pow(nu, 3.0) +
        2283246000087736320.0 * @core_math.pow(nu, 4.0) +
        135609173509089280.0 * @core_math.pow(nu, 5.0) +
        6013618792749568.0 * @core_math.pow(nu, 6.0) +
        202280539260800.0 * @core_math.pow(nu, 7.0) +
        5186576183360.0 * @core_math.pow(nu, 8.0) +
        100883983200.0 * @core_math.pow(nu, 9.0) +
        1465415952.0 * @core_math.pow(nu, 10.0) +
        15415400.0 * @core_math.pow(nu, 11.0) +
        111020.0 * @core_math.pow(nu, 12.0) +
        490.0 * @core_math.pow(nu, 13.0) +
        @core_math.pow(nu, 14.0)
      ) +
      3268760.0 *
      @core_math.pow(lambda, 10.0) *
      (
        56026381249985642496000.0 +
        26528209254943712870400.0 * nu +
        5829784785268097679360.0 * @core_math.pow(nu, 2.0) +
        788808318946893103104.0 * @core_math.pow(nu, 3.0) +
        73496735259984691200.0 * @core_math.pow(nu, 4.0) +
        4995429470269521920.0 * @core_math.pow(nu, 5.0) +
        255881549364080640.0 * @core_math.pow(nu, 6.0) +
        10059229577965568.0 * @core_math.pow(nu, 7.0) +
        306012062928000.0 * @core_math.pow(nu, 8.0) +
        7204255847360.0 * @core_math.pow(nu, 9.0) +
        130192302240.0 * @core_math.pow(nu, 10.0) +
        1773723952.0 * @core_math.pow(nu, 11.0) +
        17635800.0 * @core_math.pow(nu, 12.0) +
        120820.0 * @core_math.pow(nu, 13.0) +
        510.0 * @core_math.pow(nu, 14.0) +
        @core_math.pow(nu, 15.0)
      ) +
      2042975.0 *
      @core_math.pow(lambda, 9.0) *
      (
        1008474862499741564928000.0 +
        533534147838972474163200.0 * nu +
        131464335389769471098880.0 * @core_math.pow(nu, 2.0) +
        20028334526312173535232.0 * @core_math.pow(nu, 3.0) +
        2111749553626617544704.0 * @core_math.pow(nu, 4.0) +
        163414465724836085760.0 * @core_math.pow(nu, 5.0) +
        9601297358822973440.0 * @core_math.pow(nu, 6.0) +
        436947681767460864.0 * @core_math.pow(nu, 7.0) +
        15567446710669568.0 * @core_math.pow(nu, 8.0) +
        435688668180480.0 * @core_math.pow(nu, 9.0) +
        9547717287680.0 * @core_math.pow(nu, 10.0) +
        162119333376.0 * @core_math.pow(nu, 11.0) +
        2091168352.0 * @core_math.pow(nu, 12.0) +
        19810560.0 * @core_math.pow(nu, 13.0) +
        130000.0 * @core_math.pow(nu, 14.0) +
        528.0 * @core_math.pow(nu, 15.0) +
        @core_math.pow(nu, 16.0)
      ) +
      1081575.0 *
      @core_math.pow(lambda, 8.0) *
      (
        16135597799995865038848000.0 +
        9545021227923301151539200.0 * nu +
        2636963514075284011745280.0 * @core_math.pow(nu, 2.0) +
        451917687810764247662592.0 * @core_math.pow(nu, 3.0) +
        53816327384338054250496.0 * @core_math.pow(nu, 4.0) +
        4726381005223994916864.0 * @core_math.pow(nu, 5.0) +
        317035223466003660800.0 * @core_math.pow(nu, 6.0) +
        16592460267102347264.0 * @core_math.pow(nu, 7.0) +
        686026829138173952.0 * @core_math.pow(nu, 8.0) +
        22538465401557248.0 * @core_math.pow(nu, 9.0) +
        588452144783360.0 * @core_math.pow(nu, 10.0) +
        12141626621696.0 * @core_math.pow(nu, 11.0) +
        195578027008.0 * @core_math.pow(nu, 12.0) +
        2408137312.0 * @core_math.pow(nu, 13.0) +
        21890560.0 * @core_math.pow(nu, 14.0) +
        138448.0 * @core_math.pow(nu, 15.0) +
        544.0 * @core_math.pow(nu, 16.0) +
        @core_math.pow(nu, 17.0)
      ) +
      480700.0 *
      @core_math.pow(lambda, 7.0) *
      (
        225898369199942110543872000.0 +
        149765894990922081160396800.0 * nu +
        46462510424977277315973120.0 * @core_math.pow(nu, 2.0) +
        8963811143425983479021568.0 * @core_math.pow(nu, 3.0) +
        1205346271191497007169536.0 * @core_math.pow(nu, 4.0) +
        119985661457473983086592.0 * @core_math.pow(nu, 5.0) +
        9164874133748046168064.0 * @core_math.pow(nu, 6.0) +
        549329667205436522496.0 * @core_math.pow(nu, 7.0) +
        26196835875036782592.0 * @core_math.pow(nu, 8.0) +
        1001565344759975424.0 * @core_math.pow(nu, 9.0) +
        30776795428524288.0 * @core_math.pow(nu, 10.0) +
        758434917487104.0 * @core_math.pow(nu, 11.0) +
        14879718999808.0 * @core_math.pow(nu, 12.0) +
        229291949376.0 * @core_math.pow(nu, 13.0) +
        2714605152.0 * @core_math.pow(nu, 14.0) +
        23828832.0 * @core_math.pow(nu, 15.0) +
        146064.0 * @core_math.pow(nu, 16.0) +
        558.0 * @core_math.pow(nu, 17.0) +
        @core_math.pow(nu, 18.0)
      ) +
      177100.0 *
      @core_math.pow(lambda, 6.0) *
      (
        2710780430399305326526464000.0 +
        2023089109091007084468633600.0 * nu +
        707316020090649408952074240.0 * @core_math.pow(nu, 2.0) +
        154028244146089079064231936.0 * @core_math.pow(nu, 3.0) +
        23427966397723947565056000.0 * @core_math.pow(nu, 4.0) +
        2645174208681184804208640.0 * @core_math.pow(nu, 5.0) +
        229964151062450537103360.0 * @core_math.pow(nu, 6.0) +
        15756830140213284438016.0 * @core_math.pow(nu, 7.0) +
        863691697705877913600.0 * @core_math.pow(nu, 8.0) +
        38215620012156487680.0 * @core_math.pow(nu, 9.0) +
        1370886889902266880.0 * @core_math.pow(nu, 10.0) +
        39878014438369536.0 * @core_math.pow(nu, 11.0) +
        936991545484800.0 * @core_math.pow(nu, 12.0) +
        17631222392320.0 * @core_math.pow(nu, 13.0) +
        261867211200.0 * @core_math.pow(nu, 14.0) +
        3000551136.0 * @core_math.pow(nu, 15.0) +
        25581600.0 * @core_math.pow(nu, 16.0) +
        152760.0 * @core_math.pow(nu, 17.0) +
        570.0 * @core_math.pow(nu, 18.0) +
        @core_math.pow(nu, 19.0)
      ) +
      53130.0 *
      @core_math.pow(lambda, 5.0) *
      (
        27107804303993053265264640000.0 +
        22941671521309376171212800000.0 * nu +
        9096249309997501173989376000.0 * @core_math.pow(nu, 2.0) +
        2247598461551540199594393600.0 * @core_math.pow(nu, 3.0) +
        388307908123328554714791936.0 * @core_math.pow(nu, 4.0) +
        49879708484535795607142400.0 * @core_math.pow(nu, 5.0) +
        4944815719305690175242240.0 * @core_math.pow(nu, 6.0) +
        387532452464583381483520.0 * @core_math.pow(nu, 7.0) +
        24393747117272063574016.0 * @core_math.pow(nu, 8.0) +
        1245847897827442790400.0 * @core_math.pow(nu, 9.0) +
        51924488911179156480.0 * @core_math.pow(nu, 10.0) +
        1769667034285962240.0 * @core_math.pow(nu, 11.0) +
        49247929893217536.0 * @core_math.pow(nu, 12.0) +
        1113303769408000.0 * @core_math.pow(nu, 13.0) +
        20249894504320.0 * @core_math.pow(nu, 14.0) +
        291872722560.0 * @core_math.pow(nu, 15.0) +
        3256367136.0 * @core_math.pow(nu, 16.0) +
        27109200.0 * @core_math.pow(nu, 17.0) +
        158460.0 * @core_math.pow(nu, 18.0) +
        580.0 * @core_math.pow(nu, 19.0) +
        @core_math.pow(nu, 20.0)
      ) +
      12650.0 *
      @core_math.pow(lambda, 4.0) *
      (
        216862434431944426122117120000.0 +
        210641176474468062634967040000.0 * nu +
        95711666001289385563127808000.0 * @core_math.pow(nu, 2.0) +
        27077037002409822770744524800.0 * @core_math.pow(nu, 3.0) +
        5354061726538168637312729088.0 * @core_math.pow(nu, 4.0) +
        787345575999614919571931136.0 * @core_math.pow(nu, 5.0) +
        89438234238981317009080320.0 * @core_math.pow(nu, 6.0) +
        8045075339022357227110400.0 * @core_math.pow(nu, 7.0) +
        582682429402759890075648.0 * @core_math.pow(nu, 8.0) +
        34360530299891605897216.0 * @core_math.pow(nu, 9.0) +
        1661243809116876042240.0 * @core_math.pow(nu, 10.0) +
        66081825185466854400.0 * @core_math.pow(nu, 11.0) +
        2163650473431702528.0 * @core_math.pow(nu, 12.0) +
        58154360048481536.0 * @core_math.pow(nu, 13.0) +
        1275302925442560.0 * @core_math.pow(nu, 14.0) +
        22584876284800.0 * @core_math.pow(nu, 15.0) +
        317923659648.0 * @core_math.pow(nu, 16.0) +
        3473240736.0 * @core_math.pow(nu, 17.0) +
        28376880.0 * @core_math.pow(nu, 18.0) +
        163100.0 * @core_math.pow(nu, 19.0) +
        588.0 * @core_math.pow(nu, 20.0) +
        @core_math.pow(nu, 21.0)
      ) +
      2300.0 *
      @core_math.pow(lambda, 3.0) *
      (
        1301174606591666556732702720000.0 +
        1480709493278752801931919360000.0 * nu +
        784911172482204376013733888000.0 * @core_math.pow(nu, 2.0) +
        258173888015748322187594956800.0 * @core_math.pow(nu, 3.0) +
        59201407361638834594620899328.0 * @core_math.pow(nu, 4.0) +
        10078135182535858154744315904.0 * @core_math.pow(nu, 5.0) +
        1323974981433502821626413056.0 * @core_math.pow(nu, 6.0) +
        137708686273115460371742720.0 * @core_math.pow(nu, 7.0) +
        11541169915438916567564288.0 * @core_math.pow(nu, 8.0) +
        788845611202109525458944.0 * @core_math.pow(nu, 9.0) +
        44327993154592862150656.0 * @core_math.pow(nu, 10.0) +
        2057734760229677168640.0 * @core_math.pow(nu, 11.0) +
        79063728026057069568.0 * @core_math.pow(nu, 12.0) +
        2512576633722591744.0 * @core_math.pow(nu, 13.0) +
        65806177601136896.0 * @core_math.pow(nu, 14.0) +
        1410812183151360.0 * @core_math.pow(nu, 15.0) +
        24492418242688.0 * @core_math.pow(nu, 16.0) +
        338763104064.0 * @core_math.pow(nu, 17.0) +
        3643502016.0 * @core_math.pow(nu, 18.0) +
        29355480.0 * @core_math.pow(nu, 19.0) +
        166628.0 * @core_math.pow(nu, 20.0) +
        594.0 * @core_math.pow(nu, 21.0) +
        @core_math.pow(nu, 22.0)
      ) +
      300.0 *
      @core_math.pow(lambda, 2.0) *
      (
        5204698426366666226930810880000.0 +
        7224012579706677764460380160000.0 * nu +
        4620354183207570305986854912000.0 * @core_math.pow(nu, 2.0) +
        1817606724545197664764113715200.0 * @core_math.pow(nu, 3.0) +
        494979517462303660566078554112.0 * @core_math.pow(nu, 4.0) +
        99513948091782267213598162944.0 * @core_math.pow(nu, 5.0) +
        15374035108269869441249968128.0 * @core_math.pow(nu, 6.0) +
        1874809726525964663113383936.0 * @core_math.pow(nu, 7.0) +
        183873365934871126641999872.0 * @core_math.pow(nu, 8.0) +
        14696552360247354669400064.0 * @core_math.pow(nu, 9.0) +
        966157583820480974061568.0 * @core_math.pow(nu, 10.0) +
        52558932195511570825216.0 * @core_math.pow(nu, 11.0) +
        2373989672333905446912.0 * @core_math.pow(nu, 12.0) +
        89114034560947436544.0 * @core_math.pow(nu, 13.0) +
        2775801344127139328.0 * @core_math.pow(nu, 14.0) +
        71449426333742336.0 * @core_math.pow(nu, 15.0) +
        1508781856122112.0 * @core_math.pow(nu, 16.0) +
        25847470658944.0 * @core_math.pow(nu, 17.0) +
        353337112128.0 * @core_math.pow(nu, 18.0) +
        3760923936.0 * @core_math.pow(nu, 19.0) +
        30021992.0 * @core_math.pow(nu, 20.0) +
        169004.0 * @core_math.pow(nu, 21.0) +
        598.0 * @core_math.pow(nu, 22.0) +
        @core_math.pow(nu, 23.0)
      ) +
      25.0 *
      lambda *
      (
        10409396852733332453861621760000.0 +
        19652723585780021755851571200000.0 * nu +
        16464720946121818376434089984000.0 * @core_math.pow(nu, 2.0) +
        8255567632297965635515082342400.0 * @core_math.pow(nu, 3.0) +
        2807565759469804985896270823424.0 * @core_math.pow(nu, 4.0) +
        694007413645868194993274880000.0 * @core_math.pow(nu, 5.0) +
        130262018308322006096098099200.0 * @core_math.pow(nu, 6.0) +
        19123654561321798767476736000.0 * @core_math.pow(nu, 7.0) +
        2242556458395706916397383680.0 * @core_math.pow(nu, 8.0) +
        213266470655365835980800000.0 * @core_math.pow(nu, 9.0) +
        16628867527888316617523200.0 * @core_math.pow(nu, 10.0) +
        1071275448211504115712000.0 * @core_math.pow(nu, 11.0) +
        57306911540179381719040.0 * @core_math.pow(nu, 12.0) +
        2552217741455800320000.0 * @core_math.pow(nu, 13.0) +
        94665637249201715200.0 * @core_math.pow(nu, 14.0) +
        2918700196794624000.0 * @core_math.pow(nu, 15.0) +
        74466990045986560.0 * @core_math.pow(nu, 16.0) +
        1560476797440000.0 * @core_math.pow(nu, 17.0) +
        26554144883200.0 * @core_math.pow(nu, 18.0) +
        360858960000.0 * @core_math.pow(nu, 19.0) +
        3820967920.0 * @core_math.pow(nu, 20.0) +
        30360000.0 * @core_math.pow(nu, 21.0) +
        170200.0 * @core_math.pow(nu, 22.0) +
        600.0 * @core_math.pow(nu, 23.0) +
        @core_math.pow(nu, 24.0)
      ) +
      nu *
      (
        10409396852733332453861621760000.0 +
        19652723585780021755851571200000.0 * nu +
        16464720946121818376434089984000.0 * @core_math.pow(nu, 2.0) +
        8255567632297965635515082342400.0 * @core_math.pow(nu, 3.0) +
        2807565759469804985896270823424.0 * @core_math.pow(nu, 4.0) +
        694007413645868194993274880000.0 * @core_math.pow(nu, 5.0) +
        130262018308322006096098099200.0 * @core_math.pow(nu, 6.0) +
        19123654561321798767476736000.0 * @core_math.pow(nu, 7.0) +
        2242556458395706916397383680.0 * @core_math.pow(nu, 8.0) +
        213266470655365835980800000.0 * @core_math.pow(nu, 9.0) +
        16628867527888316617523200.0 * @core_math.pow(nu, 10.0) +
        1071275448211504115712000.0 * @core_math.pow(nu, 11.0) +
        57306911540179381719040.0 * @core_math.pow(nu, 12.0) +
        2552217741455800320000.0 * @core_math.pow(nu, 13.0) +
        94665637249201715200.0 * @core_math.pow(nu, 14.0) +
        2918700196794624000.0 * @core_math.pow(nu, 15.0) +
        74466990045986560.0 * @core_math.pow(nu, 16.0) +
        1560476797440000.0 * @core_math.pow(nu, 17.0) +
        26554144883200.0 * @core_math.pow(nu, 18.0) +
        360858960000.0 * @core_math.pow(nu, 19.0) +
        3820967920.0 * @core_math.pow(nu, 20.0) +
        30360000.0 * @core_math.pow(nu, 21.0) +
        170200.0 * @core_math.pow(nu, 22.0) +
        600.0 * @core_math.pow(nu, 23.0) +
        @core_math.pow(nu, 24.0)
      )
    26 =>
      @core_math.pow(lambda, 26.0) +
      26.0 * @core_math.pow(lambda, 25.0) * (50.0 + nu) +
      325.0 *
      @core_math.pow(lambda, 24.0) *
      (2400.0 + 98.0 * nu + @core_math.pow(nu, 2.0)) +
      2600.0 *
      @core_math.pow(lambda, 23.0) *
      (
        110400.0 +
        6908.0 * nu +
        144.0 * @core_math.pow(nu, 2.0) +
        @core_math.pow(nu, 3.0)
      ) +
      14950.0 *
      @core_math.pow(lambda, 22.0) *
      (
        4857600.0 +
        414352.0 * nu +
        13244.0 * @core_math.pow(nu, 2.0) +
        188.0 * @core_math.pow(nu, 3.0) +
        @core_math.pow(nu, 4.0)
      ) +
      65780.0 *
      @core_math.pow(lambda, 21.0) *
      (
        204019200.0 +
        22260384.0 * nu +
        970600.0 * @core_math.pow(nu, 2.0) +
        21140.0 * @core_math.pow(nu, 3.0) +
        230.0 * @core_math.pow(nu, 4.0) +
        @core_math.pow(nu, 5.0)
      ) +
      230230.0 *
      @core_math.pow(lambda, 20.0) *
      (
        8160768000.0 +
        1094434560.0 * nu +
        61084384.0 * @core_math.pow(nu, 2.0) +
        1816200.0 * @core_math.pow(nu, 3.0) +
        30340.0 * @core_math.pow(nu, 4.0) +
        270.0 * @core_math.pow(nu, 5.0) +
        @core_math.pow(nu, 6.0)
      ) +
      657800.0 *
      @core_math.pow(lambda, 19.0) *
      (
        310109184000.0 +
        49749281280.0 * nu +
        3415641152.0 * @core_math.pow(nu, 2.0) +
        130099984.0 * @core_math.pow(nu, 3.0) +
        2969120.0 * @core_math.pow(nu, 4.0) +
        40600.0 * @core_math.pow(nu, 5.0) +
        308.0 * @core_math.pow(nu, 6.0) +
        @core_math.pow(nu, 7.0)
      ) +
      1562275.0 *
      @core_math.pow(lambda, 18.0) *
      (
        11163930624000.0 +
        2101083310080.0 * nu +
        172712362752.0 * @core_math.pow(nu, 2.0) +
        8099240576.0 * @core_math.pow(nu, 3.0) +
        236988304.0 * @core_math.pow(nu, 4.0) +
        4430720.0 * @core_math.pow(nu, 5.0) +
        51688.0 * @core_math.pow(nu, 6.0) +
        344.0 * @core_math.pow(nu, 7.0) +
        @core_math.pow(nu, 8.0)
      ) +
      3124550.0 *
      @core_math.pow(lambda, 17.0) *
      (
        379573641216000.0 +
        82600763166720.0 * nu +
        7973303643648.0 * @core_math.pow(nu, 2.0) +
        448086542336.0 * @core_math.pow(nu, 3.0) +
        16156842912.0 * @core_math.pow(nu, 4.0) +
        387632784.0 * @core_math.pow(nu, 5.0) +
        6188112.0 * @core_math.pow(nu, 6.0) +
        63384.0 * @core_math.pow(nu, 7.0) +
        378.0 * @core_math.pow(nu, 8.0) +
        @core_math.pow(nu, 9.0)
      ) +
      5311735.0 *
      @core_math.pow(lambda, 16.0) *
      (
        12146356518912000.0 +
        3022798062551040.0 * nu +
        337746479763456.0 * @core_math.pow(nu, 2.0) +
        22312072998400.0 * @core_math.pow(nu, 3.0) +
        965105515520.0 * @core_math.pow(nu, 4.0) +
        28561092000.0 * @core_math.pow(nu, 5.0) +
        585652368.0 * @core_math.pow(nu, 6.0) +
        8216400.0 * @core_math.pow(nu, 7.0) +
        75480.0 * @core_math.pow(nu, 8.0) +
        410.0 * @core_math.pow(nu, 9.0) +
        @core_math.pow(nu, 10.0)
      ) +
      7726160.0 *
      @core_math.pow(lambda, 15.0) *
      (
        364390695567360000.0 +
        102830298395443200.0 * nu +
        13155192455454720.0 * @core_math.pow(nu, 2.0) +
        1007108669715456.0 * @core_math.pow(nu, 3.0) +
        51265238464000.0 * @core_math.pow(nu, 4.0) +
        1821938275520.0 * @core_math.pow(nu, 5.0) +
        46130663040.0 * @core_math.pow(nu, 6.0) +
        832144368.0 * @core_math.pow(nu, 7.0) +
        10480800.0 * @core_math.pow(nu, 8.0) +
        87780.0 * @core_math.pow(nu, 9.0) +
        440.0 * @core_math.pow(nu, 10.0) +
        @core_math.pow(nu, 11.0)
      ) +
      9657700.0 *
      @core_math.pow(lambda, 14.0) *
      (
        10202939475886080000.0 +
        3243639050639769600.0 * nu +
        471175687148175360.0 * @core_math.pow(nu, 2.0) +
        41354235207487488.0 * @core_math.pow(nu, 3.0) +
        2442535346707456.0 * @core_math.pow(nu, 4.0) +
        102279510178560.0 * @core_math.pow(nu, 5.0) +
        3113596840640.0 * @core_math.pow(nu, 6.0) +
        69430705344.0 * @core_math.pow(nu, 7.0) +
        1125606768.0 * @core_math.pow(nu, 8.0) +
        12938640.0 * @core_math.pow(nu, 9.0) +
        100100.0 * @core_math.pow(nu, 10.0) +
        468.0 * @core_math.pow(nu, 11.0) +
        @core_math.pow(nu, 12.0)
      ) +
      10400600.0 *
      @core_math.pow(lambda, 13.0) *
      (
        265276426373038080000.0 +
        94537554792520089600.0 * nu +
        15494206916492328960.0 * @core_math.pow(nu, 2.0) +
        1546385802542850048.0 * @core_math.pow(nu, 3.0) +
        104860154221881344.0 * @core_math.pow(nu, 4.0) +
        5101802611350016.0 * @core_math.pow(nu, 5.0) +
        183233028035200.0 * @core_math.pow(nu, 6.0) +
        4918795179584.0 * @core_math.pow(nu, 7.0) +
        98696481312.0 * @core_math.pow(nu, 8.0) +
        1462011408.0 * @core_math.pow(nu, 9.0) +
        15541240.0 * @core_math.pow(nu, 10.0) +
        112268.0 * @core_math.pow(nu, 11.0) +
        494.0 * @core_math.pow(nu, 12.0) +
        @core_math.pow(nu, 13.0)
      ) +
      9657700.0 *
      @core_math.pow(lambda, 12.0) *
      (
        6366634232952913920000.0 +
        2534177741393520230400.0 * nu +
        466398520788335984640.0 * @core_math.pow(nu, 2.0) +
        52607466177520730112.0 * @core_math.pow(nu, 3.0) +
        4063029503868002304.0 * @core_math.pow(nu, 4.0) +
        227303416894281728.0 * @core_math.pow(nu, 5.0) +
        9499395284194816.0 * @core_math.pow(nu, 6.0) +
        301284112345216.0 * @core_math.pow(nu, 7.0) +
        7287510731072.0 * @core_math.pow(nu, 8.0) +
        133784755104.0 * @core_math.pow(nu, 9.0) +
        1835001168.0 * @core_math.pow(nu, 10.0) +
        18235672.0 * @core_math.pow(nu, 11.0) +
        124124.0 * @core_math.pow(nu, 12.0) +
        518.0 * @core_math.pow(nu, 13.0) +
        @core_math.pow(nu, 14.0)
      ) +
      7726160.0 *
      @core_math.pow(lambda, 11.0) *
      (
        140065953124964106240000.0 +
        62118544543610358988800.0 * nu +
        12794945198736911892480.0 * @core_math.pow(nu, 2.0) +
        1623762776693792047104.0 * @core_math.pow(nu, 3.0) +
        141994115262616780800.0 * @core_math.pow(nu, 4.0) +
        9063704675542200320.0 * @core_math.pow(nu, 5.0) +
        436290113146567680.0 * @core_math.pow(nu, 6.0) +
        16127645755789568.0 * @core_math.pow(nu, 7.0) +
        461609348428800.0 * @core_math.pow(nu, 8.0) +
        10230775343360.0 * @core_math.pow(nu, 9.0) +
        174154780800.0 * @core_math.pow(nu, 10.0) +
        2236185952.0 * @core_math.pow(nu, 11.0) +
        20966400.0 * @core_math.pow(nu, 12.0) +
        135520.0 * @core_math.pow(nu, 13.0) +
        540.0 * @core_math.pow(nu, 14.0) +
        @core_math.pow(nu, 15.0)
      ) +
      5311735.0 *
      @core_math.pow(lambda, 10.0) *
      (
        2801319062499282124800000.0 +
        1382436843997171286016000.0 * nu +
        318017448518348596838400.0 * @core_math.pow(nu, 2.0) +
        45270200732612752834560.0 * @core_math.pow(nu, 3.0) +
        4463645081946127663104.0 * @core_math.pow(nu, 4.0) +
        323268208773460787200.0 * @core_math.pow(nu, 5.0) +
        17789506938473553920.0 * @core_math.pow(nu, 6.0) +
        758843028262359040.0 * @core_math.pow(nu, 7.0) +
        25359832724365568.0 * @core_math.pow(nu, 8.0) +
        666224855296000.0 * @core_math.pow(nu, 9.0) +
        13713870959360.0 * @core_math.pow(nu, 10.0) +
        218878499840.0 * @core_math.pow(nu, 11.0) +
        2655513952.0 * @core_math.pow(nu, 12.0) +
        23676800.0 * @core_math.pow(nu, 13.0) +
        146320.0 * @core_math.pow(nu, 14.0) +
        560.0 * @core_math.pow(nu, 15.0) +
        @core_math.pow(nu, 16.0)
      ) +
      3124550.0 *
      @core_math.pow(lambda, 9.0) *
      (
        50423743124987078246400000.0 +
        27685182254448365273088000.0 * nu +
        7106750917327446029107200.0 * @core_math.pow(nu, 2.0) +
        1132881061705378147860480.0 * @core_math.pow(nu, 3.0) +
        125615812207643050770432.0 * @core_math.pow(nu, 4.0) +
        10282472839868421832704.0 * @core_math.pow(nu, 5.0) +
        643479333665984757760.0 * @core_math.pow(nu, 6.0) +
        31448681447196016640.0 * @core_math.pow(nu, 7.0) +
        1215320017300939264.0 * @core_math.pow(nu, 8.0) +
        37351880119693568.0 * @core_math.pow(nu, 9.0) +
        913074532564480.0 * @core_math.pow(nu, 10.0) +
        17653683956480.0 * @core_math.pow(nu, 11.0) +
        266677750976.0 * @core_math.pow(nu, 12.0) +
        3081696352.0 * @core_math.pow(nu, 13.0) +
        26310560.0 * @core_math.pow(nu, 14.0) +
        156400.0 * @core_math.pow(nu, 15.0) +
        578.0 * @core_math.pow(nu, 16.0) +
        @core_math.pow(nu, 17.0)
      ) +
      1562275.0 *
      @core_math.pow(lambda, 8.0) *
      (
        806779889999793251942400000.0 +
        493386659196160922615808000.0 * nu +
        141393196931687501738803200.0 * @core_math.pow(nu, 2.0) +
        25232847904613496394874880.0 * @core_math.pow(nu, 3.0) +
        3142734057027666960187392.0 * @core_math.pow(nu, 4.0) +
        290135377645537800093696.0 * @core_math.pow(nu, 5.0) +
        20578142178524177956864.0 * @core_math.pow(nu, 6.0) +
        1146658236821121024000.0 * @core_math.pow(nu, 7.0) +
        50893801724011044864.0 * @core_math.pow(nu, 8.0) +
        1812950099216036352.0 * @core_math.pow(nu, 9.0) +
        51961072640725248.0 * @core_math.pow(nu, 10.0) +
        1195533475868160.0 * @core_math.pow(nu, 11.0) +
        21920527972096.0 * @core_math.pow(nu, 12.0) +
        315984892608.0 * @core_math.pow(nu, 13.0) +
        3502665312.0 * @core_math.pow(nu, 14.0) +
        28812960.0 * @core_math.pow(nu, 15.0) +
        165648.0 * @core_math.pow(nu, 16.0) +
        594.0 * @core_math.pow(nu, 17.0) +
        @core_math.pow(nu, 18.0)
      ) +
      657800.0 *
      @core_math.pow(lambda, 7.0) *
      (
        11294918459997105527193600000.0 +
        7714193118746046168563712000.0 * nu +
        2472891416239785946959052800.0 * @core_math.pow(nu, 2.0) +
        494653067596276451267051520.0 * @core_math.pow(nu, 3.0) +
        69231124703000833837498368.0 * @core_math.pow(nu, 4.0) +
        7204629344065196161499136.0 * @core_math.pow(nu, 5.0) +
        578229368144876291489792.0 * @core_math.pow(nu, 6.0) +
        36631357494019872292864.0 * @core_math.pow(nu, 7.0) +
        1859171460957275652096.0 * @core_math.pow(nu, 8.0) +
        76275103113035553792.0 * @core_math.pow(nu, 9.0) +
        2540405116186189824.0 * @core_math.pow(nu, 10.0) +
        68698541302879488.0 * @core_math.pow(nu, 11.0) +
        1502420867477504.0 * @core_math.pow(nu, 12.0) +
        26344316468608.0 * @core_math.pow(nu, 13.0) +
        365022206976.0 * @core_math.pow(nu, 14.0) +
        3906046752.0 * @core_math.pow(nu, 15.0) +
        31132032.0 * @core_math.pow(nu, 16.0) +
        173964.0 * @core_math.pow(nu, 17.0) +
        608.0 * @core_math.pow(nu, 18.0) +
        @core_math.pow(nu, 19.0)
      ) +
      230230.0 *
      @core_math.pow(lambda, 6.0) *
      (
        135539021519965266326323200000.0 +
        103865235884949659549958144000.0 * nu +
        37388890113623477532072345600.0 * @core_math.pow(nu, 2.0) +
        8408728227395103362163671040.0 * @core_math.pow(nu, 3.0) +
        1325426564032286457317031936.0 * @core_math.pow(nu, 4.0) +
        155686676831783187775488000.0 * @core_math.pow(nu, 5.0) +
        14143381761803711659376640.0 * @core_math.pow(nu, 6.0) +
        1017805658073114759004160.0 * @core_math.pow(nu, 7.0) +
        58941415025507180118016.0 * @core_math.pow(nu, 8.0) +
        2774472698313702297600.0 * @core_math.pow(nu, 9.0) +
        106759964507269831680.0 * @core_math.pow(nu, 10.0) +
        3364787611820743680.0 * @core_math.pow(nu, 11.0) +
        86727591712609536.0 * @core_math.pow(nu, 12.0) +
        1818552665100800.0 * @core_math.pow(nu, 13.0) +
        30724582952320.0 * @core_math.pow(nu, 14.0) +
        411894768000.0 * @core_math.pow(nu, 15.0) +
        4279631136.0 * @core_math.pow(nu, 16.0) +
        33219600.0 * @core_math.pow(nu, 17.0) +
        181260.0 * @core_math.pow(nu, 18.0) +
        620.0 * @core_math.pow(nu, 19.0) +
        @core_math.pow(nu, 20.0)
      ) +
      65780.0 *
      @core_math.pow(lambda, 5.0) *
      (
        1355390215199652663263232000000.0 +
        1174191380369461861825904640000.0 * nu +
        477754137021184434870681600000.0 * @core_math.pow(nu, 2.0) +
        121476172387574511153709056000.0 * @core_math.pow(nu, 3.0) +
        21662993867717967935333990400.0 * @core_math.pow(nu, 4.0) +
        2882293332350118335071911936.0 * @core_math.pow(nu, 5.0) +
        297120494449820304369254400.0 * @core_math.pow(nu, 6.0) +
        24321438342534859249418240.0 * @core_math.pow(nu, 7.0) +
        1607219808328186560184320.0 * @core_math.pow(nu, 8.0) +
        86686142008644203094016.0 * @core_math.pow(nu, 9.0) +
        3842072343386400614400.0 * @core_math.pow(nu, 10.0) +
        140407840625477268480.0 * @core_math.pow(nu, 11.0) +
        4232063528946839040.0 * @core_math.pow(nu, 12.0) +
        104913118363617536.0 * @core_math.pow(nu, 13.0) +
        2125798494624000.0 * @core_math.pow(nu, 14.0) +
        34843530632320.0 * @core_math.pow(nu, 15.0) +
        454691079360.0 * @core_math.pow(nu, 16.0) +
        4611827136.0 * @core_math.pow(nu, 17.0) +
        35032200.0 * @core_math.pow(nu, 18.0) +
        187460.0 * @core_math.pow(nu, 19.0) +
        630.0 * @core_math.pow(nu, 20.0) +
        @core_math.pow(nu, 21.0)
      ) +
      14950.0 *
      @core_math.pow(lambda, 4.0) *
      (
        10843121721597221306105856000000.0 +
        10748921258155347557870469120000.0 * nu +
        4996224476538937340791357440000.0 * @core_math.pow(nu, 2.0) +
        1449563516121780524100354048000.0 * @core_math.pow(nu, 3.0) +
        294780123329318254636380979200.0 * @core_math.pow(nu, 4.0) +
        44721340526518914615909285888.0 * @core_math.pow(nu, 5.0) +
        5259257287948680770025947136.0 * @core_math.pow(nu, 6.0) +
        491692001190099178364600320.0 * @core_math.pow(nu, 7.0) +
        37179196809160351730892800.0 * @core_math.pow(nu, 8.0) +
        2300708944397340184936448.0 * @core_math.pow(nu, 9.0) +
        117422720755735408009216.0 * @core_math.pow(nu, 10.0) +
        4965335068390218762240.0 * @core_math.pow(nu, 11.0) +
        174264348857051980800.0 * @core_math.pow(nu, 12.0) +
        5071368475855779328.0 * @core_math.pow(nu, 13.0) +
        121919506320609536.0 * @core_math.pow(nu, 14.0) +
        2404546739682560.0 * @core_math.pow(nu, 15.0) +
        38481059267200.0 * @core_math.pow(nu, 16.0) +
        491585696448.0 * @core_math.pow(nu, 17.0) +
        4892084736.0 * @core_math.pow(nu, 18.0) +
        36531880.0 * @core_math.pow(nu, 19.0) +
        192500.0 * @core_math.pow(nu, 20.0) +
        638.0 * @core_math.pow(nu, 21.0) +
        @core_math.pow(nu, 22.0)
      ) +
      2600.0 *
      @core_math.pow(lambda, 3.0) *
      (
        65058730329583327836635136000000.0 +
        75336649270529306653328670720000.0 * nu +
        40726268117388971602618613760000.0 * @core_math.pow(nu, 2.0) +
        13693605573269620485393481728000.0 * @core_math.pow(nu, 3.0) +
        3218244256097690051918639923200.0 * @core_math.pow(nu, 4.0) +
        563108166488431742331836694528.0 * @core_math.pow(nu, 5.0) +
        76276884254210999236064968704.0 * @core_math.pow(nu, 6.0) +
        8209409295089275840213549056.0 * @core_math.pow(nu, 7.0) +
        714767182045061288749957120.0 * @core_math.pow(nu, 8.0) +
        50983450475544392840511488.0 * @core_math.pow(nu, 9.0) +
        3005245268931752632991744.0 * @core_math.pow(nu, 10.0) +
        147214731166076720582656.0 * @core_math.pow(nu, 11.0) +
        6010921161532530647040.0 * @core_math.pow(nu, 12.0) +
        204692559712186656768.0 * @core_math.pow(nu, 13.0) +
        5802885513779436544.0 * @core_math.pow(nu, 14.0) +
        136346786758704896.0 * @core_math.pow(nu, 15.0) +
        2635433095285760.0 * @core_math.pow(nu, 16.0) +
        41430573445888.0 * @core_math.pow(nu, 17.0) +
        520938204864.0 * @core_math.pow(nu, 18.0) +
        5111276016.0 * @core_math.pow(nu, 19.0) +
        37686880.0 * @core_math.pow(nu, 20.0) +
        196328.0 * @core_math.pow(nu, 21.0) +
        644.0 * @core_math.pow(nu, 22.0) +
        @core_math.pow(nu, 23.0)
      ) +
      325.0 *
      @core_math.pow(lambda, 2.0) *
      (
        260234921318333311346540544000000.0 +
        366405327411700554449949818880000.0 * nu +
        238241721740085193063803125760000.0 * @core_math.pow(nu, 2.0) +
        95500690410467453544192540672000.0 * @core_math.pow(nu, 3.0) +
        26566582597660380693068041420800.0 * @core_math.pow(nu, 4.0) +
        5470676922051417021245986701312.0 * @core_math.pow(nu, 5.0) +
        868215703505275739276096569344.0 * @core_math.pow(nu, 6.0) +
        109114521434568102596919164928.0 * @core_math.pow(nu, 7.0) +
        11068478023269520995213377536.0 * @core_math.pow(nu, 8.0) +
        918700983947238860112003072.0 * @core_math.pow(nu, 9.0) +
        63004431551271403372478464.0 * @core_math.pow(nu, 10.0) +
        3594104193596059515322368.0 * @core_math.pow(nu, 11.0) +
        171258415812206843170816.0 * @core_math.pow(nu, 12.0) +
        6829691400381277274112.0 * @core_math.pow(nu, 13.0) +
        227904101767304402944.0 * @core_math.pow(nu, 14.0) +
        6348272660814256128.0 * @core_math.pow(nu, 15.0) +
        146888519139847936.0 * @core_math.pow(nu, 16.0) +
        2801155389069312.0 * @core_math.pow(nu, 17.0) +
        43514326265344.0 * @core_math.pow(nu, 18.0) +
        541383308928.0 * @core_math.pow(nu, 19.0) +
        5262023536.0 * @core_math.pow(nu, 20.0) +
        38472192.0 * @core_math.pow(nu, 21.0) +
        198904.0 * @core_math.pow(nu, 22.0) +
        648.0 * @core_math.pow(nu, 23.0) +
        @core_math.pow(nu, 24.0)
      ) +
      26.0 *
      lambda *
      (
        520469842636666622693081088000000.0 +
        993045576141734420246440181760000.0 * nu +
        842888770891870940577556070400000.0 * @core_math.pow(nu, 2.0) +
        429243102561020100152188207104000.0 * @core_math.pow(nu, 3.0) +
        148633855605788214930328623513600.0 * @core_math.pow(nu, 4.0) +
        37507936441763214735560014823424.0 * @core_math.pow(nu, 5.0) +
        7207108329061968499798179840000.0 * @core_math.pow(nu, 6.0) +
        1086444746374411944469934899200.0 * @core_math.pow(nu, 7.0) +
        131251477481107144587345920000.0 * @core_math.pow(nu, 8.0) +
        12905879991163998715437383680.0 * @core_math.pow(nu, 9.0) +
        1044709847049781666856960000.0 * @core_math.pow(nu, 10.0) +
        70192639938463522403123200.0 * @core_math.pow(nu, 11.0) +
        3936621025220473201664000.0 * @core_math.pow(nu, 12.0) +
        184917798612969397719040.0 * @core_math.pow(nu, 13.0) +
        7285499603915886080000.0 * @core_math.pow(nu, 14.0) +
        240600647088932915200.0 * @core_math.pow(nu, 15.0) +
        6642049699093952000.0 * @core_math.pow(nu, 16.0) +
        152490829917986560.0 * @core_math.pow(nu, 17.0) +
        2888184041600000.0 * @core_math.pow(nu, 18.0) +
        44597092883200.0 * @core_math.pow(nu, 19.0) +
        551907356000.0 * @core_math.pow(nu, 20.0) +
        5338967920.0 * @core_math.pow(nu, 21.0) +
        38870000.0 * @core_math.pow(nu, 22.0) +
        200200.0 * @core_math.pow(nu, 23.0) +
        650.0 * @core_math.pow(nu, 24.0) +
        @core_math.pow(nu, 25.0)
      ) +
      nu *
      (
        520469842636666622693081088000000.0 +
        993045576141734420246440181760000.0 * nu +
        842888770891870940577556070400000.0 * @core_math.pow(nu, 2.0) +
        429243102561020100152188207104000.0 * @core_math.pow(nu, 3.0) +
        148633855605788214930328623513600.0 * @core_math.pow(nu, 4.0) +
        37507936441763214735560014823424.0 * @core_math.pow(nu, 5.0) +
        7207108329061968499798179840000.0 * @core_math.pow(nu, 6.0) +
        1086444746374411944469934899200.0 * @core_math.pow(nu, 7.0) +
        131251477481107144587345920000.0 * @core_math.pow(nu, 8.0) +
        12905879991163998715437383680.0 * @core_math.pow(nu, 9.0) +
        1044709847049781666856960000.0 * @core_math.pow(nu, 10.0) +
        70192639938463522403123200.0 * @core_math.pow(nu, 11.0) +
        3936621025220473201664000.0 * @core_math.pow(nu, 12.0) +
        184917798612969397719040.0 * @core_math.pow(nu, 13.0) +
        7285499603915886080000.0 * @core_math.pow(nu, 14.0) +
        240600647088932915200.0 * @core_math.pow(nu, 15.0) +
        6642049699093952000.0 * @core_math.pow(nu, 16.0) +
        152490829917986560.0 * @core_math.pow(nu, 17.0) +
        2888184041600000.0 * @core_math.pow(nu, 18.0) +
        44597092883200.0 * @core_math.pow(nu, 19.0) +
        551907356000.0 * @core_math.pow(nu, 20.0) +
        5338967920.0 * @core_math.pow(nu, 21.0) +
        38870000.0 * @core_math.pow(nu, 22.0) +
        200200.0 * @core_math.pow(nu, 23.0) +
        650.0 * @core_math.pow(nu, 24.0) +
        @core_math.pow(nu, 25.0)
      )
    27 =>
      @core_math.pow(lambda, 27.0) +
      27.0 * @core_math.pow(lambda, 26.0) * (52.0 + nu) +
      351.0 *
      @core_math.pow(lambda, 25.0) *
      (2600.0 + 102.0 * nu + @core_math.pow(nu, 2.0)) +
      2925.0 *
      @core_math.pow(lambda, 24.0) *
      (
        124800.0 +
        7496.0 * nu +
        150.0 * @core_math.pow(nu, 2.0) +
        @core_math.pow(nu, 3.0)
      ) +
      17550.0 *
      @core_math.pow(lambda, 23.0) *
      (
        5740800.0 +
        469616.0 * nu +
        14396.0 * @core_math.pow(nu, 2.0) +
        196.0 * @core_math.pow(nu, 3.0) +
        @core_math.pow(nu, 4.0)
      ) +
      80730.0 *
      @core_math.pow(lambda, 22.0) *
      (
        252595200.0 +
        26403904.0 * nu +
        1103040.0 * @core_math.pow(nu, 2.0) +
        23020.0 * @core_math.pow(nu, 3.0) +
        240.0 * @core_math.pow(nu, 4.0) +
        @core_math.pow(nu, 5.0)
      ) +
      296010.0 *
      @core_math.pow(lambda, 21.0) *
      (
        10608998400.0 +
        1361559168.0 * nu +
        72731584.0 * @core_math.pow(nu, 2.0) +
        2069880.0 * @core_math.pow(nu, 3.0) +
        33100.0 * @core_math.pow(nu, 4.0) +
        282.0 * @core_math.pow(nu, 5.0) +
        @core_math.pow(nu, 6.0)
      ) +
      888030.0 *
      @core_math.pow(lambda, 20.0) *
      (
        424359936000.0 +
        65071365120.0 * nu +
        4270822528.0 * @core_math.pow(nu, 2.0) +
        155526784.0 * @core_math.pow(nu, 3.0) +
        3393880.0 * @core_math.pow(nu, 4.0) +
        44380.0 * @core_math.pow(nu, 5.0) +
        322.0 * @core_math.pow(nu, 6.0) +
        @core_math.pow(nu, 7.0)
      ) +
      2220075.0 *
      @core_math.pow(lambda, 19.0) *
      (
        16125677568000.0 +
        2897071810560.0 * nu +
        227362621184.0 * @core_math.pow(nu, 2.0) +
        10180840320.0 * @core_math.pow(nu, 3.0) +
        284494224.0 * @core_math.pow(nu, 4.0) +
        5080320.0 * @core_math.pow(nu, 5.0) +
        56616.0 * @core_math.pow(nu, 6.0) +
        360.0 * @core_math.pow(nu, 7.0) +
        @core_math.pow(nu, 8.0)
      ) +
      4686825.0 *
      @core_math.pow(lambda, 18.0) *
      (
        580524392448000.0 +
        120420262748160.0 * nu +
        11082126173184.0 * @core_math.pow(nu, 2.0) +
        593872872704.0 * @core_math.pow(nu, 3.0) +
        20422632384.0 * @core_math.pow(nu, 4.0) +
        467385744.0 * @core_math.pow(nu, 5.0) +
        7118496.0 * @core_math.pow(nu, 6.0) +
        69576.0 * @core_math.pow(nu, 7.0) +
        396.0 * @core_math.pow(nu, 8.0) +
        @core_math.pow(nu, 9.0)
      ) +
      8436285.0 *
      @core_math.pow(lambda, 17.0) *
      (
        19737829343232000.0 +
        4674813325885440.0 * nu +
        497212552636416.0 * @core_math.pow(nu, 2.0) +
        31273803845120.0 * @core_math.pow(nu, 3.0) +
        1288242373760.0 * @core_math.pow(nu, 4.0) +
        36313747680.0 * @core_math.pow(nu, 5.0) +
        709414608.0 * @core_math.pow(nu, 6.0) +
        9484080.0 * @core_math.pow(nu, 7.0) +
        83040.0 * @core_math.pow(nu, 8.0) +
        430.0 * @core_math.pow(nu, 9.0) +
        @core_math.pow(nu, 10.0)
      ) +
      13037895.0 *
      @core_math.pow(lambda, 16.0) *
      (
        631610538983424000.0 +
        169331855771566080.0 * nu +
        20585615010250752.0 * @core_math.pow(nu, 2.0) +
        1497974275680256.0 * @core_math.pow(nu, 3.0) +
        72497559805440.0 * @core_math.pow(nu, 4.0) +
        2450282299520.0 * @core_math.pow(nu, 5.0) +
        59015015136.0 * @core_math.pow(nu, 6.0) +
        1012905168.0 * @core_math.pow(nu, 7.0) +
        12141360.0 * @core_math.pow(nu, 8.0) +
        96800.0 * @core_math.pow(nu, 9.0) +
        462.0 * @core_math.pow(nu, 10.0) +
        @core_math.pow(nu, 11.0)
      ) +
      17383860.0 *
      @core_math.pow(lambda, 15.0) *
      (
        18948316169502720000.0 +
        5711566212130406400.0 * nu +
        786900306079088640.0 * @core_math.pow(nu, 2.0) +
        65524843280658432.0 * @core_math.pow(nu, 3.0) +
        3672901069843456.0 * @core_math.pow(nu, 4.0) +
        146006028791040.0 * @core_math.pow(nu, 5.0) +
        4220732753600.0 * @core_math.pow(nu, 6.0) +
        89402170176.0 * @core_math.pow(nu, 7.0) +
        1377145968.0 * @core_math.pow(nu, 8.0) +
        15045360.0 * @core_math.pow(nu, 9.0) +
        110660.0 * @core_math.pow(nu, 10.0) +
        492.0 * @core_math.pow(nu, 11.0) +
        @core_math.pow(nu, 12.0)
      ) +
      20058300.0 *
      @core_math.pow(lambda, 14.0) *
      (
        530552852746076160000.0 +
        178872170109154099200.0 * nu +
        27744774782344888320.0 * @core_math.pow(nu, 2.0) +
        2621595917937524736.0 * @core_math.pow(nu, 3.0) +
        168366073236275200.0 * @core_math.pow(nu, 4.0) +
        7761069875992576.0 * @core_math.pow(nu, 5.0) +
        264186545891840.0 * @core_math.pow(nu, 6.0) +
        6723993518528.0 * @core_math.pow(nu, 7.0) +
        127962257280.0 * @core_math.pow(nu, 8.0) +
        1798416048.0 * @core_math.pow(nu, 9.0) +
        18143840.0 * @core_math.pow(nu, 10.0) +
        124436.0 * @core_math.pow(nu, 11.0) +
        520.0 * @core_math.pow(nu, 12.0) +
        @core_math.pow(nu, 13.0)
      ) +
      20058300.0 *
      @core_math.pow(lambda, 13.0) *
      (
        13794374171397980160000.0 +
        5181229275584082739200.0 * nu +
        900236314450121195520.0 * @core_math.pow(nu, 2.0) +
        95906268648720531456.0 * @core_math.pow(nu, 3.0) +
        6999113822080679936.0 * @core_math.pow(nu, 4.0) +
        370153890012082176.0 * @core_math.pow(nu, 5.0) +
        14629920069180416.0 * @core_math.pow(nu, 6.0) +
        439010377373568.0 * @core_math.pow(nu, 7.0) +
        10051012207808.0 * @core_math.pow(nu, 8.0) +
        174721074528.0 * @core_math.pow(nu, 9.0) +
        2270155888.0 * @core_math.pow(nu, 10.0) +
        21379176.0 * @core_math.pow(nu, 11.0) +
        137956.0 * @core_math.pow(nu, 12.0) +
        546.0 * @core_math.pow(nu, 13.0) +
        @core_math.pow(nu, 14.0)
      ) +
      17383860.0 *
      @core_math.pow(lambda, 12.0) *
      (
        331064980113551523840000.0 +
        138143876785415965900800.0 * nu +
        26786900822386991431680.0 * @core_math.pow(nu, 2.0) +
        3201986762019413950464.0 * @core_math.pow(nu, 3.0) +
        263885000378656849920.0 * @core_math.pow(nu, 4.0) +
        15882807182370652160.0 * @core_math.pow(nu, 5.0) +
        721271971672412160.0 * @core_math.pow(nu, 6.0) +
        25166169126146048.0 * @core_math.pow(nu, 7.0) +
        680234670360960.0 * @core_math.pow(nu, 8.0) +
        14244317996480.0 * @core_math.pow(nu, 9.0) +
        229204815840.0 * @core_math.pow(nu, 10.0) +
        2783256112.0 * @core_math.pow(nu, 11.0) +
        24690120.0 * @core_math.pow(nu, 12.0) +
        151060.0 * @core_math.pow(nu, 13.0) +
        570.0 * @core_math.pow(nu, 14.0) +
        @core_math.pow(nu, 15.0)
      ) +
      13037895.0 *
      @core_math.pow(lambda, 11.0) *
      (
        7283429562498133524480000.0 +
        3370230269392702773657600.0 * nu +
        727455694877929777397760.0 * @core_math.pow(nu, 2.0) +
        97230609586814098341888.0 * @core_math.pow(nu, 3.0) +
        9007456770349864648704.0 * @core_math.pow(nu, 4.0) +
        613306758390811197440.0 * @core_math.pow(nu, 5.0) +
        31750790559163719680.0 * @core_math.pow(nu, 6.0) +
        1274927692447625216.0 * @core_math.pow(nu, 7.0) +
        40131331874087168.0 * @core_math.pow(nu, 8.0) +
        993609666283520.0 * @core_math.pow(nu, 9.0) +
        19286823944960.0 * @core_math.pow(nu, 10.0) +
        290436450304.0 * @core_math.pow(nu, 11.0) +
        3326438752.0 * @core_math.pow(nu, 12.0) +
        28013440.0 * @core_math.pow(nu, 13.0) +
        163600.0 * @core_math.pow(nu, 14.0) +
        592.0 * @core_math.pow(nu, 15.0) +
        @core_math.pow(nu, 16.0)
      ) +
      8436285.0 *
      @core_math.pow(lambda, 10.0) *
      (
        145668591249962670489600000.0 +
        74688034950352188997632000.0 * nu +
        17919344166951298321612800.0 * @core_math.pow(nu, 2.0) +
        2672067886614211744235520.0 * @core_math.pow(nu, 3.0) +
        277379744993811391315968.0 * @core_math.pow(nu, 4.0) +
        21273591938166088597504.0 * @core_math.pow(nu, 5.0) +
        1248322569574085591040.0 * @core_math.pow(nu, 6.0) +
        57249344408116224000.0 * @core_math.pow(nu, 7.0) +
        2077554329929368576.0 * @core_math.pow(nu, 8.0) +
        60003525199757568.0 * @core_math.pow(nu, 9.0) +
        1379346145182720.0 * @core_math.pow(nu, 10.0) +
        25095552951040.0 * @core_math.pow(nu, 11.0) +
        356965225344.0 * @core_math.pow(nu, 12.0) +
        3886707552.0 * @core_math.pow(nu, 13.0) +
        31285440.0 * @core_math.pow(nu, 14.0) +
        175440.0 * @core_math.pow(nu, 15.0) +
        612.0 * @core_math.pow(nu, 16.0) +
        @core_math.pow(nu, 17.0)
      ) +
      4686825.0 *
      @core_math.pow(lambda, 9.0) *
      (
        2622034642499328068812800000.0 +
        1490053220356302072446976000.0 * nu +
        397236229955475558786662400.0 * @core_math.pow(nu, 2.0) +
        66016566126007109717852160.0 * @core_math.pow(nu, 3.0) +
        7664903296502816787922944.0 * @core_math.pow(nu, 4.0) +
        660304399880800986071040.0 * @core_math.pow(nu, 5.0) +
        43743398190499629236224.0 * @core_math.pow(nu, 6.0) +
        2278810768920177623040.0 * @core_math.pow(nu, 7.0) +
        94645322346844858368.0 * @core_math.pow(nu, 8.0) +
        3157617783525004800.0 * @core_math.pow(nu, 9.0) +
        84831755813046528.0 * @core_math.pow(nu, 10.0) +
        1831066098301440.0 * @core_math.pow(nu, 11.0) +
        31520927007232.0 * @core_math.pow(nu, 12.0) +
        426925961280.0 * @core_math.pow(nu, 13.0) +
        4449845472.0 * @core_math.pow(nu, 14.0) +
        34443360.0 * @core_math.pow(nu, 15.0) +
        186456.0 * @core_math.pow(nu, 16.0) +
        630.0 * @core_math.pow(nu, 17.0) +
        @core_math.pow(nu, 18.0)
      ) +
      2220075.0 *
      @core_math.pow(lambda, 8.0) *
      (
        41952554279989249101004800000.0 +
        26462886168200161227964416000.0 * nu +
        7845832899643911013033574400.0 * @core_math.pow(nu, 2.0) +
        1453501287971589314272296960.0 * @core_math.pow(nu, 3.0) +
        188655018870052178324619264.0 * @core_math.pow(nu, 4.0) +
        18229773694595632565059584.0 * @core_math.pow(nu, 5.0) +
        1360198770928795053850624.0 * @core_math.pow(nu, 6.0) +
        80204370493222471204864.0 * @core_math.pow(nu, 7.0) +
        3793135926469695356928.0 * @core_math.pow(nu, 8.0) +
        145167206883244935168.0 * @core_math.pow(nu, 9.0) +
        4514925876533749248.0 * @core_math.pow(nu, 10.0) +
        114128813385869568.0 * @core_math.pow(nu, 11.0) +
        2335400930417152.0 * @core_math.pow(nu, 12.0) +
        38351742387712.0 * @core_math.pow(nu, 13.0) +
        498123488832.0 * @core_math.pow(nu, 14.0) +
        5000939232.0 * @core_math.pow(nu, 15.0) +
        37426656.0 * @core_math.pow(nu, 16.0) +
        196536.0 * @core_math.pow(nu, 17.0) +
        646.0 * @core_math.pow(nu, 18.0) +
        @core_math.pow(nu, 19.0)
      ) +
      888030.0 *
      @core_math.pow(lambda, 7.0) *
      (
        587335759919849487414067200000.0 +
        412432960634791506292506624000.0 * nu +
        136304546763214915410434457600.0 * @core_math.pow(nu, 2.0) +
        28194850931246161412845731840.0 * @core_math.pow(nu, 3.0) +
        4094671552152319810816966656.0 * @core_math.pow(nu, 4.0) +
        443871850594391034235453440.0 * @core_math.pow(nu, 5.0) +
        37272556487598763318968320.0 * @core_math.pow(nu, 6.0) +
        2483059957833909650718720.0 * @core_math.pow(nu, 7.0) +
        133308273463798206201856.0 * @core_math.pow(nu, 8.0) +
        5825476822835124449280.0 * @core_math.pow(nu, 9.0) +
        208376169154717424640.0 * @core_math.pow(nu, 10.0) +
        6112729263935923200.0 * @core_math.pow(nu, 11.0) +
        146824426411709696.0 * @core_math.pow(nu, 12.0) +
        2872325323845120.0 * @core_math.pow(nu, 13.0) +
        45325471231360.0 * @core_math.pow(nu, 14.0) +
        568136638080.0 * @core_math.pow(nu, 15.0) +
        5524912416.0 * @core_math.pow(nu, 16.0) +
        40178160.0 * @core_math.pow(nu, 17.0) +
        205580.0 * @core_math.pow(nu, 18.0) +
        660.0 * @core_math.pow(nu, 19.0) +
        @core_math.pow(nu, 20.0)
      ) +
      296010.0 *
      @core_math.pow(lambda, 6.0) *
      (
        7048029119038193848968806400000.0 +
        5536531287537347562924146688000.0 * nu +
        2048087521793370491217720115200.0 * @core_math.pow(nu, 2.0) +
        474642757938168852364583239680.0 * @core_math.pow(nu, 3.0) +
        77330909557073999142649331712.0 * @core_math.pow(nu, 4.0) +
        9421133759285012221642407936.0 * @core_math.pow(nu, 5.0) +
        891142528445576194063073280.0 * @core_math.pow(nu, 6.0) +
        67069275981605679127592960.0 * @core_math.pow(nu, 7.0) +
        4082759239399488125140992.0 * @core_math.pow(nu, 8.0) +
        203213995337819699593216.0 * @core_math.pow(nu, 9.0) +
        8325990852691733544960.0 * @core_math.pow(nu, 10.0) +
        281728920321948503040.0 * @core_math.pow(nu, 11.0) +
        7874622380876439552.0 * @core_math.pow(nu, 12.0) +
        181292330297851136.0 * @core_math.pow(nu, 13.0) +
        3416230978621440.0 * @core_math.pow(nu, 14.0) +
        52143110888320.0 * @core_math.pow(nu, 15.0) +
        634435587072.0 * @core_math.pow(nu, 16.0) +
        6007050336.0 * @core_math.pow(nu, 17.0) +
        42645120.0 * @core_math.pow(nu, 18.0) +
        213500.0 * @core_math.pow(nu, 19.0) +
        672.0 * @core_math.pow(nu, 20.0) +
        @core_math.pow(nu, 21.0)
      ) +
      80730.0 *
      @core_math.pow(lambda, 5.0) *
      (
        70480291190381938489688064000000.0 +
        62413341994411669478210273280000.0 * nu +
        26017406505471052475101347840000.0 * @core_math.pow(nu, 2.0) +
        6794515101175059014863552512000.0 * @core_math.pow(nu, 3.0) +
        1247951853508908843791076556800.0 * @core_math.pow(nu, 4.0) +
        171542247149924121359073411072.0 * @core_math.pow(nu, 5.0) +
        18332559043740774162273140736.0 * @core_math.pow(nu, 6.0) +
        1561835288261632985339002880.0 * @core_math.pow(nu, 7.0) +
        107896868375600560379002880.0 * @core_math.pow(nu, 8.0) +
        6114899192777685121073152.0 * @core_math.pow(nu, 9.0) +
        286473903864737035042816.0 * @core_math.pow(nu, 10.0) +
        11143280055911218575360.0 * @core_math.pow(nu, 11.0) +
        360475144130712898560.0 * @core_math.pow(nu, 12.0) +
        9687545683854950912.0 * @core_math.pow(nu, 13.0) +
        215454640084065536.0 * @core_math.pow(nu, 14.0) +
        3937662087504640.0 * @core_math.pow(nu, 15.0) +
        58487466759040.0 * @core_math.pow(nu, 16.0) +
        694506090432.0 * @core_math.pow(nu, 17.0) +
        6433501536.0 * @core_math.pow(nu, 18.0) +
        44780120.0 * @core_math.pow(nu, 19.0) +
        220220.0 * @core_math.pow(nu, 20.0) +
        682.0 * @core_math.pow(nu, 21.0) +
        @core_math.pow(nu, 22.0)
      ) +
      17550.0 *
      @core_math.pow(lambda, 4.0) *
      (
        563842329523055507917504512000000.0 +
        569787027145675294315370250240000.0 * nu +
        270552594038180089279021056000000.0 * @core_math.pow(nu, 2.0) +
        80373527314871524594009767936000.0 * @core_math.pow(nu, 3.0) +
        16778129929246329765192164966400.0 * @core_math.pow(nu, 4.0) +
        2620289830708301814663663845376.0 * @core_math.pow(nu, 5.0) +
        318202719499850314657258536960.0 * @core_math.pow(nu, 6.0) +
        30827241349833838044985163776.0 * @core_math.pow(nu, 7.0) +
        2425010235266437468371025920.0 * @core_math.pow(nu, 8.0) +
        156816061917822041347588096.0 * @core_math.pow(nu, 9.0) +
        8406690423695581401415680.0 * @core_math.pow(nu, 10.0) +
        375620144312026783645696.0 * @core_math.pow(nu, 11.0) +
        14027081208956921763840.0 * @core_math.pow(nu, 12.0) +
        437975509601552505856.0 * @core_math.pow(nu, 13.0) +
        11411182804527475200.0 * @core_math.pow(nu, 14.0) +
        246955936784102656.0 * @core_math.pow(nu, 15.0) +
        4405561821576960.0 * @core_math.pow(nu, 16.0) +
        64043515482496.0 * @core_math.pow(nu, 17.0) +
        745974102720.0 * @core_math.pow(nu, 18.0) +
        6791742496.0 * @core_math.pow(nu, 19.0) +
        46541880.0 * @core_math.pow(nu, 20.0) +
        225676.0 * @core_math.pow(nu, 21.0) +
        690.0 * @core_math.pow(nu, 22.0) +
        @core_math.pow(nu, 23.0)
      ) +
      2925.0 *
      @core_math.pow(lambda, 3.0) *
      (
        3383053977138333047505027072000000.0 +
        3982564492397107273809726013440000.0 * nu +
        2193102591374755829989496586240000.0 * @core_math.pow(nu, 2.0) +
        752793757927409236843079663616000.0 * @core_math.pow(nu, 3.0) +
        181042306890349503185162757734400.0 * @core_math.pow(nu, 4.0) +
        32499868913496140653174148038656.0 * @core_math.pow(nu, 5.0) +
        4529506147707403702607215067136.0 * @core_math.pow(nu, 6.0) +
        503166167598853342927169519616.0 * @core_math.pow(nu, 7.0) +
        45377302761432462855211319296.0 * @core_math.pow(nu, 8.0) +
        3365906606773369716456554496.0 * @core_math.pow(nu, 9.0) +
        207256204459995529756082176.0 * @core_math.pow(nu, 10.0) +
        10660411289567742103289856.0 * @core_math.pow(nu, 11.0) +
        459782631565768314228736.0 * @core_math.pow(nu, 12.0) +
        16654934266566236798976.0 * @core_math.pow(nu, 13.0) +
        506442606428717357056.0 * @core_math.pow(nu, 14.0) +
        12892918425232091136.0 * @core_math.pow(nu, 15.0) +
        273389307713564416.0 * @core_math.pow(nu, 16.0) +
        4789822914471936.0 * @core_math.pow(nu, 17.0) +
        68519360098816.0 * @core_math.pow(nu, 18.0) +
        786724557696.0 * @core_math.pow(nu, 19.0) +
        7070993776.0 * @core_math.pow(nu, 20.0) +
        47895936.0 * @core_math.pow(nu, 21.0) +
        229816.0 * @core_math.pow(nu, 22.0) +
        696.0 * @core_math.pow(nu, 23.0) +
        @core_math.pow(nu, 24.0)
      ) +
      351.0 *
      @core_math.pow(lambda, 2.0) *
      (
        13532215908553332190020108288000000.0 +
        19313311946726762142743931125760000.0 * nu +
        12754974857896130593767712358400000.0 * @core_math.pow(nu, 2.0) +
        5204277623084392777361815240704000.0 * @core_math.pow(nu, 3.0) +
        1476962985488807249583730694553600.0 * @core_math.pow(nu, 4.0) +
        311041782544334065797859349889024.0 * @core_math.pow(nu, 5.0) +
        50617893504325755463603008307200.0 * @core_math.pow(nu, 6.0) +
        6542170818102817074315893145600.0 * @core_math.pow(nu, 7.0) +
        684675378644583194348014796800.0 * @core_math.pow(nu, 8.0) +
        58840929188525941721037537280.0 * @core_math.pow(nu, 9.0) +
        4194931424613351835480883200.0 * @core_math.pow(nu, 10.0) +
        249897849618266498169241600.0 * @core_math.pow(nu, 11.0) +
        12499541815830815360204800.0 * @core_math.pow(nu, 12.0) +
        526402368632033261424640.0 * @core_math.pow(nu, 13.0) +
        18680704692281106227200.0 * @core_math.pow(nu, 14.0) +
        558014280129645721600.0 * @core_math.pow(nu, 15.0) +
        13986475656086348800.0 * @core_math.pow(nu, 16.0) +
        292548599371452160.0 * @core_math.pow(nu, 17.0) +
        5063900354867200.0 * @core_math.pow(nu, 18.0) +
        71666258329600.0 * @core_math.pow(nu, 19.0) +
        815008532800.0 * @core_math.pow(nu, 20.0) +
        7262577520.0 * @core_math.pow(nu, 21.0) +
        48815200.0 * @core_math.pow(nu, 22.0) +
        232600.0 * @core_math.pow(nu, 23.0) +
        700.0 * @core_math.pow(nu, 24.0) +
        @core_math.pow(nu, 25.0)
      ) +
      27.0 *
      lambda *
      (
        27064431817106664380040216576000000.0 +
        52158839802006856475507970539520000.0 * nu +
        44823261662519023330279355842560000.0 * @core_math.pow(nu, 2.0) +
        23163530104064916148491342839808000.0 * @core_math.pow(nu, 3.0) +
        8158203594062007276529276629811200.0 * @core_math.pow(nu, 4.0) +
        2099046550577475381179449394331648.0 * @core_math.pow(nu, 5.0) +
        412277569552985576725065366503424.0 * @core_math.pow(nu, 6.0) +
        63702235140531389612234794598400.0 * @core_math.pow(nu, 7.0) +
        7911521575391983463011922739200.0 * @core_math.pow(nu, 8.0) +
        802357237021635077790089871360.0 * @core_math.pow(nu, 9.0) +
        67230792037752645391999303680.0 * @core_math.pow(nu, 10.0) +
        4694727123849884831819366400.0 * @core_math.pow(nu, 11.0) +
        274896933249928128889651200.0 * @core_math.pow(nu, 12.0) +
        13552346553094881883054080.0 * @core_math.pow(nu, 13.0) +
        563763778016595473879040.0 * @core_math.pow(nu, 14.0) +
        19796733252540397670400.0 * @core_math.pow(nu, 15.0) +
        585987231441818419200.0 * @core_math.pow(nu, 16.0) +
        14571572854829253120.0 * @core_math.pow(nu, 17.0) +
        302676400081186560.0 * @core_math.pow(nu, 18.0) +
        5207232871526400.0 * @core_math.pow(nu, 19.0) +
        73296275395200.0 * @core_math.pow(nu, 20.0) +
        829533687840.0 * @core_math.pow(nu, 21.0) +
        7360207920.0 * @core_math.pow(nu, 22.0) +
        49280400.0 * @core_math.pow(nu, 23.0) +
        234000.0 * @core_math.pow(nu, 24.0) +
        702.0 * @core_math.pow(nu, 25.0) +
        @core_math.pow(nu, 26.0)
      ) +
      nu *
      (
        27064431817106664380040216576000000.0 +
        52158839802006856475507970539520000.0 * nu +
        44823261662519023330279355842560000.0 * @core_math.pow(nu, 2.0) +
        23163530104064916148491342839808000.0 * @core_math.pow(nu, 3.0) +
        8158203594062007276529276629811200.0 * @core_math.pow(nu, 4.0) +
        2099046550577475381179449394331648.0 * @core_math.pow(nu, 5.0) +
        412277569552985576725065366503424.0 * @core_math.pow(nu, 6.0) +
        63702235140531389612234794598400.0 * @core_math.pow(nu, 7.0) +
        7911521575391983463011922739200.0 * @core_math.pow(nu, 8.0) +
        802357237021635077790089871360.0 * @core_math.pow(nu, 9.0) +
        67230792037752645391999303680.0 * @core_math.pow(nu, 10.0) +
        4694727123849884831819366400.0 * @core_math.pow(nu, 11.0) +
        274896933249928128889651200.0 * @core_math.pow(nu, 12.0) +
        13552346553094881883054080.0 * @core_math.pow(nu, 13.0) +
        563763778016595473879040.0 * @core_math.pow(nu, 14.0) +
        19796733252540397670400.0 * @core_math.pow(nu, 15.0) +
        585987231441818419200.0 * @core_math.pow(nu, 16.0) +
        14571572854829253120.0 * @core_math.pow(nu, 17.0) +
        302676400081186560.0 * @core_math.pow(nu, 18.0) +
        5207232871526400.0 * @core_math.pow(nu, 19.0) +
        73296275395200.0 * @core_math.pow(nu, 20.0) +
        829533687840.0 * @core_math.pow(nu, 21.0) +
        7360207920.0 * @core_math.pow(nu, 22.0) +
        49280400.0 * @core_math.pow(nu, 23.0) +
        234000.0 * @core_math.pow(nu, 24.0) +
        702.0 * @core_math.pow(nu, 25.0) +
        @core_math.pow(nu, 26.0)
      )
    _ => {
      @base.ql_require(false, "only moments up to 28 are supported.")
      0.0
    }
  }
}

///|
fn noncentral_chi_square_pdf(
  nu : Double,
  lambda : Double,
  x : Double,
) -> Double raise @base.QlError {
  @base.ql_require(
    nu > 0.0 && nu.is_finite(),
    "Degrees of freedom must be positive and finite",
  )
  @base.ql_require(
    lambda >= 0.0 && lambda.is_finite(),
    "Noncentrality must be nonnegative and finite",
  )
  @base.ql_require(x >= 0.0, "Chi-square variate must be nonnegative")
  if x == 0.0 {
    return if lambda == 0.0 && nu == 2.0 { 0.5 } else { 0.0 }
  }
  if !x.is_finite() {
    return 0.0
  }
  let half_x = x / 2.0
  let mean = lambda / 2.0
  let shape = nu / 2.0
  let root_x = x.sqrt()
  let root_lambda = lambda.sqrt()
  let root_product = 0.5 * root_x * root_lambda
  let order = shape - 1.0
  if root_product >= 64.0 && order.abs() / root_product.sqrt() <= 0.125 {
    // The scaled Bessel expansion avoids cancellation and a broad Poisson
    // sum when the Bessel argument dominates its order.
    let inverse_argument = 0.5 / root_product
    let four_order_squared_over_argument = 4.0 *
      (order * inverse_argument) *
      order
    let mut term = 1.0
    let mut series = 1.0
    for k in 1..<=12 {
      let index = k.to_double()
      let odd = 2.0 * index - 1.0
      term *= (odd * odd * inverse_argument - four_order_squared_over_argument) /
        (8.0 * index)
      series += term
      if term.abs() <= @base.QL_EPSILON * series {
        break
      }
    }
    let separation = (x - lambda) / (root_x + root_lambda)
    let log_argument = @core_math.ln(root_product) + @base.M_LN2
    let log_scale = order * @core_math.ln(root_x / root_lambda) -
      0.5 * separation * separation -
      0.5 * (@core_math.ln(@base.M_TWOPI) + log_argument) -
      @base.M_LN2
    return @core_math.exp(log_scale) * series
  }
  let gamma = @distributions.GammaFunction::new()
  // Sum the Poisson mixture of central chi-square densities from its largest
  // term. The ratio of terms k+1 and k is mean*half_x/((k+1)*(shape+k)).
  let shift = (shape - 1.0) / 2.0
  let mode = if root_product > shape.sqrt() {
    let distance = @core_math.hypot(shift, root_product)
    if shift > 0.0 {
      (root_product / (distance + shift) * root_product).floor()
    } else {
      (distance - shift).floor()
    }
  } else {
    0.0
  }
  @base.ql_require(
    mode < 4503599627370496.0,
    "Chi-square density summation index is outside Double integer precision",
  )
  let log_poisson = if mode == 0.0 {
    -mean
  } else {
    mode * @core_math.ln(mean) - mean - gamma.log_value(mode + 1.0)
  }
  let log_chi_square = (shape + mode - 1.0) * (@core_math.ln(x) - @base.M_LN2) -
    half_x -
    gamma.log_value(shape + mode) -
    @base.M_LN2
  let mut sum = 1.0
  let mut term = 1.0
  for k = mode; k > 0.0; k = k - 1.0 {
    term *= k / root_product * ((shape + k - 1.0) / root_product)
    sum += term
    if term <= @base.QL_EPSILON * sum {
      break
    }
  }
  term = 1.0
  for k = mode; ; k = k + 1.0 {
    term *= root_product / (k + 1.0) * (root_product / (shape + k))
    sum += term
    if term <= @base.QL_EPSILON * sum {
      break
    }
  }
  @core_math.exp(log_poisson + log_chi_square + @core_math.ln(sum))
}

///|
pub fn GaussNonCentralChiSquaredPolynomial::moment(
  self : GaussNonCentralChiSquaredPolynomial,
  order : Int32,
) -> Double raise @base.QlError {
  self.base.moment(order)
}

///|
pub fn GaussNonCentralChiSquaredPolynomial::w(
  self : GaussNonCentralChiSquaredPolynomial,
  x : Double,
) -> Double raise @base.QlError {
  noncentral_chi_square_pdf(self.nu, self.lambda, x)
}

///|
pub impl @integrals.GaussianOrthogonalPolynomial for GaussNonCentralChiSquaredPolynomial with fn mu_0(
  self,
) {
  @integrals.GaussianOrthogonalPolynomial::mu_0(self.base)
}

///|
pub impl @integrals.GaussianOrthogonalPolynomial for GaussNonCentralChiSquaredPolynomial with fn alpha(
  self,
  order,
) {
  @integrals.GaussianOrthogonalPolynomial::alpha(self.base, order)
}

///|
pub impl @integrals.GaussianOrthogonalPolynomial for GaussNonCentralChiSquaredPolynomial with fn beta(
  self,
  order,
) {
  @integrals.GaussianOrthogonalPolynomial::beta(self.base, order)
}

///|
// The inherited weight slot is non-raising. Use the concrete w for domain errors (K0059).
pub impl @integrals.GaussianOrthogonalPolynomial for GaussNonCentralChiSquaredPolynomial with fn w(
  self,
  x,
) {
  try! self.w(x)
}
