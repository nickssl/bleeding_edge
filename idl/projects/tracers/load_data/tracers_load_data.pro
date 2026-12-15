;+
; NAME:
;       is_tname
;       
; DESCRIPTION:
;       Little helper function to replace common usage for 
;       checking whether or not a variable is a tplot variable.
; 
; PARAMETERS:
;       varname: required, string
;               Variable name to check
; 
; KEYWORDS:
;       None
; 
; RETURNS:
;       boolean, 1 if varname is a tplot variable name, 0 otherwise. 
;-
function is_tname, varname
    return, (total(tnames(varname) ne '') ge 1)
end

;+
; NAME: 
;       correct_tracers_tplot_vname
;
; DESCRIPTION:
;       Renames tplot variables for a given prefix (logical_source)
;       so that the names start with substrings which uniquely identify that tplot
;       variable.
;
; PARAMETERS:
;       vnames: required, array(string)
;               Tplot variable names to update.
;       logical_source: required, string
;               Prefix which each renamed variable will start with.
;               
; KEYWORDS:
;       skip_rename:
;               If set, does not attempt to rename tplot variable which matches
;               original name.
;   
; RETURNS:
;       array(string): Updated tplot variable names.
;-
function correct_tracers_tplot_vname, vnames, logical_source, skip_rename=skip_rename
    logical_source_set = strsplit(logical_source,'_',/extract)
    vnames_corrected = []
    for i = 0, n_elements(vnames)-1 do begin
        vname = vnames[i]
        vname_set = strsplit(vname,'_',/extract)
        vname_new_set = logical_source_set
        foreach vname_part, vname_set do begin
            if ~in_set(vname_part,logical_source_set) then append_array,vname_new_set,[vname_part]
        endforeach
        vname_new = strjoin(vname_new_set,'_')
        if vname_new eq logical_source then begin
            dprint, dlevel=1, "ERROR: failed to update tplot variable named: " + vname
        endif else begin
            if keyword_set(skip_rename) then begin
                append_array, vnames_corrected, vname_new
            endif else begin
                if is_tname(vname) then begin
                    ; rename vname to new_vname:
                    tplot_rename, vname, vname_new
                    append_array, vnames_corrected, vname_new
                endif else begin
                    dprint, dlevel=1, "ERROR: "+vname+" is not a tplot variable; skipping tplot_rename for this variable..."
                endelse
            endelse
        endelse
    endfor
    if n_elements(vnames_corrected) eq 0 then append_array, vnames_corrected, ''
    return, vnames_corrected
end

;+
; NAME:
;       get_correct_name
; 
; DESCRIPTION:
;       Little helper function to quickly make sure a variable name
;       has been made unique, if necessary. Replaces otherwise 
;       frequent usage of correct_tracers_tplot_vname
; 
; PARAMETERS:
;       vname: required, string
;               Variable name to update to corrected version, if 
;               applicable.
;       logical_source: required, string
;               Prefix which each renamed variable will start with.
; 
; KEYWORDS:
;       unique_tvarnames:
;               If set, updates vname to unique version, starting with logical_source
; 
; RETURNS:
;       string: unique version of vname if unique_tvarnames set, vname otherwise.
;       
;-
function get_correct_name, vname, logical_source, unique_tvarnames=unique_tvarnames
    if keyword_set(unique_tvarnames) then begin
        return, (correct_tracers_tplot_vname([vname], logical_source, /skip_rename))[0]
    endif else begin
        return, vname
    endelse
    
end

;+
; NAME:
;       tracers_construct_mission_opts
;   
; DESCRIPTION:
;       Generates hash structure containing level, instrument, and datatype options for 
;       each TRACERS probe
;   
; PARAMETERS:
;       None
;   
; KEYWORDS:
;       None
; 
; RETURNS:
;       mission_opts, hash structure
;               Hash structure containing level, instrument, and datatype options for 
;               each TRACERS probe
;       
; USAGE:
;   
;       Return datatype options for L2 EFI data:
;   
;       >>> mission_opts = tracers_construct_mission_opts
;       >>> print,mission_opts['l2','efi']
;   
; AUTHOR:
;       dcarpenter
;
;-
function tracers_construct_mission_opts
    ; Initialize mission_opts hash structure:
    mission_opts = HASH()
    ; Create sub-hash for every data level:
    mission_levels = ['l1a','l1b','l2','l3']
    mission_instrs = ['ace','aci','efi','mag','magic','msc']
    foreach mission_level, mission_levels do begin
        mission_opts[mission_level] = HASH()
        ; Create empty string arrays for every instrument:
        foreach mission_instr, mission_instrs do begin
            mission_opts[mission_level,mission_instr] = ['']
        endforeach
    endforeach
    ; Enter data types for each combination of level and instrument:
    ; ace:
    mission_opts['l1a','ace']=['epd_x2a3','epd_x2b2','epd_x2b3']
    mission_opts['l1b','ace']=[mission_opts['l1a','ace'],'hsk-analog_x2a1','hsk-digital_x2a1']
    mission_opts['l2','ace']=['def']
    mission_opts['l3','ace']=['pitch-angle-dist']
    ; aci:
    mission_opts['l1a','aci']=['hsk-anode_x281','hsk-fast_x28c','hsk-fast_x281','hsk_x281','ipd_x292']
    mission_opts['l1b','aci']=mission_opts['l1a','aci']
    mission_opts['l2','aci']=['ipd']
    ; efi:
    mission_opts['l1a','efi']=['eac_x276','edc-bor_x273','edc-roi_x272','ehf_x277','vdc-bor_x275','vdc-roi_x274']
    mission_opts['l1b','efi']=[mission_opts['l1a','efi'],'hsk_x261']
    mission_opts['l2','efi']=['eac','ehf','hsk','vdc','edc','edc-roi']
    ; mag:
    mission_opts['l1a','mag']=['bdc-bor_x213','bdc-roi_x212']
    mission_opts['l1b','mag']=['bdc-bor_x233','bdc-roi_x232']
    mission_opts['l2','mag']=['bdc-16sps']
    ; magic:
    mission_opts['l1a','magic']=['bdc-bor_x213','bdc-roi_x212']
    mission_opts['l1b','magic']=[mission_opts['l1a','magic'],'hsk-fast_x201']
    mission_opts['l2','magic']=['bdc-16sps']
    ; msc:
    mission_opts['l1a','msc']=['bac_x252']
    mission_opts['l1b','msc']=mission_opts['l1a','msc']
    mission_opts['l2','msc']=['bac']
    
    return, mission_opts
end

;+
; NAME: 
;       tracers_parse_input
;
; DESCRIPTION:
;       Parse a set of inputs as strings, and compares the inputs against a set of input 
;       options. If the inputs match an alias, modify the alias to the proper form. 
;   
; PARAMETERS:
;       inputs: optional, any
;               User inputs to be parsed. If undefined, uses default_inputs as inputs value.
;       input_options: required, array(string)
;               Valid options for inputs.
;       input_description: required, string
;               Name of inputs category, used for error reporting.
;       alias_match: required, array(string)
;               A set of aliases to check against the inputs. If an input is in the set,
;               the input gets modified to a standard form (see alias_modifier). Set as 
;               [''] if no aliases are required.
;       alias_modifier: required, string
;               If the input matches an element in the set of valid aliases, the input string
;               gets modified using this value. Set as '' if no aliases are required.
;       default_inputs, required, any
;               Input to use for inputs if inputs is undefined.
;   
; KEYWORDS:
;       None
;   
; RETURNS:
;       inputs, array(string)
;               Array containing valid inputs, parsed as strings.
;-
function tracers_parse_input,inputs,input_options,input_description,alias_match,alias_modifier,default_inputs
    if undefined(inputs) then inputs = default_inputs
    if ~is_array(inputs) then inputs = strsplit(inputs,' ',/extract)
    inputs = strcompress(string(inputs), /rem) ; inputs should be strings
    inputs = strlowcase(inputs)
    if in_set('all',inputs) or in_set('*',inputs) then begin
        inputs = input_options
    endif else begin
        for i = 0, n_elements(inputs)-1 do begin
            if in_set(inputs[i],alias_match) then inputs[i] = alias_modifier + inputs[i]
            if ~in_set(inputs[i],input_options) then begin
                dprint, dlevel=2,"ERROR: Received invalid "+input_description+" option: "+inputs[i]+"; exiting..."
                return,1
            endif
        endfor
    endelse
    return, inputs
end

