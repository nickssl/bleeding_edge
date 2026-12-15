;+
; Function:
;     spd_geopack_model_coeff
;
; Purpose:
;     Read the coefficient table coef/spd_geo_coef_<stem>.dat into an array
;     of the given dimensions (values in IDL element order). The table must
;     contain exactly that many values, each a complete finite number, read
;     with spd_geopack_read_fit /EXACT. Otherwise an error is raised and
;     nothing is returned, so a caller's coefficient cache stays undefined.
;
; Calling Sequence:
;     table = spd_geopack_model_coeff(stem, dimensions, /zero_based)
;
; Keywords:
;     zero_based: Return the array with the given dimensions. Without it, one
;         leading element is added in each dimension (Fortran-style indexing).
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_model_coeff.pro $
;-

function spd_geopack_model_coeff, stem, dimensions, zero_based=zero_based
  compile_opt idl2

  source = routine_info('spd_geopack_model_coeff', /source, /functions)
  path = file_dirname(source.path)
  filename = filepath('spd_geo_coef_' + stem + '.dat', root_dir=path, subdirectory='coef')
  values = make_array(dimension=dimensions, /double)
  catch, error
  if error ne 0 then begin
    catch, /cancel
    message, 'Cannot read field model coefficients: ' + filename + ' (' + !error_state.msg + ')'
  endif
  ; Every token must be a complete finite number and the table must hold
  ; exactly the expected number of values (READF would accept 1.2X+01 as 1.2).
  values[0] = spd_geopack_read_fit(filename, n_elements(values), /exact)
  catch, /cancel

  if keyword_set(zero_based) then return, values
  result = make_array(dimension=dimensions + 1L, /double)
  ; IDL inserts an entire array starting at these subscripts.
  case n_elements(dimensions) of
    1: result[1] = values
    2: result[1, 1] = values
    3: result[1, 1, 1] = values
    else: message, 'Unsupported model coefficient dimensions.'
  endcase
  return, result
end
