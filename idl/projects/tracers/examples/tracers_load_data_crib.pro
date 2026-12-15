;+
; NAME:
;       tracers_load_data_crib.pro
; DESCRIPTION:
;       Demonstrates loading of TRACERS data from various sources.
; 
;-

;; load ACE, ACI data for 2025-09-26 and '2025-09-28':
;del_data,'*'
;timespan, '2025-09-26', 3 ; one day of data
;tracers_load_data, instruments=['ace','aci'], levels=2, cdf_filenames=cdf_filenames, /download_only
;dprint,dlevel=1,"The following files were retrieved:"
;dprint,dlevel=1,cdf_filenames
;; ts2_ace_en_eflux requires support data:
;tracers_load_data, instruments=['ace','aci'], levels=2, /no_download, /get_support_data
;get_data, 'ts2_ace_en_eflux', data = dat, limit = lim
;store_data, 'ts2_ace_en_eflux', data = dat, limit = {ylog: 1, zlog: 1, ytitle: 'Energy [eV]', ztitle: 'Diff. En. Flux', spec: 1, ystyle: 1, no_interp: 1}
;
;dprint,dlevel=1,"The tplot variables have start time: " + time_string(dat.x[0])
;dprint,dlevel=1,"The tplot variables have end time time: " + time_string(dat.x[-1])

; Load EFI data for same dates:
del_data,'*'
timespan, '2025-09-26', 2 ; one day of data
undefine, cdf_filenames
; leave login_info undefined to be prompted:
tracers_load_data, login_info=login_info, remote_source='teams', probes=2, instruments='efi', levels=2, cdf_filenames=cdf_filenames, /download_only
dprint,dlevel=1,"The following files were retrieved:"
dprint,dlevel=1,cdf_filenames
tracers_load_data, probes=['ts2'], instruments='efi', levels=2, /get_support_data, /no_download
tplot, ['ts2_l2_edc_gei', 'ts2_l2_hf','ts2_l2_eac']
tplot, ['ts2_l2_hf_spec', 'ts2_efi_hf_spec_filt_kHz']
; also load solar wind data:
tracers_load_data, login_info=login_info, cdf_filenames=cdf_filenames_sw, /load_sw, /ancillary_only, /download_only
dprint,dlevel=1,"The following files were retrieved:"
dprint,dlevel=1,cdf_filenames_sw
tracers_load_data, /load_sw, /ancillary_only, /no_download

; load msc data:
del_data,'*'
undefine, cdf_filenames
timespan, '2026-03-06', 1 ; one day of data
tracers_load_data, remote_source='public', instruments='msc', cdf_filenames=cdf_filenames, /download_only ; returns the full path and filenames of the downloaded
; data files for the given time span, doesn't create tplot variables
tracers_load_data, instruments='msc', /no_download, /unique_tvarnames
tplot, tnames('ts2_l2_msc_*')

;; load eph data:
del_data,'*'
undefine, cdf_filenames
timespan, '2025-09-26', 1 ; one day of data
; download predict eph data:
tracers_load_data, login_info=login_info, cdf_filenames=cdf_filenames, /load_eph, /ancillary_only, /pred, /download_only
dprint,dlevel=1,"The following files were retrieved:"
dprint,dlevel=1,cdf_filenames
; download definitive eph data:
tracers_load_data, login_info=login_info, cdf_filenames=cdf_filenames, /load_eph, /ancillary_only, /download_only
dprint,dlevel=1,"The following files were retrieved:"
dprint,dlevel=1,cdf_filenames
; load predict eph data:
tracers_load_data, /load_eph, /ancillary_only, /no_download, /pred
; load definitive eph data:
tracers_load_data, /load_eph, /ancillary_only, /no_download

; load roi data:
del_data,'*'
timespan, '2025-11-17', 1 ; one day of data
tracers_load_data, remote_source='public', probes=['ts1','ts2'], /load_roi, /ancillary_only, /download_only
tracers_load_data, probes=['all'], /load_roi, /ancillary_only, /no_download

if tnames('ts2_roi-list_start_epoch') ne '' then begin
    undefine, demodata
    get_data,'ts2_roi-list_start_epoch',data=demodata
    dprint,dlevel=1,"TS2 ROI start times:"
    dprint,dlevel=1,time_string(demodata.y)
endif
if tnames('ts2_roi-list_end_epoch') ne '' then begin
    undefine, demodata
    get_data,'ts2_roi-list_end_epoch',data=demodata
    dprint,dlevel=1,"TS2 ROI end times:"
    dprint,dlevel=1,time_string(demodata.y)
endif
if tnames('tandem_rois_start_epoch') ne '' then begin
    undefine, demodata
    get_data,'tandem_rois_start_epoch',data=demodata
    dprint,dlevel=1,"Tandem ROI start times:"
    dprint,dlevel=1,time_string(demodata.y)
endif
if tnames('tandem_rois_end_epoch') ne '' then begin
    undefine, demodata
    get_data,'tandem_rois_end_epoch',data=demodata
    dprint,dlevel=1,"Tandem ROI end times:"
    dprint,dlevel=1,time_string(demodata.y)
endif


end