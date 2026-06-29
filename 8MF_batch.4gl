#------------------------------------------------------------------------------
# 8MF_batch.4gl - Automated MPGS Cash Book Update
# Compatible with Informix 4GL (7.50, 14.10)
# No interactive elements. Date = TODAY. Skips RMS if no data.
#------------------------------------------------------------------------------

DATABASE sisdb

GLOBALS
DEFINE 
    g_batch_mode      CHAR(1),
    g_batch_cmpy      CHAR(4),
    g_batch_user      CHAR(8),
    g_log_file        CHAR(255),
    g_debug_mode      CHAR(1),
    
    resit01 
      RECORD
        receipt_date    LIKE rechead.receipt_date, 
        reg_bk_code     LIKE rechead.reg_bk_code, 
        receipt_amt     DECIMAL(14,2)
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
        cmpy_code         CHAR(4),                
        bank_code         CHAR(9),                
        cash_book_bal     MONEY(14,2),        
        available_bal_amt MONEY(14,2)    
      END RECORD,
      
    pr_banktran
      RECORD
        cmpy_code         CHAR(4),     
        bk_code_trn       CHAR(9),     
        branch_trn        CHAR(2),     
        tran_ref          CHAR(10),    
        tran_date         DATE,        
        tran_code         CHAR(3),     
        debit_ref         CHAR(16),   
        credit_ref        CHAR(16),   
        tran_amt          MONEY(14,2), 
        chg_amt           MONEY(10,2), 
        desc1_text        CHAR(40),   
        desc2_text        CHAR(40),   
        tran_fund_cd      CHAR(2),    
        year_num          SMALLINT,   
        period_num        SMALLINT,   
        post_flag         CHAR(1),  
        bk_code_rec       CHAR(9),  
        branch_rec        CHAR(2),  
        rec_fund_cd       CHAR(2),  
        entry_code        CHAR(8),  
        entry_date        DATE,     
        verify_code       CHAR(8),  
        verify_date       DATE,     
        apprv_code        CHAR(8),  
        apprv_date        DATE,     
        status_ind        CHAR(1),  
        confirm_desc1     CHAR(40), 
        confirm_desc2     CHAR(40), 
        confirm_desc3     CHAR(40), 
        tran_type         CHAR(1),  
        bk_sheet          SMALLINT, 
        bk_seq            SMALLINT, 
        kod_projek        CHAR(12) 
      END RECORD,
      
    g_post_run_num       SMALLINT,
    rec_cnt, cnt2        INTEGER,
    sy, cmpy             CHAR(4),
    whom                 CHAR(8),
    rpt_note, rpt_note1, rpt_note2, rpt_note3 CHAR(80),
    pr_output            CHAR(255),
    query_text2, query_text, where_part CHAR(900),
    print_option         CHAR(1),
    rpt_wid, x, pr_thn, pr_mth, prev_thn, prev_mth SMALLINT,
    next_no1             CHAR(6), 
    next_no              INTEGER, 
    pr_yy, pr_mm         CHAR(2), 
    rpt_date             DATE,
    pr_tran_type         CHAR(2), 
    rpt_time             CHAR(10),
    bil_no               CHAR(13),
    line1, line2         CHAR(80),
    offset1, offset2, offset3, hasil SMALLINT,
    cost_center          CHAR(6),
    tahun                CHAR(4),
    date_from, date_to   DATE,
    bank_code            CHAR(9),
    tkh_terima           DATE,
    g_retry_count        INTEGER,
    g_max_retry          INTEGER,
    g_row_count          INTEGER
    
DEFINE c10, c20, c30, c40, c50 DECIMAL(14,2)
END GLOBALS

