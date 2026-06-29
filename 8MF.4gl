database sisdb
globals
define 
resit01 
  RECORD
	receipt_date 	 LIKE rechead.receipt_date, 
	reg_bk_code 	 LIKE rechead.reg_bk_code, 
	receipt_amt 	 DECIMAL(14,2)
  END RECORD, 
pr_bank
  RECORD
        bank_code         LIKE maindb:bank.bank_code,
        acct_code         LIKE maindb:bank.acct_code,
        bank_acct_num     LIKE maindb:bank.bank_acct_num,
        cash_book_bal     LIKE maindb:bank.cash_book_bal,
        available_bal_amt LIKE maindb:bank.available_bal_amt
  END RECORD, 
pr_bank20 
  RECORD
       cmpy_code char(4),                
       bank_code char(9),                
       cash_book_bal money(12,2),        
       available_bal_amt money(12,2)    
  END RECORD,
pr_banktran
  RECORD
       cmpy_code            char(4),     
       bk_code_trn          char(9),     
       branch_trn           char(2),     
       tran_ref             char(10),    
       tran_date            date,        
       tran_code            char(3),     
       debit_ref            char(16),    
       credit_ref           char(16),    
       tran_amt             money(12,2), 
       chg_amt              money(10,2), 
       desc1_text           char(40),    
       desc2_text           char(40),    
       tran_fund_cd         char(2),     
       year_num             smallint,    
       period_num           smallint,    
       post_flag            char(1),  
       bk_code_rec          char(9),  
       branch_rec           char(2),  
       rec_fund_cd          char(2),  
       entry_code           char(8),  
       entry_date           date,     
       verify_code          char(8),  
       verify_date          date,     
       apprv_code           char(8),  
       apprv_date           date,     
       status_ind           char(1),  
       confirm_desc1        char(40), 
       confirm_desc2        char(40), 
       confirm_desc3        char(40), 
       tran_type            char(1),  
       bk_sheet             smallint, 
       bk_seq               smallint, 
       kod_projek           char(12) 
  END RECORD 
define g_post_run_num smallint
define rec_cnt,cnt2 integer
define  sy, cmpy like maindb:company.cmpy_code,
      	whom char(8),
      	rpt_note,
      	rpt_note1,
      	rpt_note2, 
        rpt_note3 CHAR(80),
      	pr_maxuser record like maindb:maxuser.*,
      	pr_output char(60),
      	query_text2,query_text, where_part char(900),
      	print_option char(1),
      	rpt_wid,x,pr_thn,pr_mth,prev_thn,prev_mth smallint,
        next_no1 char(6), 
        next_no integer, 
        pr_yy,pr_mm char(2), 
      	rpt_date date,
        pr_tran_type char(02), 
      	rpt_time char(10),
        bil_no char(13),
      	line1, line2 char(80),
      	offset1, offset2, offset3, hasil smallint,
      	cost_center char(6),
      	tahun    char(4),
      	date_from,date_to   date,
        bank_code char(9),
      	tkh_terima date
DEFINE c10, c20, c30, c40,c50 decimal(12,2)
end globals

MAIN						#0000 
	options input wrap

	call itmhead("8MF"," Kemaskini Buku Tunai - MPGS")
   	database maindb
   	call security("8MF") returning cmpy, whom
   	database sisdb

   	let rpt_wid   = 210 
   	let rpt_note  = null
   	let rpt_time  = time
   	let rpt_date  = today
   	open window w8H0L at 6,3 with form "8H0L"
      	attribute (border, message line first)

   	menu "Laporan  "
      	   command "Run Report" "Selection Criteria and Print Report"
       	      if f_proses() then					 
       		 next option "Print"
       		 let rpt_note = " "
       	      end if
      	   command "Print" "Print or view using RMS"
              run "fglgo URS.4gi"
              next option "Exit"
      	   command key(interrupt,"E","X")"Exit" "Exit to Menus"
              exit menu
   	end menu
   	close window w8H0L
END MAIN				#0000

