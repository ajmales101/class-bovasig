--------------------------------------------------------
--  DDL for Procedure TRN_TO_UPDATE_268325
--------------------------------------------------------
set define off;

  CREATE OR REPLACE EDITIONABLE PROCEDURE "BOVASIG"."TRN_TO_UPDATE_268325" as

/* differences from https://bovjira.bov.com:8443/browse/CPRD-11561
*/

begin

execute immediate 'truncate table STMT_0911_TO_UPDATE';


insert into STMT_0911_TO_UPDATE
(
id_now      ,
  acc ,
  totalcr_new ,
  totaldr_new ,
  initial_balance_new ,
  bank_date
)
with stmt_0911 as
(
  select * from bovasig.bv_statements a--Unele sunt gresite la initial balance total dr total cr
  where (1=1)
  and bank_date=to_date('09/11/2024','dd/mm/yyyy')
  and bv_process=268325
)
,
ultim_extras as( --ultim extras pentru verificare sold final cu sold initial
    select * from
    (select row_number() over (partition by bv_Account_number order by bv_stmt_number desc,bv_date_created desc) rn,s.*
    from bovasig.bv_statements s where(1=1)
    and bank_date<to_date('09/11/2024','dd/mm/yyyy')
    )where rn=1
)
,stmt_0911_gresite as (--5096 gresite
  select stmt_0911.BV_ACCOUNT_NUMBER as acc,stmt_0911.bv_id as id_now,ultim_extras.bv_id as id_ultim
  ,stmt_0911.BV_STMT_NUMBER as no_now, ultim_extras.BV_STMT_NUMBER as no_ultim
  ,stmt_0911.BV_INITIAL_BALANCE initial_balance_now, ultim_extras.BV_final_BALANCE final_balance_ultim,stmt_0911.BV_FINAL_BALANCE as final_balance_now,stmt_0911.total_cr as TOTAL_CR_NOW, stmt_0911.total_dr as total_dr_now
  ,stmt_0911.bank_date as bd0911
  from stmt_0911 left join ultim_extras on (stmt_0911.bv_Account_number=ultim_extras.bv_Account_number)
  where (1=1)
  --and stmt_0911.bv_initial_balance  <> nvl(ultim_extras.bv_final_balance,0)
  and stmt_0911.bv_account_number  in (select DISTINCT ac_no from bovasig.stg_transactions_268325 where trn_dt= '09-NOV-2024')
)
,trn_911_stmt_gresite_now as(

    select a.ac_no
              ,sum(case when future_trn_flag='N' then case when drcr_ind='D'
                   then 0 else nvl(fcy_amount,lcy_amount) end else 0 end ) totalCR_new
              ,sum(case when future_trn_flag='N' then case when drcr_ind='C'
                   then 0 else nvl(fcy_amount,lcy_amount) end else 0 end )  totalDR_new
              ,sum(case when future_trn_flag='Y' then case when drcr_ind='D'
                   then 0 else nvl(fcy_amount,lcy_amount) end else 0 end )  totalFutureCR_new
              ,sum(case when future_trn_flag='Y' then case when drcr_ind='C'
                   then 0 else nvl(fcy_amount,lcy_amount) end else 0 end ) totalFutureDR_new
    from bovasig.stg_transactions_268325 a
    inner join stmt_0911_gresite b on (a.ac_no=b.acc)
    where a.process_number=268325 and  a.dont_showin_stmt='N'
     group by a.ac_no

     /*
       bv.accset_initial_balance = nvl(bv.acy_curr_balance,0) -
                              nvl(baza.totalCR,0) +
                              nvl(baza.totalDR,0) -
                              nvl(totalFutureCR,0) +
                              nvl(totalFutureDR,0)
     */
)
,stmt_0911_to_update as (
  select ID_NOW,ACC,TOTALCR_NEW,TOTALDR_NEW,INITIAL_BALANCE_NEW,bd0911 as BANK_DATE FROM (
  select * from (
  select a.*, abs(a.initial_balance_now-a.final_balance_ultim) as diff_now_ultim_initb_finalb,
  abs( abs(TOTAL_CR_NOW-TOTAL_DR_NOW) -abs (TOTALCR_new-TOTALDR_new)) as diff_total_dr_cr, final_balance_ultim + totalcr_new-totaldr_new as final_balance_new, a.final_balance_ultim as initial_balance_new ,

  b.* from stmt_0911_gresite a
  left join trn_911_stmt_gresite_now b on (a.acc=b.ac_no)
  )
  order by acc asc
))
select 
id_now      ,
  acc ,
  nvl(totalcr_new,0) ,
  nvl(totaldr_new,0) ,
  nvl(initial_balance_new,0) ,
  bank_date
from  stmt_0911_to_update;

commit;

end;





--#####
--1. TREBUIE UPDATAT total_cr (TOTALCR) total_dr (TOTALDR) si  BV_INITIAL_BALANCE ( initial_balance_new)

/
