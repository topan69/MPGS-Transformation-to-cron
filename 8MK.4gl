
database sisdb
define 	g_bilhead	record like bilhead.*,
	g_bildtl	record like bildtl.*,
	g_rechead	record like rechead.*,
	g_ftpfiledetail2_mpgs record like ftpfiledetail2_mpgs.*,
	g_feestype 	record like feestype.*,
	g_feestypedetl 	record like feestypedetl.*,
	g_feestypenew 	record like feestypenew.*,
	g_bankinfo 	record like bankinfo.*,
	g_gst_parms 	record like maindb:gst_parms.*,

	g_recsumdtl	record like recsumdtl21_mpgs.*,
	g_recsumhead	record like recsumhead21_mpgs.*,

	date_from,
	date_to			date,
	cmpy       		char(4),
	whom			char(8)
main

  database maindb

  call itmhead("8MK"," Proses Terimaan - MPGS")
  call security("8MK") returning cmpy, whom

  open window w8H0A at 6,3 with form "8H0L"
  attribute (border, message line first)

  MENU "Laporan  "
  	command "Run Report" "Selection Criteria and Print Report"
  	   if f_input_tarikh() then					 
	      display "Completed ..." at 3,2
  	      next option "Print"
           end if
      	command "Print" "Print or view using RMS"
           run "fglgo URS.4gi"
           next option "Exit"
      	command key(interrupt,"E","X")"Exit" "Exit to Menus"
           exit menu
  END MENU
  close window w8H0A

end main

FUNCTION f_input_tarikh()				#1000

	input by name date_from,date_to 
		without defaults

		before field date_from
  		if date_from is null 
			then LET date_from = today
		end if 

   		after field date_from
    		if date_from is null then
       			error "Tarikh Terimaan Dari mesti dimasukkan"
       			next field date_from
    		end if

   		before field date_to
    		if date_to is null 
			then LET date_to = date_from
		end if 

   		after field date_to
		if (date_to < date_from) then
			error "Tarikh hingga mesti > dari Tarikh Dari"
      			next field date_to
		end if

    		if date_to is null then
       			error "Tarikh Hingga mesti dimasukkan"
       			next field date_to
    		end if
	end input
	
	if int_flag then
		LET int_flag =  FALSE
		return
	end if
  
	display "Processing ..." at 3,2
  	call create_table()
  	call get_record()

  	return true 

end function


function get_record()
define	d_flag	smallint,

	p_cnt  smallint,
	p_bil_no like bilhead.bil_no,

	l_tot_SA,
	l_tot_AS,
	l_tot_AA decimal(10,2),

	p_caj, 
	p_gst	decimal(12,2),

	pr_output char(70),
	l_cmpyasal like rujacctdcr.cmpyasal,
	l_pusatkos like rujacctdcr.pusatkos,
	l_cmpy_new like bilhead.cmpy_new,
	l_c3	char(1),
	l_cmpy2 char(2),
	l_jns_pengajian like rujprgkos.jns_pengajian,
	l_pusat_kos like rujprgkos.pusat_kos,

	g_ujrecsumdtl2 	record like ujt_recsumdtl2_mpgs.*,
	l_feestypenew 	record like feestypenew.*


call upd_rms(cmpy, whom, "1", 132,"8MK", "Laporan Pecahan Akaun (8MK)")  
   	returning pr_output

database sisdb

start report laporan to pr_output 

declare c1_selbil_ptr cursor for
select c.*, b.*, a.*
from ccrecinfo_mpgs a1, ftpfiledetail2_mpgs a, rechead b, bilhead c         
where a1.bil_no = a.bil_no
and a.bil_no = b.bil_no                           
and b.bil_no = c.bil_no                             #06/03/15
and a1.bil_date between date_from and date_to
#and b.rec_status in ("G","V")
#and a1.bil_no = "2023872176014"
and b.rec_status in ("M")   #M---->N
and b.reg_bk_code = "RHB8155" #

order by a.bil_no

#begin work 

select *
into g_gst_parms.*
from maindb:gst_parms
where cmpy_code = "SA"

let l_jns_pengajian = "S"

FOREACH c1_selbil_ptr into g_bilhead.*,
			   g_rechead.*,
			   g_ftpfiledetail2_mpgs.*

	declare c1_bildtl_ptr cursor for
	select bildtl.*, feestypenew.*
	from bildtl, feestypenew
	where bildtl.cmpy_code = g_bilhead.cmpy_code 
	and bildtl.bil_no = g_bilhead.bil_no
	and bildtl.cmpy_code = feestypenew.cmpy_code
	and bildtl.fee_code = feestypenew.fee_code

	let g_recsumdtl.cmpy_code = g_bilhead.cmpy_code 
	let g_recsumdtl.kmpid = g_bilhead.cmpy_new
	let g_recsumdtl.cost_center = g_bilhead.cost_center
	let g_recsumdtl.jour_code  = ""
	let g_recsumdtl.jour_num   = ""
	#let g_recsumdtl.tran_ref  
	let g_recsumdtl.tran_date  = g_rechead.receipt_date 
	let g_recsumdtl.year_num   = year(g_rechead.receipt_date)
	let g_recsumdtl.period_num = month(g_rechead.receipt_date)

	let g_recsumdtl.bil_no = g_bilhead.bil_no

### Insert Bank Debit  (B)

	let g_recsumdtl.cmpy_code = "SA"

	select *
	into g_bankinfo.*
	from bankinfo 
	where bk_code = "RHB8155" 

	select desc_text
	into g_recsumdtl.desc_text 
	from maindb:coa
	where cmpy_code = g_recsumdtl.cmpy_code
	and acct_code = g_bankinfo.gl_acct_code 

	let g_recsumdtl.acct_code = g_bankinfo.gl_acct_code
	let g_recsumdtl.credit_amt = 0
	let g_recsumdtl.debit_amt = g_ftpfiledetail2_mpgs.amn_sebenar


	insert into uj_recsumdtl2 values (g_recsumdtl.*) 

