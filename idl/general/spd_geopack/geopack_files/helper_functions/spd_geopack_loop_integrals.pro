;+
; Procedure:
;     spd_geopack_loop_integrals
;
; Purpose:
;     Complete elliptic integrals K and E for the current-loop fields of T96
;     and T01, using the polynomial approximations of those models.
;
; Inputs:
;     p: Complementary parameter 1 - k^2 (k is the elliptic modulus).
;
; Outputs:
;     k: Complete elliptic integral of the first kind.
;     e: Complete elliptic integral of the second kind.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_loop_integrals.pro $
;-

pro spd_geopack_loop_integrals, p, k, e
  compile_opt idl2

  dl = alog(1d0 / p)
  k = poly(p, [1.38629436112d0, 0.09666344259d0, 0.03590092383d0, 0.03742563713d0, 0.01451196212d0]) + $
    dl*poly(p, [0.5d0, 0.12498593597d0, 0.06880248576d0, 0.03328355346d0, 0.00441787012d0])
  e = poly(p, [1d0, 0.44325141463d0, 0.0626060122d0, 0.04757383546d0, 0.01736506451d0]) + $
    dl*p*poly(p, [0.2499836831d0, 0.09200180037d0, 0.04069697526d0, 0.00526449639d0])
end
