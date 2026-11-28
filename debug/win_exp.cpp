// Windows/MSVC check of MLX's generic-path float32 exp (mlx/backend/cpu/simd/math.h), old vs patched header.
#include "mlx/backend/cpu/simd/simd.h"
#include <cmath>
#include <cstdio>
#include <random>
#include <vector>
#include <algorithm>
namespace ms = mlx::core::simd;
static float e1(float x) { return ms::exp(ms::Simd<float, 1>(x)).value; }
static double ulp_of(double ref) { float r = (float)std::fabs(ref); return (double)std::nextafter(r, INFINITY) - (double)r; }
int main() {
  printf("max_size<float> = %d, _MSC_VER = %d\n", ms::max_size<float>,
#ifdef _MSC_VER
         _MSC_VER
#else
         0
#endif
  );
  std::mt19937 g(0);
  const double ranges[][2] = {{-1, 1}, {-10, 10}, {-87, 87}, {-20, 0}};
  for (auto& r : ranges) {
    std::uniform_real_distribution<float> d((float)r[0], (float)r[1]);
    double me = 0; float wx = 0, wy = 0; int nonfinite = 0;
    for (int i = 0; i < 2000000; ++i) { float x = d(g); float y = e1(x); double re = std::exp((double)x);
      if (!std::isfinite(y)) { nonfinite++; continue; }
      double er = std::fabs((double)y - re) / ulp_of(re); if (er > me) { me = er; wx = x; wy = y; } }
    printf("[%4.0f,%3.0f] max %10.2f ulp at x=%.9g (got %.9g, want %.9g), non-finite %d\n", r[0], r[1], me, wx, wy, std::exp((double)wx), nonfinite);
  }
  const float pts[] = {0.f, -0.f, 1.f, -1.f, 0.5f, -0.5f, 5.f, -5.f, 0.3465736f, -0.3465736f, 0.34657359f, 1e-6f, -1e-6f, -3.7f, 88.f, -88.f};
  for (float x : pts) printf("exp(%.9g) = %.9g (want %.9g)\n", x, e1(x), std::exp((double)x));
  // softmax like python/tests/test_ops.py::test_softmax: randn(16, 8, 32), axis = last, atol 1e-6
  std::normal_distribution<float> nd(0, 1); double worst = 0;
  for (int t = 0; t < 2000; ++t) { float a[32]; float m = -1e30f; for (auto& v : a) { v = nd(g); m = std::max(m, v); }
    float s = 0, ex[32]; double sd = 0, exd[32];
    for (int i = 0; i < 32; ++i) { ex[i] = e1(a[i] - m); s += ex[i]; exd[i] = std::exp((double)a[i] - (double)m); sd += exd[i]; }
    for (int i = 0; i < 32; ++i) worst = std::max(worst, std::fabs((double)(ex[i] * (1.0f / s)) - exd[i] / sd)); }
  printf("softmax (32 wide, 2000 rows): max abs error %.3e (test tolerance 1e-6)\n", worst);
  return 0;
}