### Insert Bank Debit (E)
{

### Insert Caj Bank Debit - GST  (B)
	if g_rechead.receipt_date >= g_gst_parms.gst_start_date
	  then 
	       	#let g_recsumdtl.acct_code = "01-93144-0124001-1"
	       	let g_recsumdtl.acct_code = "01-52902-0124001-1"

	       	call split_gst(g_ftpfiledetail2_mpgs.amn_asal, 
		       g_ftpfiledetail2_mpgs.discount)
			returning p_caj, p_gst

		select desc_text
		into g_recsumdtl.desc_text 
		from maindb:coa
		where cmpy_code = g_recsumdtl.cmpy_code
		and acct_code = g_recsumdtl.acct_code 

		let g_recsumdtl.credit_amt = 0
		#let g_recsumdtl.debit_amt = g_ftpfiledetail2_mpgs.discount
		let g_recsumdtl.debit_amt = p_gst
		let g_ftpfiledetail2_mpgs.discount = p_caj

		insert into uj_recsumdtl2 values (g_recsumdtl.*) 
	 end if

### Insert Bank Debit  - GST (E)

### Insert Caj Bank Debit  (B)

	let g_recsumdtl.acct_code = "01-52902-0124001-1"

	select desc_text
	into g_recsumdtl.desc_text 
	from maindb:coa
	where cmpy_code = g_recsumdtl.cmpy_code
	and acct_code = g_recsumdtl.acct_code 

	let g_recsumdtl.credit_amt = 0
	let g_recsumdtl.debit_amt = g_ftpfiledetail2_mpgs.discount

	insert into uj_recsumdtl2 values (g_recsumdtl.*) 

### Insert Bank Debit (E)

### Recharging Caj Bank (B)
	if g_bilhead.cmpy_code != "SA"
	  then let g_recsumdtl.cmpy_code = "SA"

	       let g_recsumdtl.acct_code = "01-52902-0124001-1"

	       select desc_text
	       into g_recsumdtl.desc_text 
	       from maindb:coa
	       where cmpy_code = g_recsumdtl.cmpy_code
	       and acct_code = g_recsumdtl.acct_code 
	
	       let g_recsumdtl.credit_amt = g_ftpfiledetail2_mpgs.discount
	       let g_recsumdtl.debit_amt = 0
	
	       insert into uj_recsumdtl2 values (g_recsumdtl.*) 

	       let g_recsumdtl.cmpy_code = g_bilhead.cmpy_code

	       let g_recsumdtl.acct_code = "02-52902-703000"

	       select desc_text
	       into g_recsumdtl.desc_text 
	       from maindb:coa
	       where cmpy_code = g_recsumdtl.cmpy_code
	       and acct_code = g_recsumdtl.acct_code 
	
	       let g_recsumdtl.credit_amt = 0
	       let g_recsumdtl.debit_amt = g_ftpfiledetail2_mpgs.discount
	
	       insert into uj_recsumdtl2 values (g_recsumdtl.*) 

	       let g_recsumdtl.cmpy_code = "SA"

	       let g_recsumdtl.acct_code = "01-96104-0124001-1"

	       select desc_text
	       into g_recsumdtl.desc_text 
	       from maindb:coa
	       where cmpy_code = g_recsumdtl.cmpy_code
	       and acct_code = g_recsumdtl.acct_code 
	
	       let g_recsumdtl.credit_amt = 0
	       let g_recsumdtl.debit_amt = g_ftpfiledetail2_mpgs.discount
	
	       insert into uj_recsumdtl2 values (g_recsumdtl.*) 

	       let g_recsumdtl.cmpy_code = g_bilhead.cmpy_code
	       let g_recsumdtl.acct_code = "02-83101-703000"

	       select desc_text
	       into g_recsumdtl.desc_text 
	       from maindb:coa
	       where cmpy_code = g_recsumdtl.cmpy_code
	       and acct_code = g_recsumdtl.acct_code 
	
	       let g_recsumdtl.credit_amt = g_ftpfiledetail2_mpgs.discount
	       let g_recsumdtl.debit_amt = 0
	
	       insert into uj_recsumdtl2 values (g_recsumdtl.*) 

	end if #g_bilhead.cmpy_code != "SA"
} # Azizi Request
### Recharging Caj Bank (E)

	if g_bilhead.cmpy_new = "B3" or  
	   g_bilhead.cmpy_new[1] = "F" or
	   g_bilhead.cmpy_new = "B7" or
	   g_bilhead.cmpy_new = "B21" or 
	   g_bilhead.cmpy_new = "B16"
	  then let g_bilhead.cmpy_new = "B" 
	end if

	select *
	from rechead a
	where a.bil_no = g_bilhead.bil_no
	and a.reg_bk_code != "RHB8155" #Dah terima bayaran other  

	if status = 100  
	  then 
		if p_bil_no IS NULL
		   then let p_bil_no = g_bilhead.bil_no 
			let p_cnt = p_cnt + 1
		   else if p_bil_no = g_bilhead.bil_no 
			  then let p_cnt = p_cnt + 1
			  else let p_bil_no = g_bilhead.bil_no 
			       let p_cnt = 1
			end if 
		end if 

		#if p_cnt >= 2
		if p_cnt > 2
		  then let g_recsumdtl.cmpy_code = "SA"
	       	       let g_recsumdtl.acct_code = "01-81109-0124001-1"
	       	       let g_recsumdtl.credit_amt = g_bilhead.bil_amt
	               let g_recsumdtl.debit_amt = 0

	       	       insert into uj_recsumdtl2 values (g_recsumdtl.*) 

		       INSERT INTO uj_bilno VALUES (g_bilhead.cmpy_code, 
							g_bilhead.bil_no)
	       	       continue foreach
		end if

	  else 
	       let g_recsumdtl.cmpy_code = "SA"
	       let g_recsumdtl.acct_code = "01-81109-0124001-1"
	       let g_recsumdtl.credit_amt = g_bilhead.bil_amt
	       let g_recsumdtl.debit_amt = 0

	       insert into uj_recsumdtl2 values (g_recsumdtl.*) 

	       INSERT INTO uj_bilno VALUES (g_bilhead.cmpy_code, 
						g_bilhead.bil_no)
	       continue foreach
	end if 

	select *
	from bilganti
	where bil_asal = g_bilhead.bil_no 

	if status = 100
	  then 
	  else 
	       let g_recsumdtl.cmpy_code = "SA"
	       let g_recsumdtl.acct_code = "01-81109-0124001-1"
	       let g_recsumdtl.credit_amt = g_bilhead.bil_amt
	       let g_recsumdtl.debit_amt = 0

	       insert into uj_recsumdtl2 values (g_recsumdtl.*) 

	       continue foreach
	end if 


	foreach c1_bildtl_ptr into g_bildtl.*, g_feestypenew.*

	  declare c1_feecode_ptr scroll cursor for
	  select *
	  from feestypedetl
	  where cmpy_code = g_bildtl.cmpy_code
	  and fee_code = g_bildtl.fee_code

	  let d_flag = false
	  let l_tot_AS = 0
	  let l_tot_AA = 0
	  let l_tot_SA = 0

	  let g_recsumdtl.cmpy_code = g_bilhead.cmpy_code 

	  FOREACH c1_feecode_ptr into g_feestypedetl.*

	    let d_flag = true

	    if g_feestypedetl.cmpy_cat = "AS"
	      then let g_recsumdtl.cmpy_code = "AA"
		   let l_tot_AS = l_tot_AS + g_feestypedetl.fee_amt
	      else 
		   if g_bilhead.cmpy_new != "B" 
		     then 
		   	  select a.cmpyasal, a.pusatkos
		   	  into l_cmpyasal , l_pusatkos
		   	  from rujacctdcr a
		   	  where a.cmpy = g_bildtl.cmpy_code
		   	  and a.kampus = g_bilhead.cmpy_new
		          and a.hasil = g_feestypedetl.cmpy_cat

			  let g_recsumdtl.cmpy_code = l_cmpyasal
		     else if g_feestypedetl.cmpy_cat = "AA" 
			   then let g_recsumdtl.cmpy_code = "AA"
			   else let g_recsumdtl.cmpy_code = g_bildtl.cmpy_code
			  end if
		   end if 
		   if g_feestypedetl.cmpy_cat = "AA"
		     then let l_tot_AA = l_tot_AA + g_feestypedetl.fee_amt
		   end if
	    end if

	    if g_feestypedetl.cmpy_cat = "SA" 
	      then if g_bilhead.cmpy_new != "B" 
		    then 
		     let l_tot_SA = l_tot_SA + g_feestypedetl.fee_amt
		     let g_recsumdtl.cmpy_code = "SA",l_cmpyasal[3,4] 
	    	     let g_recsumdtl.acct_code = 
					g_feestypedetl.fee_glacct_code[1,9],
					l_pusatkos
	            else let l_tot_SA = l_tot_SA + g_feestypedetl.fee_amt
		     let g_recsumdtl.cmpy_code = "SA"
	    	     let g_recsumdtl.acct_code = g_feestypedetl.fee_glacct_code 
		   end if 
	      else
	       let g_recsumdtl.acct_code = g_feestypedetl.fee_glacct_code
	    end if 

	    if g_bilhead.cmpy_code = "SA" and 
	  	g_bilhead.cmpy_new = "B" and
		g_recsumdtl.acct_code[1,2] = "01"
	      then 
		   let g_recsumdtl.acct_code = 
			 g_recsumdtl.acct_code[1,9],
			 g_bilhead.cost_center clipped,"-1"

		   if g_bilhead.cost_center = " "
		     then 
		   	  select a.pusat_kos  
			  into l_pusat_kos
		   	  from rujprgkos a
		   	  where a.prgid = g_bilhead.course_code
			  and a.jns_pengajian = l_jns_pengajian

		   	  let g_recsumdtl.acct_code = 
			   	g_recsumdtl.acct_code[1,9],
			 	l_pusat_kos clipped,"-1"

		   end if
	    end if 

	    select desc_text
	    into g_recsumdtl.desc_text 
	    from maindb:coa
	    where cmpy_code = g_recsumdtl.cmpy_code
	    and acct_code = g_feestypedetl.fee_glacct_code 

	    let g_recsumdtl.credit_amt = g_feestypedetl.fee_amt 
	    let g_recsumdtl.debit_amt = 0
