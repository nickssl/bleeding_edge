spd_geopack coefficient files
=============================

This directory holds the numerical tables read by the spd_geopack routines.
Files are named spd_geo_coef_<name>.dat. Unless noted otherwise, a file holds
only numbers, one per line, in IDL element order; the routines read them with
spd_geopack_model_coeff('<name>', dimensions), which reads them through
spd_geopack_read_fit /EXACT: every token must be a complete finite number and
the file must hold exactly the expected count, otherwise the call raises an
error and caches nothing. The IGRF table is checked row by row by
spd_geopack_recalc_core (all 195 rows, no duplicates). The GEOPACK DLM has no such
files: its coefficients are compiled into the binary, except the TA16 and TS07
files described below, which the DLM also reads from disk.

The model tables reproduce the DATA statements or parameter files of the
original Fortran codes of N. A. Tsyganenko and collaborators. The values were
checked against the sources listed for each group.


IGRF-14
-------
spd_geo_coef_igrf14.dat
    The IAGA IGRF-14 coefficient table, version 2 (25 November 2024),
    unchanged (file igrf14coeffs.txt, SHA-256
    8f8d88403028fc4ee92c4f38d97b46e0a87e2cfc496045b43c9e26c1d6b0903c).
    Schmidt semi-normalised g and h coefficients (nT) for 1900-2025 and
    the secular variation for 2025-2030 (nT/yr). Text format with header
    lines; read by spd_geopack_igrf_coeff (in spd_geopack_recalc_core.pro).
    Source: IAGA, doi:10.5281/zenodo.14218973. License: CC BY 4.0.


Solar wind history parameters W1-W6 (spd_geopack_getw)
-----------------------------------------------------
spd_geo_coef_index_w.dat
    Six rows (W1-W6) of four columns: density exponent, speed exponent,
    southward IMF exponent and decay rate (1/hour). These are the TS05 fit
    parameters A(51)-A(68) (exponents) and A(45)-A(50) (decay rates) of
    SUBROUTINE T04_s in TS04c.for (version of 24 June 2006), which
    Tsyganenko's Prepare_input_4.f uses to compute the published TS05 driver
    files (https://geo.phys.spbu.ru/~tsyganenko/models/ts05/).


T89
---
spd_geo_coef_t89_t89c_param.dat
    The 30 x 7 T89c parameters, one column per activity level IOPT = 1-7
    (T89c Fortran; values as in the t89 module of the Python geopack package
    of Sheng Tian).


T96
---
spd_geo_coef_t96_*.dat
    DATA statements of T96_01 (T96.for): t96_01_a (A), tailrc96_arc,
    tailrc96_atail2, tailrc96_atail3, ringcurr96_f/beta, taildisk_f/beta,
    dipshld_a1/a2, birk1shld_a, birk1tot_02_c1/c2 and the loop coordinates
    birk1tot_02_cv_coord11_*/coord21_*, birk2shl_a and intercon_a. Values as
    in the t96 module of the Python geopack package of Sheng Tian.


T01, storm-time T01 and TS04
----------------------------
spd_geo_coef_t01_*.dat
    DATA statements of T01_01 (release of 8 August 2001 with the
    coefficients replaced on 24 June 2006): t01_01_a (the 43 fit parameters
    A), shlcar3x3_01_a, birk_1n2_a11/a12/a21/a22, birk_tot_sh11/sh12/sh21/sh22,
    full_rc_c_sy, full_rc_c_pr, taildisk_01_b/c/f and unwarped_a1/a2. Values
    as in the t01 module of the Python geopack package of Sheng Tian; the
    driver table t01_01_a equals the DATA A statement of Tsyganenko01.f of
    IRBEM. TS04 (TS04c.for) uses identical tables for its dipole shielding,
    Birkeland current, ring current and tail routines, and TS07D uses the
    same dipole shielding and Birkeland tables, so spd_geopack_ts04_field and
    spd_geopack_ts07_field read these files.
spd_geo_coef_t01s_t01_s_a.dat
spd_geo_coef_t01s_full_rc_s_c_sy.dat
spd_geo_coef_t01s_symmetric_potential_fit.dat
    Storm-time T01 (T01_S): the 51 fit parameters A of T01_S, the symmetric
    ring current shielding coefficients C_SY of FULL_RC_S and the 17
    parameters of the symmetric ring current potential AP_S, as in t01_s.f
    of IRBEM (https://github.com/PRBEM/IRBEM, source/t01_s.f). The other
    storm-time tables equal the T01 tables above.
spd_geo_coef_ts04_t04_s_a.dat
    The 69 fit parameters A of T04_s in TS04c.for (24 June 2006).


TS07D
-----
spd_geo_coef_ts07_tail.dat
    The static tail shielding coefficients: the 45 files of TAIL_PAR.zip
    (tailamebhr1-5.par, then tailamhr_o_NM.par and tailamhr_e_NM.par),
    80 values each, 3600 numbers in total. Distributed with the GEOPACK DLM
    in 'ts07 auxiliary files'; dataset by G. K. Stephens, H. Korth and
    M. I. Sitnov, doi:10.5281/zenodo.14733741, license CC BY 4.0. The
    directory of the original 45 files can also be selected with
    spd_geopack_ts07_setpath.
spd_geo_coef_ts07_birtotsy_2015_sh11.dat ... sh22.dat
    Shielding coefficients of the symmetric Birkeland current modes of
    TS07D (fac_total_ts07.f of ARGUS, https://github.com/grantkstephens/ARGUS).
    The time-dependent TS07D coefficients are not included; load a fit, for
    example from the NASA SPDF TS07D archive, with spd_geopack_ts07_loadcoef.


TA15B and TA15N
---------------
spd_geo_coef_ta15b_driver_fit.dat
spd_geo_coef_ta15n_driver_fit.dat
    3 x 23 arrays: each of the 23 model parameters as a quadratic function of
    the B-index (TA_2015_B.f) or the N-index (TA_2015_N.f).
spd_geo_coef_ta15_*.dat
    The remaining TA15 fits, identical in TA_2015_B.f and TA_2015_N.f:
    dipole_shield_a, deform_xz_yz_a, tail15_shld_a, src_shld_a,
    prc_shld_nm_a, prc_shld_dd_a, prcs_shld_a, r1_r_shld_a, r1_a_shld_a,
    r1_fac_r_rr (wire radii), prc_abr and prc_abt (partial ring current
    profiles), src_axisymmetric_fit and prcs_axisymmetric_fit.
    Source: https://geo.phys.spbu.ru/~tsyganenko/models/ta15/


TA16
----
spd_geo_coef_ta16_rbf.dat
    The 23,328 coefficients of TA16_RBF.par (18 columns of 1296 values),
    without the three trailing lines of fit statistics. Distributed with the
    GEOPACK DLM in 'ta16 coefficients' and at
    https://geo.phys.spbu.ru/~tsyganenko/models/ta16_rbf/. Tsyganenko's
    original TA16_RBF.par can be selected with spd_geopack_ta16_setpath.


Licenses of the sources
-----------------------
The Fortran codes and parameter files on Tsyganenko's web site
(https://geo.phys.spbu.ru/~tsyganenko/empirical-models/) are distributed
under the GNU General Public License (GPL-3.0-or-later). IRBEM is
distributed under the GNU Lesser General Public License, version 3. The
IGRF-14 table and the TAIL_PAR dataset are licensed CC BY 4.0. The code
licenses of the Python geopack package (MIT) and ARGUS (BSD 3-Clause) are
reproduced in the headers of the IDL files derived from them.
