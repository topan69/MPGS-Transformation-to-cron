 
########################################################################
#                                                                      #
#                       Sistem Kewangan Bersepadu                      #
#                                                                      #
########################################################################
#                                                                      #
# Program ID : userwind.4gl                                            #
# Author     : Solsis (M) Sdn. Bhd.                                    #
# Function   : Program Window Kod Program                              #
# Date Create: 24/04/1998                                              #
# Last Update:                                                         #
# Comments   :                                                         #
#              							       #
########################################################################
database maindb

{
main  
  call show_user()
end main 
}

function show_user() 
   { Window Function for prog searches and returns prog id to to caller}
      
define 
program like maxuser.sign_on_code,
pa_prog array[60] of record
   sign_on_code like maxuser.sign_on_code,
   name_text like maxuser.name_text
end record, 
idx smallint, 
scrn smallint,
try_another char(1),
query_text, sel_text char(200)

open window userwind at 5,10
with form "userwind"
attributes (border, cyan, message line first)

label another_go: 

let try_another = "N"

#call error_msg(500)
#message " Enter criteria - press ESC" attribute (yellow)

construct query_text
on sign_on_code, name_text
from sr_program[1].*

let sel_text = "select sign_on_code, name_text from maxuser where ",
query_text clipped,
" order by 1"

prepare vender from sel_text
declare vendcurs cursor for vender
open vendcurs #using program

let idx = 1
foreach vendcurs into pa_prog[idx].*
   let idx = idx + 1
   if idx > 50 then
      exit foreach
         
   end if
      
end foreach

   let idx = idx - 1
   if idx > 0
   then
      message " Tekan ESC Untuk Memilih, F9-Pilih Semula" attribute (yellow)
   else
      message " Kod Program Tidak Wujud, F9-Pilih Semula" attribute (yellow)
   end if
   
   call set_count(idx)
   
   input array pa_prog without defaults from sr_program.*
   
   on key(F9)
   let try_another = "Y"
   exit input
   
   before row
   let idx = arr_curr()
   let scrn = scr_line()

end input
if try_another = "Y"
then
   goto another_go
end if
let idx = arr_curr()
let int_flag = false
let quit_flag = false

close window userwind

return pa_prog[idx].sign_on_code

end function

