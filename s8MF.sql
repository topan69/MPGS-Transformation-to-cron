{
SELECT a.receipt_date, 
       a.reg_bk_code, 
	  sum(c.amn_sebenar) 
	  FROM ccrecinfo_mpgs dd, rechead a, ftpfiledetail2_mpgs c 
	  WHERE dd.bil_date between "041226" and  "041226"
	  AND   dd.bil_no = a.bil_no 
	  AND   a.bil_no = c.bil_no 
	  AND   a.rec_status = 'L' 
	  GROUP BY a.receipt_date, a.reg_bk_code
	  }

select *
from maindb:banktran
where cmpy_code = "SA"
and bk_code_trn = "RHB8155"
and tran_date = "041226"