#------------------------------------------------------------------------------
# MAIN - Batch entry point
#------------------------------------------------------------------------------
MAIN
    DEFINE ret_val INTEGER
    
    LET g_batch_mode = fgl_getenv("BATCH_MODE")
    LET g_batch_cmpy = fgl_getenv("BATCH_CMPY")
    LET g_batch_user = fgl_getenv("BATCH_USER")
    LET g_debug_mode = fgl_getenv("DEBUG_MODE")
    LET g_log_file = fgl_getenv("LOG_FILE")
    LET g_max_retry = 3
    LET g_retry_count = 0
    
    IF g_batch_user IS NULL OR g_batch_user = "" THEN
        LET g_batch_user = "batchuser"
    END IF
    
    IF g_batch_cmpy IS NULL OR g_batch_cmpy = "" THEN
        LET g_batch_cmpy = "UITM"
    END IF
    
    IF g_log_file IS NULL OR g_log_file = "" THEN
        LET g_log_file = "../logs/8mf_batch_" || 
                         CURRENT YEAR TO SECOND USING "%Y%m%d_%H%M%S" || 
                         ".log"
    END IF
    
    CALL batch_log("INFO", "8MF Batch Job Started")
    CALL batch_log("INFO", "Company: " || g_batch_cmpy || " User: " || g_batch_user)
    
    DATABASE maindb
    IF STATUS != 0 THEN
        CALL batch_log("FATAL", "Cannot connect to maindb - SQLCODE: " || SQLERRD(3))
        EXIT PROGRAM 1
    END IF
    CALL batch_log("INFO", "Connected to maindb")
    
    DATABASE sisdb
    IF STATUS != 0 THEN
        CALL batch_log("FATAL", "Cannot connect to sisdb - SQLCODE: " || SQLERRD(3))
        EXIT PROGRAM 1
    END IF
    CALL batch_log("INFO", "Connected to sisdb")
    
    LET cmpy = g_batch_cmpy
    LET whom = g_batch_user
    
    LET ret_val = 0
    
    WHILE g_retry_count < g_max_retry
        IF f_proses_batch() = TRUE THEN
            CALL batch_log("INFO", "8MF Batch completed successfully")
            LET ret_val = 0
            EXIT WHILE
        ELSE
            LET g_retry_count = g_retry_count + 1
            CALL batch_log("WARNING", "Batch failed, retry " || 
                          g_retry_count USING "<<>>" || " of " || g_max_retry)
            
            IF g_retry_count < g_max_retry THEN
                RUN "sleep 60"
            ELSE
                LET ret_val = 1
            END IF
        END IF
    END WHILE
    
    EXIT PROGRAM ret_val
    
END MAIN

