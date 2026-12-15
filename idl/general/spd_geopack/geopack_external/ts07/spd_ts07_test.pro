;+
; Script:
;     spd_ts07_test
;
; Purpose:
;     A few tests to verify that the model and the wrapper
;     procedures work correctly
;
; Source:
;     external/IDL_GEOPACK/ts07/ts07_test.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/ts07/spd_ts07_test.pro $
;-

timespan, '2008-03-23'

;load state data
thm_load_state, probe = 'b', coord = 'gsm'

; load spedas configuration

spedas_init

param_dir=!spedas.geopack_param_dir
param_file='ts07_sample_dyncoef.par'
if ~file_test(filepath(param_file,root_dir=param_dir),/regular) then spd_ts07_download,local_dir=param_dir
;test with single number argument
spd_tts07, 'thb_state_pos',pdyn=2.0D,error=e,ts07_param_dir=param_dir,ts07_param_file=param_file

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

tplot,'thb_state_pos_bts07'

stop

del_data,'thb_state_pos_bts07'

get_data,'thb_state_pos',data=d

n = n_elements(d.x)

;test with an array argument
spd_tts07, 'thb_state_pos',pdyn=replicate(2.0D,n),error=e,ts07_param_dir=param_dir,ts07_param_file=param_file,/skip_ts07_load

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

tplot,'thb_state_pos_bts07'

stop

del_data,'thb_state_pos_bts07'

d2 = {x:d.x[0],y:2.0D}

store_data,'t_pdyn',data=d2


;test with tplot arguments
spd_tts07,'thb_state_pos',pdyn='t_pdyn',error=e,ts07_param_dir=param_dir,ts07_param_file=param_file,/skip_ts07_load

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

tplot,'thb_state_pos_bts07'

stop

del_data,'thb_state_pos_bts07'

;test with newname
spd_tts07, 'thb_state_pos',pdyn=2.0D,newname='test',error=e,ts07_param_dir=param_dir,ts07_param_file=param_file,/skip_ts07_load

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

tplot,'test'

stop

del_data,'test'

;test with a different period

spd_tts07, 'thb_state_pos',pdyn=2.0D,period=30,error=e,ts07_param_dir=param_dir,ts07_param_file=param_file,/skip_ts07_load

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

tplot,'thb_state_pos_bts07'

stop

;test with an incremented tilt
spd_tts07, 'thb_state_pos',pdyn=2.0D,error=e,get_tilt='tilt_vals',get_nperiod=gn,add_tilt=1,ts07_param_dir=param_dir,ts07_param_file=param_file,/skip_ts07_load

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

tplot,'tilt_vals'

stop

;test with a set tilt
spd_tts07, 'thb_state_pos',pdyn=2.0D,error=e,get_tilt='tilt_vals',get_nperiod=gn,set_tilt=1,ts07_param_dir=param_dir,ts07_param_file=param_file,/skip_ts07_load

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

options,'tilt_vals',yrange=[0,2]
tplot,'tilt_vals'
options,'tilt_vals',yrange=[1,1]  ;reset to auto-range
stop

spd_orbital_vf_ts07,'thb_state_pos',param_dir,param_file

print,'The plot produced should look like the plot titled spd_ts07_test.png'

end
