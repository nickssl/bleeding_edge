;+
; Procedure:
;     spd_crib_ts05_fl_tracing_equ
;
; Purpose:
;     Compare TS04 field-line traces for the specified spacecraft position and model inputs.
;
; Notes:
;     Crib sheet and regression test for field line tracing
;
;     This crib sheet is derived from a bug report submitted by Yoshi Miyoshi and the ERG team in late 2024.  They had noticed that when
;     they did a field line trace from the ERG spacecraft position to the northern ionosphere, then took that foot point and traced backward to the
;     southern ionosphere, the start position of the reverse trace was offset from the intended start location, and the traces didn't line up as expected.
;
;     The issue turned out to be an inconsistency in the times used to perform the GSE<->GSW coordinate transforms in trace2iono and trace2equator
;     (which only occur if /geopack_2008 is specified).
;
;     The purpose of this crib is to perform several field line traces, starting each trace from the previous foot point or spacecraft position, and
;     demonstrate that there are no more offsets in the start positions, and that the traces for a given timestamp all lie on top of each other, as one
;     would expect.  Two spacecraft positions are chosen, near the start and end of the time interval, to show that the correction is effective throughout the
;     interval.  This crib tests both trace2iono and trace2equator, to ensure that the corrections are effective for both routines.
;
; Source:
;     external/IDL_GEOPACK/examples/crib_ts05_fl_tracing_equ.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/examples/spd_crib_ts05_fl_tracing_equ.pro $
;-

pro spd_crib_ts05_fl_tracing_equ
  compile_opt idl2
  del_data, '*'
  timespan, '2022-11-22', 2
  ;;load omni data
  omni_hro_load, /res5min
  store_data, 'omni_imf', data=['OMNI_HRO_5min_BY_GSM', 'OMNI_HRO_5min_BZ_GSM']
  ;;make tsyganenko parameter set
  spd_get_tsy_params, 'OMNI_HRO_5min_SYM_H', 'omni_imf', 'OMNI_HRO_5min_proton_density',  'OMNI_HRO_5min_flow_speed', 'T04s', /speed, /imf_yz
  ;;Load erg orbit data
  timespan, '2022-11-23', 1, /day
  erg_load_orb
  avg_data, 'erg_orb_l2_pos_gsm' ;; boxcar-averaging with a 1-min window
  time_clip, 'erg_orb_l2_pos_gsm_avg', '2022-11-23/01:00', '2022-11-23/02:00'
  get_data,'erg_orb_l2_pos_gsm_avg_tclip', data=d
  n_times=n_elements(d.x)
  ;; FL-tracing from satellite positions to their
  ;; footprints on the northen i'sphere

  geopack_2008=1
  standard_mapping=0

  ;; FL-tracing from ERG position to magnetic equator
  spd_ttrace2equator, 'erg_orb_l2_pos_gsm_avg_tclip', newname='foot_equ', in_coord='gsm', out_coord='gsm', external_model='t04s', par='t04s_par', trace='fline_erg_to_equ',geopack_2008=geopack_2008
  ;; FL-tracing from equator foot point to northern ionosphere
  spd_ttrace2iono, 'foot_equ', newname='foot_n', in_coord='gsm', out_coord='gsm', external='t04s',  par='t04s_par', trace='fline_equ_to_np',geopack_2008=geopack_2008, standard_mapping=standard_mapping
  ;; Reverse FL trace from northern foot point back to the magnetic equator
  spd_ttrace2equator, 'foot_n', newname='retrace_equ', in_coord='gsm', out_coord='gsm', external='t04s',  par='t04s_par', trace='fline_np_to_equ',geopack_2008=geopack_2008


  ; Plot the traces
  ptime=spd_ns_trace_draw_equ(0)
  print,'Field line traces from the ERG spacecraft position at the start of the time interval.'
  print, 'Orange: trace from ERG position to magnetic equator'
  print, 'Blue: trace from equator to northern ionosphere'
  print, 'Magenta: trace from northern foot point back to equator'
  print, ''
  print,'Plot window 0: zoomed out view.'
  print,'Window 1: Zoomed in on ERG s/c position (indicated with a diamond marker)'
  print,'Window 2: Zoomed in on northern foot point'
  print,''
  print,'All traces should be plotted on top of each other, with no offsets between traces at the magnetic equator or northern ionosphere (where the trace direction is reversed from the previous endpoint).'
  print,'In plot 1, the traces should all pass directly through the ERG s/c position'
  stop
  ptime=spd_ns_trace_draw_equ(50)
  print,'Another trace from a spacecraft position near the end of the time interval.  Traces should still be on top of each other, and pass through the S/C position in window 1.'
end
