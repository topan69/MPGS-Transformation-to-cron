########################################################################
#                                                                      #
#                         MAXIMISE FINANCIALS                          #
#                                                                      #
#       Copyright 1991 - Maximise Software International Limited       #
#                                                                      #
########################################################################
database sisdb
function show_statuswinds()
  { Window Function for status searches and returns jenis status to caller}
      
define jnstaja char(2),
   pa_taja array[60] of record
   status_code like rujstatpel.status_code,
   status_desc like rujstatpel.status_desc
end record, 

idx smallint,
cnt smallint,
scrn smallint,
try_another char(1),
query_text, sel_text char(200)


open window statuswind at 5,10
with form "jnsstatus"
attributes (border, cyan, message line first)

label another_go: 

let try_another = "N"

message " Enter criteria - press ESC" attribute (yellow)

construct query_text
on status_code, status_desc
from sr_taja[1].*

let sel_text =
"select status_code, status_desc from rujstatpel where ",
query_text clipped
# " and ",
# "cmpy_code = ?"

if int_flag then
   exit program
    else
   prepare pre_status from sel_text
   declare c_statuscurs cursor for pre_status
   open c_statuscurs # using cmpy
end if

let idx = 1
foreach c_statuscurs into pa_taja[idx].*
   let idx = idx + 1
   if idx > 50 then
      exit foreach
   end if
end foreach

   let idx = idx - 1
   if idx > 0
   then
      message "ESC accept, F5 menu, F9 reselect,F10 add" attribute (yellow)
   else
      message "No status found, F5 menu, F9 reselect, F10 add" attribute (yellow)
   end if
   
   let cnt = idx
   call set_count(idx)
   
   input array pa_taja without defaults from sr_taja.*
   
   on key(F5)
   run "fglgo TOPMENUR.4gi"

   on key(F10)
   run "fglgo P11.4gi"
   
   on key(F9)
   let try_another = "Y"
   exit input
   
   before row
   let idx  = arr_curr()
   let scrn = scr_line()
   if idx  <= cnt then
      display pa_taja[idx].* to sr_taja[scrn].*
      attribute(reverse)
   end if
   after row
   if idx <= cnt then
      display pa_taja[idx].* to sr_taja[scrn].*
      attribute(cyan)
   end if
end input
if try_another = "Y"
then
   goto another_go
end if
let idx = arr_curr()
close window statuswind

let int_flag = 0
let quit_flag = 0
return pa_taja[idx].status_code

end function

