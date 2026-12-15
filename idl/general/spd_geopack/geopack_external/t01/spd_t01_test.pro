;+
; Script:
;     spd_t01_test
;
; Purpose:
;     A few tests to verify that the model and the wrapper
;     procedures work correctly
;
; Notes:
;     tt01_test
;
; Source:
;     external/IDL_GEOPACK/t01/t01_test.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/t01/spd_t01_test.pro $
;-

timespan, '2007-03-23'

;load state data
thm_load_state, probe = 'b', coord = 'gsm'

;test with single number argument
spd_tt01, 'thb_state_pos',pdyn=2.0D,dsti=-30.0D,yimf=0.0D,zimf=-5.0D,g1=6.0D,g2=10.0D,error=e

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

tplot,'thb_state_pos_bt01'

stop

del_data,'thb_state_pos_bt01'

get_data,'thb_state_pos',data=d

n = n_elements(d.x)

;test with an array argument
spd_tt01, 'thb_state_pos',pdyn=replicate(2.0D,n),dsti=replicate(-30.0D,n),yimf=replicate(0.0D,n),zimf=replicate(-5.0D,n),g1=replicate(6.0D,n),g2=replicate(10.0D,n),error=e

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

tplot,'thb_state_pos_bt01'

stop

del_data,'thb_state_pos_bt01'

d2 = {x:d.x[0],y:2.0D}

store_data,'t_pdyn',data=d2

d2 = {x:d.x[0],y:-30.0D}

store_data,'t_dsti',data=d2

d2 = {x:d.x[0],y:0.0D}

store_data,'t_yimf',data=d2

d2 = {x:d.x[0],y:-5.0D}

store_data,'t_zimf',data=d2

d2 = {x:d.x[0],y:6.0D}

store_data,'t_g1',data=d2

d2 = {x:d.x[0],y:10.0D}

store_data,'t_g2',data=d2

;test with tplot arguments
spd_tt01,'thb_state_pos',pdyn='t_pdyn',dsti='t_dsti',yimf='t_yimf',zimf='t_zimf',g1='t_g1',g2='t_g2',error=e

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

tplot,'thb_state_pos_bt01'

stop

del_data,'thb_state_pos_bt01'

;test with newname
spd_tt01, 'thb_state_pos',pdyn=2.0D,dsti=-30.0D,yimf=0.0D,zimf=-5.0D,newname='test',g1='t_g1',g2='t_g2',error=e

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

tplot,'test'

stop

del_data,'test'

;test with a different period
spd_tt01, 'thb_state_pos',pdyn=2.0D,dsti=-30.0D,yimf=0.0D,zimf=-5.0D,period=30,g1='t_g1',g2='t_g2',error=e

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

tplot,'thb_state_pos_bt01'

stop

del_data,'test'

;test with an incremented tilt
spd_tt01, 'thb_state_pos',pdyn=2.0D,dsti=-30.0D,yimf=0.0D,zimf=-5.0D,period=30,error=e,get_tilt='tilt_vals',get_nperiod=gn,add_tilt=1,g1='t_g1',g2='t_g2'

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

tplot,'tilt_vals'

stop

;test with a set tilt
spd_tt01, 'thb_state_pos',pdyn=2.0D,dsti=-30.0D,yimf=0.0D,zimf=-5.0D,period=30,error=e,get_tilt='tilt_vals',get_nperiod=gn,set_tilt=1,g1='t_g1',g2='t_g2'

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

print,gn

options,'tilt_vals',yrange=[0,2]
tplot,'tilt_vals'
options,'tilt_vals',yrange=[1,1]  ;reset to auto-range
stop

spd_orbital_vf_t01,'thb_state_pos'

print,'The plot produced should look like the plot in spd_t01_test.png'

end
