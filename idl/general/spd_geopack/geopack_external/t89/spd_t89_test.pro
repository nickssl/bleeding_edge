;+
; Script:
;     spd_t89_test
;
; Purpose:
;     A few tests to verify that the model and the wrapper
;     procedures work correctly
;
; Notes:
;     tt89_test
;
; Source:
;     external/IDL_GEOPACK/t89/t89_test.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/t89/spd_t89_test.pro $
;-

timespan, '2007-03-23'

;load state data
thm_load_state, probe = 'b', coord = 'gsm'

;no argument test
spd_tt89, 'thb_state_pos',error=e

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

tplot,'thb_state_pos_bt89'

stop

del_data,'thb_state_pos_bt89'

;test with single number argument
spd_tt89, 'thb_state_pos',kp=2.0D,error=e

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

tplot,'thb_state_pos_bt89'

stop

del_data,'thb_state_pos_bt89'

get_data,'thb_state_pos',data=d

n = n_elements(d.x)

;test with an array argument
spd_tt89, 'thb_state_pos',kp=replicate(2.0D,n),error=e

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

tplot,'thb_state_pos_bt89'

stop

del_data,'thb_state_pos_bt89'

d2 = {x:d.x[0],y:2.0D}

store_data,'t_kp',data=d2

;test with a tplot argument
spd_tt89,'thb_state_pos',kp='t_kp',error=e

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

tplot,'thb_state_pos_bt89'

stop

del_data,'thb_state_pos_bt89'

;test with newname
spd_tt89, 'thb_state_pos',kp=2.0D,newname='test',error=e

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

tplot,'test'

stop

del_data,'test'

;test with a different period
spd_tt89, 'thb_state_pos',kp=2.0D,period=30,error=e

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

tplot,'thb_state_pos_bt89'

stop

;test with an incremented tilt
spd_tt89, 'thb_state_pos',kp=2.0,period=30,error=e,get_tilt='tilt_vals',get_nperiod=gn,add_tilt=1

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

tplot,'tilt_vals'

stop

;test with a set tilt
spd_tt89, 'thb_state_pos',kp=2.0,period=30,error=e,get_tilt='tilt_vals',get_nperiod=gn,set_tilt=1

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

options,'tilt_vals',yrange=[0,2]
tplot,'tilt_vals'
options,'tilt_vals',yrange=[1,1]  ;reset to auto-range
stop

spd_orbital_vf_t89,'thb_state_pos'

print,'The plot produced should look like the plot in spd_t89_test.png'

end
