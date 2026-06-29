#@#####################################################################
#@ When : Version 3.46 3  -  Fri Jul 17 13:01:40 PDT 1992
#@ Log # : J 163a
#@ What  : Include Maximise Message handling function
#@ Who   : shaunp
#@#####################################################################
#@ When : Version 3.40 5  -  Thu Feb 13 10:59:55 PST 1992
#@ What  : Allow for passwords that have a single space
#@ Why   : So that existing entries is menus are excluded
#@ Who   : jeffp
#@#####################################################################
#@ When : Version 3.40 3  -  Thu Feb 06 14:59:26 PST 1992
#@ Log # : JOB 121
#@ What  : Implement a menu level password security facility
#@ Why   : Increase Max functionality
#@ Who   : shaunp
#@#####################################################################
#@ When : Version 3.24 01  -  Fri May 31 11:00:27 est 1991
#@ What  : Cater for isam -107 locked row and sqlcode -246
#@       : by adding "set isolation level to dirty read
#@ Why   : This problem occurs in online sites only.
#@       : The isolation level of SE and OLNINE are different
#@       : The default for SE is dirty read          
#@       : The default for ONLINE is committed read
#@ Who   : duncan
########################################################################
#                                                                      #
#                         MAXIMISE FINANCIALS                          #
#                                                                      #
#       Copyright 1991 - Maximise Software International Limited       #
#                                                                      #
########################################################################
#      'secufunc.4gl'
#          This function is included in the make of every MAXIMISE
#          program. It contains system wide function calls.
#
database maindb
globals
   define
      glob_maxuser record like maindb:maxuser.*
end globals
 
function security(prog) 
   define
      #cmpy like company.cmpy_code,
      cmpy char(4),
      whom like maxuser.sign_on_code,
      zone like zone.zone_code,
      pr_menu3 record like menu3.*,
      pr_temp_password like maxuser.password_text,
      cmd1 char(1),
      cmd2 char(1),
      cmd3 char(1),
      prog char(3),
      help_file char(40),
      cnt smallint
      
   select 1
      into cnt
      from systables
     where tabname = "syslog"
       and tabtype = "L"
   if status = notfound then
                         #     must be an online or turbo site.
                         #     if it has a log then it is the
                         #     Standard Engine and the
                         #     following stmt causes a fatal error.
     set isolation to dirty read
   end if
   {let help_file = "../mans/",prog,".ex"
   options help file help_file,
      help key F5 
} -- jep 27/8/2003
   call startlog("maxlog")
   select *
      into glob_maxuser.*
      from maxuser
      where sign_on_code = user
   if status = notfound then
      error " User not found - see system administrator"
      sleep 10
      exit program
   else
      let cmpy = glob_maxuser.cmpy_code
      let whom = glob_maxuser.sign_on_code
   end if
   let cmd1 = prog[1,1]
   let cmd2 = prog[2,2]
   let cmd3 = prog[3,3]
   select menu3.*
      into pr_menu3.*
      from menu3
     where menu1_code = cmd1
       and menu2_code = cmd2
       and menu3_code = cmd3
       #and security_ind <= glob_maxuser.security_ind
   if status = notfound then
      select count(*)
         into cnt        
         from menu3
        where run_text[1,3] = prog
          #and security_ind <= glob_maxuser.security_ind
      if cnt = 0 then
         error " Program not found or Inadequate Security"
         sleep 5
         exit program
      end if
   end if
   let pr_menu3.password_text = pr_menu3.password_text clipped
   if pr_menu3.password_text is null
   or pr_menu3.password_text = " " then
      #return cmpy,zone, whom
      return cmpy, whom
   end if
   open window U129 at 10,15 with form "U129"
      attribute(white, border, message line first)
   display pr_menu3.name_text
        to name_text
      attribute (white)
   options input attribute (invisible)
   for cnt = 1 to 3
      input pr_temp_password from maxuser.password_text
      let int_flag = false
      let quit_flag = false
      if pr_temp_password = pr_menu3.password_text then
         close window U129
         options input attribute (normal)
         #return cmpy,zone, whom
         return cmpy, whom
      else
         message "Incorrect Password - Try Again"
            attribute(red)
      end if
   end for
   options input attribute (white)
   close window U129
   error "Password Invalid - No Entry to ",pr_menu3.name_text
   exit program
end function