FUNCTION f_proses()						#1000
define	p_where	     char(500), 
	t_status_ind    LIKE maindb:bankdetails.status_ind,  
	t_bk_year LIKE maindb:bankslips.bk_in_yr,   
	t_bk_period LIKE maindb:bankslips.bk_in_per,
        t_tran_type like maindb:bankdetails.tran_type,
	t_clear_ref like maindb:bankslips.clear_ref,
	t_clear_date 	DATE,

	t_banktran	record like maindb:banktran.*,

        st_error char(20),
        status_to_update char(2), 
        ctrl_tran_ref char(4), 
        t_bil_no LIKE bilhead.bil_no, 

        prev_bank_code LIKE maindb:bank.bank_code, 
        opening_cb LIKE maindb:bank.cash_book_bal, 
        opening_ab LIKE maindb:bank.available_bal_amt,
        run_bal_cb LIKE maindb:bank.cash_book_bal,
        run_bal_ab LIKE maindb:bank.available_bal_amt  

	database maindb
	call upd_rms(cmpy, whom, "1", 132,"8MF", 
             "Laporan Kemaskini Buku Tunai (8MF)")  
	returning pr_output

	database sisdb
   	start report laporan to pr_output                           
	MESSAGE "Enter selection criteria - ESC to continue"

	let date_from = today
	let date_to = today
	input by name date_from,date_to 
		without defaults

		before field date_from
  		if date_from is null 
			then let date_from = today
		end if 

   		after field date_from
    		if date_from is null then
       			error "Tarikh Terimaan Dari mesti dimasukkan"
       			next field date_from
    		end if

   		before field date_to
    		if date_to is null 
			then let date_to = date_from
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
		let int_flag =  FALSE
		return
	end if

      call f_create_temp()

      let query_text = 
          " SELECT a.receipt_date, ",
                 " a.reg_bk_code, ",
	         " sum(c.amn_sebenar) ",
	  " FROM ccrecinfo_mpgs dd, rechead a, ftpfiledetail2_mpgs c ",
          " WHERE dd.bil_date between '",date_from,"' and '",date_to,"'",
          " AND   dd.bil_no = a.bil_no ",            
          " AND   a.bil_no = c.bil_no ",            
          " AND   a.rec_status = 'L' ", 
	  " GROUP BY a.receipt_date, a.reg_bk_code"

   	prepare cursor01 from query_text
   	declare rekod01 cursor for cursor01

   	display  " Generating Report ...","" at 1,1 
   	attribute(yellow,blink)
   	display  "" at 2,1

	-- display "break here!!!"
	-- sleep 3

	LET rec_cnt = 0 
        LET cnt2 = 0
        LET status_to_update = "OK"
        FOREACH rekod01 INTO resit01.*  -- rekod01 

               SELECT a.bank_code,a.acct_code,a.bank_acct_num,
                      a.cash_book_bal,a.available_bal_amt
               INTO   pr_bank.bank_code,
                      pr_bank.acct_code,
                      pr_bank.bank_acct_num, 
                      pr_bank.cash_book_bal,
                      pr_bank.available_bal_amt 
               FROM   maindb:bank a, bankinfo b 
               WHERE  b.bk_code   = resit01.reg_bk_code  
               AND    b.reg_acct_no = a.bank_acct_num  
               AND    a.cmpy_code   = cmpy

               IF status = 0 THEN -- rekod bank ada
                  LET st_error = "OK"    
                  LET cnt2 = cnt2 + 1
                  IF cnt2 = 1 THEN  -- permulaan rekod simpan ke dlm temp 
                     LET prev_bank_code = pr_bank.bank_code
                     LET opening_cb = pr_bank.cash_book_bal
                     LET opening_ab = pr_bank.available_bal_amt
                     LET run_bal_cb = pr_bank.cash_book_bal
                     LET run_bal_ab = pr_bank.available_bal_amt
                  END IF
                  IF prev_bank_code <> pr_bank.bank_code THEN -- diff bank code 
                     LET prev_bank_code = pr_bank.bank_code          
                     LET opening_cb = pr_bank.cash_book_bal         
                     LET opening_ab = pr_bank.available_bal_amt     
                     LET run_bal_cb = pr_bank.cash_book_bal + 
                                      resit01.receipt_amt     
                     LET run_bal_ab = pr_bank.available_bal_amt + 
                                      resit01.receipt_amt 
                  ELSE      -- bank code yang sama  
                     LET run_bal_cb = run_bal_cb + resit01.receipt_amt 
                     LET run_bal_ab = run_bal_ab + resit01.receipt_amt  
                  END IF                                            

                  SELECT * 
		  FROM t_bank
                  WHERE cmpy_code = cmpy
                  AND   bank_code = pr_bank.bank_code

                  IF status != 0 THEN -- tiada rekod bank di t_bank
                     INSERT INTO t_bank(cmpy_code,
                                        bank_code,
                                        cash_book_bal,
                                        available_bal_amt)
                               VALUES  (cmpy,
                                        pr_bank.bank_code,
                                        resit01.receipt_amt,
                                        resit01.receipt_amt)
                  ELSE
                     UPDATE t_bank
                        SET cash_book_bal     = cash_book_bal + 
                                                resit01.receipt_amt,
                            available_bal_amt = available_bal_amt +
                                                resit01.receipt_amt
                     WHERE  t_bank.cmpy_code = cmpy
                       AND  t_bank.bank_code = pr_bank.bank_code 
                  END IF 

		  LET t_bk_year    = year(resit01.receipt_date)
		  LET t_bk_period  = month(resit01.receipt_date)
		  LET t_clear_date = resit01.receipt_date

		  LET t_status_ind = "CL"
		  LET t_clear_ref = resit01.receipt_date using "ddmmyyyy"
		  LET t_tran_type = "DCR"

		  LET t_banktran.tran_date = resit01.receipt_date
		  LET t_banktran.credit_ref = resit01.receipt_date 
						using "ddmmyyyy"
		  LET t_banktran.desc2_text = resit01.receipt_date 
						using "dd/mm/yyyy"
                    
     		  insert into t_banktran
         	        (cmpy_code, bk_code_trn, 
			 tran_ref, tran_date,
          	         tran_code, credit_ref, 
			 tran_amt, desc1_text, 
			 desc2_text, tran_fund_cd, 
			 year_num, period_num,
          	         post_flag, bk_code_rec, 
		         entry_code, entry_date, 
		         verify_code, verify_date,
		         apprv_code, apprv_date,
		         status_ind, confirm_desc1, 
          	         tran_type)
     	  	  values
         	        (cmpy, pr_bank.bank_code, 
                         resit01.receipt_date,  t_banktran.tran_date,
          	         "DEP", t_banktran.credit_ref , 
			 resit01.receipt_amt, 
		         "Terimaan Bagi Pelajar (8MF.4gl): ",
			 t_banktran.desc2_text,
          	         "01", t_bk_year, t_bk_period,
		         "Y", pr_bank.bank_code,
          	         whom, today, 
		         whom, today, 
		         whom, today, 
		         "P","Merekod Terimaan Dari MPGS","O")
    
                  output to report laporan(cmpy,
                                           resit01.receipt_date,
                                           pr_bank.bank_code,
                                           pr_bank.cash_book_bal,
                                           pr_bank.available_bal_amt,
                                           resit01.receipt_amt,
                                           opening_cb, 
                                           opening_ab,
                                           run_bal_cb, 
                                           run_bal_ab,
                                           st_error ) 
               ELSE -- rekod bank tiada
                  LET status_to_update = "XX"
                  LET st_error = "TIADA REKOD BANK"
                  LET pr_bank.bank_code = "NOBANK" 
                  output to report laporan(cmpy,
                                           resit01.receipt_date,  
                                           pr_bank.bank_code,        
                                           pr_bank.cash_book_bal,    
                                           pr_bank.available_bal_amt,
                                           resit01.receipt_amt,       
                                           opening_cb,               
                                           opening_ab,               
                                           run_bal_cb,               
                                           run_bal_ab,               
                                           st_error )                

               END IF           
        END FOREACH    -- rekod01 
        finish report laporan 

        IF status_to_update = "OK" THEN -- tiada rekod yang bermasaalah  
           error "Kemaskini buku tunai di bank  OK"  
           
           BEGIN WORK;
 
           let query_text = " select * from t_bank "
           prepare cursor20 from query_text                       
           declare rekod20 cursor for cursor20                    
           FOREACH rekod20 INTO pr_bank20.*  -- rekod20             
                   UPDATE maindb:bank 
                   SET cash_book_bal     = nvl(cash_book_bal,0) +      
                                           pr_bank20.cash_book_bal,    
                       available_bal_amt = nvl(available_bal_amt,0) +  
                                           pr_bank20.available_bal_amt 
                   WHERE maindb:bank.cmpy_code= pr_bank20.cmpy_code   
                   AND   maindb:bank.bank_code= pr_bank20.bank_code   
           END FOREACH  -- rekod20 
  
           let cnt2 = 0                                                     
           let next_no = 0                                                 
           let query_text = " select * from t_banktran order by tran_date " 
           prepare cursor30 from query_text               
           declare rekod30 cursor for cursor30            
           FOREACH rekod30 INTO pr_banktran.*  -- rekod30   
                   let pr_thn = year(pr_banktran.tran_date)
                   let pr_mth = month(pr_banktran.tran_date) 
                   let tahun = pr_thn using "&&&&" 
                   let pr_yy = tahun[3,4]  
                   let pr_mm = pr_mth using "&&" 
                   let cnt2 = cnt2 + 1                                       
                   if cnt2 = 1 then -- permulaan rekod dibaca                
                 select max(tran_ref[5,10]) into next_no1 from maindb:banktran  
                      where cmpy_code = cmpy                                 
                      and   tran_ref[01,02] = pr_yy                          
                      and   tran_ref[03,04] = pr_mm                         
                      and   desc1_text =  "Terimaan Bagi Pelajar (8MF.4gl):" 
                      and   tran_ref[5,6] >= "15"    -- Tambah statement ini
                                                     -- kerana khas untuk rekod
                                                     -- pelajar dlm banktran
                                                    -- 23/9/05 
                      let next_no = (next_no1)  
                      let prev_thn = pr_thn                           
                      let prev_mth = pr_mth                           
                      #if next_no is null then let next_no = 0 end if  
                      if next_no is null then 
                         let next_no = 750000  -- Starting no untuk rekod  
                                               -- pelajar insert dalam table
                                               -- banktran (6 char yg akhir)
                                                    -- 23/9/05 
                      end if  
                      let next_no = next_no + 1                       
                   else  -- rekod kedua dan seterusnya                
                         -- sama period                                        
                      if pr_thn = prev_thn and pr_mth = prev_mth then          
                         let next_no = next_no + 1 -- jika sama period         
                      else -- period bertukar                                  
                         # let next_no = 0 
                          let next_no = 750000  -- Starting no untuk pelajar
                                                -- dalam table banktran 
                                                    -- 23/9/05 
                 select max(tran_ref[5,10]) into next_no1 from maindb:banktran  
                     where cmpy_code = cmpy                                 
                     and   tran_ref[01,02] = pr_yy                         
                     and   tran_ref[03,04] = pr_mm                         
                     and   desc1_text =  "Terimaan Bagi Pelajar (8MF.4gl):" 
                     and   tran_ref[5,6] >= "75"    
                         let next_no = (next_no1)  
                         let prev_thn = pr_thn                            
                         let prev_mth = pr_mth                            
                      #   if next_no is null then let next_no = 0 end if   
                      if next_no is null then 
                         let next_no = 750000  -- Starting no untuk rekod  
                                               -- pelajar insert dalam table
                                               -- banktran (6 char yg akhir)
                                                    -- 23/9/05 
                      end if  
                         let next_no = next_no + 1                        
                      end if -- pr_thn = prev_thn and pr_mth = prev_mth   
                   end if -- cnt2 = 1                                     
                   let tahun = pr_thn using "&&&&"  
                   let pr_banktran.tran_ref = tahun[3,4] using "&&",     
                                              pr_mth using "&&",     
                                              next_no using "&&&&&&" 
            error pr_banktran.desc2_text,"  ",pr_banktran.tran_ref,next_no1  
            -- sleep 8

                   insert into maindb:banktran values (pr_banktran.*)  
                   #let bil_no = pr_banktran.desc2_text[1,13] 
                   let bil_no = pr_banktran.credit_ref
 
           END FOREACH  -- rekod30                           

      	   let query_text2 = 
          " SELECT a.bil_no ",
	  " FROM rechead a, ftpfiledetail2_mpgs c",
          " WHERE a.receipt_date between '",date_from,"' and '",date_to,"'",
          " AND   a.bil_no = c.bil_no ",            
          " AND   a.rec_status = 'L' "
		
   	   prepare cursor02 from query_text2
   	   declare rekod02 cursor for cursor02

	   foreach rekod02 into t_bil_no 

                   update bilhead                                      
                   set bilhead.rec_status = "M"  #Pre-Post       
                   where bilhead.bil_no = t_bil_no   
                   and   bilhead.rec_status = "D" -- selepas update bayaran 
                                                                       
                   update rechead     
                   set rechead.rec_status = "M" #Pre-Posted  
                   where rechead.bil_no = t_bil_no   
                   and   rechead.rec_status = "L" -- selepas update bayaran 

	   end foreach # rekod02

           COMMIT WORK;

        ELSE -- terdapat rekod yang bermasaalah jadi semua tidak di update 
        error "ERROR - buku tunai di bank tidak dikemaskini sila semak LAPORAN" 
        END IF

        drop table t_hasil
        drop table t_bank
        drop table t_banktran
   	return true