#
#Cr Side for AS+AA - With Detail Fees
#
	    insert into uj_recsumdtl2 values (g_recsumdtl.*) 
###
####Debit Side (B)

	    let g_recsumdtl.cmpy_code = "SA"

	    if g_feestypedetl.cmpy_cat = "AS"
	      then call get_sa_cr(g_recsumdtl.cmpy_code,
				"AA",
				"B")
			returning g_recsumdtl.acct_code,
				  l_cmpyasal
	      else call get_sa_cr(g_recsumdtl.cmpy_code,
				g_feestypedetl.cmpy_cat,
				g_bilhead.cmpy_new)
			returning g_recsumdtl.acct_code,
				  l_cmpyasal
	    end if

	    if g_feestypedetl.cmpy_cat = "SA"
	      then 
	           let g_recsumdtl.credit_amt = g_feestypedetl.fee_amt
	           let g_recsumdtl.debit_amt = 0
       
		   if g_recsumdtl.acct_code is not null
	            then insert into uj_recsumdtl2 values (g_recsumdtl.*) 
		   end if

	      else
	           select desc_text
	           into g_recsumdtl.desc_text 
	           from maindb:coa
	           where cmpy_code = g_recsumdtl.cmpy_code
	           and acct_code = g_recsumdtl.acct_code 
       
	           let g_recsumdtl.credit_amt = g_feestypedetl.fee_amt
	           let g_recsumdtl.debit_amt = 0
       
	           insert into uj_recsumdtl2 values (g_recsumdtl.*) 
       
	           let g_recsumdtl.cmpy_code = g_bildtl.cmpy_code
	    end if

### Debit Side (E)
###

	  END FOREACH #c1_feecode_ptr 


	  if not d_flag and g_bilhead.cmpy_new = "B" 
			and g_bilhead.cmpy_code = "SA"
	    then 
#
#Cr Side for AS+AA - Without Detail Fees
#
		 let g_recsumdtl.cmpy_code = g_bildtl.cmpy_code

		 if g_feestypenew.cmpy_cat = "AS"
		   then 
		 	let g_recsumdtl.cmpy_code = "AA"

		 	let g_recsumdtl.acct_code = g_bildtl.fee_glacct_code
	    	 	let g_recsumdtl.credit_amt = g_bildtl.fee_amt 
	    	 	let g_recsumdtl.debit_amt = 0

	    	 	select desc_text
	    	 	into g_recsumdtl.desc_text 
	    	 	from maindb:coa
	    	 	where cmpy_code = g_recsumdtl.cmpy_code
	    	 	and acct_code = g_recsumdtl.acct_code 

	         	insert into uj_recsumdtl2 values (g_recsumdtl.*)

			select a.dr
			into g_recsumdtl.acct_code 
			from rujacctdcr a
			where a.cmpy = g_bilhead.cmpy_code
			and a.kampus = g_bilhead.cmpy_new
			and a.hasil = "AA"

	    	 	let g_recsumdtl.credit_amt = 0
	    	 	let g_recsumdtl.debit_amt = g_bildtl.fee_amt 

	    	 	select desc_text
	    	 	into g_recsumdtl.desc_text 
	    	 	from maindb:coa
	    	 	where cmpy_code = g_recsumdtl.cmpy_code
	    	 	and acct_code = g_recsumdtl.acct_code 

	         	insert into uj_recsumdtl2 values (g_recsumdtl.*)

		 	let g_recsumdtl.cmpy_code = "SA"

			select a.cr
			into g_recsumdtl.acct_code 
			from rujacctdcr2 a
			where a.cmpy = g_recsumdtl.cmpy_code
			and a.kampus = g_bilhead.cmpy_new
			and a.hasil = "AA"

	    	 	let g_recsumdtl.credit_amt = g_bildtl.fee_amt 
	    	 	let g_recsumdtl.debit_amt = 0

	    	 	select desc_text
	    	 	into g_recsumdtl.desc_text 
	    	 	from maindb:coa
	    	 	where cmpy_code = g_recsumdtl.cmpy_code
	    	 	and acct_code = g_recsumdtl.acct_code 

	         	insert into uj_recsumdtl2 values (g_recsumdtl.*)

		 end if #g_feestypenew.cmpy_cat = "AS"

		 if g_feestypenew.cmpy_cat = "AA"
		   then 

		 	let g_recsumdtl.cmpy_code = "AA" #Birin

		       	select a.cr,cmpyasal
		       	into g_recsumdtl.acct_code ,
			     g_recsumdtl.cmpy_code
		       	from rujacctdcr a
		 	where a.cmpy = g_recsumdtl.cmpy_code
		 	and a.kampus = g_bilhead.cmpy_new
		 	and a.hasil = g_feestypenew.cmpy_cat

			if status = 100
			  then
		       		select a.cr, cmpyasal
		       		into g_recsumdtl.acct_code,
				     g_recsumdtl.cmpy_code
		       		from rujacctdcr2 a
		 		where a.cmpy = g_recsumdtl.cmpy_code
		 		and a.kampus = g_bilhead.cmpy_new
		 		and a.hasil = g_feestypenew.cmpy_cat
			end if 

		 	let g_recsumdtl.acct_code = g_bildtl.fee_glacct_code
	    	 	let g_recsumdtl.credit_amt = g_bildtl.fee_amt 
	    	 	let g_recsumdtl.debit_amt = 0

	    	 	select desc_text
	    	 	into g_recsumdtl.desc_text 
	    	 	from maindb:coa
	    	 	where cmpy_code = g_recsumdtl.cmpy_code
	    	 	and acct_code = g_recsumdtl.acct_code 

	         	insert into uj_recsumdtl2 values (g_recsumdtl.*)

			select a.dr
			into g_recsumdtl.acct_code 
			from rujacctdcr a
			where a.cmpy = g_bilhead.cmpy_code
			and a.kampus = g_bilhead.cmpy_new
			and a.hasil = "AA"

	    	 	let g_recsumdtl.credit_amt = 0
	    	 	let g_recsumdtl.debit_amt = g_bildtl.fee_amt 

	    	 	select desc_text
	    	 	into g_recsumdtl.desc_text 
	    	 	from maindb:coa
	    	 	where cmpy_code = g_recsumdtl.cmpy_code
	    	 	and acct_code = g_recsumdtl.acct_code 

	         	insert into uj_recsumdtl2 values (g_recsumdtl.*)

		 	let g_recsumdtl.cmpy_code = "SA"

			select a.cr
			into g_recsumdtl.acct_code 
			from rujacctdcr2 a
			where a.cmpy = g_recsumdtl.cmpy_code
			and a.kampus = g_bilhead.cmpy_new
			and a.hasil = "AA"

	    	 	let g_recsumdtl.credit_amt = g_bildtl.fee_amt 
	    	 	let g_recsumdtl.debit_amt = 0

	    	 	select desc_text
	    	 	into g_recsumdtl.desc_text 
	    	 	from maindb:coa
	    	 	where cmpy_code = g_recsumdtl.cmpy_code
	    	 	and acct_code = g_recsumdtl.acct_code 

	         	insert into uj_recsumdtl2 values (g_recsumdtl.*)

		 end if 

		 if g_feestypenew.cmpy_cat = "SA"
		   then 

		 	let g_recsumdtl.acct_code = g_bildtl.fee_glacct_code
	    	 	let g_recsumdtl.credit_amt = g_bildtl.fee_amt 
	    	 	let g_recsumdtl.debit_amt = 0
