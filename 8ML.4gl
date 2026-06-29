database maindb
globals
   define
      cmpy like company.cmpy_code,
      whom like maxuser.sign_on_code,
      secu_level like maxuser.secu_level,
      zone like maxuser.zone_code,
      cost like maxuser.cost_center,
      pr_glparms record like glparms.*,
      pr_recsumhead21 record like sisdb:recsumhead21_mpgs.*,
      pr_recsumdtl21 record like sisdb:recsumdtl21_mpgs.*,
      pr_period record like period.*,
      pr_maxuser record like maxuser.*,
      bal_rec record
         tran_type_ind like batchdetl.tran_type_ind,
         acct_code like batchdetl.acct_code,
         desc_text like batchdetl.desc_text
      end record,
      pa_period array[300] of record
         year_num smallint,
         period_num smallint,
         post_req char(1)                   
      end record,
      doit char(1),
      pr_current record
         tran_type_ind like batchdetl.tran_type_ind,
         jour_code char(2),
         jour_num  integer,
         ref_num   integer,
         base_debit_amt money(14,2),
         base_credit_amt money(14,2),
         currency_code char(3)
      end record,
   	pr_posttemp  record
          analysis_text char(18),
	  ref_num 	integer,
	  ref_text	char(10),
	  post_acct_code char(18),
	  desc_text	char(40),
	  debit_amt	money(14,2),
	  credit_amt	money(14,2),
	  base_debit_amt money(14,2),
	  base_credit_amt money(14,2),
	  currency_code	char(3),
	  conv_qty	float,
	  tran_date	date,
	  stats_qty	decimal(15,3),
	  pay_acct_code	char(18)
	end record,
      sel_text, where_text, sel_stmt char(900),
      rpt_wid char(3),
      pr_output char(60),
      try_again char(1),
      err_message char(80),

      proceed_flag char(1),
      fisc_year, i, scrn, idx, per_post, tempper smallint

end globals

main
   call security("8ML") returning cmpy, whom
   call itmhead("8ML","Posting to GL-MPGS ") 
   defer interrupt
   defer quit
   open window w8B03 at 6,13 with form "8B03" 
     attribute(border, cyan, message line 2)
   let int_flag = 0
   let quit_flag = 0
   
   select * into pr_glparms.*
   from glparms where cmpy_code = cmpy and
   key_code = "1"

   if status = 100 then
      error " GL Parameters missing "
      sleep 10
      exit program
   end if

   let rpt_wid = "132"

   call get_info()
end main


function get_info()

   message "Enter selection - ESC to search"
   attribute (yellow)
   
   construct by name where_text on year_num,
                                   period_num
   
   let sel_text = "select unique year_num,period_num ",
                  "from period ",
                  "where cmpy_code = \"",cmpy,"\" ",
                  "and ", where_text clipped,
                  "order by year_num, period_num "
   
   if int_flag or quit_flag then
      exit program
   end if

   prepare q_period from sel_text
   declare c_period cursor for q_period  
   
   let idx = 0
   foreach c_period into pr_period.year_num, pr_period.period_num
      let idx = idx + 1
      let pa_period[idx].year_num = pr_period.year_num
      let pa_period[idx].post_req = " "                 
      let pa_period[idx].period_num = pr_period.period_num
      if idx = 300 then
            message " Only first 300 selected "
               attribute(yellow)
            sleep 4
         exit foreach
      end if
   end foreach
   call set_count (idx)
   
   message ""
   message "Press RETURN on line to post, F10 to check "
      attribute (yellow)
   
   options insert key F36
   options delete key F36
   input array pa_period without defaults from sr_period.*
      before row
         let idx = arr_curr()
         let scrn = scr_line()
         
         if arr_curr() > arr_count() then
            error "No more rows in the direction you are going"
         end if
      
      on key (F10)

         for i=1 to arr_count()
            
            let pa_period[i].post_req = "N"
            declare post_check cursor for
               select unique period_num
                  into per_post     
                  from sisdb:recsumhead21_mpgs a
                  where a.cmpy_code = cmpy
		    and a.period_num = pa_period[i].period_num
                    and a.year_num = pa_period[i].year_num
                    and a.post_flag = "N"

            foreach post_check
               let pa_period[i].post_req = "Y"
               exit foreach
            end foreach
            if i <= 12 then
               display pa_period[i].* to sr_period[i].*
            end if
         end for
         
      before field period_num
	case
       when pa_period[idx].post_req = "Y"
          let tempper = pa_period[idx].period_num
          let fisc_year = pa_period[idx].year_num
     	  call create_temp()
      	  call posting_gl()
       when pa_period[idx].post_req = "N"
     	  error "Not Needed to be posted"
       when pa_period[idx].post_req is null
	  error "Press F10 first"
	end case
      next field year_num
      
   end input
   # options insert key F1
   # options delete key F2
   if int_flag or quit_flag then
      let quit_flag = false 
      let int_flag = false 
   end if
