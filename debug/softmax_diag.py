import sys, platform, numpy as np, mlx.core as mx
print("mlx", mx.__version__, mx.default_device(), "| numpy", np.__version__, "|", platform.platform(), "|", platform.processor())
def np_softmax(x, axis):
    ex = np.exp(x - np.max(x, axis=axis, keepdims=True)); return ex / np.sum(ex, axis=axis, keepdims=True)
x = np.random.default_rng(0).uniform(-87, 87, 1_000_000).astype(np.float32)
y = np.array(mx.exp(mx.array(x))).astype(np.float64); ref = np.exp(x.astype(np.float64))
print("mx.exp max ulp on [-87,87]: %.2f" % np.max(np.abs(y - ref) / np.spacing(np.abs(ref.astype(np.float32))).astype(np.float64)))
xs = np.linspace(-20, 0, 2_000_001, dtype=np.float32); ys = np.array(mx.exp(mx.array(xs))).astype(np.float64); rs = np.exp(xs.astype(np.float64))
e = np.abs(ys - rs) / np.spacing(np.abs(rs.astype(np.float32))).astype(np.float64); i = int(np.argmax(e))
print("mx.exp max ulp on [-20,0]: %.2f at x=%r got %r want %r" % (e[i], float(xs[i]), float(ys[i]), float(rs[i])))
N = int(sys.argv[1]) if len(sys.argv) > 1 else 500
runs_fail = 0; fails = {}; worst = {}; shown = 0
for t in range(N):
    bad = False
    for dtype, atol in [(np.float32, 1e-6), (np.float16, 1e-3)]:
        a = np.random.randn(16, 8, 32).astype(dtype); am = mx.array(a)
        for axes in (None, 0, 1, 2, (0, 1), (1, 2), (0, 2), (0, 1, 2)):
            b = np_softmax(a, axes); m = np.array(mx.softmax(am, axes)); key = (dtype.__name__, str(axes))
            d = np.abs(b.astype(np.float64) - m.astype(np.float64)); worst[key] = max(worst.get(key, 0), float(d.max()))
            if not np.allclose(b, m, atol=atol):
                bad = True; fails[key] = fails.get(key, 0) + 1
                if shown < 6:
                    shown += 1; j = np.unravel_index(int(np.argmax(d)), d.shape); ex = np_softmax(a.astype(np.float64), axes)
                    print("  example", key, "index", j, "numpy", float(b[j]), "mlx", float(m[j]), "float64", float(ex[j]), "| elements over tol:", int((d > atol + 1e-5 * np.abs(m)).sum()))
    runs_fail += bad
print("test_softmax would fail in %d/%d runs" % (runs_fail, N))
for k in sorted(worst): print("  ", k, "fails %d" % fails.get(k, 0), "worst abs diff %.3e" % worst[k])