#######

	    	        if g_bilhead.cmpy_code = "SA" and 
	  			g_bilhead.cmpy_new = "B" and
				g_recsumdtl.acct_code[1,2] = "01"
	      		  then 
		   		  let g_recsumdtl.acct_code = 
			 		  g_recsumdtl.acct_code[1,9],
			 		  g_bilhead.cost_center clipped,"-1"
		  
		   		  if (g_bilhead.cost_center = " " or
					g_bilhead.cost_center is null)
		     		    then 
		   	  		select a.pusat_kos  
			  		into l_pusat_kos
		   	  		from rujprgkos a
		   	  		where a.prgid = g_bilhead.course_code
			  		and a.jns_pengajian = l_jns_pengajian

		   	  		let g_recsumdtl.acct_code = 
			   			g_recsumdtl.acct_code[1,9],
			 			l_pusat_kos clipped,"-1"
		
		   		  end if
	    		end if 
#######
	    	 	select desc_text
	    	 	into g_recsumdtl.desc_text 
	    	 	from maindb:coa
	    	 	where cmpy_code = g_recsumdtl.cmpy_code
	    	 	and acct_code = g_recsumdtl.acct_code 

	         	insert into uj_recsumdtl2 values (g_recsumdtl.*)

		 end if #cmpy_cat = "AA"

	  end if #not d_flag and g_bilhead.cmpy_new = "B" 
#
#bil pengeluar ada selain SA and kampus != "B"
# Begin

	  if g_bilhead.cmpy_code != "SA" and not d_flag  and
		g_bilhead.cmpy_new = "B"
	    then 

	  	 	call get_aa_dr(g_bildtl.cmpy_code, 
					g_feestypenew.cmpy_cat,
					g_bilhead.cmpy_new)
				returning g_recsumdtl.acct_code

	    	 	select desc_text
	    	 	into g_recsumdtl.desc_text 
	    	 	from maindb:coa
	    	 	where cmpy_code = g_bildtl.cmpy_code
	    	 	and acct_code = g_recsumdtl.acct_code 

	    	 	let g_recsumdtl.credit_amt = 0
	    	 	let g_recsumdtl.debit_amt = g_bildtl.fee_amt 

	         	insert into uj_recsumdtl2 values (g_recsumdtl.*)

			let g_recsumdtl.acct_code = g_bildtl.fee_glacct_code

	    	 	select desc_text
	    	 	into g_recsumdtl.desc_text 
	    	 	from maindb:coa
	    	 	where cmpy_code = g_bildtl.cmpy_code
	    	 	and acct_code = g_recsumdtl.acct_code 

	    	 	let g_recsumdtl.credit_amt = g_bildtl.fee_amt 
	    	 	let g_recsumdtl.debit_amt = 0

	         	insert into uj_recsumdtl2 values (g_recsumdtl.*)

	    	 	let g_recsumdtl.cmpy_code = "SA"

	    	 	call get_sa_cr(g_recsumdtl.cmpy_code,
					g_feestypenew.cmpy_cat,
					g_bilhead.cmpy_new)
				returning g_recsumdtl.acct_code,
					  l_cmpyasal

	    	 	select desc_text
	    	 	into g_recsumdtl.desc_text 
	    	 	from maindb:coa
	    	 	where cmpy_code = g_recsumdtl.cmpy_code
	    	 	and acct_code = g_recsumdtl.acct_code 
	
	    	 	let g_recsumdtl.credit_amt = g_bildtl.fee_amt
	    	 	let g_recsumdtl.debit_amt = 0
	
	    	 	insert into uj_recsumdtl2 values (g_recsumdtl.*) 

	    	 	let g_recsumdtl.cmpy_code = g_bildtl.cmpy_code

### Debit Side (E)
###
	  end if #not d_flag and g_bilhead.cmpy_new = "B"
# End 
#bil pengeluar ada selain SA and kampus != "B"
# 

########### cmpy SA + cmpy_new != B + xde dtl bil
#  SA - Cr Hasil        999
#        Dr Bank          999
#  SA?? - Dr InterCo    999
#           Cr Hasil      999
#
###########

	  if not d_flag and g_bilhead.cmpy_new != "B" 
		and g_bilhead.cmpy_code = "SA" 
	    then 
###### 

		 if g_feestypenew.cmpy_cat = "AS"
		   then 
		 	let g_recsumdtl.cmpy_code = "AA"

		 	let g_recsumdtl.acct_code = g_bildtl.fee_glacct_code
	    	 	let g_recsumdtl.credit_amt = g_bildtl.fee_amt 
	    	 	let g_recsumdtl.debit_amt = 0

	    	 	select desc_text
	    	 	into g_recsumdtl.desc_text 
	    	 	from maindb:coa
	    	 	where cmpy_code = g_recsumdtl.cmpy_code
	    	 	and acct_code = g_recsumdtl.acct_code 

	         	insert into uj_recsumdtl2 values (g_recsumdtl.*)

			select a.dr
			into g_recsumdtl.acct_code 
			from rujacctdcr a
			where a.cmpy = g_bilhead.cmpy_code
			and a.kampus = "B"
			and a.hasil = "AA"

	    	 	let g_recsumdtl.credit_amt = 0
	    	 	let g_recsumdtl.debit_amt = g_bildtl.fee_amt 

	    	 	select desc_text
	    	 	into g_recsumdtl.desc_text 
	    	 	from maindb:coa
	    	 	where cmpy_code = g_recsumdtl.cmpy_code
	    	 	and acct_code = g_recsumdtl.acct_code 

	         	insert into uj_recsumdtl2 values (g_recsumdtl.*)

		 	let g_recsumdtl.cmpy_code = "SA"

			select a.cr
			into g_recsumdtl.acct_code 
			from rujacctdcr2 a
			where a.cmpy = g_recsumdtl.cmpy_code
			and a.kampus = "B"
			and a.hasil = "AA"

	    	 	let g_recsumdtl.credit_amt = g_bildtl.fee_amt 
	    	 	let g_recsumdtl.debit_amt = 0

	    	 	select desc_text
	    	 	into g_recsumdtl.desc_text 
	    	 	from maindb:coa
	    	 	where cmpy_code = g_recsumdtl.cmpy_code
	    	 	and acct_code = g_recsumdtl.acct_code 

	         	insert into uj_recsumdtl2 values (g_recsumdtl.*)

		else

