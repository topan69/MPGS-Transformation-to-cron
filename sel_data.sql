select bil_no 
from bildtl
where cmpy_code = "SA"
and bil_no in (
select bil_no
from bilhead
where cmpy_code = "SA"
and bil_date > "010124"
and rec_status = "F")
and fee_code in ("XX001", "XX410")
