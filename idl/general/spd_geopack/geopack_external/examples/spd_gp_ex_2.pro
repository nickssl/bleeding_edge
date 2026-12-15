;+
; Procedure:
;     spd_gp_ex_2
;
; Purpose:
;     Run the original DLM example from its fixed southern start and report
;     where the native trace stops.
;
; Source:
;     external/IDL_GEOPACK/examples/gp_ex_2.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/examples/spd_gp_ex_2.pro $
;-

pro spd_gp_ex_2,refine=refine

  ; Show geopack version installed
  spd_geopack_help
  ; If no 'refine' keyword provided, enable it (to reproduce the tracing issue)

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

  ; The original DLM start has radius 0.9999997 RE. With /REFINE the
  ; outward trace reaches the 1.015696 RE ionospheric shell in the south.
  sfoot_gsw = [0.65405689D, 0.31240662D, -0.68892024D]

  ; calculate tilt

  spd_geopack_recalc_08, year, doy, hour, minute, sec, tilt = tilt

  print, 'Native tilt (degrees): ', tilt
  print, 'Original DLM example tilt (degrees): -25.531946614204912'

  ; set model parameters

  par_iter = [1.7358368713587498D, -1.0000000000000000D, -3.4670000076293945D, 1.4919999718666077D, 0.030043020864904266D, 0.012242400554213096D, 0.025672221363611112D, 0.0061831478743294430D,0.0015737276816553134D,0.0078245301655424995D]

  ; Trace outward from the fixed starting point.

  sp_foot_x = sfoot_gsw[0]
  sp_foot_y = sfoot_gsw[1]
  sp_foot_z = sfoot_gsw[2]

  dir=-1

  spd_geopack_trace_08, sp_foot_x, sp_foot_y, sp_foot_z, dir, par_iter, ret_foot_x, ret_foot_y, ret_foot_z, RLIM=60.0, fline=trgsm_out, tilt=tilt, IGRF=1, TS04=1, refine=refine, ionosphere=ionosphere, status=reason

  print, 'Trace point count: ', n_elements(trgsm_out)/3
  print, 'Native termination reason: ', reason
  print, 'Native endpoint (GSW, RE): ',ret_foot_x, ret_foot_y, ret_foot_z
  print, 'Original DLM example north foot point: -0.22478692  0.35936250  0.92365387'
  tr_sp_np = trgsm_out
  plot,tr_sp_np[*,0], tr_sp_np[*,1]


  loadct,2
  ; Plot the trace from the fixed southern starting point.
  !p.background = !d.table_size - 1
  plot,tr_sp_np[*,0],tr_sp_np[*,1],color=25, thick=5
end
