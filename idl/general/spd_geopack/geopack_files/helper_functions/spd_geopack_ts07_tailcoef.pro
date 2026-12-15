;+
; Procedure:
;     spd_geopack_ts07_tailcoef
;
; Purpose:
;     Load the 45 static TS07D tail shielding tables (80 values each) from
;     spd_geo_coef_ts07_tail.dat, or from the 45 files of TAIL_PAR.zip, in
;     the TS07 directory. With DIRECTORY, set that directory and reload.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_ts07_tailcoef.pro $
;-

pro spd_geopack_ts07_tailcoef, directory=directory
  compile_opt idl2
  common spd_geopack_ts07_static_basis, tables
  config = spd_geopack_config()
  if n_elements(directory) gt 0 then config.ts07 = file_expand_path(directory) else begin
    if config.tailready && n_elements(tables) eq 3600 then return
  endelse
  merged = filepath('spd_geo_coef_ts07_tail.dat',root_dir=config.ts07)
  ; Commit the new table after all 45 columns have been read successfully.
  if file_test(merged,/regular) then begin
    data = reform(spd_geopack_read_fit(merged, 3600L), 80, 45)
    ; In the distributed tables the radial index runs fastest; the expansion
    ; weights run over four azimuthal orders for each radial index.
    foreach first, [5L,25L] do begin
      block = reform(data[*,first:first+19L],80,5,4)
      data[*,first:first+19L] = reform(transpose(block,[0,2,1]),80,20)
    endforeach
  endif else begin
    data = dblarr(80,45)
    folder = config.ts07
    subdir = filepath('TAIL_PAR',root_dir=folder)
    if file_test(subdir,/directory) then folder = subdir
    for i = 0L,44L do begin
      if i lt 5 then name = 'tailamebhr'+strtrim(i+1L,2) else begin
        pair = (i-5L) mod 20L
        prefix = (i lt 25) ? 'tailamhr_o_' : 'tailamhr_e_'
        name = prefix+strtrim(pair/4L+1L,2)+strtrim(pair mod 4L+1L,2)
      endelse
      data[*,i] = spd_geopack_read_fit(filepath(name+'.par',root_dir=folder), 80L)
    endfor
  endelse
  tables = data
  config.tailready = 1b
  unused = spd_geopack_config(set=config)
end
