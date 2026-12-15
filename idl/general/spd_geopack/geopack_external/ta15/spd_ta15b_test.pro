;+
; Script:
;     spd_ta15b_test
;
; Purpose:
;     A few tests to verify that the model and the wrapper
;     procedures work correctly
;
; Source:
;     external/IDL_GEOPACK/ta15/ta15b_test.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/ta15/spd_ta15b_test.pro $
;-

timespan, '2008-03-23'

;load state data
thm_load_state, probe = 'b', coord = 'gsm'

;test with single number argument
spd_tta15b, 'thb_state_pos',pdyn=2.0D,yimf=0.0D,zimf=-5.0D,xind=1.5D,error=e

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

tplot,'thb_state_pos_bta15b'

stop

del_data,'thb_state_pos_bta15b'

get_data,'thb_state_pos',data=d

n = n_elements(d.x)

;test with an array argument
spd_tta15b, 'thb_state_pos',pdyn=replicate(2.0D,n),yimf=replicate(0.0D,n),zimf=replicate(-5.0D,n),xind=replicate(1.5D,n),error=e

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

tplot,'thb_state_pos_bta15b'

stop

del_data,'thb_state_pos_bta15b'

d2 = {x:d.x[0],y:2.0D}

store_data,'t_pdyn',data=d2

d2 = {x:d.x[0],y:-30.0D}

store_data,'t_yimf',data=d2

d2 = {x:d.x[0],y:-5.0D}

store_data,'t_zimf',data=d2

d2 = {x:d.x[0],y:1.5D}

store_data,'t_xind',data=d2


;test with tplot arguments
spd_tta15b,'thb_state_pos',pdyn='t_pdyn',yimf='t_yimf',zimf='t_zimf',xind='t_xind',error=e

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

tplot,'thb_state_pos_bta15b'

stop

del_data,'thb_state_pos_bta15b'

;test with newname
spd_tta15b, 'thb_state_pos',pdyn=2.0D,yimf=0.0D,zimf=-5.0D,xind=1.5D,newname='test',error=e

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

tplot,'test'

stop

del_data,'test'

;test with a different period

spd_tta15b, 'thb_state_pos',pdyn=2.0D,yimf=0.0D,zimf=-5.0D,xind=1.5D,period=30,error=e

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

tplot,'thb_state_pos_bta15b'

stop

;test with an incremented tilt
spd_tta15b, 'thb_state_pos',pdyn=2.0D,yimf=0.0D,zimf=-5.0D,xind=1.5D,period=30,error=e,get_tilt='tilt_vals',get_nperiod=gn,add_tilt=1

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

tplot,'tilt_vals'

stop

;test with a set tilt
spd_tta15b, 'thb_state_pos',pdyn=2.0D,yimf=0.0D,zimf=-5.0D,xind=1.5D,period=30,error=e,get_tilt='tilt_vals',get_nperiod=gn,set_tilt=1

if e eq 0 then begin
  message,/continue,'error detected, stopping'
  stop
endif

options,'tilt_vals',yrange=[0,2]
tplot,'tilt_vals'
options,'tilt_vals',yrange=[1,1]  ;reset to auto-range
stop

spd_orbital_vf_ta15b,'thb_state_pos'

print,'The plot produced should look like the plot in spd_ta15b_test.png'

end
