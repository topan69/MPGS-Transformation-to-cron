#------------------------------------------------------------------------------
# 8MF_VIEW.4gl - MPGS Cash Book Report Viewer (File + more)
# Uses the original REPORT laporan() with individual parameters.
# Writes a file in the current directory, displays with "more".
# Filename: 8mf_view_YYYYMMDD_HHMMSS.rpt
#------------------------------------------------------------------------------

DATABASE sisdb

GLOBALS
DEFINE 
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
      
    date_from, date_to   DATE,
    cmpy                 CHAR(4),
    whom                 CHAR(8),
    query_text           CHAR(900)

DEFINE c10, c20, c30, c40, c50 DECIMAL(14,2)
END GLOBALS

#------------------------------------------------------------------------------
# MAIN
#------------------------------------------------------------------------------
MAIN
    DATABASE sisdb
    IF STATUS != 0 THEN
        DISPLAY "ERROR: Cannot connect to sisdb"
        EXIT PROGRAM 1
    END IF
    
    DATABASE maindb
    IF STATUS != 0 THEN
        DISPLAY "ERROR: Cannot connect to maindb"
        EXIT PROGRAM 1
    END IF
    
    LET cmpy = "SA"
    LET whom = "ujang"
    
    OPEN WINDOW w_view AT 6,3 WITH FORM "8mf_view"
        ATTRIBUTE (BORDER, MESSAGE LINE FIRST)
    
    LET date_from = NULL
    LET date_to = NULL
    
    INPUT BY NAME date_from, date_to
        WITHOUT DEFAULTS
        
        BEFORE FIELD date_from
            DISPLAY "Enter dates in DD/MM/YYYY format" AT 5,1
            DISPLAY "From date: " TO date_from
            
        AFTER FIELD date_from
            IF date_from IS NULL THEN
                ERROR "From date is required"
                NEXT FIELD date_from
            END IF
            
        BEFORE FIELD date_to
            DISPLAY "To date: " TO date_to
            
        AFTER FIELD date_to
            IF date_to IS NULL THEN
                ERROR "To date is required"
                NEXT FIELD date_to
            END IF
            IF date_to < date_from THEN
                ERROR "To date must be >= From date"
                NEXT FIELD date_to
            END IF
    END INPUT
    
    IF int_flag THEN
        LET int_flag = FALSE
        DISPLAY "Exiting..."
        CLOSE WINDOW w_view
        EXIT PROGRAM 0
    END IF
    
    CLOSE WINDOW w_view
    CALL display_report()
    DISPLAY "Report viewer ended."
    
END MAIN