######

#
#Cr Side for AS+AA - Without Detail Fees
# Begin
		 select *
		 into l_feestypenew.*
		 from feestypenew
		 where cmpy_code = g_bildtl.cmpy_code
		 and fee_code = g_bildtl.fee_code

		 select a.pusatkos
		 into l_pusatkos 
		 from rujacctdcr a
		 where a.cmpy = g_bildtl.cmpy_code
		 and a.kampus = g_bilhead.cmpy_new
		 and a.hasil = l_feestypenew.cmpy_cat

		 let g_recsumdtl.cmpy_code = g_bildtl.cmpy_code

	    	 call get_sa_cr(g_recsumdtl.cmpy_code,
				l_feestypenew.cmpy_cat,
				g_bilhead.cmpy_new)
				returning g_recsumdtl.acct_code,
					  l_cmpyasal

	    	 let g_recsumdtl.credit_amt = g_bildtl.fee_amt 
	    	 let g_recsumdtl.debit_amt = 0

	    	 select desc_text
	    	 into g_recsumdtl.desc_text 
	    	 from maindb:coa
	    	 where cmpy_code = g_bildtl.cmpy_code
	    	 and acct_code = g_bildtl.fee_glacct_code 

	         insert into uj_recsumdtl2 values (g_recsumdtl.*)

#End 
#Cr Side for AS+AA - Without Detail Fees
# 

#
#Dr Side for AS+AA - Without Detail Fees - cmpy_new - kampus selain "B"
# Begin
		 let g_recsumdtl.cmpy_code = l_cmpyasal

	  	 call get_aa_dr(g_bilhead.cmpy_code,
				l_feestypenew.cmpy_cat,
				g_bilhead.cmpy_new)
			returning g_recsumdtl.acct_code

		 let l_cmpy2 = l_cmpyasal[1,2]

		 if l_cmpy2 = "SA"
		   then let g_recsumdtl.acct_code = 
				g_recsumdtl.acct_code[1,9],
						l_pusatkos clipped,"-1"
		 end if 

	    	 let g_recsumdtl.credit_amt = 0
	    	 let g_recsumdtl.debit_amt = g_bildtl.fee_amt 

	    	 select desc_text
	    	 into g_recsumdtl.desc_text 
	    	 from maindb:coa
	    	 where cmpy_code = g_recsumdtl.cmpy_code
	    	 and acct_code = g_recsumdtl.acct_code 

	         insert into uj_recsumdtl2 values (g_recsumdtl.*)

#End 
#Dr Side for AS+AA - Without Detail Fees - kampus selain "B"
#
#Cr Side for AS+AA - Without Detail Fees - cmpy_new - kampus selain "B"
# Begin
		 let g_recsumdtl.cmpy_code = l_cmpyasal
		 let g_recsumdtl.acct_code = l_feestypenew.fee_glacct_code 

		 if l_cmpy2 = "SA"
		   then let g_recsumdtl.acct_code = 
				g_recsumdtl.acct_code[1,9],
						l_pusatkos clipped,"-1"
		 end if 

	    	 let g_recsumdtl.credit_amt = g_bildtl.fee_amt 
	    	 let g_recsumdtl.debit_amt = 0

	    	 select desc_text
	    	 into g_recsumdtl.desc_text 
	    	 from maindb:coa
	    	 where cmpy_code = g_bildtl.cmpy_code
	    	 and acct_code = g_bildtl.fee_glacct_code 

	         insert into uj_recsumdtl2 values (g_recsumdtl.*)

#End Kat sini "AS"
#Cr Side for AS+AA - Without Detail Fees - kampus selain "B"

		 if g_bilhead.cmpy_code != "SA"  #bil pengeluar ada selain SA
		   then 

	  	 	call get_aa_dr(g_bildtl.cmpy_code, 
					g_feestypenew.cmpy_cat,
					g_bilhead.cmpy_new)
				returning g_recsumdtl.acct_code

	    	 	select desc_text
	    	 	into g_recsumdtl.desc_text 
	    	 	from maindb:coa
	    	 	where cmpy_code = g_bildtl.cmpy_code
	    	 	and acct_code = g_recsumdtl.acct_code 

	    	 	let g_recsumdtl.credit_amt = 0
	    	 	let g_recsumdtl.debit_amt = g_bildtl.fee_amt 

	         	insert into uj_recsumdtl2 values (g_recsumdtl.*)
###
####Debit Side (B)

	    	 	let g_recsumdtl.cmpy_code = "SA"

	    	 	call get_sa_cr(g_recsumdtl.cmpy_code,
					g_feestypenew.cmpy_cat,
					g_bilhead.cmpy_new)
				returning g_recsumdtl.acct_code,
					  l_cmpyasal

	    	 	select desc_text
	    	 	into g_recsumdtl.desc_text 
	    	 	from maindb:coa
	    	 	where cmpy_code = g_recsumdtl.cmpy_code
	    	 	and acct_code = g_recsumdtl.acct_code 
	
	    	 	let g_recsumdtl.credit_amt = g_bildtl.fee_amt
	    	 	let g_recsumdtl.debit_amt = 0
	
	    	 	insert into uj_recsumdtl2 values (g_recsumdtl.*) 

	    	 	let g_recsumdtl.cmpy_code = g_bildtl.cmpy_code
	
		 end if #g_bilhead.cmpy_code 

### Debit Side (E)
###
	   end if #g_feestypenew.cmpy_cat = "AS"

	  end if #not d_flag and g_bilhead.cmpy_new = "B"