end function 
   
function create_temp()
   create temp table posttemp
   (
   analysis_text                char(18),
   ref_num                      integer,
   ref_text                     char(10),
   post_acct_code               char(18),
   desc_text                    char(40),
   debit_amt                    money(14,2),
   credit_amt                   money(14,2),
   base_debit_amt               money(14,2),
   base_credit_amt              money(14,2),
   currency_code                char(3),
   conv_qty                     float,
   tran_date                    date,
   stats_qty                    decimal(15,3),
   pay_acct_code                char(18) )
end function


function posting_gl()
   call upd_rms(cmpy, whom, pr_maxuser.security_ind,
                rpt_wid, "8M3", "Stud-CC-MPGS: Posting To GL Report")
   returning pr_output
   
   begin work
   set lock mode to wait

   start report bdt_list to pr_output

   let err_message = "Update Parameter file"

   update glparms set (last_post_date) = (today)
   where cmpy_code = cmpy and key_code = "1"
	
   call read_dist()
   #finish report bdt_list

   prompt "Posting complete - RETURN - accept, CTRL-C - Abort"
       for char doit

   close window wprompt

   if int_flag or quit_flag then
         rollback work
   else
      commit work
      run "fglgo URS"
   end if
end function


function read_dist()
define	a_cr, a_tr, a_dr	decimal(12,2),
	a_hr,
	a_cnt			integer


   declare cur1 scroll cursor for
      select unique a.* 
         from sisdb:recsumhead21_mpgs a
         where a.cmpy_code = cmpy
	   and a.year_num = fisc_year
           and a.period_num = tempper
           and a.post_flag = "N"
	   and a.jour_code is null
	   and a.rec_type in ("P") # 
	   #and a.tran_ref = "110728B21:12:03DCR-01"  #Ujang
      #for update

      let a_tr = 0 
      let a_dr = 0 
      let a_cr = 0 
      let a_hr = 0

   foreach cur1 into pr_recsumhead21.*

      let pr_posttemp.analysis_text =  ""   
      let pr_posttemp.ref_num  = "" 

      let a_hr = a_hr + 1

      declare a_recsumdtl21_ptr scroll cursor for
      select strd.* 
      from sisdb:recsumdtl21_mpgs strd
      where strd.cmpy_code = cmpy
      and strd.kmpid = pr_recsumhead21.kmpid
      and strd.tran_ref = pr_recsumhead21.tran_ref
      and strd.jour_code is null

      foreach a_recsumdtl21_ptr into pr_recsumdtl21.*

        let pr_posttemp.desc_text = null
        let pr_posttemp.analysis_text = pr_recsumdtl21.bil_no

        select a.desc_text 
	into pr_posttemp.desc_text
        from   coa a
	where  a.cmpy_code=cmpy
        and    a.acct_code=pr_recsumdtl21.acct_code

	if pr_recsumdtl21.debit_amt is null
	  then let pr_recsumdtl21.debit_amt = 0 
	end if 

	if pr_recsumdtl21.credit_amt is null
	  then let pr_recsumdtl21.credit_amt = 0 
	end if 

	let a_dr = a_dr + pr_recsumdtl21.debit_amt
	let a_cr = a_cr + pr_recsumdtl21.credit_amt
	let a_cnt = a_cnt + 1

        insert into posttemp values
               (pr_posttemp.analysis_text,
                pr_posttemp.ref_num,
	        pr_recsumdtl21.tran_ref,
                pr_recsumdtl21.acct_code,
                pr_posttemp.desc_text,
                pr_recsumdtl21.debit_amt,
                pr_recsumdtl21.credit_amt,
                pr_recsumdtl21.debit_amt,
                pr_recsumdtl21.credit_amt,
                "RM",
	        1,
                pr_recsumhead21.tran_date,
                null,
                "00-00000-0000")
     end foreach
  
   end foreach


   call create_gl_batches()
   call update_recsumhead21() 

