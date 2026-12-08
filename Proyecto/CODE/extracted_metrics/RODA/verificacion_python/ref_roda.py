"""
Referencia independiente (Python/NumPy) de las metricas de RODA, escrita a partir del
codigo MATLAB ORIGINAL (features/*.m, data_representation/*.m, import/noldus/*.m).
Se usa solo para generar los valores de datos_ejemplo/valores_referencia_python.csv.
No es necesaria para usar las funciones MATLAB.
"""
import math, re, numpy as np

ARENA_R = 100.0; CX = 0.0; CY = 0.0
PX, PY, PR = -50.0, 10.0, 6.0

# ---------------------------------------------------------------- entrada
def leer_ethovision(path):
    rat = idn = trial = None; enc = False; T = []; X = []; Y = []
    for linea in open(path, encoding='latin-1'):
        campos = linea.rstrip('\r\n').split(',')
        clave = campos[0].strip()
        if not enc:
            if clave.startswith('Sample no.'):
                enc = True
            elif len(campos) >= 2:
                m = re.match(r'\s*(-?\d+)', campos[1])
                if m:
                    v = int(m.group(1))
                    if clave.startswith('rat') and rat is None: rat = v
                    elif clave.startswith('id') and idn is None: idn = v
                    elif clave.startswith('trial') and trial is None: trial = v
        elif len(campos) >= 4:
            try:
                t, x, y = float(campos[1]), float(campos[2]), float(campos[3])
            except ValueError:
                continue
            T.append(t); X.append(x); Y.append(y)
    return np.array(T), np.array(X), np.array(Y), (rat if rat is not None else idn), trial

def preprocesar(pts, dx=-100.0, dy=-100.0, recortar=True):
    pts = pts.copy(); pts[:, 1] += dx; pts[:, 2] += dy
    if recortar:
        n = len(pts); cuti = n
        for k in range(n):
            if math.hypot(pts[n-1-k, 1]-PX, pts[n-1-k, 2]-PY) > 1.5*PR: break
            cuti = n-k-1
        pts = pts[:cuti]
    return pts

# ---------------------------------------------------------------- utilidades MATLAB
def _prct(x, p):
    x = np.sort(np.asarray(x, float)); n = len(x)
    pos = p/100*n + 0.5
    if pos <= 1: return x[0]
    if pos >= n: return x[-1]
    lo = int(math.floor(pos)); fr = pos - lo
    return x[lo-1] + fr*(x[lo]-x[lo-1])
def iqr(x): return _prct(x, 75) - _prct(x, 25)
def acos_abs(v):                      # abs(acos(v)) como MATLAB (complejo si |v| > 1)
    return float(abs(np.arccos(complex(v))))

# ---------------------------------------------------------------- metricas
def longitud(p): return float(sum(math.hypot(*(p[i,1:3]-p[i-1,1:3])) for i in range(1, len(p))))
def latencia(p): return float(p[-1,0]-p[0,0]) if len(p) else 0.0
def velocidad_media(p, min_len=1.0):
    t = []
    for i in range(1, len(p)):
        l = math.hypot(*(p[i,1:3]-p[i-1,1:3]))
        if l > min_len: t.append(l/(p[i,0]-p[i-1,0]))
    return float(np.mean(t)) if t else float('nan')
def perfil_velocidad(p, umbral=3.0):
    n = len(p); spd = np.zeros(n); prev = 0
    for i in range(1, n):
        l = math.hypot(*(p[i,1:3]-p[prev,1:3]))
        if l > umbral:
            dt = p[i,0]-p[prev,0]
            if prev > 0: spd[prev:i+1] = 0.5*spd[prev-1] + 0.5*l/dt
            else: spd[0:i+1] = l/dt
            prev = i
    return spd
def varianza_velocidad(p):
    s = perfil_velocidad(p)
    return float(np.var(s, ddof=1)) if len(s) > 1 else 0.0