###########
#
#bil pengeluar ada selain SA and kampus != "B"
# Begin

	  if g_bilhead.cmpy_code != "SA" and not d_flag  and
		g_bilhead.cmpy_new != "B"
	    then 
	    	 	call get_sa_cr("SA",
					g_feestypenew.cmpy_cat,
					g_bilhead.cmpy_new)
				returning g_recsumdtl.acct_code,
					  l_cmpyasal

			let g_recsumdtl.cmpy_code = l_cmpyasal

			if g_feestypenew.cmpy_cat = "AS"
			  then let g_recsumdtl.cmpy_code = "AA"  
			       let g_recsumdtl.acct_code = "02-96280-703000"
			  else let g_recsumdtl.cmpy_code = l_cmpyasal

	  	 	       #call get_aa_dr(g_bildtl.cmpy_code, 
	  	 	       call get_aa_dr("SA",
					g_feestypenew.cmpy_cat,
					g_bilhead.cmpy_new)
					returning g_recsumdtl.acct_code
			end if 

	    	 	select desc_text
	    	 	into g_recsumdtl.desc_text 
	    	 	from maindb:coa
	    	 	where cmpy_code = g_bildtl.cmpy_code
	    	 	and acct_code = g_recsumdtl.acct_code 

	    	 	let g_recsumdtl.credit_amt = 0
	    	 	let g_recsumdtl.debit_amt = g_bildtl.fee_amt 

	         	insert into uj_recsumdtl2 values (g_recsumdtl.*)

			let g_recsumdtl.acct_code = g_bildtl.fee_glacct_code

	    	 	select desc_text
	    	 	into g_recsumdtl.desc_text 
	    	 	from maindb:coa
	    	 	where cmpy_code = g_bildtl.cmpy_code
	    	 	and acct_code = g_recsumdtl.acct_code 

	    	 	let g_recsumdtl.credit_amt = g_bildtl.fee_amt 
	    	 	let g_recsumdtl.debit_amt = 0

	         	insert into uj_recsumdtl2 values (g_recsumdtl.*)

	    	 	let g_recsumdtl.cmpy_code = "SA"


	    	 	call get_sa_cr(g_recsumdtl.cmpy_code,
					g_feestypenew.cmpy_cat,
					g_bilhead.cmpy_new)
				returning g_recsumdtl.acct_code,
					  l_cmpyasal

			if g_feestypenew.cmpy_cat = "AS"
			  then let g_recsumdtl.acct_code = 
						"01-83370-0124001-1"
			end if 

	    	 	select desc_text
	    	 	into g_recsumdtl.desc_text 
	    	 	from maindb:coa
	    	 	where cmpy_code = g_recsumdtl.cmpy_code
	    	 	and acct_code = g_recsumdtl.acct_code 
	
	    	 	let g_recsumdtl.credit_amt = g_bildtl.fee_amt
	    	 	let g_recsumdtl.debit_amt = 0
	
	    	 	insert into uj_recsumdtl2 values (g_recsumdtl.*) 

	    	 	let g_recsumdtl.cmpy_code = g_bildtl.cmpy_code

### Debit Side (E)
###
	  end if #not d_flag and g_bilhead.cmpy_new != "B"
# End 
###########
	  if d_flag 
	    then 
		 if l_tot_AS > 0
		   then 

		 let g_recsumdtl.cmpy_code = "AA"

 		 let g_recsumdtl.acct_code = "02-96280-703000"

	    	 select desc_text
	    	 into g_recsumdtl.desc_text 
	    	 from maindb:coa
	    	 where cmpy_code = g_recsumdtl.cmpy_code
	    	 and acct_code = g_recsumdtl.acct_code 

	    	 let g_recsumdtl.credit_amt = 0
	    	 let g_recsumdtl.debit_amt = l_tot_AS

	         insert into uj_recsumdtl2 values (g_recsumdtl.*)

		 end if #l_tot_AS > 0

		 if l_tot_AA > 0  
		   then

		 select a.cmpyasal
		 into l_cmpyasal 
		 from rujacctdcr2 a
		 where a.cmpy = g_bildtl.cmpy_code
		 and a.kampus = g_bilhead.cmpy_new
		 #and a.hasil = g_feestypedetl.cmpy_cat
		 and a.hasil = "AA"

		 if status = 100
		   then 
		 	select a.cmpyasal
		 	into l_cmpyasal 
		 	from rujacctdcr a
		 	where a.cmpy = "SA"
		 	and a.kampus = g_bilhead.cmpy_new
		 	and a.hasil = "AA"
		 	#and a.hasil = g_feestypedetl.cmpy_cat
		 end if

		 if g_bilhead.cmpy_new = "B"
		   then let l_cmpyasal = "AA"
		 end if 

		 let g_recsumdtl.cmpy_code = l_cmpyasal
		 let l_c3 = l_cmpyasal[3]

		 if (l_cmpyasal = "SA" OR l_cmpyasal = "AA" OR
			 l_c3 = "0")
 		   then let g_recsumdtl.acct_code = "02-96280-703000"
		 end if
		 if l_c3 ="0" or l_c3 != " "
 		   then let g_recsumdtl.acct_code = "02-99001-703000"
		 end if 

	    	 select desc_text
	    	 into g_recsumdtl.desc_text 
	    	 from maindb:coa
	    	 where cmpy_code = g_recsumdtl.cmpy_code
	    	 and acct_code = g_recsumdtl.acct_code 

	    	 let g_recsumdtl.credit_amt = 0
	    	 let g_recsumdtl.debit_amt = l_tot_AA

	         insert into uj_recsumdtl2 values (g_recsumdtl.*)

		 end if #l_tot_AA > 0

		 if l_tot_SA > 0  
		   then

		 select a.cmpyasal,dr
		 into l_cmpyasal , g_recsumdtl.acct_code
		 from rujacctdcr2 a
		 where a.cmpy = g_bildtl.cmpy_code
		 and a.kampus = g_bilhead.cmpy_new
		 and a.hasil = "SA"
		 #and a.hasil = g_feestypedetl.cmpy_cat

		 if status = 100
		   then 
		 	select a.cmpyasal, dr
		 	into l_cmpyasal, g_recsumdtl.acct_code
		 	from rujacctdcr a
		 	where a.cmpy = "SA"
		 	and a.kampus = g_bilhead.cmpy_new
		 	and a.hasil = "SA"
		 	#and a.hasil = g_feestypedetl.cmpy_cat
		 end if

		 if g_bilhead.cmpy_new = "B"
		   then let l_cmpyasal = "SA"
		 end if 

		 let g_recsumdtl.cmpy_code = l_cmpyasal
		 let l_c3 = l_cmpyasal[3]

	    	 select desc_text
	    	 into g_recsumdtl.desc_text 
	    	 from maindb:coa
	    	 where cmpy_code = g_recsumdtl.cmpy_code
	    	 and acct_code = g_recsumdtl.acct_code 

	    	 let g_recsumdtl.credit_amt = 0
	    	 let g_recsumdtl.debit_amt = l_tot_SA

		 if g_recsumdtl.acct_code is not null
	           then insert into uj_recsumdtl2 values (g_recsumdtl.*)
		 end if

		 end if #l_tot_SA > 0

	   end if #d_flag


	end foreach #c1_bildtl_ptr

	INSERT INTO uj_bilno VALUES (g_bilhead.cmpy_code, g_bilhead.bil_no)


END FOREACH #c1_selbil_ptr

declare c_report_ptr scroll cursor for
select *
from uj_recsumdtl2

foreach c_report_ptr into g_ujrecsumdtl2.*

   output to report laporan (g_ujrecsumdtl2.*)

end foreach #c_report_ptr

call write_recsum()

#commit work

finish report laporan

end function

FUNCTION get_aa_dr(p_cmpy, p_cmpy_bil, p_cmpy_new)
DEFINE 	p_cmpy	LIKE bilhead.cmpy_code,
	p_cmpy_bil LIKE bilhead.cmpy_code,
	p_cmpy_new LIKE bilhead.cmpy_new,

	l_rujacctdcr RECORD LIKE rujacctdcr.*

 
 SELECT a.*
 INTO l_rujacctdcr.*
 FROM rujacctdcr2 a
 WHERE a.cmpy = p_cmpy
 AND a.hasil = p_cmpy_bil
 AND a.kampus = p_cmpy_new

 IF status = 100
   THEN 
 	SELECT a.*
 	INTO l_rujacctdcr.*
 	FROM rujacctdcr a
 	WHERE a.cmpy = p_cmpy
 	AND a.hasil = p_cmpy_bil
 	AND a.kampus = p_cmpy_new

 END IF 

 RETURN l_rujacctdcr.dr