#------------------------------------------------------------------------------
# f_proses_batch - Main processing logic (with no-data check)
#------------------------------------------------------------------------------
FUNCTION f_proses_batch()
DEFINE
    t_status_ind        CHAR(2),
    t_bk_year           SMALLINT,
    t_bk_period         SMALLINT,
    t_tran_type         CHAR(3),
    t_clear_ref         CHAR(16),
    t_clear_date        DATE,
    t_banktran          RECORD LIKE maindb:banktran.*,
    st_error            CHAR(20),
    status_to_update    CHAR(2), 
    t_bil_no            LIKE bilhead.bil_no,
    prev_bank_code      CHAR(9),
    opening_cb          DECIMAL(14,2),
    opening_ab          DECIMAL(14,2),
    run_bal_cb          DECIMAL(14,2),
    run_bal_ab          DECIMAL(14,2),
    t_row_count         INTEGER,
    t_count             INTEGER,
    row_count           INTEGER

    DATABASE maindb
    
    CALL batch_log("INFO", "f_proses_batch started")
    
    LET date_from = TODAY
    LET date_to = TODAY
    
    CALL batch_log("INFO", "Processing date: " || date_from USING "yyyy-mm-dd")
    
    # -----------------------------------------------------------------
    # Check if any data exists for the date range
    # -----------------------------------------------------------------
    LET query_text = 
        "SELECT COUNT(*) ",
        "FROM ccrecinfo_mpgs dd, rechead a, ftpfiledetail2_mpgs c ",
        "WHERE dd.bil_date BETWEEN '", date_from USING "%Y-%m-%d", 
        "' AND '", date_to USING "%Y-%m-%d", "' ",
        "AND dd.bil_no = a.bil_no ",
        "AND a.bil_no = c.bil_no ",
        "AND a.rec_status = 'L'"
    
    PREPARE cnt_stmt FROM query_text
    DECLARE cnt_curs CURSOR FOR cnt_stmt
    OPEN cnt_curs
    FETCH cnt_curs INTO row_count
    CLOSE cnt_curs
    FREE cnt_curs
    
    IF row_count IS NULL OR row_count = 0 THEN
        CALL batch_log("INFO", "No receipts found for " || date_from USING "yyyy-mm-dd" || 
                       ". Exiting without RMS registration or bank updates.")
        RETURN TRUE
    END IF
    
    CALL batch_log("INFO", "Found " || row_count || " receipts. Proceeding with RMS and bank update.")
    
    # -----------------------------------------------------------------
    # Register RMS report only when data exists
    # -----------------------------------------------------------------
    CALL upd_rms_batch(cmpy, whom, "1", 132, "8MF_BATCH", 
                       "Laporan Kemaskini Buku Tunai (Batch)")
    
    CALL batch_log("INFO", "RMS report output: " || pr_output)
    
    DATABASE sisdb
    
    START REPORT laporan_batch TO pr_output
    
    CALL f_create_temp_batch()
    CALL batch_log("INFO", "Temporary tables created")
    
    LET query_text = 
        "SELECT a.receipt_date, a.reg_bk_code, SUM(c.amn_sebenar) ",
        "FROM ccrecinfo_mpgs dd, rechead a, ftpfiledetail2_mpgs c ",
        "WHERE dd.bil_date BETWEEN '", date_from USING "%Y-%m-%d", 
        "' AND '", date_to USING "%Y-%m-%d", "' ",
        "AND dd.bil_no = a.bil_no ",
        "AND a.bil_no = c.bil_no ",
        "AND a.rec_status = 'L' ",
        "GROUP BY a.receipt_date, a.reg_bk_code"
    
    IF g_debug_mode = "Y" THEN
        CALL batch_log("DEBUG", "Query: " || query_text)
    END IF
    
    PREPARE cursor01 FROM query_text
    DECLARE rekod01 CURSOR FOR cursor01
    
    LET rec_cnt = 0 
    LET cnt2 = 0
    LET status_to_update = "OK"
    LET t_row_count = 0
    
    FOREACH rekod01 INTO resit01.*
        LET t_row_count = t_row_count + 1
        
        IF g_debug_mode = "Y" AND MOD(t_row_count, 100) = 0 THEN
            CALL batch_log("DEBUG", "Processed " || t_row_count || " rows")
        END IF
        
        SELECT a.bank_code, a.acct_code, a.bank_acct_num,
               NVL(a.cash_book_bal, 0), NVL(a.available_bal_amt, 0)
        INTO pr_bank.bank_code, pr_bank.acct_code, pr_bank.bank_acct_num, 
             pr_bank.cash_book_bal, pr_bank.available_bal_amt
        FROM maindb:bank a, bankinfo b 
        WHERE b.bk_code = resit01.reg_bk_code  
        AND b.reg_acct_no = a.bank_acct_num  
        AND a.cmpy_code = cmpy
        
        IF STATUS = 0 THEN
            LET st_error = "OK"    
            LET cnt2 = cnt2 + 1
            
            IF cnt2 = 1 THEN
                LET prev_bank_code = pr_bank.bank_code
                LET opening_cb = pr_bank.cash_book_bal
                LET opening_ab = pr_bank.available_bal_amt
                LET run_bal_cb = pr_bank.cash_book_bal
                LET run_bal_ab = pr_bank.available_bal_amt
            END IF
            
            IF prev_bank_code <> pr_bank.bank_code THEN
                LET prev_bank_code = pr_bank.bank_code          
                LET opening_cb = pr_bank.cash_book_bal         
                LET opening_ab = pr_bank.available_bal_amt     
                LET run_bal_cb = pr_bank.cash_book_bal + resit01.receipt_amt     
                LET run_bal_ab = pr_bank.available_bal_amt + resit01.receipt_amt 
            ELSE
                LET run_bal_cb = run_bal_cb + resit01.receipt_amt 
                LET run_bal_ab = run_bal_ab + resit01.receipt_amt  
            END IF
            
            SELECT COUNT(*) INTO t_count FROM t_bank
            WHERE cmpy_code = cmpy AND bank_code = pr_bank.bank_code
            
            IF t_count = 0 THEN
                INSERT INTO t_bank(cmpy_code, bank_code, cash_book_bal, available_bal_amt)
                VALUES (cmpy, pr_bank.bank_code, resit01.receipt_amt, resit01.receipt_amt)
            ELSE
                UPDATE t_bank
                SET cash_book_bal = cash_book_bal + resit01.receipt_amt,
                    available_bal_amt = available_bal_amt + resit01.receipt_amt
                WHERE t_bank.cmpy_code = cmpy
                AND t_bank.bank_code = pr_bank.bank_code
            END IF
            
            LET t_bk_year = YEAR(resit01.receipt_date)
            LET t_bk_period = MONTH(resit01.receipt_date)
            LET t_clear_date = resit01.receipt_date
            
            LET t_banktran.tran_date = resit01.receipt_date
            LET t_banktran.credit_ref = resit01.receipt_date USING "ddmmyyyy"
            LET t_banktran.desc2_text = resit01.receipt_date USING "dd/mm/yyyy"
            
            INSERT INTO t_banktran
                (cmpy_code, bk_code_trn, tran_ref, tran_date,
                 tran_code, credit_ref, tran_amt, desc1_text, 
                 desc2_text, tran_fund_cd, year_num, period_num,
                 post_flag, bk_code_rec, entry_code, entry_date,
                 verify_code, verify_date, apprv_code, apprv_date,
                 status_ind, confirm_desc1, tran_type)
            VALUES
                (cmpy, pr_bank.bank_code, resit01.receipt_date, t_banktran.tran_date,
                 "DEP", t_banktran.credit_ref, resit01.receipt_amt,
                 "Terimaan Bagi Pelajar (8MF_BATCH): ", t_banktran.desc2_text,
                 "01", t_bk_year, t_bk_period,
                 "Y", pr_bank.bank_code, whom, CURRENT,
                 whom, CURRENT, whom, CURRENT,
                 "P", "Merekod Terimaan Dari MPGS", "O")
            
            OUTPUT TO REPORT laporan_batch(cmpy, resit01.receipt_date, 
                                           pr_bank.bank_code,
                                           pr_bank.cash_book_bal, 
                                           pr_bank.available_bal_amt,
                                           resit01.receipt_amt, 
                                           opening_cb, opening_ab,
                                           run_bal_cb, run_bal_ab, st_error)
        ELSE
            LET status_to_update = "XX"
            LET st_error = "TIADA REKOD BANK"
            LET pr_bank.bank_code = "NOBANK"
            CALL batch_log("ERROR", "Bank not found: " || resit01.reg_bk_code)
            
            OUTPUT TO REPORT laporan_batch(cmpy, resit01.receipt_date, 
                                           pr_bank.bank_code,
                                           pr_bank.cash_book_bal, 
                                           pr_bank.available_bal_amt,
                                           resit01.receipt_amt, 
                                           opening_cb, opening_ab,
                                           run_bal_cb, run_bal_ab, st_error)
        END IF
    END FOREACH
    
    FINISH REPORT laporan_batch
    CALL batch_log("INFO", "Report completed. Rows: " || t_row_count)
    
    IF status_to_update = "OK" THEN
        CALL batch_log("INFO", "Proceeding with database updates")
        
        BEGIN WORK
        
        DECLARE rekod20 CURSOR FOR SELECT * FROM t_bank
        FOREACH rekod20 INTO pr_bank20.*
            UPDATE maindb:bank 
            SET cash_book_bal = NVL(cash_book_bal, 0) + pr_bank20.cash_book_bal,    
                available_bal_amt = NVL(available_bal_amt, 0) + pr_bank20.available_bal_amt 
            WHERE maindb:bank.cmpy_code = pr_bank20.cmpy_code   
            AND maindb:bank.bank_code = pr_bank20.bank_code
        END FOREACH
        
        LET cnt2 = 0
        LET next_no = 0
        
        DECLARE rekod30 CURSOR FOR SELECT * FROM t_banktran ORDER BY tran_date
        FOREACH rekod30 INTO pr_banktran.*
            LET pr_thn = YEAR(pr_banktran.tran_date)
            LET pr_mth = MONTH(pr_banktran.tran_date)
            LET tahun = pr_thn
            LET pr_yy = tahun[3,4]
            LET pr_mm = pr_mth USING "&&"
            LET cnt2 = cnt2 + 1
            
            IF cnt2 = 1 THEN
                SELECT MAX(SUBSTR(tran_ref, 5, 6)) INTO next_no1 
                FROM maindb:banktran  
                WHERE cmpy_code = cmpy                                 
                AND SUBSTR(tran_ref, 1, 2) = pr_yy                          
                AND SUBSTR(tran_ref, 3, 2) = pr_mm                         
                AND desc1_text = "Terimaan Bagi Pelajar (8MF_BATCH):"
                
                IF next_no1 IS NULL THEN
                    LET next_no = 750000
                ELSE
                    LET next_no = next_no1
                END IF
                
                LET prev_thn = pr_thn                           
                LET prev_mth = pr_mth
                LET next_no = next_no + 1
            ELSE
                IF pr_thn = prev_thn AND pr_mth = prev_mth THEN
                    LET next_no = next_no + 1
                ELSE
                    SELECT MAX(SUBSTR(tran_ref, 5, 6)) INTO next_no1 
                    FROM maindb:banktran  
                    WHERE cmpy_code = cmpy                                 
                    AND SUBSTR(tran_ref, 1, 2) = pr_yy                         
                    AND SUBSTR(tran_ref, 3, 2) = pr_mm                         
                    AND desc1_text = "Terimaan Bagi Pelajar (8MF_BATCH):"
                    
                    IF next_no1 IS NULL THEN
                        LET next_no = 750000
                    ELSE
                        LET next_no = next_no1
                    END IF
                    
                    LET prev_thn = pr_thn                            
                    LET prev_mth = pr_mth
                    LET next_no = next_no + 1
                END IF
            END IF
            
            LET tahun = pr_thn
            LET pr_banktran.tran_ref = tahun[3,4] || pr_mth USING "&&" || 
                                       next_no USING "&&&&&&"
            
            INSERT INTO maindb:banktran VALUES (pr_banktran.*)
            LET bil_no = pr_banktran.credit_ref
        END FOREACH
        
        CALL batch_log("INFO", "Inserted " || cnt2 || " bank transactions")
        
        LET query_text2 = 
            "SELECT DISTINCT a.bil_no ",
            "FROM rechead a, ftpfiledetail2_mpgs c ",
            "WHERE a.receipt_date BETWEEN '", date_from USING "%Y-%m-%d", 
            "' AND '", date_to USING "%Y-%m-%d", "' ",
            "AND a.bil_no = c.bil_no ",
            "AND a.rec_status = 'L' "
        
        PREPARE cursor02 FROM query_text2
        DECLARE rekod02 CURSOR FOR cursor02
        
        LET t_row_count = 0
        FOREACH rekod02 INTO t_bil_no
            UPDATE bilhead                                      
            SET bilhead.rec_status = "M"
            WHERE bilhead.bil_no = t_bil_no   
            AND bilhead.rec_status = "D"
            
            UPDATE rechead     
            SET rechead.rec_status = "M"
            WHERE rechead.bil_no = t_bil_no   
            AND rechead.rec_status = "L"
            
            LET t_row_count = t_row_count + 1
        END FOREACH
        
        CALL batch_log("INFO", "Updated " || t_row_count || " receipts to 'M'")
        
        COMMIT WORK
        CALL batch_log("INFO", "Transaction COMMITTED")
        
    ELSE
        CALL batch_log("ERROR", "Errors detected - Transaction ROLLED BACK")
        ROLLBACK WORK
    END IF
    
    DROP TABLE t_hasil
    DROP TABLE t_bank
    DROP TABLE t_banktran
    
    CALL batch_log("INFO", "f_proses_batch completed")
    RETURN (status_to_update = "OK")
    