#------------------------------------------------------------------------------
# display_report - Uses original REPORT with individual parameters
#------------------------------------------------------------------------------
FUNCTION display_report()
DEFINE
    st_error            CHAR(20),
    prev_bank_code      CHAR(9),
    opening_cb          DECIMAL(14,2),
    opening_ab          DECIMAL(14,2),
    run_bal_cb          DECIMAL(14,2),
    run_bal_ab          DECIMAL(14,2),
    cnt2                INTEGER,
    total_all           DECIMAL(14,2),
    group_bank_total    DECIMAL(14,2),
    group_date_total    DECIMAL(14,2),
    group_company_total DECIMAL(14,2),
    current_bank        CHAR(9),
    current_date        DATE,
    first_row           INTEGER,
    row_count           INTEGER,
    date_from_str       CHAR(10),
    date_to_str         CHAR(10),
    filename            CHAR(40)

    DATABASE sisdb
    
    # Build the same aggregated query
    LET date_from_str = date_from USING "dd/mm/yyyy"
    LET date_to_str = date_to USING "dd/mm/yyyy"
    
    LET query_text = 
        "SELECT a.receipt_date, a.reg_bk_code, SUM(c.amn_sebenar) " ||
        "FROM ccrecinfo_mpgs dd, rechead a, ftpfiledetail2_mpgs c " ||
        "WHERE dd.bil_date BETWEEN '" || date_from_str || "' AND '" || date_to_str || "' " ||
        "AND dd.bil_no = a.bil_no " ||
        "AND a.bil_no = c.bil_no " ||
        "AND a.rec_status = 'L' " ||
        "GROUP BY a.receipt_date, a.reg_bk_code " ||
        "ORDER BY a.receipt_date, a.reg_bk_code"
    
    PREPARE cur_stmt FROM query_text
    DECLARE report_curs CURSOR FOR cur_stmt
    OPEN report_curs
    
    # Generate filename 
    SELECT TO_CHAR(CURRENT YEAR TO SECOND, "%d%m%Y_%H%M%S")
    	INTO filename
    	FROM systables
    	WHERE tabid = 1;

    LET filename = "8mf_view_", filename CLIPPED, ".rpt"
    
    # Start the report to the file
    START REPORT laporan TO filename
    
    LET cnt2 = 0
    LET total_all = 0
    LET group_company_total = 0
    LET first_row = 1
    LET current_bank = ""
    LET current_date = NULL
    LET group_bank_total = 0
    LET group_date_total = 0
    LET row_count = 0
    
    FOREACH report_curs INTO resit01.*
        LET row_count = row_count + 1
        
        # Get bank details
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
            
            IF first_row = 1 THEN
                LET prev_bank_code = pr_bank.bank_code
                LET opening_cb = pr_bank.cash_book_bal
                LET opening_ab = pr_bank.available_bal_amt
                LET run_bal_cb = pr_bank.cash_book_bal + resit01.receipt_amt
                LET run_bal_ab = pr_bank.available_bal_amt + resit01.receipt_amt
                LET current_bank = pr_bank.bank_code
                LET current_date = resit01.receipt_date
                LET group_bank_total = resit01.receipt_amt
                LET group_date_total = resit01.receipt_amt
                LET group_company_total = resit01.receipt_amt
                LET first_row = 0
            ELSE
                IF prev_bank_code <> pr_bank.bank_code THEN
                    LET prev_bank_code = pr_bank.bank_code
                    LET opening_cb = pr_bank.cash_book_bal
                    LET opening_ab = pr_bank.available_bal_amt
                    LET run_bal_cb = pr_bank.cash_book_bal + resit01.receipt_amt
                    LET run_bal_ab = pr_bank.available_bal_amt + resit01.receipt_amt
                    LET current_bank = pr_bank.bank_code
                    LET group_bank_total = resit01.receipt_amt
                ELSE
                    LET run_bal_cb = run_bal_cb + resit01.receipt_amt
                    LET run_bal_ab = run_bal_ab + resit01.receipt_amt
                    LET group_bank_total = group_bank_total + resit01.receipt_amt
                END IF
                
                IF current_date <> resit01.receipt_date THEN
                    LET current_date = resit01.receipt_date
                    LET group_date_total = resit01.receipt_amt
                ELSE
                    LET group_date_total = group_date_total + resit01.receipt_amt
                END IF
            END IF
            
            # Output to report using individual parameters (like original)
            OUTPUT TO REPORT laporan(cmpy,
                                     resit01.receipt_date,
                                     pr_bank.bank_code,
                                     pr_bank.cash_book_bal,
                                     pr_bank.available_bal_amt,
                                     resit01.receipt_amt,
                                     opening_cb,
                                     opening_ab,
                                     run_bal_cb,
                                     run_bal_ab,
                                     st_error)
            
            LET total_all = total_all + resit01.receipt_amt
            LET group_company_total = group_company_total + resit01.receipt_amt
            
        ELSE
            LET st_error = "TIADA REKOD BANK"
            # Use dummy bank code
            LET pr_bank.bank_code = "NOBANK"
            OUTPUT TO REPORT laporan(cmpy,
                                     resit01.receipt_date,
                                     pr_bank.bank_code,
                                     0,
                                     0,
                                     resit01.receipt_amt,
                                     0,
                                     0,
                                     0,
                                     0,
                                     st_error)
            LET cnt2 = cnt2 + 1
        END IF
        
    END FOREACH
    
    FINISH REPORT laporan
    CLOSE report_curs
    FREE report_curs
    
    # Display the report file using more
    RUN "more " || filename
    
    DISPLAY " "
    DISPLAY "Total rows processed: ", cnt2
    DISPLAY " "
    DISPLAY "Report file: ", filename
    DISPLAY "Report generated (read-only mode). No database updates performed."
    
END FUNCTION