END FUNCTION 		

FUNCTION f_create_temp() 

         CREATE TEMP TABLE t_hasil                                
               (cmpy_code char(4),
                cmpy_cat char(2),
                cmpy_new char(3),
                receipt_date date,
                receipt_no char(14),
                stud_no char(12),
                bil_no char(13),
                rec_id integer,
                fee_amt decimal(12,2))                               
                with  no log            

         CREATE TEMP TABLE t_bank 
               (cmpy_code char(4),
                bank_code char(9),
                cash_book_bal money(12,2),
                available_bal_amt money(12,2))
                with no log

         CREATE TEMP TABLE t_banktran
               (cmpy_code            char(4),    
                bk_code_trn          char(9),    
                branch_trn           char(2),    
                tran_ref             char(10),   
                tran_date            date,       
                tran_code            char(3),    
                debit_ref            char(16),   
                credit_ref           char(16),   
                tran_amt             money(12,2), 
                chg_amt              money(10,2), 
                desc1_text           char(40),   
                desc2_text           char(40),   
                tran_fund_cd         char(2),    
                year_num             smallint, 
                period_num           smallint, 
                post_flag            char(1),  
                bk_code_rec          char(9),  
                branch_rec           char(2),  
                rec_fund_cd          char(2),  
                entry_code           char(8),  
                entry_date           date,     
                verify_code          char(8),  
                verify_date          date,     
                apprv_code           char(8),  
                apprv_date           date,     
                status_ind           char(1),  
                confirm_desc1        char(40), 
                confirm_desc2        char(40), 
                confirm_desc3        char(40), 
                tran_type            char(1),  
                bk_sheet             smallint, 
                bk_seq               smallint, 
                kod_projek           char(12)) 
                with no log

