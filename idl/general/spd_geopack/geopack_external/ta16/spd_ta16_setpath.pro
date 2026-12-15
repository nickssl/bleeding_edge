;+
; Procedure:
;     spd_ta16_setpath
;
; Purpose:
;     Select the TA16 radial-basis coefficient file supplied with the wrapper.
;
; Notes:
;     The original author coefficient file is retained with its required spd_ prefix.
;
; Source:
;     external/IDL_GEOPACK/ta16/ta16_setpath.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/ta16/spd_ta16_setpath.pro $
;-

pro spd_ta16_setpath
  compile_opt idl2
  directory=file_dirname(routine_filepath('spd_ta16_setpath'))
  filename=filepath('spd_TA16_RBF.par',root_dir=directory)
  if ~file_test(filename,/regular) then message,'Copied TA16 coefficient file is missing: '+filename
  spd_geopack_ta16_setpath,filename,/quiet
end
