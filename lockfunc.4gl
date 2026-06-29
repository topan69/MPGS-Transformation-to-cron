########################################################################
#                                                                      #
#                         MAXIMISE FINANCIALS                          #
#                                                                      #
#       Copyright 1992 - Computer Systems Implementation Limited       #
#                                                                      #
########################################################################
#
#    - Recovers Programs from lock out situations and various other
#         anticipated problems.
#    - Rollback Transactions etc
#
#**************************************************************************
# Modification log
#
# Version   3.48  Release 3
# Date      Who   JR        What
# 070992    sdc             amended so user must acknowledge with 'Y' or 'N'
#                           avoides accidental acknowledgement
#                           also added more locking status'
#
#**************************************************************************
#@#####################################################################
#@ When : Version 3.40 9  -  Fri Apr 10 10:53:10 PDT 1992
#@ Log # : J 766
#@ What  : Include check for invalid table or database permissions
#@       : in return status
#@ Why   : More comprehensive error recovery
#@ Who   : shaunp
#@######################################################################
#@#####################################################################
#@ When : Version 3.40 8  -  Tue Mar 17 09:07:48 PST 1992
#@ Log # : 
#@ What  : Store sqlca.sqlerrd[2] code before rollback work
#@ Why   : The value is cleared by the rollback work before we get to it
#@ Who   : jeffp
#@######################################################################
#@#####################################################################
#@ When : Version 3.40 7  -  Wed Mar 11 07:07:31 PST 1992
#@ Log # : PR 585
#@ What  : Include ISAM errors 107,113 & 144 as locked record status
#@         Redesgned the display window to be more meaningfull 
#@ Why   : Indexed reads failing on locked rows
#@ Who   : shaunp
#@######################################################################
#@#####################################################################
#@ When : Version 3.36 2  -  Tue Aug 06 10:42:44 PDT 1991
#@ Log # : 
#@ What  : pass status to error_recover
#@ Why   : Bug in Informix Ver 4. Handles status in external modules
#@ What  : add -289 (already an exclusive lock)
#@ Who   : duncan
#@######################################################################



database maindb
   
function error_recover(message1, save_status)
   	define 	ans char(1),
      		message1 char(40),
      		save_status integer,
      		save_sqlerrd integer,
      		err_display,
      		error_message char(55)
   
   	let save_sqlerrd = sqlca.sqlerrd[2] 
   	whenever error continue
      	rollback work
   	whenever error stop
   	case
      	when save_sqlerrd = -107 {record is locked}
        or save_sqlerrd = -113 {the file is locked}
        or save_sqlerrd = -115 {cannot create lock file}
        or save_sqlerrd = -134 {no more locks}
        or save_sqlerrd = -143 {deadlock detected}
        or save_sqlerrd = -144 {key value locked}
        or save_sqlerrd = -154 {deadlock timeout expired - possible deadlock}
        or save_status = -78  {deadlock situation detected/avoided}
        or save_status = -79  {no record locks available}
        or save_status = -233 {record loced by another user}
        or save_status = -250 {cannot read record from file for update}
        or save_status = -263 {cannot lock row for update}
        or save_status = -288 {table not locked by current user}
        or save_status = -289 {cannot lock table in requested mode}
        or save_status = -291 {cannot change lock mode of table}
        or save_status = -327 {Cannot unlock table (%s) within a transaction.}
        or save_status = -378 {Record currently locked by another user.}
        or save_status = -503 {Too many tables locked.}
        or save_status = -504 {Cannot lock a view.}
        or save_status = -521 {Cannot lock system catalog (%s).}
        or save_status = -563 {Cannot acquire exclusive lock for db conversion}
        or save_status = -621 {Unable to update new lock level.}
        or save_status = -3011 {A table is locked -- no reading or writing}
        or save_status = -3460 {This row has been locked by another user}
         display ascii 07
         open window lock1 at 12,12 with 3 rows, 52 columns
            attribute (border)
         options prompt line 2
         let error_message = err_get(save_status)
         display " Key Y or N and <Enter> to continue" at 1,1
         let err_display = save_status using "<<<<<<"," ",
                           error_message[1,45]
         display err_display at 3,2 attribute(bold)
         while(true)
             prompt " Locking error has occurred - Try again? (y/n)"    
                    for ans
             if (ans not matches "[YyNn]") or (ans is null) then
                 error "Enter Y or N !!!"
                 continue while
             end if
             exit while
         end while
         close window lock1
      when save_status = -104
        or save_sqlerrd = -104
         display ascii 07
         open window lock1 at 12,12 with 1 rows, 52 columns
            attribute (border, reverse)
         while(true)
             prompt " Too many files open under UNIX - Try again? (y/n) "    
                      for ans
             if (ans not matches "[YyNn]") or (ans is null) then
                 error "Enter Y or N !!!"
                 continue while
             end if
             exit while
         end while
         close window lock1
      otherwise
         let error_message = err_get(save_status)
         open window bad1 at 2,4 with 11 rows, 74 columns
            attribute (border, reverse, prompt line last)
         display "SQL Error Report" at 2,26
         display "Status Code: ", save_status,"  ",error_message at 4,4
         display "Problem location : ", message1 at 6,4
         display "Isam error / Serial value : ", save_sqlerrd 
            using "-------" at 7,4
         display "You will be returned to the menu. Please Check",
                 " error before continuing" at 9,4
         display "transaction. The latest work has not been added",
                 " to the database." at 10,4
         open window cntd at 13,28 with 1 rows, 26 columns
            attribute(border)
         while(true)
             prompt "Enter 'Y' to Acknowledge "
                for ans
             if (ans not matches "[Yy]") or (ans is null) then
                 error "Enter Y to continue !!!"
                 continue while
             end if
             exit while
         end while
         close window cntd
         close window bad1
         let ans = "N"     
   	end case
   	let ans = upshift(ans)
   	let int_flag = false
   	let quit_flag = false
   	return (ans)
end function
