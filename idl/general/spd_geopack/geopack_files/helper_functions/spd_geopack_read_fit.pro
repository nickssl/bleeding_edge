;+
; Function:
;     spd_geopack_read_fit
;
; Purpose:
;     Read the required number of finite coefficients. Every token read as a
;     coefficient must be a complete decimal number (optionally with an E or
;     D exponent); READF would accept only the numeric prefix of a malformed
;     token such as 1.32554X+01.
;
;     Default: static files use spaces, tabs or commas as separators, and
;     anything after the required values (for example fit statistics) is
;     ignored.
;
;     EXACT: the file must contain exactly the required number of values
;     and nothing else (bundled flat tables).
;
;     HASH_COMMENTS: TS07 dynamic coefficient layout. Values are separated by
;     whitespace, and text after '#' on each line is ignored. Every line
;     holding coefficients must contain only numbers, and all of these lines
;     must hold the same number of values, except the line with the last
;     required value, which may hold fewer but no more. After the last
;     value, lines that contain text (for example "Q=" or "B_rms=") are
;     ignored, but a line made only of numbers is an error. A stray number
;     therefore cannot shift the coefficients that follow it.
;
; Calling Sequence:
;     values = spd_geopack_read_fit(filename, required [, /exact | /hash_comments])
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_read_fit.pro $
;-

function spd_geopack_read_fit, filename, required, hash_comments=hash_comments, exact=exact
  compile_opt idl2
  values = dblarr(required)
  count = 0L
  need_value = 1b
  layout = keyword_set(hash_comments)
  strict = keyword_set(exact)
  per_line = 0L
  line = ''
  unit = 0L
  catch, error
  if error ne 0 then begin
    detail = !error_state.msg
    catch, /cancel
    if unit gt 0 then free_lun, unit
    message, 'Cannot read coefficients from ' + filename + ' (' + detail + ')'
  endif
  openr, unit, filename, /get_lun
  pattern = '^[+-]?([0-9]+\.?[0-9]*|\.[0-9]+)([EeDd][+-]?[0-9]+)?$'
  while ~eof(unit) do begin
    ; Without EXACT or HASH_COMMENTS, whatever follows the values is not read.
    if count eq required && ~layout && ~strict then break
    readf, unit, line
    if layout then begin
      comment = strpos(line, '#')
      if comment eq 0 then continue
      if comment gt 0 then line = strmid(line, 0, comment)
      words = strsplit(line, /extract, count=nwords)
      if nwords eq 0 then continue
      numeric = stregex(words, pattern, /boolean)
      if count eq required then begin
        ; Trailing fit statistics are labelled ("Q=", "B_rms=", ...).
        if min(numeric) eq 1 then message, 'More than ' + strtrim(required, 2) + ' coefficients.'
        continue
      endif
      if min(numeric) eq 0 then message, 'Invalid numeric coefficient.'
      if per_line eq 0 then per_line = nwords
      if nwords gt required-count then message, 'More than ' + strtrim(required, 2) + ' coefficients.'
      if nwords ne per_line && count+nwords lt required then $
        message, 'Inconsistent number of coefficients per line.'
      if nwords gt per_line then message, 'Inconsistent number of coefficients per line.'
      values[count:count+nwords-1L] = double(words)
      count += nwords
      continue
    endif
    fields = [line]
    if strpos(line, ',') ge 0 then fields = strsplit(line, ',', /extract, /preserve_null)
    foreach field, fields, i do begin
      if i gt 0 then begin
        ; Two commas without a value would shift every subsequent coefficient.
        if need_value then message, 'Missing coefficient before comma.'
        need_value = 1b
      endif
      words = strsplit(field, /extract, count=nwords)
      if nwords eq 0 then continue
      if count eq required then message, 'More than ' + strtrim(required, 2) + ' coefficients.'
      take = nwords < (required-count)
      if strict && take lt nwords then message, 'More than ' + strtrim(required, 2) + ' coefficients.'
      tokens = words[0:take-1L]
      if min(stregex(tokens, pattern, /boolean)) eq 0 then message, 'Invalid numeric coefficient.'
      values[count:count+take-1L] = double(tokens)
      count += take
      need_value = 0b
      if count eq required && ~strict then break
    endforeach
  endwhile
  free_lun, unit
  catch, /cancel
  if count ne required || min(finite(values)) eq 0 then $
    message, 'Expected ' + strtrim(required, 2) + ' finite coefficients in ' + filename
  return, values
end