#==============================================================================
# REPORT laporan - Identical to original, with all variables defined
#==============================================================================
REPORT laporan(cmpy_code, receipt_date, bank_code, cash_book_bal, 
               available_bal_amt, fee_amt, opening_cb, opening_ab,
               run_bal_cb, run_bal_ab, st_error)
    DEFINE cmpy_code          CHAR(4),
           receipt_date       DATE,
           bank_code          CHAR(9),
           cash_book_bal      DECIMAL(14,2),
           available_bal_amt  DECIMAL(14,2),
           fee_amt            DECIMAL(14,2),
           opening_cb         DECIMAL(14,2),
           opening_ab         DECIMAL(14,2),
           run_bal_cb         DECIMAL(14,2),
           run_bal_ab         DECIMAL(14,2),
           st_error           CHAR(20)
    
    # Local variables for report formatting (needed for PAGE HEADER)
    DEFINE bil, offset1, offset2, offset3, offset4 SMALLINT,
           rpt_wid SMALLINT,
           rpt_note2 CHAR(80),
           rpt_note3 CHAR(80)

    OUTPUT LEFT MARGIN 0 BOTTOM MARGIN 6
    ORDER BY cmpy_code,
             receipt_date,
             bank_code

    FORMAT

    PAGE HEADER
        LET rpt_wid = 130 
        LET rpt_note2 = "Laporan Kemaskini Buku Tunai"
        LET rpt_note3 = date_from USING "dd/mm/yyyy" || " Hingga " || date_to USING "dd/mm/yyyy"

        LET offset1 = (rpt_wid - LENGTH("Universiti Teknologi MARA")) / 2
        LET offset2 = (rpt_wid - LENGTH(rpt_note2)) / 2
        LET offset3 = (rpt_wid - LENGTH(rpt_note3)) / 2

        PRINT COLUMN 1, "Sistem Kewangan Pelajar",
              COLUMN offset1, "Universiti Teknologi MARA",
              COLUMN 114, "Page: ", pageno USING "<<<<"
        PRINT COLUMN 1, today, 1 SPACE, time,
              COLUMN offset2, rpt_note2 CLIPPED,
              COLUMN 114, fgl_getenv("LOGNAME")
        PRINT COLUMN offset3, rpt_note3 CLIPPED,
              COLUMN 114, "8MF"
        PRINT COLUMN 1, "Kod Bank : ", bank_code
        PRINT COLUMN 1, "----------------------------------------",
              COLUMN 41, "----------------------------------------",
              COLUMN 81, "--------------------------------------------------"
        PRINT COLUMN 1, "Kam",
              COLUMN 8, "Tarikh",
              COLUMN 52, "Jumlah Buku",
              COLUMN 68, "Jumlah Tunai"
        PRINT COLUMN 1, "pus",
              COLUMN 8, "Resit",
              COLUMN 18, "Kod Bank",
              COLUMN 31, "Yuran Amaun(RM)",
              COLUMN 53, "Tunai (RM)",
              COLUMN 69, "Semasa (RM)",
              COLUMN 85, "No. Bil",
              COLUMN 99, "No. Resit",
              COLUMN 117, "Rekod ID"
        PRINT COLUMN 1, "----------------------------------------",
              COLUMN 41, "----------------------------------------",
              COLUMN 81, "--------------------------------------------------"

        LET bil = 0

    BEFORE GROUP OF cmpy_code
        SKIP TO TOP OF PAGE
        PRINT COLUMN 1, cmpy_code

    BEFORE GROUP OF receipt_date
        PRINT COLUMN 6, receipt_date USING "dd/mm/yyyy"

    BEFORE GROUP OF bank_code
        PRINT COLUMN 18, bank_code
        PRINT COLUMN 47, opening_cb USING "-,---,---,--&.&&",
              COLUMN 65, opening_ab USING "-,---,---,--&.&&"

    ON EVERY ROW
        LET cash_book_bal = cash_book_bal + fee_amt
        LET available_bal_amt = available_bal_amt + fee_amt
        IF st_error = "OK" THEN
            PRINT COLUMN 29, fee_amt USING "-,---,---,--&.&&",
                  COLUMN 47, run_bal_cb USING "-,---,---,--&.&&",
                  COLUMN 65, run_bal_ab USING "-,---,---,--&.&&"
        ELSE
            PRINT COLUMN 29, fee_amt USING "-,---,---,--&.&&",
                  COLUMN 47, st_error
        END IF

    AFTER GROUP OF bank_code
        PRINT COLUMN 1, "----------------------------------------",
              COLUMN 41, "----------------------------------------",
              COLUMN 81, "----------------------------------------",
              COLUMN 121, "----------"
        PRINT COLUMN 1, "Jumlah : ", bank_code,
              COLUMN 29, GROUP SUM(fee_amt) USING "-,---,---,--&.&&"
        PRINT COLUMN 1, "----------------------------------------",
              COLUMN 41, "----------------------------------------",
              COLUMN 81, "----------------------------------------",
              COLUMN 121, "----------"

    AFTER GROUP OF receipt_date
        PRINT COLUMN 1, "----------------------------------------",
              COLUMN 41, "----------------------------------------",
              COLUMN 81, "----------------------------------------",
              COLUMN 121, "----------"
        PRINT COLUMN 1, "Jumlah : ", receipt_date USING "dd/mm/yyyy",
              COLUMN 29, GROUP SUM(fee_amt) USING "-,---,---,--&.&&"
        PRINT COLUMN 1, "----------------------------------------",
              COLUMN 41, "----------------------------------------",
              COLUMN 81, "----------------------------------------",
              COLUMN 121, "----------"

    AFTER GROUP OF cmpy_code
        PRINT COLUMN 1, "----------------------------------------",
              COLUMN 41, "----------------------------------------",
              COLUMN 81, "--------------------------------------------------"
        PRINT COLUMN 1, "Jumlah : ", cmpy_code,
              COLUMN 29, GROUP SUM(fee_amt) USING "-,---,---,--&.&&"
        PRINT COLUMN 1, "========================================",
              COLUMN 41, "========================================",
              COLUMN 81, "=================================================="

    ON LAST ROW
        LET rpt_note2 = "TAMAT LAPORAN"
        LET offset2 = (rpt_wid - LENGTH(rpt_note2)) / 2
        PRINT COLUMN 1, "========================================",
              COLUMN 41, "========================================",
              COLUMN 81, "=================================================="
        PRINT COLUMN 1, "Jumlah Besar : ",
              COLUMN 29, SUM(fee_amt) USING "-,---,---,--&.&&"
        PRINT COLUMN 1, "========================================",
              COLUMN 41, "========================================",
              COLUMN 81, "=================================================="
        PRINT COLUMN offset2, rpt_note2

END REPORT