END FUNCTION

function get_tranref(t_year_num, t_period_num,t_tran_type)                    
define                                                            
   pr_tranparms record like maindb:tranparms.*,                   
   pr_rowid integer,                                              
   t_year_num smallint,                                           
   t_period_num smallint,                                         
   seq char(4),                                                   
   t_tran_type char(2),                                           
   t_tran_ref  char(10)                                           
                                                                  
# tran_type 01-TRF, 02=DEP, 03=WDR, 04=FD's DEBTOR/General Journal
--let t_tran_type="05" -- untuk student                                              
                                                 
select rowid,* into pr_rowid,pr_tranparms.*      
   from maindb:tranparms                         
   where maindb:tranparms.cmpy_code = cmpy   
   and maindb:tranparms.year_num=t_year_num      
   and maindb:tranparms.period_num=t_period_num  
   and maindb:tranparms.tran_type=t_tran_type    
                                                 
if status=notfound then                           
   let pr_tranparms.cmpy_code=cmpy             
   let pr_tranparms.year_num=t_year_num           
   let pr_tranparms.period_num=t_period_num       
   let pr_tranparms.tran_type=t_tran_type         
   let pr_tranparms.next_seq=1                    
   let pr_tranparms.last_tran_date=today          
   let pr_tranparms.upd_id=whom                   
   let seq = pr_tranparms.next_seq using "&&&&"   
   let t_tran_ref = t_year_num using "&&&&"       
   let t_tran_ref = t_tran_ref[3,4], t_period_num using "&&", t_tran_type, seq 
   let pr_tranparms.next_seq = pr_tranparms.next_seq + 1                       
   insert into maindb:tranparms values (pr_tranparms.*)                        