;+
; NAME:
;       tracers_parse_inputs
;
; DESCRIPTION:
;       Parses the inputs for tracers_load_data according to a structure containing valid mission 
;       input options.
;
; PARAMETERS:
;       mission_opts: required,hash
;               Hash structure containing valid levels, instruments, and datatypes, assumed to be the 
;               same for both probes.
;       probes: bidirectional,int or string or array(int) or array(string)
;               Spacecraft identifiers. Can be number (1 or 2) or string ('1','2','ts1','ts2'). Values of 
;               'all' and '*' uses both probes. If undefined, defaults to '2'.
;       levels: bidirectional,int or string or array(int) or array(string)
;               Data product levels. Can be number (2,3) or string('1a','1b','2','3','l1a','l1b','l2','l3').
;               Values of 'all' and '*' uses all levels. If undefined, defaults to '2'.
;       instruments: bidirectional, string or array(string)
;               Data instruments. Values of 'all' and '*' uses all instruments. If undefined, defaults to 'all'.
;               Options are: 'ace','aci','efi','mag','magic', and 'msc'
;       datatypes: bidirectional, string or array(string)
;               Instrument datatypes. Values of 'all' and '*' uses all datatypes for each instrument in instruments. 
;               If undefined, defaults to 'all'.
;       cdf_version: bidirectional, string
;               Version of the CDF file. If undefined, defaults to '**' (where the highest version CDF will be used). 
;               Accepts input as 'latest', which will set to default value.
;       data_rates: bidirectional, string
;               Time resolution. If undefined, defaults to ''. More support for data_rate option will be added in 
;               the future.
;       remote_source: bidirectional, string
;               Name of remote server from which the data will be retrieved. If undefined, defaults to 'public'. If
;               levels contain l1a or l1b data, the 'login_info' parameter will be required. If login_info is provided,
;               remote_source is set to 'teams' instead. Options are 'public','spdf', and 'teams'.
;       login_info: optional, array(string)
;               Login credentials, if l1a, l1b data will be retrieved from the 
;               'teams' remote_source. Array contains two elements: username and password
;       remote_data_dir: optional, string
;               Remote location to the root of where remote files are stored. If undefined, defaults to remote location
;               specified by the remote_source parameter.
; KEYWORDS:
;       no_download:
;               Specifies that the data should be retrieved from local system, instead of from
;               a remote server. If undefined, retrieves from remote server.
;       load_eph:
;               Loads ephemeris data
;       load_roi:
;               Loads Region of Interest (ROI) data
;       load_sw:
;               Loads solar wind (SW) data
;   
; RETURNS:
;       completion_status: int
;               A number indicating if the parse was successful. A value of 1 means errors were 
;               encountered; otherwise, 0.
;-
function tracers_parse_inputs, mission_opts, probes, levels, instruments, datatypes, cdf_version, data_rates, $
    remote_source, login_info, remote_data_dir, no_download=no_download, load_roi=load_roi, load_eph=load_eph, load_sw=load_sw 
    ; Probes:
    mission_opts_probes = ['ts1','ts2']
    probes = tracers_parse_input(probes,mission_opts_probes,"probes",['1','2'],'ts','2')
    if ~is_array(probes) then return,1
    ; Levels:
    mission_opts_levels = mission_opts.keys()
    levels = tracers_parse_input(levels,mission_opts_levels,"levels",['1a','1b','2','3'],'l','2')
    if ~is_array(levels) then return,1
    ; Instruments:
    mission_opts_instruments = mission_opts['l2'].keys()
    instruments = tracers_parse_input(instruments,mission_opts_instruments,"instruments",[''],'','all')
    if ~is_array(instruments) then return,1
    ; Datatypes:
    datatypes_all = []
    foreach level, levels do begin
        foreach instr, instruments do begin
            datatypes_all = [datatypes_all,mission_opts[level,instr]]
        endforeach
    endforeach
    if undefined(datatypes) then datatypes=['all']
    if is_string(datatypes) &&  ~is_array(datatypes) then datatypes = strsplit(datatypes,' ',/extract)
    datatypes = strlowcase(strcompress(string(datatypes), /rem))
    if in_set('all',datatypes) or in_set('*',datatypes) then datatypes = ['all']
    datatypes_selected = []
    foreach level, levels do begin
        foreach instr, instruments do begin
            if in_set('all',datatypes) then begin
                datatypes_selected = [datatypes_selected,mission_opts[level,instr]]
            endif else begin
                foreach dtype, datatypes do begin
                    if ~in_set(dtype,datatypes_all) then begin
                        dprint, dlevel=2,"ERROR: Received invalid "+input_description+" option: "+inputs[i]+"; exiting..."
                        return,1
                    endif
                endforeach
            endelse
        endforeach
    endforeach
    datatypes = datatypes_selected
    ; CDF Version:
    ; default to latest version of CDF unless version specifically requested
    if undefined(cdf_version) then cdf_version='**'
    if cdf_version eq 'latest' then cdf_version='**'
    
    ; Data Rates:
    if undefined(data_rates) then data_rates = ['']
    if is_string(data_rates) && ~is_array(data_rates) then data_rates = strsplit(data_rates,' ',/extract)
    data_rates = strlowcase(data_rates)
    
    ; Remote Source
    if undefined(remote_source) then begin
        remote_source = 'public'
    endif else begin
        ; if remote_source explictly defined, set remote_data_dir
        if remote_source eq 'public' then remote_data_dir = 'https://tracers-portal.physics.uiowa.edu/'
    endelse
    remote_source_opts = ['public','teams','spdf']
    if ~in_set(remote_source,remote_source_opts) then begin
        dprint, dlevel=2,"ERROR: remote_source must be one of: "+remote_source_opts
        return, 1
    endif
    if (in_set('l1a',levels) or in_set('l1b',levels)) and remote_source ne 'teams' then begin
        dprint, dlevel=2,'L1A and L1B data are only available in the team portal; changing remote source to "teams"...'
        remote_source = 'teams'
    endif
    ; roi is not found on spdf server
    if keyword_set(load_roi) and STRLOWCASE(remote_source) eq 'spdf' then begin
        dprint, dlevel=1, "WARNING: roi data is not available on SPDF servers. Changing remote_source to 'public'..."
        remote_source = 'public'
    endif
    ; eph and sw are only found on internal site
    if (keyword_set(load_eph) or keyword_set(load_sw)) and STRLOWCASE(remote_source) ne 'teams' then begin
        dprint, dlevel=1, "WARNING: ephemeris and solar wind data are only available on teams data portal. Changing remote_source to 'teams'..."
        remote_source = 'teams'
    endif
    
    if ~keyword_set(no_download) then begin
        if ~undefined(login_info) then begin
            ;remote_source = 'teams'
            if ~is_array(login_info) then begin
                dprint, dlevel=2,'ERROR: login_info must be array of strings, where the first element contains the username and the second element contains the password.'
                return,1
            endif else begin
                if n_elements(login_info) lt 2 then begin
                    dprint, dlevel=2,'ERROR: login_info must be array of strings, where the first element contains the username and the second element contains the password.'
                    return,1
                endif
            endelse
        endif else begin
            if remote_source eq 'teams' then begin
                dprint, dlevel=2,'Team portal selected for remote_source, but login_info not provided. Prompting...'
                dprint, 'Please enter teams username:'
                un = strarr(1)
                read, un
                if un eq '' then begin
                    dprint, dlevel=2,'Username required for team portal access... Exiting... '
                    return, 1
                endif
                dprint, 'Please enter teams password:'
                pw = strarr(1)
                read, pw
                if pw eq '' then begin
                    dprint, dlevel=2,'Password required for team portal access... Exiting... '
                    return, 1
                endif
                login_info = [un,pw]
                undefine, un, pw
            endif
        endelse
    endif
    
    if undefined(remote_data_dir) then begin
        if remote_source eq 'teams' then remote_data_dir = 'https://tracers-portal.physics.uiowa.edu/teams/flight/'
        if remote_source eq 'spdf' then remote_data_dir = 'https://spdf.gsfc.nasa.gov/pub/data/tracers/'
    endif
    return,0
end

;+
; NAME: 
;       tracers_make_url
;       
; DESCRIPTION:
;       Little helper function to handle the different remote sources when constructing URLs
; 
; PARAMETERS:
;       remote_source: {'public','teams','spdf'}
;               Selects the style of URL to construct.
;       source: required, struct
;               Environment variable structure containing retrieval information.
;       probe: required, string
;               Spacecraft identifier.
;       level: required, string
;               Data product level.
;       instrument: required, string
;               Instrument identifier.
;       datatype: required, string
;               Instrument data product identifier.
;       dailyname: required, string
;               Date, in format of YYYYMMDD, where YYYY is the year, MM is the month, and DD is
;               the day.
; 
; KEYWORDS:
;       None
;       
; RETURNS:
;       string: URL which should contain data for a given date.
;               
;-
function tracers_make_url, remote_source, source, probe, level, instrument, datatype, daily_name
    case STRLOWCASE(remote_source) of
        'spdf': begin
            remote_dir = tracers_make_spdf_url(source_remote_dir=source.remote_data_dir, $
                probe=probe, level=level, instrument=instrument, datatype=datatype, $
                daily_name=daily_name)
        end
        'teams': begin
            remote_dir = tracers_make_teams_url(source_remote_dir=source.remote_data_dir, $
                probe=probe, level=level, instrument=instrument, datatype=datatype, $
                daily_name=daily_name)
        end
        'public': begin
            remote_dir = tracers_make_public_url(source_remote_dir=source.remote_data_dir, $
                probe=probe, level=level, instrument=instrument, datatype=datatype, $
                daily_name=daily_name)
        end
        else: begin
            dprint, dlevel=2, "ERROR: remote_source must be one of: 'public', 'teams', or 'spdf'"
            return,1
        end
    endcase
    return, remote_dir
end