def elipsoide_minimo(P, tol=1e-2, maxit=100000):
    d, N = P.shape; Q = np.vstack([P, np.ones(N)]); u = np.ones(N)/N; err = 1.0; it = 0
    while err > tol and it < maxit:
        X = (Q*u) @ Q.T; Xi = np.linalg.inv(X)
        M = np.einsum('ji,jk,ki->i', Q, Xi, Q)
        j = int(np.argmax(M)); mx = M[j]
        st = (mx-d-1)/((d+1)*(mx-1))
        nu = (1-st)*u; nu[j] += st
        err = np.linalg.norm(nu-u); u = nu; it += 1
    Pu = P @ u
    A = (1.0/d)*np.linalg.inv((P*u) @ P.T - np.outer(Pu, Pu))
    return A, Pu
def elipse(p):
    E = dict(x=CX, y=CY, a=0.0, b=0.0, inc=0.0)
    if len(p) > 3:
        A, c = elipsoide_minimo(p[:, 1:3].T)
        E['x'], E['y'] = float(c[0]), float(c[1])
        if np.isfinite(A).all():
            U, s, Vh = np.linalg.svd(A)
            E['a'] = 1/math.sqrt(s[0]); E['b'] = 1/math.sqrt(s[1]); E['inc'] = float(np.arccos(Vh[0, 0]))
    return E
def excentricidad(p, E=None):
    E = E or elipse(p); return math.sqrt(1 - E['a']**2/E['b']**2)
def radio_mediano(p, x0=CX, y0=CY):
    return float(np.median(np.hypot(p[:,1]-x0, p[:,2]-y0)/ARENA_R))
def radio_iqr(p, x0=CX, y0=CY):
    return float(iqr(np.hypot(p[:,1]-x0, p[:,2]-y0)/ARENA_R))
def focus(p, E=None):
    E = E or elipse(p); return 1 - E['a']*E['b']/(longitud(p)**2/(4*math.pi))
def densidad(p, E=None):
    E = E or elipse(p); return longitud(p)/(E['a']*E['b'])
def desplazamiento_central(p, E=None):
    E = E or elipse(p); return math.hypot(E['x']-CX, E['y']-CY)/ARENA_R
def variacion_radio_interno(p, E=None):
    E = E or elipse(p); return radio_iqr(p, E['x'], E['y'])/radio_mediano(p, E['x'], E['y'])
def proximidad_plataforma(p, r=36.0, x0=PX, y0=PY):
    ltot = lins = 0.0
    for i in range(1, len(p)):
        d = p[i,1:3]-p[i-1,1:3]; f = p[i-1,1:3]-np.array([x0, y0])
        a = d@d; b = 2*(f@d); c = f@f - r*r; disc = b*b - 4*a*c
        lseg = math.hypot(*d); ltot += lseg
        if disc >= 0:
            disc = math.sqrt(disc)
            with np.errstate(all='ignore'):
                t1 = (-b-disc)/(2*a) if a else float('nan'); t2 = (-b+disc)/(2*a) if a else float('nan')
            if 0 <= t1 <= 1:
                lins += ((t2-t1) if 0 <= t2 <= 1 else (1-t1))*lseg
            elif 0 <= t2 <= 1:
                lins += t2*lseg
            elif math.hypot(*(p[i-1,1:3]-[x0,y0])) <= r and math.hypot(*(p[i,1:3]-[x0,y0])) <= r:
                lins += lseg
    return lins/ltot if ltot else float('nan')
def angulo_medio(p, x0=CX, y0=CY):
    d = np.column_stack([p[:,1]-x0, p[:,2]-y0]); n = np.hypot(d[:,0], d[:,1]); n[n == 0] = 1e-5
    d = d/n[:,None]; v = d.sum(axis=0)
    ang = acos_abs(float(np.dot([1, 0], v)/(1.0*np.linalg.norm(v))))
    return 2*math.pi-ang if ang > math.pi else ang
def dispersion_angular(p, x0=CX, y0=CY):
    d = np.column_stack([p[:,1]-x0, p[:,2]-y0]); d = d/np.hypot(d[:,0], d[:,1])[:,None]
    amin = amax = None
    for i in range(len(d)):
        ang = acos_abs(float(d[i,0]/np.linalg.norm(d[i])))
        if d[i,1] < 0: ang = -ang
        if amin is None or ang < amin: amin = ang
        if amax is None or ang > amax: amax = ang
    return amax-amin