END FUNCTION

#------------------------------------------------------------------------------
# f_create_temp_batch - Create temporary tables
#------------------------------------------------------------------------------
FUNCTION f_create_temp_batch()
    
    CALL batch_log("DEBUG", "Creating temp tables")
    
    CREATE TEMP TABLE t_hasil                                
        (cmpy_code CHAR(4),
         cmpy_cat CHAR(2),
         cmpy_new CHAR(3),
         receipt_date DATE,
         receipt_no CHAR(14),
         stud_no CHAR(12),
         bil_no CHAR(13),
         rec_id INTEGER,
         fee_amt DECIMAL(14,2))                               
        WITH NO LOG
    
    CREATE TEMP TABLE t_bank 
        (cmpy_code CHAR(4),
         bank_code CHAR(9),
         cash_book_bal MONEY(14,2),
         available_bal_amt MONEY(14,2))
        WITH NO LOG
    
    CREATE TEMP TABLE t_banktran
        (cmpy_code            CHAR(4),    
         bk_code_trn          CHAR(9),    
         branch_trn           CHAR(2),    
         tran_ref             CHAR(10),   
         tran_date            DATE,       
         tran_code            CHAR(3),    
         debit_ref            CHAR(16),   
         credit_ref           CHAR(16),   
         tran_amt             MONEY(14,2), 
         chg_amt              MONEY(10,2), 
         desc1_text           CHAR(40),   
         desc2_text           CHAR(40),   
         tran_fund_cd         CHAR(2),    
         year_num             SMALLINT, 
         period_num           SMALLINT, 
         post_flag            CHAR(1),  
         bk_code_rec          CHAR(9),  
         branch_rec           CHAR(2),  
         rec_fund_cd          CHAR(2),  
         entry_code           CHAR(8),  
         entry_date           DATE,     
         verify_code          CHAR(8),  
         verify_date          DATE,     
         apprv_code           CHAR(8),  
         apprv_date           DATE,     
         status_ind           CHAR(1),  
         confirm_desc1        CHAR(40), 
         confirm_desc2        CHAR(40), 
         confirm_desc3        CHAR(40), 
         tran_type            CHAR(1),  
         bk_sheet             SMALLINT, 
         bk_seq               SMALLINT, 
         kod_projek           CHAR(12)) 
        WITH NO LOG
    
    CALL batch_log("DEBUG", "Temp tables created")
    