function maxmsg(pr_source_ind, pr_msg_num, pr_ex_text)
   define
      pr_source_ind like maxmsg.source_ind,
      pr_msg_num like maxmsg.msg_num,
      pr_ex_text char(60),
      pr_maxmsg record like maxmsg.*,
      line1 like maxmsg.msg1_text,
      line2 char(80),
      line3 like maxmsg.msg1_text,
      ans char(1),
      l_1, l_2, l_3, l_win, x, y smallint

################### Temporary Code Until this function is a goer
####
   let pr_maxmsg.msg_ind = "7"
#### It is imperative that msg_num #1 be "Any Key to Continue" 
################### Remove All Code Between the these lines
#  select maxmsg.*
#     into pr_maxmsg.*
#     from maxmsg
#     where source_ind = pr_source_ind
#       and msg_num = pr_msg_num
#       and language_code = glob_maxuser.language_code
#  if status = notfound then
#     return ""
#  end if
#  options prompt line 1
#  let pr_ex_text = pr_ex_text clipped
   let line1 = pr_maxmsg.msg1_text clipped
   let line2 = pr_maxmsg.msg2_text clipped," ",pr_ex_text clipped
   if length(line2) > 60 then
      let line2 = pr_maxmsg.msg2_text clipped
   end if
   case pr_maxmsg.msg_ind
      when "1"
         display line1 at 1,2
            attribute(yellow)
         display line2 at 2,2
            attribute(yellow)
      when "2"
         display line1 at 1,2
            attribute(yellow)
         display line2 at 2,2
            attribute(yellow)
         sleep 3
      when "3"
         display line2 at 2,2
            attribute(yellow)
         prompt line1 attribute(yellow)
            for char ans
      when "4"
         display line2 at 2,2
            attribute(yellow)
         prompt line1 attribute(yellow)
            for char ans
      when "5"
      when "6"
      when "7"
###########
########### This select will return the 'Any Key to Continue' message
#        select msg1_text
#           into line3
#           from maxmsg
#           where 
         let line3 = "Any key to Continue"
########### when the function is fully implemented
###########
         let y = 0
         let l_1 = length(line1 clipped)
         let l_2 = length(line2 clipped)
         let l_3 = length(line3 clipped)
         if l_1 > 0 then
            let y = y + 1
         end if
         if l_2 > 0 then
            let y = y + 1
         end if
         if l_3 > 0 then
            let y = y + 1
         end if
         if l_1 > l_2 then
            if l_1 > l_3 then
               let l_win = l_1 + 1
            else 
               let l_win = l_3 + 1
            end if
         else 
            if l_2 > l_3 then
               let l_win = l_2 + 1
            else 
               let l_win = l_3 + 1
            end if
         end if
         let x = 77 - l_win
         open window maxmsg at 3,x with y rows,l_win columns
            attribute(border,prompt line last)
         if l_1 > 0 then
            display line1 at 1,2
               attribute(yellow)
         end if
         if l_2 > 0 then
            display line2 at 2,2
               attribute(yellow)
         end if
         prompt line3 attribute(yellow)
            for char ans
         close window maxmsg
      when "8"
         let y = 0
         let l_1 = length(line1 clipped)
         let l_2 = length(line2 clipped)
         if l_1 > 0 then
            let y = y + 1
         end if
         if l_2 > 0 then
            let y = y + 1
         end if
         if l_1 > l_2 then
            let l_win = l_1 + 1
         else 
            let l_win = l_2 + 1
         end if
         let x = 77 - l_win
         open window maxmsg at 3,x with y rows,l_win columns
            attribute(border,prompt line last)
         if l_2 > 0 then
            display line2 at 2,2
               attribute(yellow)
         end if
         prompt line1 attribute(yellow)
            for char ans
         close window maxmsg
      when "9"
         error line1
   end case
   let int_flag = false
   let quit_flag = false
   return ""
end function

function itm_security(cmpy,whom)

	define
        cmpy  char(4),
		whom like maindb:maxuser.sign_on_code,
		pr_maxuser record like maindb:maxuser.*

	select secu_level,
          zone_code,
          cost_center
	into pr_maxuser.secu_level,
         pr_maxuser.zone_code,
         pr_maxuser.cost_center
	from maindb:maxuser where cmpy_code = cmpy and
			   sign_on_code = whom

	return
		pr_maxuser.secu_level,
		pr_maxuser.zone_code,
		pr_maxuser.cost_center

end function