END FUNCTION

FUNCTION get_sa_cr(p_cmpy, p_cmpy_bil, p_cmpy_new)
DEFINE 	p_cmpy	LIKE bilhead.cmpy_code,
	p_cmpy_bil LIKE bilhead.cmpy_code,
	p_cmpy_new LIKE bilhead.cmpy_new,

	l_rujacctdcr RECORD LIKE rujacctdcr.*

 
 SELECT a.*
 INTO l_rujacctdcr.*
 FROM rujacctdcr2 a
 WHERE a.cmpy = p_cmpy
 AND a.hasil = p_cmpy_bil
 AND a.kampus = p_cmpy_new

 IF status = 100
   THEN 
 	SELECT a.*
 	INTO l_rujacctdcr.*
 	FROM rujacctdcr a
 	WHERE a.cmpy = p_cmpy
 	AND a.hasil = p_cmpy_bil
 	AND a.kampus = p_cmpy_new

 END IF 

 RETURN l_rujacctdcr.cr,
	l_rujacctdcr.cmpyasal

END FUNCTION

REPORT laporan (pr_recsumdtl)				#2000
DEFINE pr_recsumdtl record like recsumdtl21_mpgs.*,

      	rpt_wid,x,error_status	smallint,
      	rpt_date 		date,
      	rpt_time 		char(10),
      	line1, line2 		char(80),
      	offset1, offset2, 
	offset3, hasil 		smallint,
      	rpt_note,
      	rpt_note1,
      	rpt_note2, 
       	rpt_note3 		CHAR(80) ,

	l_acct_desc		LIKE maindb:coa.desc_text


   	OUTPUT 	LEFT MARGIN 0
      		BOTTOM MARGIN 6

      	ORDER BY pr_recsumdtl.cmpy_code, 
		 pr_recsumdtl.tran_date,
		 pr_recsumdtl.acct_code
 
   	FORMAT

   	PAGE HEADER
                
		LET rpt_wid = 130 
      		LET rpt_note2 = "Laporan Pecahan Akaun"
		LET rpt_note3 = date_from using  "dd/mm/yyyy",
                                " Hingga ",date_to using "dd/mm/yyyy"

		LET offset1 = (rpt_wid - length("Universiti Teknologi MARA"))/2
		LET offset2 = (rpt_wid - length(rpt_note2))/2
                LET offset3 = (rpt_wid - length(rpt_note3))/2

		PRINT 	COLUMN 	001, "Sistem Kewangan Pelajar",
	      			COLUMN 	offset1, "Universiti Teknologi MARA",
	      			COLUMN 114, "Page: ", pageno using "<<<<"

        	PRINT 	COLUMN 	001, today, 1 space,time,
	      			COLUMN 	offset2, rpt_note2 clipped,
	      			COLUMN 	114, fgl_getenv("LOGNAME") 

{
        	PRINT	COLUMN offset3, rpt_note3 clipped,
                        COLUMN 114, "8M1"
                PRINT COLUMN 001, "Kod Bank : ", pr_report.bk_code
		     }
               PRINT COLUMN 001, "----------------------------------------",
                     COLUMN 041, "----------------------------------------",
                     COLUMN 081, "--------------------------------------------------"           
               PRINT COLUMN 001, "Kampus",                                  
                     COLUMN 009, "Tarikh",                                  
                     COLUMN 027, "Kod Akaun",                              
                     COLUMN 044, "Keterangan",                                  
                     COLUMN 083, "Dr (RM)",  
                     COLUMN 100, "Cr (RM)"                              

               PRINT COLUMN 001, "----------------------------------------",
                     COLUMN 041, "----------------------------------------",
                     COLUMN 081, "--------------------------------------------------"           

        BEFORE GROUP OF pr_recsumdtl.cmpy_code
               PRINT COLUMN 001, pr_recsumdtl.cmpy_code; 
        BEFORE GROUP OF pr_recsumdtl.tran_date
               PRINT COLUMN 007, pr_recsumdtl.tran_date using  "dd/mm/yyyy";


        AFTER GROUP OF pr_recsumdtl.acct_code 

	       SELECT a.desc_text
	       INTO l_acct_desc
	       FROM maindb:coa a
	       WHERE a.cmpy_code = pr_recsumdtl.cmpy_code
	       AND a.acct_code = pr_recsumdtl.acct_code

               PRINT COLUMN 024, pr_recsumdtl.acct_code,
                     COLUMN 043, l_acct_desc, 
                     COLUMN 084, group sum(pr_recsumdtl.debit_amt) USING "-,---,---,--&.&&",
                     COLUMN 102, group sum(pr_recsumdtl.credit_amt) 
                                 USING "-,---,---,--&.&&"
          
        AFTER GROUP OF pr_recsumdtl.cmpy_code                          
               SKIP 1 LINE
               PRINT COLUMN 001, "----------------------------------------", 
                     COLUMN 041, "----------------------------------------", 
           COLUMN 081, "--------------------------------------------------"  
     PRINT COLUMN 001, "Jumlah : ",pr_recsumdtl.cmpy_code," ",
                        
           COLUMN 084, group sum(pr_recsumdtl.debit_amt) USING "-,---,---,--&.&&",
           COLUMN 102, group sum(pr_recsumdtl.credit_amt) USING "-,---,---,--&.&&"

               PRINT COLUMN 001, "========================================", 
                     COLUMN 041, "========================================", 
           COLUMN 081, "=================================================="  
               SKIP 1 LINE

    	ON LAST ROW
               PRINT COLUMN 001, "========================================",    
                     COLUMN 041, "========================================",    
              COLUMN 081, "=================================================="  
                PRINT COLUMN 001, "Jumlah Besar : ",                            
           COLUMN 084, sum(pr_recsumdtl.debit_amt) USING "-,---,---,--&.&&",
           COLUMN 102, sum(pr_recsumdtl.credit_amt) USING "-,---,---,--&.&&"
               PRINT COLUMN 001, "========================================",    
                     COLUMN 041, "========================================",    
               COLUMN 081, "==================================================" 


END REPORT							#2000

FUNCTION create_table()

CREATE TEMP table uj_recsumdtl2 
  (
    cmpy_code char(4) not null ,
    kmpid char(2),
    cost_center char(7),
    jour_code char(3),
    jour_num integer,
    tran_ref char(40),
    tran_date date,
    year_num smallint,
    period_num smallint,
    acct_code char(18) not null ,
    desc_text char(30),
    debit_amt money(14,2),
    credit_amt money(14,2),
    bil_no char(13)
  ) with no log

CREATE TEMP TABLE uj_bilno (
    cmpy_code  char(4),
    bil_no     char(13)) with no log

CREATE TEMP TABLE t_recsumdtl21 
  (
    cmpy_code char(4),
    kmpid char(2),
    cost_center char(7),
    jour_code char(3),
    jour_num integer,
    tran_ref char(40),
    tran_date date,
    year_num smallint,
    period_num smallint,
    acct_code char(18),
    desc_text char(30),
    debit_amt money(14,2),
    credit_amt money(14,2),
    bil_no char(13)
  ) with no log