def simplificar(p, lmin):
    if len(p) == 0: return p
    T = [p[0]]; prev = p[0]
    for i in range(1, len(p)):
        if math.hypot(*(prev[1:3]-p[i,1:3])) >= lmin:
            T.append(p[i]); prev = p[i]
    return np.array(T)
def bucle_mas_largo(p, ext=40.0, tol=4.0):
    P = simplificar(p, tol); n = len(P)
    d = np.diff(P[:,1:3], axis=0) if n > 1 else np.zeros((0, 2))
    nd = len(d); L = nd if nd != 1 else 2      # length() de MATLAB
    cr = lambda a, b: a[0]*b[1]-a[1]*b[0]
    mx = 0.0; i = 1
    while i < L:
        for j in range(i+2, L+1):
            rs = cr(d[i-1], d[j-1])
            if rs != 0:
                pq = P[j-1,1:3]-P[i-1,1:3]
                t = cr(pq, d[j-1])/rs; u = cr(pq, d[i-1])/rs; inter = False
                if 0 <= t <= 1 and 0 <= u <= 1: inter = True
                elif i == 1 and 0 <= u <= 1:
                    e = np.linalg.norm(d[i-1])*abs(t)+np.linalg.norm(d[j-1])*u
                    if t < 0 and e <= ext: inter = True
                elif j == nd and 0 <= t <= 1:
                    e = np.linalg.norm(d[i-1])*(1-t)+np.linalg.norm(d[j-1])*abs(u)
                    if u > 0 and e < ext: inter = True
                if inter:
                    l = float(np.sum(np.hypot(d[i:j-1,0], d[i:j-1,1])))
                    l += np.linalg.norm(d[i-1])*(1-t)+np.linalg.norm(d[j-1])*u
                    mx = max(l, mx); i = j; break
        i += 1
    return float(mx)

ORDEN = ['r_12', 'r_iqr', 'f', 'D_ctr', 'Ri_CV', 'P_plat', 'ecc', 'L_max']
def vector8(p):
    E = elipse(p)
    return [radio_mediano(p), radio_iqr(p), focus(p, E), desplazamiento_central(p, E), variacion_radio_interno(p, E),
            proximidad_plataforma(p), excentricidad(p, E), bucle_mas_largo(p)]
def todas(p):
    E = elipse(p)
    R = dict(L=longitud(p), Lat=latencia(p), v_m=velocidad_media(p), x=E['x'], y=E['y'], r_a=E['a'], r_b=E['b'], inc=E['inc'],
             ecc=excentricidad(p, E), r_12=radio_mediano(p), r_iqr=radio_iqr(p), f=focus(p, E), ang0=angulo_medio(p), rho=densidad(p, E),
             d_ang=dispersion_angular(p), v_var=varianza_velocidad(p), L_max=bucle_mas_largo(p), D_ctr=desplazamiento_central(p, E),
             P_plat=proximidad_plataforma(p), Ri_CV=variacion_radio_interno(p, E))
    return R

def segmentar(p, lseg, ovlp):
    n = len(p); cum = np.zeros(n)
    for i in range(1, n): cum[i] = cum[i-1]+math.hypot(*(p[i,1:3]-p[i-1,1:3]))
    off = lseg*(1.-ovlp)
    if cum[-1] > lseg:
        nseg = math.ceil((cum[-1]-lseg)/off)+1; off = off+(cum[-1]-lseg-off*(nseg-1))/nseg
    else: nseg = 1
    out = []
    for seg in range(nseg):
        starti = 0; so = 0.0; idx = []
        if nseg == 1: idx = list(range(n))
        else:
            for i in range(n):
                if cum[i] >= seg*off:
                    if starti == 0: starti = i+1
                    if cum[i] > seg*off+lseg: break
                    if not idx: so = cum[i]
                    idx.append(i)
        if idx: out.append(dict(seg=seg+1, offset=float(so), puntos=p[idx], longitud=longitud(p[idx])))
    return out
