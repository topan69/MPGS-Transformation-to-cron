#@#####################################################################
#@ When : Version 3.48 01  -  Wed Jul 29 13:47:40 PDT 1992
#@ Log # : J 166
#@ What  : Increase size of report name to 60 chars
#@ Why   : New URS allows this Many
#@ Who   : shaunp
#@#####################################################################
#@ When : Version 3.40 3  -  Thu Feb 06 14:59:26 PST 1992
#@ Log # : P478
#@ What  : changed so that when the next report number reaches 99999
#@       : it is reset to 1
#@ Why   : if the next report number reaches 10000 then no reports
#@       : can be run and a report labelled "99.****" is created.
#@       : If this report is deleted then ALL reports in the reports
#@       : directory are also deleted.
#@ Who   : marion
#@#####################################################################
#@ When : Version 3.38 4  -  Fri Jan 10 17:51:43 PST 1992
#@ Log # : P298
#@ What  : Change default on Invoice and Order hold from "N" to "Y" when no RMS
#@       : information is found
#@ Why   : This is what is wanted
#@ Who   : sam
#@######################################################################
#@ When  : Version 3.35 01  -  Mon Jul 22 10:30:36 est 1991
#@ What  : change definition of sec_lvl from char(1) to dec(1)
#@ Why   : odd results at some sites cos of parameter/argument mismatch
#@ Who   : duncan
########################################################################
#                                                                      #
#                         MAXIMISE FINANCIALS                          #
#                                                                      #
#       Copyright 1991 - Maximise Software International Limited       #
#                                                                      #
########################################################################
#
database maindb

function upd_rms(cmpy,
                 whom,
                 pr_security_ind,
                 pr_report_width_num,
                 pr_report_pgm_text,
                 pr_report_text)
   define
      cmpy like company.cmpy_code,
      whom like maxuser.sign_on_code,
      pr_security_ind like rmsreps.security_ind,
      pr_report_width_num like rmsreps.report_width_num,
      pr_report_pgm_text like rmsreps.report_pgm_text,
      pr_report_text like rmsreps.report_text,
      pr_rms record like rmsreps.*,
      pr_output char(65),
      nxtrep integer,
      t_rowid integer,
      t_rms record like rmsreps.*

      begin work
      declare c1_rmsreps cursor for
         select next_report_num
            from rmsparm
            where cmpy_code = cmpy
         for update
      open c1_rmsreps
      fetch c1_rmsreps into nxtrep
      if status = notfound then
         let nxtrep = 1
         insert into rmsparm (cmpy_code ,
                             order_hold_flag ,
                             order_print_text ,
                             inv_hold_flag ,
                             inv_print_text ,
                             inv_print_qty ,
                             next_report_num)
                     values (cmpy,
                             "Y",
                             " ",
                             "Y",
                             " ",
                             1,
                             2)
      else
         if nxtrep >= 99999 then
            update rmsparm
               set next_report_num = 1
               where current of c1_rmsreps
         else
            update rmsparm
               set next_report_num = nxtrep + 1
                where current of c1_rmsreps
         end if
      end if
   commit work
   let pr_rms.cmpy_code = cmpy
   let pr_rms.report_code = nxtrep
   let pr_rms.report_text = pr_report_text
   let pr_rms.entry_code = whom
   let pr_rms.status_text = "To be Printed"
   let pr_rms.security_ind = pr_security_ind
   let pr_rms.report_date = today
   let pr_rms.report_pgm_text = pr_report_pgm_text
   let pr_rms.report_time = time
   let pr_rms.report_width_num = pr_report_width_num

   select rowid, * into t_rowid,t_rms.* from rmsreps
   where cmpy_code=cmpy and report_code=nxtrep
   if status=notfound then
      insert into rmsreps values(pr_rms.*)
   else
      update rmsreps set * = pr_rms.* where rowid=t_rowid
   end if
   let pr_output = "../reports/" clipped,cmpy clipped,
                   ".",pr_rms.report_code clipped using "<<<<<<<<<<"
   return pr_output
end function


function reports(cmpy,
                 whom,
                 pr_report_text)
   define
      cmpy like company.cmpy_code,
      whom like maxuser.sign_on_code,
      pr_report_width_num like rmsreps.report_width_num,
      pr_report_pgm_text like rmsreps.report_pgm_text,
      pr_report_text like rmsreps.report_text,
      pr_rmsreps record like rmsreps.*,
      pr_output char(65),
      i smallint

   select security_ind
      into pr_rmsreps.security_ind
      from maxuser
      where cmpy_code = cmpy
        and sign_on_code = whom
   begin work
      declare c2_rmsreps cursor for
         select next_report_num
            from rmsparm
            where cmpy_code = cmpy
         for update
      open c2_rmsreps
      fetch c2_rmsreps into pr_rmsreps.report_code
      if status = notfound then
         let pr_rmsreps.report_code = 1
         insert into rmsparm (cmpy_code ,
                             order_hold_flag ,
                             order_print_text ,
                             inv_hold_flag ,
                             inv_print_text ,
                             inv_print_qty ,
                             next_report_num)
                     values (cmpy,
                             "Y",
                             " ",
                             "Y",
                             " ",
                             1,
                             2)
      else
         if pr_rmsreps.report_code = 99999 then
            update rmsparm
               set next_report_num = 1
               where current of c2_rmsreps
         else
            update rmsparm
               set next_report_num = pr_rmsreps.report_code + 1
                where current of c2_rmsreps
         end if
      end if
   commit work
   let pr_rmsreps.cmpy_code = cmpy
   let pr_rmsreps.entry_code = whom
   let pr_rmsreps.report_text = pr_report_text
   let pr_rmsreps.status_text = "To be Printed"
   let pr_rmsreps.report_date = today
   let pr_rmsreps.report_pgm_text = arg_val(0)
   let i = length(pr_rmsreps.report_pgm_text)
   if pr_rmsreps.report_pgm_text[i-3,i] = ".4gi" then
      let pr_rmsreps.report_pgm_text = pr_rmsreps.report_pgm_text[1,i-4] 
   end if
   let pr_rmsreps.report_time = time
   insert into rmsreps values(pr_rmsreps.*)
   let pr_output = "../reports/" clipped,cmpy clipped,
                   ".",pr_rmsreps.report_code clipped using "<<<<<<<<<<"
   return pr_output
end function


function upd_reports(pr_report_code,
                     pr_page_num,
                     pr_report_width_num,
                     pr_page_length_num)
   define
      pr_report_code char(25),
      pr_page_num like rmsreps.page_num,
      pr_report_width_num like rmsreps.report_width_num,
      pr_page_length_num like rmsreps.page_length_num,
      pr_rmsreps record like rmsreps.*

   let pr_rmsreps.report_code = pr_report_code[15,22] clipped
   update rmsreps
      set page_num = pr_page_num,
          report_width_num = pr_report_width_num,
          page_length_num = pr_page_length_num
      where report_code = pr_rmsreps.report_code
end function