END FUNCTION

FUNCTION split_gst(p_amt, p_caj)
define	p_amt,
	p_caj	decimal(12,2),

	l_cc_rate,
	l_gst	    decimal(12,3),
	l_diff,
	l_18,
	l_tot_asal,
	l_caj_gst   decimal(12,2)

  let l_gst = 0.06
  let l_cc_rate = 0.018

  let l_18 = p_amt * l_cc_rate
  let l_caj_gst = l_18 * l_gst 
  
  let l_tot_asal = l_18 + l_caj_gst 

  let l_diff = l_tot_asal - p_caj

  if l_diff > 0 
    then let l_18 = l_18 - l_diff 
    else if l_diff < 0
	   then let l_18 = l_18 + (l_diff * -1)
	 end if
  end if

  return l_18,
	 l_caj_gst

END FUNCTION 

FUNCTION write_recsum()
define	l_recsumdtl 	record 
    		cmpy_code char(4),
    		kmpid char(2),
    		cost_center char(7),
		bil_no char(13),
    		tran_date date,
    		acct_code char(18),
    		debit_amt money(14,2),
    		credit_amt money(14,2)
			end record,

	l_recsumdtl2	record like recsumdtl21_mpgs.*,
	l_recsumhead	record like recsumhead21_mpgs.*,

	l_uj_bilno record 
    		cmpy_code char(4),
    		bil_no 	  char(13)
		   end record ,

	xtime	char(8)

BEGIN WORK

DECLARE c_recsumdtl_ptr SCROLL CURSOR FOR 
SELECT cmpy_code,kmpid, cost_center , bil_no ,tran_date, acct_code, 
			sum(debit_amt), sum(credit_amt)
FROM uj_recsumdtl2 
GROUP BY cmpy_code, kmpid, cost_center, bil_no, tran_date, acct_code

display "recsum" at 2,3
foreach c_recsumdtl_ptr into l_recsumdtl.*

	let l_recsumdtl2.cmpy_code = l_recsumdtl.cmpy_code 
	let l_recsumdtl2.kmpid = l_recsumdtl.kmpid 
	let l_recsumdtl2.cost_center = l_recsumdtl.cost_center
	let l_recsumdtl2.bil_no = l_recsumdtl.bil_no 
	let l_recsumdtl2.tran_date = l_recsumdtl.tran_date 
	let l_recsumdtl2.year_num = year(l_recsumdtl.tran_date)
	let l_recsumdtl2.period_num = month(l_recsumdtl.tran_date)
	let l_recsumdtl2.acct_code = l_recsumdtl.acct_code

	if l_recsumdtl2.cost_center is null
	  then 

	       select a.pusatkos
	       into l_recsumdtl2.cost_center
	       from rujacctdcr a
	       where a.cmpy = "SA"
	       and a.kampus = l_recsumdtl2.kmpid 
	       and a.hasil = l_recsumdtl2.cmpy_code[1,2]

	       if l_recsumdtl2.cost_center = " " or 
		  l_recsumdtl2.cost_center is null
		  then let l_recsumdtl2.cost_center = "0124001"
	       end if
	end if

	select a.desc_text
	into l_recsumdtl2.desc_text
	from maindb:coa a
	where a.cmpy_code = l_recsumdtl2.cmpy_code
	and a.acct_code = l_recsumdtl2.acct_code

	if status = 100
	  then let l_recsumdtl2.desc_text = "Kod Akaun Tidak Wujud."
	end if 

	let l_recsumdtl2.debit_amt = l_recsumdtl.debit_amt
	let l_recsumdtl2.credit_amt = l_recsumdtl.credit_amt

 
	let l_recsumdtl2.tran_ref = l_recsumdtl.tran_date using "yymmdd",
				    l_recsumdtl.kmpid clipped,
				    l_recsumdtl.cost_center clipped,
				    current hour to second,"RHB8155" 

	if l_recsumdtl.debit_amt > 0 and l_recsumdtl.credit_amt > 0
	  then let l_recsumdtl2.debit_amt = l_recsumdtl.debit_amt
	       let l_recsumdtl2.credit_amt = 0

	       insert into recsumdtl21_mpgs values (l_recsumdtl2.*)
	       insert into t_recsumdtl21 values (l_recsumdtl2.*)

	       let l_recsumdtl2.debit_amt = 0
	       let l_recsumdtl2.credit_amt = l_recsumdtl.credit_amt

	       insert into recsumdtl21_mpgs values (l_recsumdtl2.*)
	       insert into t_recsumdtl21 values (l_recsumdtl2.*)

	  else insert into recsumdtl21_mpgs values (l_recsumdtl2.*)
	       insert into t_recsumdtl21 values (l_recsumdtl2.*)

	end if 

end foreach #c_recsumdtl

let xtime = time
declare c_recsumhead_ptr scroll cursor for
select cmpy_code, kmpid, cost_center, tran_date, sum(debit_amt)
from t_recsumdtl21
group by 1,2,3,4

foreach c_recsumhead_ptr into l_recsumhead.cmpy_code,
			      l_recsumhead.kmpid,
			      l_recsumhead.cost_center,
			      l_recsumhead.tran_date,
			      l_recsumhead.tran_amt

  let l_recsumhead.jour_code = ""  
  let l_recsumhead.jour_num = ""  
  let l_recsumhead.jour_date = ""  
  let l_recsumhead.year_num = year(l_recsumhead.tran_date)
  let l_recsumhead.period_num = month(l_recsumhead.tran_date)
  let l_recsumhead.post_flag = "N"
  let l_recsumhead.com1_text = "Pungutan Dari Pelajar (8MK.4gi)"
  let l_recsumhead.entry_code = whom
  let l_recsumhead.entry_date = today
  let l_recsumhead.rec_type = "P"

  let l_recsumhead.tran_ref = l_recsumhead.tran_date using "yymmdd",
			      l_recsumhead.kmpid clipped,	
			      l_recsumhead.cost_center clipped,
			      xtime clipped,"RHB8155"


  insert into recsumhead21_mpgs values (l_recsumhead.*)

  update recsumdtl21_mpgs
     set tran_ref = l_recsumhead.tran_ref 
   where recsumdtl21_mpgs.cmpy_code = l_recsumhead.cmpy_code
     and recsumdtl21_mpgs.kmpid = l_recsumhead.kmpid
     and recsumdtl21_mpgs.cost_center = l_recsumhead.cost_center
     and recsumdtl21_mpgs.tran_date = l_recsumhead.tran_date

end foreach #c_recsumdtl_ptr

declare c2_bil_ptr scroll cursor for
select *
from uj_bilno

foreach c2_bil_ptr into l_uj_bilno.*

	UPDATE bilhead
	   set rec_status = "N"
	 WHERE bilhead.cmpy_code = l_uj_bilno.cmpy_code
	   AND bilhead.bil_no = l_uj_bilno.bil_no
	   AND bilhead.rec_status = "M"

	UPDATE rechead
	   set rec_status = "N"
	 WHERE rechead.bil_no = l_uj_bilno.bil_no
	   AND rechead.rec_status = "M"

end foreach

COMMIT WORK 

END FUNCTION

