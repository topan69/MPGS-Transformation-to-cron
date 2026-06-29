DATABASE maindb

FUNCTION itmhead(id,desc)

	DEFINE 	user_id		CHAR(8),
		sys_desc	CHAR(45),
		sys_date	CHAR(10),
		sys_time	CHAR(10),
		id		CHAR(8),
		desc,tmp	CHAR(45),
		idx1,idx2,i,j	smallint

	OPTIONS
        FORM LINE 1
	
	CLEAR SCREEN

	OPEN FORM f_ITMHEAD FROM "ITMHEAD"
	DISPLAY FORM f_ITMHEAD
	call fgl_drawbox(4,78,1,2)

	{let id = arg_val(0)
	
	for i = 1 to 8
	  if id[i,i] = "." then
	     let id[i,8] = " "
	     exit for
	  end if
	end for}

	let j = 0

	for i = 1 to 45
	  if desc[i] = " " then
	     let desc[i] = "@"
	  else
	     exit for
	  end if
	end for

	for i = 1 to 45  
	  if desc[i] != "@" then
	     let tmp = desc[i,45]
	     exit for
	  end if
	end for
	let desc = " "
	let idx1 = (45 -  length(tmp))/2

        for i = 1 to idx1
          let desc[i] = "@"
	end for
   
	let desc = desc clipped,tmp

	for i = 1 to 45
	  if desc[i,i] = "@" then
	     let desc[i,i] = " "
	  else
	     exit for
	  end if
	end for

	CASE id[1,1]
	WHEN "G"
	     LET sys_desc = "Sistem Lejer Am"
	WHEN "I"
	     LET sys_desc = "Sistem Inventori"
	WHEN "B"
	     LET sys_desc = "Sistem Belanjawan"
	WHEN "P"
	     LET sys_desc = "Sistem Bayaran"
	WHEN "R"
	     LET sys_desc = "Sistem Perolehan"
	WHEN "S"
	     LET sys_desc = "Sistem Gaji"
	WHEN "C"
	     LET sys_desc = "Sistem Pengurusan Wang"
	WHEN "A"
	     LET sys_desc = "Sistem Akaun Penerimaan"
	WHEN "F"
	     LET sys_desc = "Sistem Harta Tetap"
	WHEN "1"
	     LET sys_desc = "Sistem Pelajar"
	WHEN "2"
	     LET sys_desc = "Sistem Pendahuluan Dan Tuntutan"
	WHEN "4"
	     LET sys_desc = "Sistem Bayaran Biasiswa"
	WHEN "5"
	     LET sys_desc = "Sistem Pinjaman Kenderaan"
	WHEN "7"
	     LET sys_desc = "Sistem Pinjaman Komputer"
	WHEN "8"
	     LET sys_desc = "Sistem Kewangan Pelajar"
	OTHERWISE 
	     LET sys_desc = "Universiti Teknologi Mara"
	END CASE

	let idx2 = (45 - length(sys_desc))/2

	for i = 1 to idx2
	  let sys_desc = " ",sys_desc
	end for

	LET sys_date = TODAY
	LET sys_time = TIME 
	 LET user_id = fgl_getenv("LOGNAME")
    #select unique user into user_id from systables

	DISPLAY sys_date TO formonly.sys_date
	DISPLAY sys_time TO formonly.sys_time
	DISPLAY user_id  TO formonly.user_id
	DISPLAY id TO formonly.screen_id
	DISPLAY desc TO formonly.screen_desc
	DISPLAY sys_desc TO formonly.sys_desc

END FUNCTION
