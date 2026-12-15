;+
; Procedure:
;     spd_geopack_ts07_loadcoef
;
; Purpose:
;     Load a time-specific TS07D dynamic coefficient file (101 values).
;     Replacement for GEOPACK_TS07_LOADCOEF of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_ts07_loadcoef, filename
;
; Inputs:
;     filename: Coefficient file, for example YYYY_DDD_HH_MM.par from the
;         NASA SPDF TS07D coefficient archive. A name that is not a file is
;         looked up in the TS07 directory (spd_geopack_ts07_setpath).
;         Text after '#' on a line is ignored.
;
; Keywords:
;     quiet: Do not print the loaded file name.
;     help: Print the calling sequence and return.
;
; Notes:
;     The file must hold 101 numbers, either all on lines with the same
;     number of values (the last coefficient line may hold fewer) or one per
;     line; text lines after the coefficients, such as "Q=" and "B_rms=", are
;     ignored, but a stray extra number is an error (spd_geopack_read_fit
;     /HASH_COMMENTS). The fit is rejected if a geometry parameter makes the
;     model singular: a zero current sheet thickness D (value 96), a hinge
;     distance (value 97) not above 5.2 RE, or a zero Region 1 or Region 2
;     current scale (values 99 and 100); values are numbered from 1.
;     If the file cannot be read or is rejected, the previously loaded fit
;     is kept.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_ts07_loadcoef.pro $
;-

pro spd_geopack_ts07_loadcoef, filename, quiet=quiet, help=help
  compile_opt idl2
  common spd_geopack_ts07_fit, fit
  if keyword_set(help) then begin
    print, 'spd_geopack_ts07_loadcoef, filename, /QUIET'
    return
  endif
  if n_elements(filename) ne 1 then message, 'FILENAME must be a scalar string.'
  config = spd_geopack_config()
  path = filename
  if ~file_test(path,/regular) then path = filepath(filename,root_dir=config.ts07)
  if ~file_test(path,/regular) then message, 'Cannot find TS07 dynamic coefficients: '+filename
  values = spd_geopack_read_fit(path, 101L, /hash_comments)
  ; Geometry parameters that the TS07D equations (spd_geopack_ts07_field)
  ; divide by. values[95] is the current sheet half-thickness D, which enters
  ; as sqrt(z^2+D^2) in the denominator. values[96] is the hinge distance;
  ; the warping radius is values[96] - 5.2 (z/r)^2, which divides r and must
  ; be positive at every latitude. values[98] and values[99] scale the
  ; positions of the Region 1 and Region 2 field-aligned current systems,
  ; whose fields divide by the scaled radius.
  if values[95] eq 0d0 then message, 'Invalid TS07 fit: current sheet thickness (value 96) is zero.'
  if values[96] le 5.2d0 then $
    message, 'Invalid TS07 fit: hinge distance (value 97) must exceed 5.2 RE.'
  if values[98] eq 0d0 || values[99] eq 0d0 then $
    message, 'Invalid TS07 fit: field-aligned current scale (value 99 or 100) is zero.'
  ; Keep the previously loaded fit until its complete replacement has been read.
  spd_geopack_ts07_tailcoef
  fit = values
  config = spd_geopack_config()
  config.dynamicready = 1b
  unused = spd_geopack_config(set=config)
  if ~keyword_set(quiet) then print, 'TS07 dynamic coefficients: ', path
end