;+
; NAME:
;       tracers_modify_ace_tplot_variables
;
; DESCRIPTION:
;       Adjusts ACE instrument tplot variables after they have been loaded.
;   
; PARAMETERS:
;       probes: required, array(string)
;               Spacecraft identifiers
;   
; KEYWORDS:
;       unique_tvarnames:
;               If set, updates vname to unique version, starting with logical source
;   
; RETURNS:
;       modify_status: int
;               Function completion status (should be 0)
;-
function tracers_modify_ace_tplot_variables, probes, unique_tvarnames=unique_tvarnames
    level = 'l2'
    if is_tname('ts?_l*_ace_*') then begin
        ; There are ACE tplot variables which have been loaded; proceed.
        foreach probe, probes do begin
            logical_source = ([probe,level,'ace']).join('_')
            
            ; _l2_ace_energy
            varname = ([probe,level,'ace','energy']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            get_data, varname, output_time, output_data
            if is_array(output_data) then begin
                energy_ave = reform(output_data)
                energies = transpose(energy_ave)
            endif
            undefine, output_data, varname
            
            ; _l2_ace_energy_anode_factor
            varname = ([probe,level,'ace','energy_anode_factor']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            get_data, varname, output_time, output_data
            if is_array(output_data) and ~undefined(energy_ave) then begin
                energy_detailed = energy_ave # output_data
            endif
            undefine, output_data, varname

            ; _l2_ace_def
            varname = ([probe,level,'ace','def']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            get_data, varname, output_time, output_data
            if is_array(output_data) then begin
                def = output_data
                espec = transpose(total(output_data, 2)) / 21.
                aspec = transpose(total(output_data, 1)) / 49.
            endif
            undefine, output_data, varname
            
            ; _l2_ace_TSCS_anode_angle
            varname = ([probe,level,'ace','TSCS_anode_angle']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            get_data, varname, output_time, output_data
            if is_array(output_data) then begin
                anode_angle = reform(output_data)
                angles = transpose(anode_angle)
            endif
            undefine, output_data, varname
            
            ; _l2_ace_counts
            varname = ([probe,level,'ace','counts']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            get_data, varname, output_time, output_data
            if is_array(output_data) then begin
                counts = output_data
                especc = transpose(total(counts, 2)) / 21.
                aspecc = transpose(total(counts, 1)) / 49.
            endif
            undefine, output_data, varname
            
            ; _l2_ace_background_counts
            varname = ([probe,level,'ace','background_counts']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            get_data, varname, output_time, output_data
            if is_array(output_data) then begin
                bgcounts = output_data
                especcb = transpose(total(bgcounts, 2)) / 21.
                aspeccb = transpose(total(bgcounts, 1)) / 49.
            endif
            undefine, output_data, varname
            
            if is_array(output_time) then begin
                nace = n_elements(output_time)-1
            endif
            
            if ~undefined(nace) and ~undefined(energy_detailed) then begin
                denergys = fltarr(49, 21, nace)
                for i = 0, 20 do begin
                    denergys[1 : 47, i, *] = abs((energy_detailed[2 : 48, i] - energy_detailed[0 : 46, i]) / 2.) # replicate(1, nace)
                    denergys[0, i, *] = denergys[1, i] * energy_detailed[0, i] / energy_detailed[1, i] # replicate(1, nace)
                    denergys[48, i, *] = denergys[47, i] * energy_detailed[48, i] / energy_detailed[47, i] # replicate(1, nace)
                endfor
            endif
            
            if ~undefined(nace) and ~undefined(angles) then begin
                allangs = fltarr(49, 21, nace)
                for i = 0, 48 do begin
                    allangs[i, *, *] = transpose(angles)#replicate(1,nace,1); transpose(angles) ; transposed bc angles was already transposed
                endfor
            endif
            
            if ~undefined(nace) and ~undefined(denergys) and ~undefined(def) then begin
                efluxes = fltarr(nace, 21)
                efluxes = transpose(total(denergys * def, 1))
            endif

            if ~undefined(nace) and ~undefined(energy_detailed) and ~undefined(def) then begin
                charens = fltarr(nace, 21)
                charens = transpose(total(energy_detailed * (def > 0), 1)) / (transpose(total((def > 0), 1)))
            endif

            if ~undefined(nace) and ~undefined(allangs) and ~undefined(def) then begin
                charangs = fltarr(nace, 49)
                charangs = 180 / !pi * acos(transpose(total(cos(allangs * !pi / 180) * (def > 0), 2)) / (transpose(total((def > 0), 2))))
            endif
            
            if ~undefined(output_time) then begin
                if ~undefined(energies) then begin
                    if ~undefined(espec) then begin
                        varname = ([probe,'ace','en_eflux']).join('_')
                        varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
                        store_data, varname, data = {x: output_time, v: energies, y: espec, ylog: 1, zlog: 1, ytitle: 'Energy [eV]', ztitle: 'Diff. En. Flux', spec: 1, ystyle: 1, no_interp: 1}, dlimits = {datagap: 60}
                        undefine, varname
                    endif
                    if ~undefined(especc) then begin
                        varname = ([probe,'ace','en_counts']).join('_')
                        varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
                        store_data, varname, data = {x: output_time, v: energies, y: especc, ylog: 1, zlog: 1, ytitle: 'Energy [eV]', ztitle: 'Average!cCounts', spec: 1, ystyle: 1, no_interp: 1}, dlimits = {datagap: 60}
                        undefine, varname
                    endif
                    if ~undefined(especcb) then begin
                        varname = ([probe,'ace','en_bg_counts']).join('_')
                        varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
                        store_data, varname, data = {x: output_time, v: energies, y: especcb, ylog: 1, zlog: 1, ytitle: 'Energy [eV]', ztitle: 'Average!cBackground!cCounts', spec: 1, ystyle: 1, no_interp: 1}, dlimits = {datagap: 60}
                        undefine, varname
                    endif
                endif
                if ~undefined(angles) then begin
                    if ~undefined(aspec) then begin
                        varname = ([probe,'ace','an_eflux']).join('_')
                        varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
                        store_data, varname, data = {x: output_time, v: angles, y: aspec, zlog: 1, ytitle: 'Anode Angle', ztitle: 'Diff. En. Flux', spec: 1, ystyle: 1, no_interp: 1}, dlimits = {datagap: 60}
                        undefine, varname
                    endif
                    if ~undefined(aspecc) then begin
                        varname = ([probe,'ace','an_counts']).join('_')
                        varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
                        store_data, varname, data = {x: output_time, v: angles, y: aspecc, zlog: 1, ytitle: 'Anode Angle', ztitle: 'Average!cCounts', spec: 1, ystyle: 1, no_interp: 1}, dlimits = {datagap: 60}
                        undefine, varname
                    endif
                    if ~undefined(aspeccb) then begin
                        varname = ([probe,'ace','an_bg_counts']).join('_')
                        varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
                        store_data, varname, data = {x: output_time, v: angles, y: aspeccb, zlog: 1, ytitle: 'Anode Angle', ztitle: 'Average!cBackground!cCounts', spec: 1, ystyle: 1, no_interp: 1}, dlimits = {datagap: 60}
                        undefine, varname
                    endif
                    if ~undefined(efluxes) then begin
                        varname = ([probe,'ace','an_eflux_total']).join('_')
                        varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
                        store_data, varname, data = {x: output_time, v: transpose(angles), y: efluxes, zlog: 1, ztitle: 'Total En. Flux', ystyle: 1, spec: 1, no_interp: 1, ytitle: 'Anode Angle'}, dlimits = {datagap: 60}
                        undefine, varname
                    endif
                    if ~undefined(charens) then begin
                        varname = ([probe,'ace','an_char_en']).join('_')
                        varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
                        store_data, varname, data = {x: output_time, v: transpose(angles), y: charens, zlog: 1, ztitle: 'Characteristic!cEnergy [eV]', ystyle: 1, spec: 1, no_interp: 1, ytitle: 'Anode Angle'}, dlimits = {datagap: 60}
                        undefine, varname
                    endif
                endif
                if ~undefined(energy_ave) and ~undefined(charangs) then begin
                    varname = ([probe,'ace','en_char_ang']).join('_')
                    varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
                    store_data, varname, data = {x: output_time, v: transpose(energy_ave), y: charangs, ztitle: 'Characteristic!cAngle', ystyle: 1, ylog: 1, spec: 1, no_interp: 1, ytitle: 'Energy [eV]'}, dlimits = {datagap: 60}
                    undefine, varname
                endif 
            endif
        endforeach ; probe loop
    endif ; ace tvar check
    return,0
end

;+
; NAME:
;       tracers_modify_aci_tplot_variables
;   
; DESCRIPTION:
;       Adjusts ACI instrument tplot variables after they have been loaded.
;   
; PARAMETERS:
;       probes: required, array(string)
;               Spacecraft identifiers
;   
; KEYWORDS:
;       unique_tvarnames:
;               If set, updates vname to unique version, starting with logical source
;   
; RETURNS:
;       modify_status: int
;               Function completion status (should be 0)
;-
function tracers_modify_aci_tplot_variables, probes, unique_tvarnames=unique_tvarnames
    if is_tname('ts?_l*_aci_*') then begin
        foreach probe, probes do begin
            level = 'l2'
            logical_source = ([probe,level,'aci']).join('_')
            ; ACI differential energy flux
            varname = ([probe,level,'aci','tscs_def']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            if is_tname(varname) then begin
                get_data, varname, data = out_dat, limit = out_lim, dlimit = out_dlim
                if isa(out_dat, 'struct') then begin
                    energy_steps = out_dat.v1
                    angle_Steps = out_dat.v2
                    ; angle-averaged energy spectrogram: mean over 16 anode angles
                    espec_avg = total(out_dat.y, 3) / n_elements(out_dat.v2) ; look angles
                    varname = ([probe,level,'aci','en_eflux_avg']).join('_')
                    varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
                    store_data, varname, data = {x: out_dat.x, y: espec_avg, v: energy_steps}, $
                        limit = {ylog: 1, zlog: 1, ytitle: strupcase(probe) + '!CEnergy [eV]', ztitle: 'Avg Diff. En. Flux', $
                        spec: 1, yrange: [8., 2.e4], ystyle: 1, no_interp: 1}, $
                        dlimit = {data_gap: 60}
                    ; angle-integrated energy spectrogram: sum over 16 anode angles
                    espec_int = total(out_dat.y, 3)
                    varname = ([probe,level,'aci','en_eflux_int']).join('_')
                    varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
                    store_data, varname, data = {x: out_dat.x, y: espec_int, v: energy_steps}, $
                        limit = {ylog: 1, zlog: 1, ytitle: strupcase(probe) + '!CEnergy [eV]', ztitle: 'Int. Diff. En. Flux', $
                        spec: 1, yrange: [8., 2.e4], ystyle: 1, no_interp: 1}, $
                        dlimit = {data_gap: 60}
                    ; energy-averaged angle spectrogram: mean over 47 energy channels
                    aspec = total(out_dat.y, 2) / n_elements(out_dat.v1)
                    varname = ([probe,level,'aci','an_eflux_avg']).join('_')
                    varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
                    store_data, varname, data = {x: out_dat.x, y: aspec, v: angle_Steps}, $
                        limit = {ylog: 0, zlog: 1, ytitle: strupcase(probe) + '!CAnode Angle', ztitle: 'Avg Diff. En. Flux', $
                        spec: 1, ystyle: 1, no_interp: 1}, $
                        dlimit = {data_gap: 60}
                endif else dprint, dlevel=2, 'WARNING: ' + varname + ' not found in CDF — skipping diff. energy flux variables.'
                undefine, out_dat, out_lim, out_dlim
            endif
            
            ; ACI counts
            varname = ([probe,level,'aci','tscs_counts']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            if is_tname(varname) then begin
                get_data, varname, data = out_dat, limit = out_lim, dlimit = out_dlim
                if isa(out_dat, 'struct') then begin
                    energy_steps = out_dat.v1
                    angle_Steps = out_dat.v2
                    ; angle-averaged counts energy spectrogram: mean over 16 anode angles
                    especc_avg = total(out_dat.y, 3) / n_elements(out_dat.v2) ; look angles
                    varname = ([probe,level,'aci','en_counts_avg']).join('_')
                    varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
                    store_data, varname, data = {x: out_dat.x, y: especc_avg, v: energy_steps}, $
                        limit = {ylog: 1, zlog: 1, ytitle: strupcase(probe) + '!CEnergy [eV]', ztitle: 'Avg Counts', $
                        spec: 1, ystyle: 1, zrange: [1.e-2, 1.e2], no_interp: 1}, $
                        dlimit = {data_gap: 60}
                    ; angle-integrated counts energy spectrogram: sum over 16 anode angles
                    especc_int = total(out_dat.y, 3)
                    varname = ([probe,level,'aci','en_counts_int']).join('_')
                    varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
                    store_data, varname, data = {x: out_dat.x, y: especc_int, v: energy_steps}, $
                        limit = {ylog: 1, zlog: 1, ytitle: strupcase(probe) + '!CEnergy [eV]', ztitle: 'Int. Counts', $
                        spec: 1, ystyle: 1, zrange: [1.e-2, 1.e2], no_interp: 1}, $
                        dlimit = {data_gap: 60}
                    ; energy-averaged angle spectrogram: mean over 47 energy channels
                    aspecc = total(out_dat.y, 2) / n_elements(out_dat.v1)
                    varname = ([probe,level,'aci','an_counts_avg']).join('_')
                    varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
                    store_data, varname, data = {x: out_dat.x, y: aspecc, v: angle_Steps}, $
                        limit = {ylog: 0, zlog: 1, ytitle: strupcase(probe) + '!CAnode Angle', ztitle: 'Avg Counts', $
                        spec: 1, ystyle: 1, zrange: [1.e-2, 1.e2], no_interp: 1}, $
                        dlimit = {data_gap: 60}
                endif else dprint, dlevel=2, 'WARNING: ' + varname + ' not found in CDF — skipping counts variables.'
                undefine, out_dat, out_lim, out_dlim
            endif

            ; ACI pitch angle -- currently does not appear to be available
            varname = ([probe,level,'aci','pitch_angle']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            if is_tname(varname) then begin
                get_data, varname, data = out_dat, limit = out_lim, dlimit = out_dlim
                if isa(out_dat, 'struct') then begin
                    ; placeholder: store raw pitch angle variable for plotting
                    store_data, varname, data = out_dat, $
                        limit = {ytitle: strupcase(probe) + '!CPitch Angle [deg]'}
                endif else dprint, dlevel=2, 'WARNING: ' + varname + ' not found in CDF — skipping pitch angle variables.'
                undefine, out_dat, out_lim, out_dlim
            endif
            
            ; ACI flux
            level = 'l1b'
            logical_source = ([probe,level,'aci']).join('_')
            
            varname = ([probe,level,'aci','tscs_flux']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            if is_tname(varname) then begin
                get_data, varname, data = out_dat, limit = out_lim, dlimit = out_dlim
                if isa(out_dat, 'struct') then begin
                    ; out_dat.y is [ntimes, nang, nen]: dim2 = anode angle (v2, 16), dim3 = energy (v1, 47)
                    energy_steps = out_dat.v1
                    angle_steps = out_dat.v2
                    ; angle spectrogram: flux integrated over energy bins
                    aflux_int = total(out_dat.y, 3)
                    varname = ([probe,level,'aci','an_flux_int']).join('_')
                    varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
                    store_data, varname, data = {x: out_dat.x, y: aflux_int, v: angle_steps}, $
                        limit = {ylog: 0, zlog: 1, ytitle: strupcase(probe) + '!CAnode Angle', ztitle: 'Int. Flux', $
                        spec: 1, ystyle: 1, no_interp: 1}, $
                        dlimit = {data_gap: 60}
                    ; energy spectrogram: flux integrated over anode angles (look direction)
                    eflux_int = total(out_dat.y, 2)
                    varname = ([probe,level,'aci','en_flux_int']).join('_')
                    varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
                    store_data, varname, data = {x: out_dat.x, y: eflux_int, v: energy_steps}, $
                        limit = {ylog: 1, zlog: 1, ytitle: strupcase(probe) + '!CEnergy [eV]', ztitle: 'Int. Flux', $
                        spec: 1, ystyle: 1, no_interp: 1}, $
                        dlimit = {data_gap: 60}
                endif else dprint, dlevel=2, 'WARNING: ' + varname + ' not found in CDF — skipping flux variables.'
                undefine, out_dat, out_lim, out_dlim
            endif
        endforeach
    endif
    return,0
end

;+
; NAME:
;       tracers_modify_efi_tplot_variables
;   
; DESCRIPTION:
;       Adjusts ACI instrument tplot variables after they have been loaded.
;   
; PARAMETERS:
;       probes: required, array(string)
;               Spacecraft identifiers
;
; KEYWORDS:
;       unique_tvarnames:
;               If set, updates vname to unique version, starting with logical source
;   
; RETURNS:
;       modify_status: int
;           Function completion status (should be 0)
;-
function tracers_modify_efi_tplot_variables, probes, unique_tvarnames=unique_tvarnames
    if is_tname('ts?_l*_efi_*') then begin
        foreach probe, probes do begin
            level = 'l2'
            logical_source = ([probe,level,'efi']).join('_')
            ; EDC options
            varname = ([probe,level,'efi','edc*_gei']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames) 
            if is_tname(varname) then options, varname, labflag = 1, labels = ['EX!DGEI!N', 'EY!DGEI!N', 'EZ!DGEI!N'], colors = ['r', 'g', 'b']
            varname = ([probe,level,'efi','edc*_fac']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            if is_tname(varname) then options, varname, labflag = 1, labels = ['EX!DFAC!N', 'EY!DFAC!N', 'EZ!DFAC!N'], colors = ['r', 'g', 'b']
            
            varname = ([probe,level,'efi','edc*_fvc']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            if is_tname(varname) then options, varname, labflag = 1, labels = ['EX!DFVC!N', 'EY!DFVC!N', 'EZ!DFVC!N'], colors = ['r', 'g', 'b']
            varname = ([probe,level,'efi','edc*_gsm']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            if is_tname(varname) then options, varname, labflag = 1, labels = ['EX!DGSM!N', 'EY!DGSM!N', 'EZ!DGSM!N'], colors = ['r', 'g', 'b']
            varname = ([probe,level,'efi','edc*_TSCS']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            if is_tname(varname) then options, varname, labflag = 1, labels = ['EX!DTSCS!N', 'EY!DTSCS!N', 'EZ!DTSCS!N'], colors = ['r', 'g', 'b']
            
            ; VDC options and derived variables.
            varname = ([probe,level,'efi','vdc_xminus']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            if is_tname(varname) then get_data, varname, data = dxm, limits = lxm, dlimits = dlxm
            varname = ([probe,level,'efi','vdc_xplus']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            if is_tname(varname) then get_data, varname, data = dxp, limits = lxp, dlimits = dlxp
            varname = ([probe,level,'efi','vdc_yminus']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            if is_tname(varname) then get_data, varname, data = dym, limits = lym, dlimits = dlym
            varname = ([probe,level,'efi','vdc_yplus']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            if is_tname(varname) then get_data, varname, data = dyp, limits = lyp, dlimits = dlyp
            if isa(dxm, 'struct') and isa(dxp, 'struct') and isa(dym, 'struct') and isa(dyp, 'struct') then begin
                varname = ([probe,level,'efi','vdc_xavg']).join('_')
                varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
                store_data, varname, data = {x: dxm.x, y: 0.5 * (dxm.y + dxp.y)}
                varname = ([probe,level,'efi','vdc_yavg']).join('_')
                varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
                store_data, varname, data = {x: dym.x, y: 0.5 * (dym.y + dyp.y)}
                varname = ([probe,level,'efi','vdc_xyavg']).join('_')
                varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
                store_data, varname, data = {x: dxm.x, y: 0.25 * (dxm.y + dxp.y + dym.y + dyp.y)}
            endif
            ; set VDC variable colors
            varname = ([probe,level,'efi','vdc_*']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            if is_tname(varname) then options, varname, colors = ['r']
            
            ; EAC options and derived variables.
            varname = ([probe,level,'efi','eac']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            if is_tname(varname) then options, varname, colors = ['r', 'g'], labflag = 1, labels = ['X', 'Y']
            varname = ([probe,level,'efi','eac_x_spec']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            if is_tname(varname) then options, varname, spec = 1, zlog = 1, zrange = [1.0e-12, 1.0e-9]
            varname = ([probe,level,'efi','eac_y_spec']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            if is_tname(varname) then options, varname, spec = 1, zlog = 1, zrange = [1.0e-12, 1.0e-9]
            
            ; HSK options and derived variables.
            ; ---------------------------------------------
            ; conversion formula, BIAS DAC setting to IBIAS in uA:  IBIAS (uA/sensor) = -22.0 uA/sensor + (10.74e-3 (uA/sensor)/(DAC count))*efi_bias?_dig.
            ibias_0 = -22.0 ; uA/sensor.
            dibias_ddac = 10.74e-3 ; (uA/sensor)/(DAC count)
            
            varname = ([probe,level,'efi','bias1_dig']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            if is_tname(varname) then begin
                get_data, varname, data = d, limits = l, dlimits = dl
                if isa(d, 'struct') then begin
                    varname = ([probe,level,'efi','bias1_uA']).join('_')
                    varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
                    store_data, varname, data = {x: d.x, y: (ibias_0 + dibias_ddac * d.y)}
                endif
            endif
            varname = ([probe,level,'efi','bias2_dig']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            if is_tname(varname) then begin
                get_data, varname, data = d, limits = l, dlimits = dl
                if isa(d, 'struct') then begin
                    varname = ([probe,level,'efi','bias2_uA']).join('_')
                    varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
                    store_data, varname, data = {x: d.x, y: (ibias_0 + dibias_ddac * d.y)}
                endif
            endif
            varname = ([probe,level,'efi','bias3_dig']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            if is_tname(varname) then begin
                get_data, varname, data = d, limits = l, dlimits = dl
                if isa(d, 'struct') then begin
                    varname = ([probe,level,'efi','bias3_uA']).join('_')
                    varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
                    store_data, varname, data = {x: d.x, y: (ibias_0 + dibias_ddac * d.y)}
                endif
            endif
            varname = ([probe,level,'efi','bias4_dig']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            if is_tname(varname) then begin
                get_data, varname, data = d, limits = l, dlimits = dl
                if isa(d, 'struct') then begin
                    varname = ([probe,level,'efi','bias4_uA']).join('_')
                    varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
                    store_data, varname, data = {x: d.x, y: (ibias_0 + dibias_ddac * d.y)}
                endif
            endif
            varname = ([probe,level,'efi','bias?_*']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            if is_tname(varname) then options, ([probe,level,'efi','bias?_*']).join('_'), colors = ['r']
            
            ; EHF options and derived variables.
            varname = ([probe,level,'efi','hf_spec']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            if is_tname(varname) then begin
                get_data, varname, data = d, limits = l, dlimits = dl
                if isa(d, 'struct') then begin
                    options, varname, 'spec', 1
                    options, varname, 'ylog', 0
                    options, varname, 'yrange', [1., 1.0e7]
                    options, varname, 'zlog', 1
                    options, varname, 'zrange', [1.0e-10, 1.0e-4]
                    nbins = 4097l
                    ff_bin = findgen(nbins)
                    hf_spec_moment = moment(d.y, dimension = 1)
                    spec_sig = hf_spec_moment[*, 0l] / sqrt(hf_spec_moment[*, 1l])
                    spec_sig_lim = 2.0
                    idx = where(spec_sig gt spec_sig_lim, icnt)
                    print, icnt
                    hf_spec_mean = hf_spec_moment[*, 0l]
                    hf_spec_mean_filt = hf_spec_mean
                    if icnt gt 0l then hf_spec_mean_filt[idx] = !values.f_nan
                    d_filt = d
                    d_filt.y[*, idx] = !values.f_nan
                    d_filt.v = 10.0e3 * findgen(4097l) / (4096.0) ; frequency bins, kHz.
                    varname = ([probe,level,'efi','hf_spec_filt_kHz']).join('_')
                    store_data, varname, data = d_filt
                    options, varname, 'spec', 1
                    options, varname, 'zrange', [1.0e-8, 1.0e-6]
                    options, varname, 'zlog', 1
                    options, varname, 'yrange', [10., 2000.]
                    options, varname, 'x_no_interp', 1
                    options, varname, 'y_no_interp', 1
                endif
            endif
            
            level = 'l1b'
            logical_source = ([probe,level,'efi']).join('_')
            
            varname = ([probe,level,'efi','edc*_roi']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            if is_tname(varname) then options, varname, labflag = 1, labels = ['EX', 'EY', 'EZ'], colors = ['r', 'g', 'b']
            
            varname = ([probe,level,'efi','ehf']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            if is_tname(varname) then options, varname, spec = 1, ylog = 1, zlog = 1
            
            ; eac
            undefine,out_dat
            varname = ([probe,level,'efi','eac']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            if is_tname(varname) then begin
                get_data, varname, data = out_dat, limit = lim, dlimit = dlim
                if isa(out_dat, 'struct') then begin
                    ch1 = reform(out_dat.y[*, 0, *]) ; channel 1
                    ch2 = reform(out_dat.y[*, 1, *]) ; channel 2
                    varname = ([probe,level,'efi','eac_ch1']).join('_')
                    varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
                    store_Data, varname, data = {x: out_dat.x, y: ch1, v: out_dat.v}, limit = {spec: 1}, dlimit = dlim
                    varname = ([probe,level,'efi','eac_ch2']).join('_')
                    varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
                    store_Data, varname, data = {x: out_dat.x, y: ch2, v: out_dat.v}, limit = {spec: 1}, dlimit = dlim
                endif
            endif

            varname = ([probe,level,'efi','eac_ch*']).join('_')
            varname = get_correct_name(varname, logical_source, unique_tvarnames=unique_tvarnames)
            if is_tname(varname) then options, varname, spec = 1
        endforeach
    endif        
end

;+
; NAME: 
;       tracers_make_filepatterns
; 
; DESCRIPTION:
;       Creates retrieval file name patterns, remote directory paths, local directory paths.
;       Generates the essential parameters to retrieve and load data.
; 
; PARAMETERS:
;       source: required, struct
;               Environment variable structure containing retrieval information.
;       mission_opts: required, struct
;               Hash structure containing level, instrument, and datatype options for
;               each TRACERS probe
;       remote_source
;               Name of remote server from which the data will be retrieved. Options are 'public','spdf', and 'teams'.
;       tr: required, array
;               Time range of data to retrieve and load.
;       probe: required, array(string)
;               Spacecraft identifiers.
;       levels: required, array(string)
;               Data product levels.
;       instruments: required, array(string)
;               Instrument identifiers.
;       datatypes: required, array(string)
;               Instrument data product identifiers.
;       cdf_version: required, string
;               Version of the data CDF file.
;       file_name_patterns: bidirectional, array(string)
;               File name patterns used for retrieval.
;       file_remote_dirs: bidirectional, array(string)
;               Remote directory paths used for retrieval.
;       file_local_dirs: bidirectional, array(string)
;               Local directory paths used for loading. 
;       logical_sources: bidirectional, array(string)
;               Unique data identifiers (usually in form of 'probe_level_instrument')
; 
; KEYWORDS:
;       load_eph:
;               Loads ephemeris data
;       load_roi:
;               Loads Region of Interest (ROI) data
;       load_sw:
;               Loads solar wind (SW) data
;       ancillary_only:
;               If set, ignores instrument data and only makes patterns for eph, roi, or sw data.
;       pred:
;               Retrieves predicted state data. If undefined, uses definitive
;               state data.
;-
function tracers_make_filepatterns, source, mission_opts, remote_source, $
    tr, probes, levels, instruments, datatypes, cdf_version, $
    file_name_patterns=file_name_patterns, file_remote_dirs=file_remote_dirs, file_local_dirs=file_local_dirs, logical_sources=logical_sources, $
    load_eph=load_eph, load_sw=load_sw, load_roi=load_roi, ancillary_only=ancillary_only, pred=pred
    
    file_name_patterns = []
    file_remote_dirs = []
    file_local_dirs = []
    logical_sources = []
    ; Download file for each date in daily_names:
    foreach daily_name, file_dailynames(trange=tr, /unique, times=times) do begin
        foreach probe, probes do begin
            if keyword_set(load_eph) then begin
                ; create eph file logical source, name pattern, local_dir:
                if keyword_set(pred) then begin
                    dtype = 'pred'
                    subdir = 'predict'
                endif else begin
                    dtype = 'def'
                    subdir = 'def'
                endelse
                logical_source = ([probe,dtype,'ead']).join('_')
                file_name_pattern = ([logical_source,daily_name,'v'+cdf_version]).join('_') + '.cdf'
                ; Define local path using dailyname for year, month, and day:
                file_local_dir = spd_addslash(filepath('', $
                    ROOT_DIR=source.local_data_dir, $
                    SUBDIRECTORY=[probe, 'ead', subdir, $
                    strmid(daily_name,0,4), $
                    strmid(daily_name,4,2), $
                    strmid(daily_name,6,2)]))
                append_array,logical_sources,logical_source
                append_array,file_name_patterns,file_name_pattern
                append_array,file_local_dirs,file_local_dir
                
                ; define eph remote dir:
                file_remote_dir = spd_addslash(source.remote_data_dir + (['SOC', STRUPCASE(probe),'ead',subdir]).join('/'))
                append_array,file_remote_dirs,file_remote_dir
                
                undefine, logical_source, file_name_pattern, file_local_dir, file_remote_dir
            endif
            
            if ~keyword_set(ancillary_only) then begin
                foreach level, levels do begin
                    foreach instrument, instruments do begin
                        foreach datatype, datatypes do begin
                            if in_set(datatype, mission_opts[level,instrument]) then begin
                                ; create instrument file logical source, name pattern, and local dir:
                                logical_source = ([probe,level,instrument]).join('_')
                                file_name_pattern = ([logical_source,datatype,daily_name,'v'+cdf_version]).join('_') + '.cdf'
                                file_local_dir = spd_addslash(filepath('', $
                                    ROOT_DIR=source.local_data_dir, $
                                    SUBDIRECTORY=[probe, level, instrument, $
                                    strmid(daily_name,0,4), $
                                    strmid(daily_name,4,2), $
                                    strmid(daily_name,6,2)]))
                                append_array,logical_sources,logical_source
                                append_array,file_name_patterns,file_name_pattern
                                append_array,file_local_dirs,file_local_dir
                                
                                ; create instrument remote path:
                                file_remote_dir = tracers_make_url(remote_source, source, probe, level, instrument, datatype, daily_name)
                                if ~isa(file_remote_dir,/string) then return,1
                                append_array,file_remote_dirs,file_remote_dir
                                
                                undefine, file_name_pattern, file_local_dir, file_remote_dir, logical_source
                            endif
                        endforeach ; datatype loop
                    endforeach ; instrument loop
                endforeach ; level loop
            endif ; ancillary_only check
        endforeach ; probes loop
        
        ; load_sw uses daily_names, but not probes
        if keyword_set(load_sw) then begin
            ; create sw file logical source, name pattern, local dir:
            logical_source = (['swpc','sw']).join('_')
            file_name_pattern = ([logical_source,daily_name,'v'+cdf_version]).join('_') + '.cdf'
            file_local_dir = spd_addslash(filepath('', ROOT_DIR=source.local_data_dir, $
                SUBDIRECTORY=['ancillary','solarwind', $
                strmid(daily_name,0,4), $
                strmid(daily_name,4,2), $
                strmid(daily_name,6,2)]))
            append_array,logical_sources,logical_source
            append_array,file_name_patterns,file_name_pattern
            append_array,file_local_dirs,file_local_dir
            ; create sw remote dir:
            file_remote_dir = spd_addslash(source.remote_data_dir + (['SOC', 'ancillary','solarwind']).join('/'))
            append_array,file_remote_dirs,file_remote_dir
            
            undefine, file_name_pattern, file_local_dir, file_remote_dir, logical_source
        endif
        
    endforeach ; daily_names loop

    ; retrieve roi data
    if keyword_set(load_roi) then begin
        foreach probe, probes do begin
            ; probe roi:
            ; create file logical source, name pattern, and local dir:
            logical_source = ([probe,'roi-list']).join('_')
            file_name_pattern = ([logical_source]).join('_') + '.csv'
            file_local_dir = spd_addslash(filepath('', $
                ROOT_DIR=source.local_data_dir, $
                SUBDIRECTORY=[probe,'events','roi_intervals']))
            append_array,logical_sources,logical_source
            append_array,file_name_patterns,file_name_pattern
            append_array,file_local_dirs,file_local_dir
            
            if remote_source eq 'public' then begin
                ; set remote directory for probe roi (public):
                file_remote_dir = spd_addslash(source.remote_data_dir + (['ancillary',STRUPCASE(probe),'events','roi_intervals']).join('/'))
                append_array,file_remote_dirs,file_remote_dir
                
                ; if public, also set tandem logical source, name pattern, local directory:
                logical_source = (['tandem','rois']).join('_')
                file_name_pattern = (['tandem','rois']).join('_') + '.csv'
                file_local_dir = spd_addslash(filepath('', ROOT_DIR=source.local_data_dir, SUBDIRECTORY=['ancillary','events']))
                append_array,logical_sources,logical_source
                append_array,file_name_patterns,file_name_pattern
                append_array,file_local_dirs,file_local_dir
                
                ; set remote directory for tandem roi:
                file_remote_dir = spd_addslash(source.remote_data_dir + (['ancillary','events']).join('/'))
                append_array,file_remote_dirs,file_remote_dir
            endif else begin
                ; set remote directory for probe roi (teams):
                file_remote_dir = spd_addslash(source.remote_data_dir + (['SOC',STRUPCASE(probe),'events','roi_intervals']).join('/'))
                append_array,file_remote_dirs,file_remote_dir
            endelse ; remote_source check
            undefine, file_name_pattern, file_local_dir, file_remote_dir, logical_source
        endforeach ; probe loop
    endif ; load_roi check
    return, 0
end

;+
; NAME:
;       tracers_retrieve_and_load
;
; DESCRIPTION:
;       Retrieve TRACERS data using lists containing remote directories and file name
;       search patterns and load the files into tplot variables. 
;
; PARAMETERS:
;       source: required, struct
;               System variable containing local and remote source paths.
;       file_name_patterns: bidirectional, array(string)
;               File name patterns used for retrieval.
;       file_remote_dirs: bidirectional, array(string)
;               Remote directory paths used for retrieval.
;       file_local_dirs: bidirectional, array(string)
;               Local directory paths used for loading.
;       logical_sources: bidirectional, array(string)
;               Unique data identifiers (usually in form of 'probe_level_instrument')
;       login_info: optional, array(string)
;               Login credentials, if l1a, l1b data will be retrieved from the
;               'teams' remote_source. Array contains two elements: username and password
;       varformat: optional, string
;               String pattern (wildcards accepted) which specifies which CDF variables
;               to load into tplot variables. If undefined, loads all non-support CDF
;               data variables into tplot variables.
;       suffix: optional, string
;               Appends string to end of tplot variable name.
;       cdf_filenames: bidirectional, array(string)
;               Array containing retrieved/loaded CDF file paths.
;       data_filenames: bidirectional, array(string)
;               Array containing retrieved/loaded CDF and CSV file paths.
;       versions: bidirectional, array
;               Array containing retrieved and loaded versions of the CDF data.
;       tplotnames: bidirectional, array
;               Array containing loaded tplot variable names.
; KEYWORDS:
;       download_only:
;               Specifies that the data should be downloaded, but not loaded into tplot variables.
;       get_support_data:
;               Loads CDF support data in addition to data variables.
;       number_records:
;               Record if only one record and not full cdf-file is requested
;       center_measurement:
;               If set, timestamps will be shifted so that each measurement time is in the middle
;               of the data interval, for consistency with other instruments
;       unique_tvarnames:
;               Renames tplot variables to ensure uniqueness. If not set,
;               some tplot variable names loaded from data CDFs (especially support data)
;               might contain duplicates.
;       tt2000:
;               Keep TT200 time in unsigned long format
;
; RETURNS:
;       retrieval_status: int
;           A number indicating if the retrieval was successful.
;           Should just return 0.
;-
function tracers_retrieve_and_load, source, file_name_patterns, file_remote_dirs, file_local_dirs, logical_sources, login_info, $
    download_only=download_only, unique_tvarnames=unique_tvarnames, $
    varformat=varformat, suffix=suffix, tt2000=tt2000, $
    get_support_data=get_support_data, $
    number_records=number_records, $
    center_measurement=center_measurement, $
    tplotnames=tplotnames, cdf_filenames=cdf_filenames, data_filenames=data_filenames
    
    ; assumes a single file type per logical source, where logical source has the 
    ; form [probe]_[level]_[instrument/product], where applicable
    
    ; each file pattern, download the file if allowed, and search for the pattern locally
    foreach logical_source, spd_uniq(logical_sources) do begin
        files_to_load = []
        ; download files individually, appending to load queue:
        foreach file_idx, where(logical_sources eq logical_source) do begin
            undefine,file_local_name
            file_name_pattern = file_name_patterns[file_idx]
            file_local_dir = file_local_dirs[file_idx]
            ; download files, if file_remote_dirs has been populated:
            if ~source.no_download then begin
                if file_test(file_local_dir,/dir) eq 0 then file_mkdir2, file_local_dir
                dprint, dlevel=1, 'Downloading ' + file_name_pattern + ' to ' + file_local_dir

                ; set credentials:
                undefine, url_username
                undefine, url_password
                if isa(login_info,/array) then begin
                    if n_elements(login_info) eq 2 then begin
                        url_username = login_info[0]
                        url_password = login_info[1]
                    endif else begin
                        dprint, dlevel=2, "ERROR: login_info must have 2 elements!"
                        return,1
                    endelse
                endif
                ; download file:
                paths = spd_download(remote_file=file_name_pattern, remote_path=file_remote_dirs[file_idx], $
                    local_file=file_local_name, local_path=file_local_dir, $
                    last_version=1, url_username=url_username, url_password=url_password)
                ; Extract Version:
                if undefined(paths) or paths eq '' then begin
                    dprint, dlevel=2, 'Unable to download ' + file_name_pattern
                endif
            endif ; no_download check
            file_to_load_results = file_search(file_local_dir, file_name_pattern)
            if n_elements(file_to_load_results) gt 0 and ~(file_to_load_results eq ['']) then begin
                file_to_load_name = file_to_load_results[-1]
                if n_elements(file_to_load_results) gt 1 then dprint, dlevel=2, "WARNING: Multiple local files match: " + file_name_pattern + "; selecting: " + file_to_load_name
                file_to_load_extension = (strsplit(FILE_BASENAME(file_to_load_name),'.',/extract))[-1]
                if file_to_load_extension eq 'cdf' then append_array, cdf_filenames, file_to_load_name
                append_array, data_filenames, file_to_load_name
                append_array, files_to_load, file_to_load_name
                append_array, versions, STRJOIN(STRSPLIT((STRSPLIT(file_to_load_name,'_v',/EXTRACT))[-1],'.'+file_to_load_extension,/EXTRACT),'.')
            endif else begin
                dprint, dlevel=2,"ERROR: No local file matching received pattern: " + file_local_dir + file_name_pattern
            endelse ; results length check
        endforeach
        ; load all of the files from the queue:
        if ~keyword_set(download_only) then begin
            if n_elements(files_to_load) eq 0 then begin
                dprint, dlevel=2, "ERROR: No files were queued to load!"
                return,1
            endif
            
            if ~in_set(file_to_load_extension,['cdf','csv']) then begin
                ; should not be reached
                dprint, dlevel=2, "ERROR: Cannot load file extension: " + file_to_load_extension + "; skipping..."
            endif else begin
                if file_to_load_extension eq 'cdf' then begin
                    ; want to avoid multiple data types/products in the 
                    ; same loading batch. Need to split files_to_load
                    ; into groups by datatype.
                    
                    ; first determine if the names each have a 
                    ; datatype parameter (i.e. check if solar wind CDFs).
                    if logical_source ne 'swpc_sw' then begin
                        fn_elements = strsplit(files_to_load,logical_source + '_',/extract,/regex)
                        if isa(fn_elements,'list') then fn_elements = fn_elements.ToArray()
                        ; files_to_load arrays with a single element need second dimension for slicing:
                        if (size(fn_elements))[0] eq 1 then fn_elements = REFORM(fn_elements,[1,2])
                        file_ends = fn_elements[*,1]
                        file_ends_parts = strsplit(file_ends,'_',/extract)
                        if isa(file_ends_parts,'list') then file_ends_parts = file_ends_parts.ToArray()
                        if (size(file_ends_parts))[0] eq 1 then file_ends_parts = REFORM(file_ends_parts,[1,n_elements(file_ends_parts)])
                        dtypes = file_ends_parts[*,0]
                        dtypes = spd_uniq(dtypes)
                        foreach dtype,dtypes do begin
                            undefine, loaded_tnames
                            dtypematch = WHERE(STRMATCH(files_to_load, '*_'+dtype+'_*', /FOLD_CASE) EQ 1,/null)
                            if ~undefined(dtypematch) then begin
                                spd_cdf2tplot, files_to_load[dtypematch], $
                                    tplotnames=loaded_tnames, $
                                    loaded_versions=files_to_load_versions, $
                                    varformat=varformat, suffix=suffix, tt2000=tt2000, $
                                    get_support_data=get_support_data, /load_labels, $
                                    number_records=number_records, $
                                    center_measurement=center_measurement
                                append_array, files_to_load_tnames,loaded_tnames
                            endif else begin
                                ; should not be reached
                                dprint, dlevel=2, "ERROR: Cannot find datatype: " + dtype + " in list of files to load; exiting..."
                                return,1
                            endelse
                        endforeach
                        
                    endif else begin
                        spd_cdf2tplot, files_to_load, $
                            tplotnames=files_to_load_tnames, $
                            loaded_versions=files_to_load_versions, $
                            varformat=varformat, suffix=suffix, tt2000=tt2000, $
                            get_support_data=get_support_data, /load_labels, $
                            number_records=number_records, $
                            center_measurement=center_measurement
                    endelse
                endif else begin
                    ; load csv (assumes ROI data):
                    ; warning: does not handle appending time series--assumes single file for each type
                    foreach file_to_load_name, files_to_load do begin
                        ; need to get number of lines before column header
                        ; read file lines until line starts with character other than '#'
                        n_table_header = 0
                        openr, lun, file_to_load_name, /get_lun
                        stillhasheaderlines = 1
                        while stillhasheaderlines do begin
                            line = ''
                            readf, lun, line
                            if STRMID(line, 0, 1) ne '#' then begin
                                stillhasheaderlines = 0
                            endif else n_table_header += 1
                        endwhile
                        free_lun, lun
                        csvstruct = READ_CSV(file_to_load_name,n_table_header=n_table_header,header=header)
                        ; create struct where the field names are equal to the header names:
                        ; get list of field datatypes
                        
                        undefine, data
                        data = {}
                        ;num_records = 0 
                        for i=0,n_elements(header)-1 do begin
                            data = CREATE_STRUCT(data,header[i],csvstruct.(i))
                            ;if n_elements(csvstruct.(i)) gt num_records then num_records = n_elements(csvstruct.(i))
                        endfor
                        ;data = CREATE_STRUCT(data,'record_number',csvstruct.(i))
                        files_to_load_tnames = []
                        ; for ROI data, use epoch start as time variable:
                        undefine,tarr
                        for i=0,n_elements(header)-1 do begin
                            tname = STRJOIN([logical_source,strlowcase(header[i])],'_')
                            if ~undefined(WHERE(STRMATCH(logical_source, '*roi*', /FOLD_CASE) EQ 1,/null)) then begin
                                ; need to convert time from 'yyyy-mm-ddThh:mm:ss' to unix time
                                ydata = data.(i)
                                if undefined(tarr) then begin
                                    tarr = strarr(n_elements(data.START_EPOCH))
                                    for j=0,n_elements(data.START_EPOCH)-1 do begin
                                        tarr[j] = strjoin((strsplit(data.START_EPOCH[j],'T',/extract)),'/')
                                    endfor
                                endif
                                if in_set(strlowcase(header[i]),['start_epoch','end_epoch']) then begin
                                    tarry = strarr(n_elements(ydata))
                                    for j=0,n_elements(ydata)-1 do begin
                                        tarry[j] = strjoin((strsplit(ydata[j],'T',/extract)),'/')
                                    endfor
                                    ydata = time_double(tarry)
                                endif
                                store_data,tname,data={x:time_double(tarr),y:ydata}
                            endif else store_data,tname,data={y:data.(i)}
                            append_array, files_to_load_tnames, tname
                        endfor
                    endforeach
                endelse ; is CDF check
                ; check if tplot variables were successfully loaded:
                if (n_elements(files_to_load_tnames) gt 0) and (files_to_load_tnames ne '') and (files_to_load_tnames ne ['']) then begin
                    if undefined(where(files_to_load_tnames eq '', /null)) then begin
                        ; all of the tplot variable names should have valid values
                        if keyword_set(unique_tvarnames) then begin
                            ; make sure the tplot variable names are unique:
                            files_to_load_tnames = correct_tracers_tplot_vname(files_to_load_tnames, logical_source)
                        endif
                    endif else begin
                        ; tplot names contain ''
                        dprint, dlevel=2,"ERROR: At least one of the tplot variables were assigned an empty name!"
                        return,1
                    endelse
                endif else begin
                    dprint, dlevel=2,"ERROR: No tplot variables were loaded!"
                    return,1
                endelse ; existing tplot names check
                ; append loaded tnames to array:
                append_array, tplotnames, spd_uniq(files_to_load_tnames)
            endelse ; extension type check
        endif ; download only check
    endforeach
    
    return, 0
end

;+
; NAME:
;       tracers_load_data
; DESCRIPTION:
;       Download L1A, L1B, L2, or L3 TRACERS data from the public portal, team data archive, or SPDF
; PARAMETERS:
;       trange: bidirectional, array
;               Time range of data to retrieve and load. Expects format of [starttime, endtime], 
;               where the starttime and endtime strings have the following format: 'YYYY-MM-DD' 
;               or 'YYYY-MM-DD/hh:mm:ss'. If undefined, prompts user to input start datetime and 
;               duration (number of days to load).
;       probes: bidirectional,int or string or array(int) or array(string)
;               Spacecraft identifiers. Can be number (1 or 2) or string ('1','2','ts1','ts2'). Values of
;               'all' and '*' uses both probes. If undefined, defaults to '2'.
;       levels: bidirectional,int or string or array(int) or array(string)
;               Data product levels. Can be number (2,3) or string('1a','1b','2','3','l1a','l1b','l2','l3').
;               Values of 'all' and '*' uses all levels. If undefined, defaults to '2'.
;       instruments: bidirectional, string or array(string)
;               Data instruments. Values of 'all' and '*' uses all instruments. If undefined, defaults to 'all'.
;               Options are: 'ace','aci','efi','mag','magic', and 'msc'
;       datatypes: bidirectional, string or array(string)
;               Instrument data product types. Values of 'all' and '*' uses all datatypes for each instrument in instruments.
;               If undefined, defaults to 'all'.
;       data_rates: bidirectional, string
;               Time resolution. If undefined, defaults to ''. More support for data_rate option will be added in
;               the future.
;       cdf_version: bidirectional, string
;               Version of the CDF file. If undefined, defaults to '**' (where the highest version CDF will be used).
;               Accepts input as 'latest', which will set to default value.
;       remote_source: bidirectional, string
;               Name of remote server from which the data will be retrieved. Options are 'public','spdf', and 'teams'.
;               If undefined, defaults to 'public'. If levels contain l1a or l1b data, the 'login_info' parameter will 
;               be required. If login_info is provided, remote_source is set to 'teams' instead. 
;       login_info: optional, array(string)
;               Login credentials, if l1a, l1b data will be retrieved from the
;               'teams' remote_source. Array contains two elements: username and password
;       source: optional, struct
;               System variable containing local and remote source paths. If undefined, uses !tracers
;       local_data_dir: optional, string
;               Path to local directory where retrieved files will be saved and from where the saved files will be loaded
;               into tplot variables.
;       remote_data_dir: optional, string
;               Remote location to the root of where remote files are stored. If undefined, defaults to remote location 
;               specified by the remote_source parameter.
;       varformat: optional, string
;               String pattern (wildcards accepted) which specifies which CDF variables
;               to load into tplot variables. If undefined, loads all non-support CDF
;               data variables into tplot variables.
;       suffix: optional, string
;               Appends string to end of tplot variable name.
;       versions: bidirectional, array
;               Array containing retrieved and loaded versions of the CDF data.
;       tplotnames: bidirectional, array(string)
;               Array containing loaded tplot variable names.
;       cdf_filenames: bidirectional, array(string)
;               Array containing retrieved/loaded CDF file paths.
;       data_filenames: bidirectional, array(string)
;               Array containing retrieved/loaded CDF and CSV file paths.
;
; KEYWORDS: 
;       pred:
;               Retrieves predicted state data. If undefined, uses definitive
;               state data.
;       no_download:
;               Specifies that the data should be retrieved from local system, instead of from
;               a remote server. If undefined, retrieves from remote server.
;       download_only: 
;               Specifies that the data should be downloaded, but not loaded into tplot variables.
;       get_support_data:
;               Loads CDF support data in addition to data variables.
;       load_eph:
;               Loads ephemeris data
;       load_roi:
;               Loads Region of Interest (ROI) data
;       load_sw:
;               Loads solar wind (SW) data
;       number_records:
;               Specify the number of records that you want to read. By default, this option will begin at record zero.
;       tt2000:
;               Keep TT200 time in unsigned long format
;       center_measurement:
;               If set, timestamps will be shifted so that each measurement time is in the middle
;               of the data interval, for consistency with other instruments
;       unique_tvarnames:
;               Renames tplot variables to ensure uniqueness. If not set,
;               some tplot variable names loaded from data CDFs (especially support data)
;               might contain duplicates.
;       no_time_sort: 
;               Set this flag to not order by time and remove duplicates
;       no_color_setup: 
;               Don't setup graphics configuration; use this keyword when you're using this load routine from a 
;               terminal without an X server running
;       no_time_clip: 
;               Don't clip the data to the requested time range; note that if you do use this keyword you may load a 
;               longer time range than requested.
;       ancillary_only:
;               If set, ignores instrument data and only retrieves and loads eph, roi, or sw data.               
;       no_update: (NOT YET IMPLEMENTED) 
;               Set this flag to preserve the original data. if not set and newer data is found the existing data will 
;               be overwritten
;
; USAGE:
;       tracers_load_data,probe='2'
; AUTHOR:
;       Adapted from the TRACERS Mission package, written by S. Shaver, S. Henderson, C. Piker, with 
;       contributions from the TRACERS Science Operations and Instrument Teams.
;       Written by D. Carpenter and J. Lewis, 2026
;--------------------------------------------------------------------------------------
pro tracers_load_data, trange=trange, probes=probes, levels=levels, instruments=instruments, datatypes = datatypes, $
    data_rates=data_dates, cdf_version=cdf_version, remote_source=remote_source, login_info=login_info, $
    source=source, local_data_dir=local_data_dir, remote_data_dir=remote_data_dir, varformat=varformat, suffix=suffix, $
    versions=versions, tplotnames=tplotnames, cdf_filenames=cdf_filenames, data_filenames=data_filenames, $
    load_eph=load_eph, load_sw=load_sw, load_roi=load_roi, pred=pred, $
    no_download=no_download, download_only=download_only, get_support_data=get_support_data, ancillary_only=ancillary_only, $
    number_records=number_records, tt2000=tt2000, center_measurement=center_measurement, unique_tvarnames=unique_tvarnames, $
    no_time_sort=no_time_sort, no_color_setup=no_color_setup, no_time_clip=no_time_clip, no_update=no_update
    
    if keyword_set(ancillary_only) and (~keyword_set(load_eph) and ~keyword_set(load_sw) and ~keyword_set(load_roi)) then begin
        dprint, dlevel=1, "ERROR: if setting ancillary_only keyword, one of the following keywords must also be set: load_eph, load_sw, load_roi"
        return
    endif
    
    ; load mission options for level, instrument, and datatype
    mission_opts = tracers_construct_mission_opts()
    
    ; Parse input arguments:
    parse_status = tracers_parse_inputs($
        mission_opts, probes, levels, instruments, datatypes, cdf_version, data_rates, $
        remote_source, login_info, remote_data_dir, no_download=no_download, load_roi=load_roi, load_eph=load_eph, load_sw=load_sw)
    if parse_status eq 1 then return
    
    ; initializes remote data directory, local directory, and no color setup
    init_tracers = 0
    if isa(source,'STRUCT') then begin
        necc_tags = ['remote_data_dir','local_data_dir','no_download']
        res = [0,0,0]
        for i=0,n_elements(necc_tags)-1 do begin
            res[i] = ~in_set(strupcase(necc_tags[i]),tag_names(source))
        endfor
        if total(res) gt 0 then begin
            dprint, dlevel = 1, 'source is missing essential tag; re-initializing using tracers_init...'
            init_tracers = 1
        endif
    endif else init_tracers = 1
    
    if init_tracers then begin
        ; source is undefined or is not a struct
        if ~undefined(remote_data_dir) or ~undefined(local_data_dir) or ~undefined(no_color_setup) or ~undefined(no_download) then begin
            tracers_init, remote_data_dir = remote_data_dir, local_data_dir = local_data_dir, no_color_setup = no_color_setup, no_download = no_download, /reset
        endif else tracers_init, remote_data_dir = remote_data_dir, local_data_dir = local_data_dir, no_color_setup = no_color_setup, no_download = no_download
        source = !tracers
    endif
        
    ; handle shortcut characters in the user's local data directory
    spawn, 'echo ' + local_data_dir, local_data_dir
    if is_array(local_data_dir) then local_data_dir = local_data_dir[0]
    
;    if undefined(pred) then pred = 0 else pred = 1
    ; varformat and get_support_data are conflicting; warn the user
    ; if they're both set, and default to varformat
    if ~undefined(varformat) && ~undefined(get_support_data) then begin
        dprint, dlevel = 1, 'Conflicting keywords set (varformat and get_support_data). Using varformat'
        get_support_data = 0
    endif
    ; time range arguments
    if ~undefined(trange) then begin
        if ~is_array(trange) then begin
            dprint, dlevel = 0, 'ERROR: trange must be an array of length 2'
            return
        endif
        if n_elements(trange) eq 2 then begin
            if (time_double(trange[1]) lt time_double(trange[0])) then begin
                dprint, dlevel = 0, 'ERROR: endtime is before starttime; trange should be: [starttime, endtime]'
                return
            endif
            tr = timerange(trange)
        endif else begin
            dprint, dlevel = 0, 'ERROR: trange must be an array of length 2'
            return
        endelse
    endif else tr = timerange()
    ;response_code = spd_check_internet_connection()
    response_code = 200
    ;combine these flags for now, if we're not downloading files then there is
    ;no reason to contact the server unless mms_get_local_files is unreliable
    if ~source.no_download then source.no_download = source.no_server or (response_code ne 200) or ~undefined(no_update)
    
    ;clear so new names are not appended to existing array
    undefine, tplotnames
    tplotnames = []
    ; clear CDF filenames, so we're not appending to an existing array
    undefine, cdf_filenames
    undefine, data_filenames
    cdf_filenames=[]
    data_filenames=[]
    
    ; create patterns for files to download:
    pattern_status = tracers_make_filepatterns(source, mission_opts, remote_source, tr, $
        probes, levels, instruments, datatypes, cdf_version, $
        file_name_patterns=file_name_patterns, file_remote_dirs=file_remote_dirs, $
        file_local_dirs=file_local_dirs, logical_sources=logical_sources, $
        load_eph=load_eph, load_sw=load_sw, load_roi=load_roi, ancillary_only=ancillary_only, pred=pred)
    if pattern_status then return
        
    ; download/load files using the patterns:
    load_status = tracers_retrieve_and_load($
        source, file_name_patterns, file_remote_dirs, $
        file_local_dirs, logical_sources, $
        login_info, download_only=download_only, unique_tvarnames=unique_tvarnames,$
        varformat=varformat, suffix=suffix, tt2000=tt2000, $
        get_support_data=get_support_data, $
        number_records=number_records, $
        center_measurement=center_measurement, $
        tplotnames=tplotnames, no_time_clip=no_time_clip, cdf_filenames=cdf_filenames,data_filenames=data_filenames)
    if pattern_status then return
    
    ; Collect tplot variable names.
    ; just in case multiple datatypes loaded identical variables
    ; (this occurs with hpca moments & logicals)
    if ~undefined(tplotnames) then tplotnames = spd_uniq(tplotnames)
    ; time clip the data
    if ~undefined(tr) && ~undefined(tplotnames) then begin
        dt_timeclip = 0.0
        error = 0
        if (n_elements(tr) eq 2) and (tplotnames[0] ne '') and ~keyword_set(no_time_clip) then begin
            tc0 = systime(/sec)
            for tc=0,n_elements(tplotnames)-1 do begin
                time_clip, tplotnames[tc], tr[0], tr[1], replace=1, error=error
                if error EQ 1 then begin
                    dprint, dlevel=1, 'The time requested for '+tplotnames[tc]+' is out of range'
                    dprint, dlevel=1, 'No data was loaded for '+tplotnames[tc]
                    del_data, tplotnames[tc]
                    ;tplotnames=''
                    ;return
                endif else begin
                    append_array, tclip_tplotnames, tplotnames[tc]
                endelse
            endfor
            dt_timeclip = systime(/sec)-tc0
        endif
        if ~undefined(tclip_tplotnames) then tplotnames=tclip_tplotnames
    endif
    
    
    ; Additional loading steps beyond standard procedures:
    ; Additional loading steps for ACE:
    if in_set('ace',instruments) then modify_status = tracers_modify_ace_tplot_variables(probes,unique_tvarnames=unique_tvarnames)
    ; Additional loading steps for ACI:
    if in_set('aci',instruments) then modify_status = tracers_modify_aci_tplot_variables(probes,unique_tvarnames=unique_tvarnames)
    ; Additional loading steps for EFI:
    if in_set('efi',instruments) then modify_status = tracers_modify_efi_tplot_variables(probes,unique_tvarnames=unique_tvarnames)
    
end