END FUNCTION

#------------------------------------------------------------------------------
# upd_rms_batch - Non-interactive RMS registration (called only when data exists)
#------------------------------------------------------------------------------
FUNCTION upd_rms_batch(cmpy, whom, pr_security_ind, pr_report_width_num, 
                       pr_report_pgm_text, pr_report_text)
DEFINE
    cmpy                  CHAR(4),
    whom                  CHAR(8),
    pr_security_ind       CHAR(1),
    pr_report_width_num   SMALLINT,
    pr_report_pgm_text    CHAR(60),
    pr_report_text        CHAR(80),
    pr_rms                RECORD LIKE rmsreps.*,
    nxtrep                INTEGER,
    t_rowid               INTEGER,
    t_rms                 RECORD LIKE rmsreps.*

    BEGIN WORK
    
    SELECT next_report_num INTO nxtrep
    FROM rmsparm
    WHERE cmpy_code = cmpy
    FOR UPDATE
    
    IF STATUS = NOTFOUND THEN
        LET nxtrep = 1
        INSERT INTO rmsparm (cmpy_code, order_hold_flag, order_print_text,
                            inv_hold_flag, inv_print_text, inv_print_qty, next_report_num)
        VALUES (cmpy, "Y", " ", "Y", " ", 1, 2)
    ELSE
        IF nxtrep >= 99999 THEN
            UPDATE rmsparm SET next_report_num = 1 WHERE cmpy_code = cmpy
        ELSE
            UPDATE rmsparm SET next_report_num = nxtrep + 1 WHERE cmpy_code = cmpy
        END IF
    END IF
    
    COMMIT WORK
    
    LET pr_rms.cmpy_code = cmpy
    LET pr_rms.report_code = nxtrep
    LET pr_rms.report_text = pr_report_text
    LET pr_rms.entry_code = whom
    LET pr_rms.status_text = "To be Printed"
    LET pr_rms.security_ind = pr_security_ind
    LET pr_rms.report_date = TODAY
    LET pr_rms.report_pgm_text = pr_report_pgm_text
    LET pr_rms.report_time = CURRENT HOUR TO MINUTE USING "HH:MI"
    LET pr_rms.report_width_num = pr_report_width_num
    
    SELECT ROWID, * INTO t_rowid, t_rms.* FROM rmsreps
    WHERE cmpy_code = cmpy AND report_code = nxtrep
    
    IF STATUS = NOTFOUND THEN
        INSERT INTO rmsreps VALUES (pr_rms.*)
    ELSE
        UPDATE rmsreps SET * = pr_rms.* WHERE ROWID = t_rowid
    END IF
    
    LET pr_output = "../reports/" || cmpy || "." || nxtrep USING "<<<<<<<<<<"
    