else                                                                           
   let pr_tranparms.last_tran_date = today                                     
   let pr_tranparms.upd_id = whom                                              
   let seq = pr_tranparms.next_seq using "&&&&"                                
   let t_tran_ref = t_year_num using "&&&&"                                    
   let t_tran_ref = t_tran_ref[3,4], t_period_num using "&&", t_tran_type, seq 
   let pr_tranparms.next_seq = pr_tranparms.next_seq + 1                       
   update maindb:tranparms set * = pr_tranparms.* where rowid = pr_rowid       
end if                                                                         
                       
return t_tran_ref      
end function           

					#1000
REPORT laporan (pr_report)					#2000
	DEFINE pr_report 	
	RECORD
		cmpy_code LIKE bilhead.cmpy_code,
        	receipt_date LIKE rechead.receipt_date,
        	bank_code    LIKE rechead.reg_bk_code,
        	cash_book_bal LIKE maindb:bank.cash_book_bal,
        	available_bal_amt LIKE maindb:bank.available_bal_amt,
        	fee_amt DECIMAL(14,2),
        	#fee_amt LIKE bildtl.fee_amt,
        	#bil_no  LIKE bilhead.bil_no,
        	#rec_id  LIKE bilhead.rec_id,
        	#receipt_no LIKE rechead.receipt_no, 
                opening_cb LIKE maindb:bank.cash_book_bal,     
                opening_ab LIKE maindb:bank.available_bal_amt,
                run_bal_cb LIKE maindb:bank.cash_book_bal, 
                run_bal_ab LIKE maindb:bank.available_bal_amt,
                st_error char(20)  
	END RECORD
	DEFINE bil,offset1, offset2, offset3, offset4 	SMALLINT
        DEFINE cash_book_bal LIKE maindb:bank.cash_book_bal,
               available_bal_amt LIKE maindb:bank.available_bal_amt

   	OUTPUT 	LEFT MARGIN 0
      				BOTTOM MARGIN 6
      	ORDER BY pr_report.cmpy_code,
                 pr_report.receipt_date,
                 pr_report.bank_code
 
   	FORMAT

   	PAGE HEADER
                
		LET rpt_wid = 130 
      		LET rpt_note2 = "Laporan Kemaskini Buku Tunai"
		LET rpt_note3 = date_from using  "dd/mm/yyyy"," Hingga ",
                                date_to using "dd/mm/yyyy"

		LET offset1 = (rpt_wid - length("Universiti Teknologi MARA"))/2
		LET offset2 = (rpt_wid - length(rpt_note2))/2
                LET offset3 = (rpt_wid - length(rpt_note3))/2

		PRINT 	COLUMN 	001, "Sistem Kewangan Pelajar",
	      			COLUMN 	offset1, "Universiti Teknologi MARA",
	      			COLUMN 114, "Page: ", pageno using "<<<<"

        	PRINT 	COLUMN 	001, today, 1 space,time,
	      			COLUMN 	offset2, rpt_note2 clipped,
	      			COLUMN 	114, fgl_getenv("LOGNAME") 

        	PRINT	COLUMN offset3, rpt_note3 clipped,
                        COLUMN 114, "8MF"
                PRINT COLUMN 001, "Kod Bank : ", pr_report.bank_code
               PRINT COLUMN 001, "----------------------------------------",
                     COLUMN 041, "----------------------------------------",
                     COLUMN 081, "--------------------------------------------------"           
               PRINT COLUMN 001, "Kam",                                  
                     COLUMN 008, "Tarikh",                                  
                     COLUMN 052, "Jumlah Buku",                              
                     COLUMN 068, "Jumlah Tunai"    
               PRINT COLUMN 001, "pus",    
                     COLUMN 008, "Resit",    
                     COLUMN 018, "Kod Bank",
                     COLUMN 031, "Yuran Amaun(RM)",
                     COLUMN 053, "Tunai (RM)",    
                     COLUMN 069, "Semasa (RM)", 
                     COLUMN 085, "No. Bil", 
                     COLUMN 099, "No. Resit",
                     COLUMN 117, "Rekod ID"      

               PRINT COLUMN 001, "----------------------------------------",
                     COLUMN 041, "----------------------------------------",
           COLUMN 081, "--------------------------------------------------"           

		LET bil = 0


        BEFORE GROUP OF pr_report.cmpy_code 
               SKIP TO TOP OF PAGE
               PRINT COLUMN 001, pr_report.cmpy_code; 
