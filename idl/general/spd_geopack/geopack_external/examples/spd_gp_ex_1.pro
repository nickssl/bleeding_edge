;+
; Procedure:
;     spd_gp_ex_1
;
; Purpose:
;     Trace from the spacecraft to the northern ionosphere, then trace to
;     the southern foot point and back to the northern foot point.
;
; Source:
;     external/IDL_GEOPACK/examples/gp_ex_1.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/examples/spd_gp_ex_1.pro $
;-

pro spd_gp_ex_1,refine=refine

  ; Show geopack version installed
  spd_geopack_help
  ; Use the refined ionospheric target by default.

  if n_elements(refine) eq 0 then begin
    refine = 1
  endif

  ; If using 'refine', also set the ionosphere flag, otherwise, set it to 0 (not valid without /refine)

  if refine eq 0 then begin
    equator = 0
    ionosphere = 0
  endif else begin
    equator = 0
    ionosphere = 1
  endelse

  ; Set time 2022-11-23 01:00:30

  year = 2022
  doy = 327
  hour = 1
  minute = 0
  sec = 30

  ; Start position (GSW in RE) (ERG s/c position at start time)

  startpos_gsw_x = 1.0773251061938103D
  startpos_gsw_y = 4.5740390469308823D
  startpos_gsw_z = 2.9926138096815640D

  ; calculate tilt

  spd_geopack_recalc_08, year, doy, hour, minute, sec, tilt = tilt

  print, 'Native tilt (degrees): ', tilt
  print, 'Original DLM example tilt (degrees): -25.531946614204912'

  ; set model parameters

  par_iter = [1.7358368713587498D, -1.0000000000000000D, -3.4670000076293945D, 1.4919999718666077D, 0.030043020864904266D, 0.012242400554213096D, 0.025672221363611112D, 0.0061831478743294430D,0.0015737276816553134D,0.0078245301655424995D]


  ; calculate foot point and trace field line from start pos north to ionosphere

  dir = -1
  spd_geopack_trace_08, startpos_gsw_x, startpos_gsw_y, startpos_gsw_z, dir, par_iter, np_foot_x, np_foot_y, np_foot_z, RLIM=60.0, fline=trgsm_out, tilt=tilt, IGRF=1, TS04=1, refine=refine, ionosphere=ionosphere

  print, 'Count of trace points, sc to north ionosphere: ',n_elements(trgsm_out)/3
  print, 'North foot point: ',np_foot_x, np_foot_y, np_foot_z
  tr_sc_np = trgsm_out
  plot,tr_sc_np[*,0], tr_sc_np[*,1]


  ; calculate foot point and trace field line from north foot point south to ionosphere
  dir=1

  spd_geopack_trace_08, np_foot_x, np_foot_y, np_foot_z, dir, par_iter, sp_foot_x, sp_foot_y, sp_foot_z, RLIM=60.0, fline=trgsm_out, tilt=tilt, IGRF=1, TS04=1, refine=refine, ionosphere=ionosphere

  print, 'Count of trace points, north ionosphere to south ionosphere: ', n_elements(trgsm_out)/3
  print, 'South foot point: ',sp_foot_x, sp_foot_y, sp_foot_z
  tr_np_sp = trgsm_out
  plot,tr_np_sp[*,0], tr_np_sp[*,1]


  ; calculate foot point and trace field line from south foot point back to north ionosphere

  dir=-1

  spd_geopack_trace_08, sp_foot_x, sp_foot_y, sp_foot_z, dir, par_iter, ret_foot_x, ret_foot_y, ret_foot_z, RLIM=60.0, fline=trgsm_out, tilt=tilt, IGRF=1, TS04=1, refine=refine, ionosphere=ionosphere

  print, 'Count of trace points, south ionosphere to north ionosphere: ', n_elements(trgsm_out)/3
  print, 'North foot point from the native spacecraft trace: ',np_foot_x, np_foot_y, np_foot_z
  print, 'Retraced north foot point: ',ret_foot_x, ret_foot_y, ret_foot_z
  tr_sp_np = trgsm_out
  plot,tr_sp_np[*,0], tr_sp_np[*,1]


  loadct,2
  ; plot all three field line traces on same plot, different colors
  !p.background = !d.table_size - 1
  plot,tr_np_sp[*,0],tr_np_sp[*,1],color=25, thick=5
  oplot,tr_sc_np[*,0],tr_sc_np[*,1],color=100,thick=3
  oplot,tr_sp_np[*,0],tr_sp_np[*,1],color=200,thick=1
end