END FUNCTION

#------------------------------------------------------------------------------
# batch_log - Simple logging function
#------------------------------------------------------------------------------
FUNCTION batch_log(severity, msg)
DEFINE
    severity      CHAR(10),
    msg           CHAR(200),
    log_entry     CHAR(255),
    timestamp_str CHAR(30)
    
    LET timestamp_str = CURRENT YEAR TO SECOND USING "%Y-%m-%d %H:%M:%S"
    LET log_entry = timestamp_str || " [" || severity || "] " || msg
    
    RUN "logger -t 8MF_BATCH " || severity || " " || msg 2>/dev/null
    
    IF g_log_file IS NOT NULL AND g_log_file != "" THEN
        RUN "echo '" || log_entry || "' >> " || g_log_file 2>/dev/null
    END IF
    
    DISPLAY log_entry
    
END FUNCTION

#------------------------------------------------------------------------------
# REPORT laporan_batch - Simplified batch report
#------------------------------------------------------------------------------
REPORT laporan_batch(pr_report)
DEFINE pr_report
    RECORD
        cmpy_code           CHAR(4),
        receipt_date        DATE,
        bank_code           CHAR(9),
        cash_book_bal       DECIMAL(14,2),
        available_bal_amt   DECIMAL(14,2),
        fee_amt             DECIMAL(14,2),
        opening_cb          DECIMAL(14,2),     
        opening_ab          DECIMAL(14,2),
        run_bal_cb          DECIMAL(14,2), 
        run_bal_ab          DECIMAL(14,2),
        st_error            CHAR(20)  
    END RECORD

    OUTPUT LEFT MARGIN 0 BOTTOM MARGIN 6
    ORDER BY pr_report.cmpy_code, pr_report.receipt_date, pr_report.bank_code

    FORMAT
    
    PAGE HEADER
        PRINT COLUMN 1, "DATE: ", TODAY USING "dd/mm/yyyy", 
              COLUMN 25, "8MF BATCH - MPGS Cash Book Update",
              COLUMN 70, "PAGE: ", PAGENO USING "<<<<"
        PRINT COLUMN 1, "================================================================================"
        PRINT COLUMN 1, "CMPY", 
              COLUMN 10, "RECEIPT DATE",
              COLUMN 25, "BANK CODE",
              COLUMN 38, "FEE AMT (RM)",
              COLUMN 55, "RUNNING BAL",
              COLUMN 70, "STATUS"
        PRINT COLUMN 1, "--------------------------------------------------------------------------------"
    
    BEFORE GROUP OF pr_report.cmpy_code
        SKIP TO TOP OF PAGE
    
    BEFORE GROUP OF pr_report.receipt_date
        PRINT COLUMN 8, pr_report.receipt_date USING "dd/mm/yyyy"
    
    BEFORE GROUP OF pr_report.bank_code
        PRINT COLUMN 23, pr_report.bank_code
    
    ON EVERY ROW
        IF pr_report.st_error = "OK" THEN
            PRINT COLUMN 36, pr_report.fee_amt USING "----------,&--.&&",
                  COLUMN 55, pr_report.run_bal_cb USING "----------,&--.&&",
                  COLUMN 70, "OK"
        ELSE
            PRINT COLUMN 36, pr_report.fee_amt USING "----------,&--.&&",
                  COLUMN 70, pr_report.st_error
        END IF
    
    AFTER GROUP OF pr_report.bank_code
        PRINT COLUMN 1, "--------------------------------------------------------------------------------"
        PRINT COLUMN 25, "Bank Subtotal: ",
              COLUMN 36, GROUP SUM(pr_report.fee_amt) USING "----------,&--.&&"
    
    AFTER GROUP OF pr_report.receipt_date
        PRINT COLUMN 25, "Date Subtotal: ",
              COLUMN 36, GROUP SUM(pr_report.fee_amt) USING "----------,&--.&&"
    
    AFTER GROUP OF pr_report.cmpy_code
        PRINT COLUMN 1, "================================================================================"
        PRINT COLUMN 25, "Company Total: ",
              COLUMN 36, GROUP SUM(pr_report.fee_amt) USING "----------,&--.&&"
    
    ON LAST ROW
        PRINT COLUMN 1, "================================================================================"
        PRINT COLUMN 25, "GRAND TOTAL: ",
              COLUMN 36, SUM(pr_report.fee_amt) USING "----------,&--.&&"
        PRINT COLUMN 1, "================================================================================"
        PRINT COLUMN 30, "*** END OF BATCH REPORT ***"

END REPORT