#           PRINT COLUMN 047, pr_report.opening_cb USING "-,---,---,--&.&&", 
#                 COLUMN 065, pr_report.opening_ab USING "-,---,---,--&.&&"  

        BEFORE GROUP OF pr_report.receipt_date          
               PRINT COLUMN 006, pr_report.receipt_date using  "dd/mm/yyyy";
        BEFORE GROUP OF pr_report.bank_code   
               PRINT COLUMN 018, pr_report.bank_code; 
           PRINT COLUMN 047, pr_report.opening_cb USING "-,---,---,--&.&&",
                 COLUMN 065, pr_report.opening_ab USING "-,---,---,--&.&&"  
        
        ON EVERY ROW

           LET pr_report.cash_book_bal = 
               pr_report.cash_book_bal + pr_report.fee_amt
           LET pr_report.available_bal_amt = 
               pr_report.available_bal_amt + pr_report.fee_amt
           IF pr_report.st_error = "OK" THEN
              PRINT COLUMN 029, pr_report.fee_amt USING "-,---,---,--&.&&",
                    COLUMN 047, pr_report.run_bal_cb USING "-,---,---,--&.&&",
        	    COLUMN 065, pr_report.run_bal_ab USING "-,---,---,--&.&&"
           ELSE
              PRINT COLUMN 029, pr_report.fee_amt USING "-,---,---,--&.&&",   
                    COLUMN 047, pr_report.st_error
           END IF              
        AFTER GROUP OF pr_report.bank_code      
              PRINT COLUMN 001, "----------------------------------------",
                    COLUMN 041, "----------------------------------------",
                    COLUMN 081, "----------------------------------------",
                    COLUMN 121, "----------"                               
              PRINT COLUMN 001, "Jumlah : ", pr_report.bank_code,        
                    COLUMN 029, GROUP SUM(pr_report.fee_amt)               
                                USING "-,---,---,--&.&&"                   
              PRINT COLUMN 001, "----------------------------------------",
                    COLUMN 041, "----------------------------------------",
                    COLUMN 081, "----------------------------------------",
                    COLUMN 121, "----------"                               

        AFTER GROUP OF pr_report.receipt_date        
              PRINT COLUMN 001, "----------------------------------------",   
                    COLUMN 041, "----------------------------------------",   
                    COLUMN 081, "----------------------------------------",
                    COLUMN 121, "----------"    

              PRINT COLUMN 001, "Jumlah : ", pr_report.receipt_date  
                                using  "dd/mm/yyyy",  
                    COLUMN 029, GROUP SUM(pr_report.fee_amt) 
                                USING "-,---,---,--&.&&" 
              PRINT COLUMN 001, "----------------------------------------",   
                    COLUMN 041, "----------------------------------------",   
                    COLUMN 081, "----------------------------------------",
                    COLUMN 121, "----------"    

        AFTER GROUP OF pr_report.cmpy_code 
               PRINT COLUMN 001, "----------------------------------------",   
                     COLUMN 041, "----------------------------------------",   
                     COLUMN 081, "--------------------------------------------------"    

              PRINT COLUMN 001, "Jumlah : ",pr_report.cmpy_code, 
                    COLUMN 029, GROUP SUM(pr_report.fee_amt)        
                                USING "-,---,---,--&.&&"            

               PRINT COLUMN 001, "========================================",   
                     COLUMN 041, "========================================",   
                     COLUMN 081, "=================================================="    

        ON LAST ROW
                LET rpt_note2 = "TAMAT LAPORAN"
                LET offset2 = (rpt_wid - length(rpt_note2))/2
               PRINT COLUMN 001, "========================================", 
                     COLUMN 041, "========================================", 
                     COLUMN 081, "=================================================="
              PRINT COLUMN 001, "Jumlah Besar : ", 
                    COLUMN 029, sum(pr_report.fee_amt)     
                                USING "-,---,---,--&.&&"         
               PRINT COLUMN 001, "========================================", 
                     COLUMN 041, "========================================", 
                     COLUMN 081, "=================================================="
              PRINT COLUMN offset2,rpt_note2

END REPORT							#2000

 