end function
   

function create_gl_batches()

define	ans	char(1)
 
  #unload to "posttemp1.unl" select * from posttemp

  display "" at 1,2
  open window wprompt at 8,07
       with 4 rows, 60 columns
       attribute (border,reverse,prompt line last)
  display "   Posting to GL ......... " at 1,2
  let pr_current.currency_code = "RM"
  let pr_current.jour_code = "PP"
  let pr_current.tran_type_ind = "PP"
  let bal_rec.desc_text = "ADJUSTMENT"
  let bal_rec.tran_type_ind = "AD"
  let bal_rec.acct_code="00-00000-0000"
  let sel_stmt = "select \"", pr_current.tran_type_ind clipped,"\",",
		     "posttemp.analysis_text, ",
		     "posttemp.ref_num, ",
		     "posttemp.ref_text, ",
		     "posttemp.post_acct_code, ",
		     "posttemp.desc_text, ",
		     "posttemp.debit_amt, ",
		     "posttemp.credit_amt, ",
		     "posttemp.base_debit_amt, ",
		     "posttemp.base_credit_amt, ",
		     "posttemp.currency_code, ",
		     "posttemp.conv_qty, ",
		     "posttemp.tran_date, ",
		     "posttemp.stats_qty ",
		     "from posttemp"
   
   let pr_current.jour_num = jourintf(sel_stmt,
        	                      cmpy,
        			      "PP",
        			       bal_rec.*,
        			       tempper,
        			       fisc_year,
        			       pr_current.jour_code,
                                       "C",
                                       pr_current.currency_code,
        			       pr_output)

   if pr_current.jour_num <= 0 then
      display "Posting Rejected: Debit/Credit not tally" at 3,2
      rollback work
      finish report bdt_list
      prompt "Press RETURN to continue ..." for char ans
   else
      display "    Batch   : ", pr_current.jour_code," : ",
                                pr_current.jour_num at 3,5
   end if

   prompt "Press RETURN to continue ..." for char ans
end function



function update_recsumhead21()

   declare cur3 cursor for
      select * into pr_recsumhead21.*
      from sisdb:recsumhead21_mpgs  a
      where a.cmpy_code = cmpy
	and a.year_num = fisc_year
        and a.period_num = tempper
        and a.post_flag = "N"
   for update

   foreach cur3
     update sisdb:recsumdtl21_mpgs
     set    sisdb:recsumdtl21_mpgs.jour_code = pr_current.jour_code,
	    sisdb:recsumdtl21_mpgs.jour_num  = pr_current.jour_num
     where  sisdb:recsumdtl21_mpgs.cmpy_code = cmpy
     and    sisdb:recsumdtl21_mpgs.tran_ref = pr_recsumhead21.tran_ref 
     and    sisdb:recsumdtl21_mpgs.jour_code is null
      
     update sisdb:recsumhead21_mpgs
     set    sisdb:recsumhead21_mpgs.post_flag = "Y",
            sisdb:recsumhead21_mpgs.jour_code = pr_current.jour_code,
            sisdb:recsumhead21_mpgs.jour_num = pr_current.jour_num,
	    sisdb:recsumhead21_mpgs.jour_date = today
     where  current of cur3 

   end foreach
end function

