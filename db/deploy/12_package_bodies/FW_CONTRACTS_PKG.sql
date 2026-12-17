--------------------------------------------------------
--  DDL for Package Body FW_CONTRACTS_PKG
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "BOVASIG"."FW_CONTRACTS_PKG" is
function FW_NEWContracts_Bank(pidproces in number) return varchar2
is
wmesaj varchar2(4000);

wdata_bancara date;
weffective_date date;
wproces BV_PROCESSES%rowtype;--### Tabel cu toate procesele (toate programele)
exceptie exception;
wcnt number;
wLEI_number number;
begin
  /*begin
  SELECT MAX(today) INTO wdata_bancara FROM FCUBS.sttm_dates;
  exception
  when no_data_found then
  wmesaj:='Banking date not found in sttm_dates!';
  raise exceptie;
  end;*/

 --### wdata_bancara:=to_date('13/04/2018','dd/mm/yyyy');
 --### weffective_date:=wdata_bancara;
begin
  select field_num into wLEI_number
  from FCUBS.cstm_function_udf_fields_map
  where function_id = 'STDCUSAC' and field_name = 'LEI_NUMBER';
 exception
 when no_data_found then
  wmesaj:='LEI_NUMBER NOT DEFINED in UDF FIELDS !';
  raise exceptie;
  end;

 begin
   select * into wproces from BV_PROCESSES a
   where a.pr_id=pidproces;
   exception
   when no_data_found then
        wmesaj:='Process does not exist:'||pidproces||'!';
   raise exceptie;
end;

update BV_PROCESSES set pr_started=sysdate,pr_status=2 where pr_id=pidproces;
commit;

wdata_bancara:=wproces.pr_bank_date;
weffective_date:=wproces.pr_bank_date;

--### si dupaia a ramas cum era

message_log
(pidproces
,1  --info
,'FW_NEWContracts_Bank'
,wdata_bancara
,'Start'
,wproces.pr_created_by
,wproces.pr_run_type
,wproces.pr_cont_adhoc);

execute immediate 'TRUNCATE TABLE STG_FW_BANK';


insert into STG_FW_BANK
(message_ref,
tr_typ,
sequence_no,
id_type_rptg_cpty1,
id_rptg_cpty1,
rptg_cpty_ctr1,
corporate_sector_id1,
nature_rptg_cpty1,
id_type_other_cpty1,
id_other_cpty1,
other_cpty_ctr1,
broker_id_type1,
broker_id1,
id_type_rpt_subm_ent1,
id_rptg_subm_ent1,
clearing_member_id_type1,
clearing_member_id1,
beneficiary_id_type1,
beneficiary_id1,
trading_capacity_id1,
counterparty_side_id1,
commercial_activity_id1,
clearing_threshold_id1,
contract_value_id1,
ccy_value_id1,
valuation_timestamp_id1,
valuation_type_id1,
collateralisation_id1,
collateral_portfolio_id1,
collateral_portfolio_code_id1,
collateral_date_id1,
initial_margin_post_id1,
ccy_initial_margin_post_id1,
variation_margin_post_id1,
ccy_variation_margin_post_id1,
initial_margin_rec_id1,
ccy_initial_margin_rec_id1,
variation_margin_rec_id1,
ccy_variation_margin_rec_id1,
excess_collateral_post_id1,
ccy_excess_collateral_post_id1,
excess_collateral_rec_id1,
ccy_excess_collateral_rec_id1,
id_type_rptg_cpty2,
id_rptg_cpty2,
rptg_cpty_ctr2,
corporate_sector_id2,
nature_rptg_cpty2,
id_type_other_cpty2,
id_other_cpty2,
other_cpty_ctr2,
broker_id_type2,
broker_id2,
id_type_rpt_subm_ent2,
id_rpt_subm_ent2,
clearing_member_id_type2,
clearing_member_id2,
beneficiary_id_type2,
beneficiary_id2,
trading_capacity_id2,
counterparty_side_id2,
commercial_activity_id2,
clearing_threshold_id2,
contract_value_id2,
ccy_value_id2,
valuation_timestamp_id2,
valuation_type_id2,
collateralisation_id2,
collateral_portfolio_id2,
collateral_portfolio_code_id2,
collateral_date_id2,
initial_margin_post_id2,
ccy_initial_margin_post_id2,
variation_margin_post_id2,
ccy_variation_margin_post_id2,
initial_margin_rec_id2,
ccy_initial_margin_rec_id2,
variation_margin_rec_id2,
ccy_variation_margin_rec_id2,
excess_collateral_post_id2,
ccy_excess_collateral_post_id2,
excess_collateral_rec_id2,
ccy_excess_collateral_rec_id2,
delegation,
contract_type,
asset_class,
product_classification_type,
product_classification,
product_id_type,
product_id,
underlying_id_type,
underlying_id,
underlying_country,
notional_currency1,
notional_currency2,
deliverable_currency,
deliverable_currency2,
trade_id,
report_tracking_number,
complex_trade_component_id,
venue,
compression,
price,
price_notation,
price_ccy,
notional_amount,
price_multiplier,
quantity,
upfront_payment,
delivery_type,
execution_timestamp,
effective_date,
modification_date,
maturity_date,
termination_date,
settlement_date,
master_agreement_type,
master_agreement_version,
confirmation_timestamp,
confirmation_means,
clearing_obligation,
cleared,
clearing_timestamp,
ccp_id_type,
ccp_identification,
intragroup,
fixed_rate_leg1,
fixed_rate_leg2,
fixed_rate_day_count1,
fixed_rate_day_count2,
fixed_rate_pay_freq1_time_per,
fixed_rate_pay_freq1_mult,
fixed_rate_pay_freq2_time_per,
fixed_rate_pay_freq2_mult,
float_rate_payfreq1_time_per,
float_rate_payfreq1_mult,
float_rate_payfreq2_time_per,
float_rate_payfreq2_mult,
float_rate_resetfreq1_time_per,
float_rate_resetfreq1_mult,
float_rate_resetfreq2_time_per,
float_rate_resetfreq2_mult,
float_rate_leg1,
float_rate_ref1_time_period,
float_rate_ref1_mult,
float_rate_leg2,
float_rate_ref2_time_period,
float_rate_ref2_mult,
delivery_ccy2,
exchange_rate1,
forward_rate,
quote_basis,
commodity_base,
commodity_details,
delivery_point,
interconnection_point,
load_type,
load_delivery_intervals,
delivery_start_date,
delivery_end_date,
duration,
days_week,
delivery_capacity,
quantity_unit,
price_time_interval_quantities,
option_type,
exercise_style,
strike_price,
strike_price_notation,
underlying_maturity_date,
seniority,
reference_entity,
freq_payment,
calculation_basis,
series,
version,
index_factor,
tranche,
attachment_point,
detachment_point,
action_type,
fwlevel,
created_by,
created_date
)
select
'BOVMFWC'||c.contract_ref_no,
'XT',
'1',
'LEI',
'529900RWC8ZYB066JF16',
'MT',
'F',
'F',
'LEI',
case when PARTY_ID1 is not null then nvl(PARTY_ID1,'NO_LEI')
     else  case when nvl(wLEI_number,1)=1 then nvl(f.FIELD_VAL_1,'NO_LEI')
                when wLEI_number=2 then nvl(f.FIELD_VAL_2,'NO_LEI')
                when wLEI_number=3 then nvl(f.FIELD_VAL_3,'NO_LEI')
                when wLEI_number=4 then nvl(f.FIELD_VAL_4,'NO_LEI')
                when wLEI_number=5 then nvl(f.FIELD_VAL_5,'NO_LEI')
                when wLEI_number=6 then nvl(f.FIELD_VAL_6,'NO_LEI')
                when wLEI_number=7 then nvl(f.FIELD_VAL_7,'NO_LEI')
                when wLEI_number=8 then nvl(f.FIELD_VAL_8,'NO_LEI')
                when wLEI_number=9 then nvl(f.FIELD_VAL_9,'NO_LEI')
                when wLEI_number=10 then nvl(f.FIELD_VAL_10,'NO_LEI')
                 else 'NO_LEI' end
       end ID_OTHER_CPTY1,

'MT',
null,
null,
'LEI',
'5299009CKES2S5E3YG94',
null,
null,
'LEI',
case when PARTY_ID1 is not null then nvl(PARTY_ID1,'NO_LEI')
     else  case when nvl(wLEI_number,1)=1 then nvl(f.FIELD_VAL_1,'NO_LEI')
                when wLEI_number=2 then nvl(f.FIELD_VAL_2,'NO_LEI')
                when wLEI_number=3 then nvl(f.FIELD_VAL_3,'NO_LEI')
                when wLEI_number=4 then nvl(f.FIELD_VAL_4,'NO_LEI')
                when wLEI_number=5 then nvl(f.FIELD_VAL_5,'NO_LEI')
                when wLEI_number=6 then nvl(f.FIELD_VAL_6,'NO_LEI')
                when wLEI_number=7 then nvl(f.FIELD_VAL_7,'NO_LEI')
                when wLEI_number=8 then nvl(f.FIELD_VAL_8,'NO_LEI')
                when wLEI_number=9 then nvl(f.FIELD_VAL_9,'NO_LEI')
                when wLEI_number=10 then nvl(f.FIELD_VAL_10,'NO_LEI')
                 else 'NO_LEI' end
       end  BENEFICIARY_ID1,
'P',
BUY_SELL_INDICATOR,
null,
null,
nvl(lcy_equivalent,0),
'EUR',
to_char(c.booking_date_time,'YYYY-MM-DD')||'T'||to_char(c.booking_date_time,'HH:mm:ss')||'Z' VALUATION_TIMESTAMP_ID1,
'M',
null,
'N',
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
'N',
'FR',
'CU',
'C',
'JRXXFP',
null,
null,
null,
null,
null,
case when (c.bot_ccy='EUR' or c.sold_ccy='EUR') then 'EUR' else c.bot_ccy end NOTIONAL_CURRENCY1,

case when (c.bot_ccy='EUR' or c.sold_ccy='EUR') then
                              (case when c.bot_ccy='EUR' then  c.sold_ccy else c.bot_ccy end )
  else c.sold_ccy end  NOTIONAL_CURRENCY2,
--decode (c.buy_sell_indicator,'S',c.SOLD_CCY,'B',c.BOT_CCY)  fixccy,
--decode (c.buy_sell_indicator,'S',c.BOT_CCY,'B',c.SOLD_CCY)  varccy,
null,
null,
'RWC8ZYB066BOVFWC'||c.contract_ref_no,
'NA',
null,
'XXXX',
'N',
case when substr(to_char(ex_rate),1,1)='.' then '0'||to_char(ex_rate) else to_char(ex_rate) end  PRICE,
'U',
case when (c.bot_ccy='EUR' or c.sold_ccy='EUR') then 'EUR' else c.bot_ccy end price_ccy,
---decode (c.buy_sell_indicator,'S',SOLD_AMOUNT,'B',BOT_AMOUNT)  notional,
case when (c.bot_ccy='EUR' ) then c.BOT_AMOUNT
     when (c.sold_ccy='EUR') then c.SOLD_AMOUNT
  else c.BOT_AMOUNT end NOTIONAL_AMOUNT,
'1',
'1',
null,
'P',
to_char(c.booking_date_time,'YYYY-MM-DD')||'T'||to_char(c.booking_date_time,'HH:mm:ss')||'Z' VALUATION_TIMESTAMP_ID1,
to_char(c.booking_date_time+2,'YYYY-MM-DD') EFFECTIVE_DATE,
null,
decode (c.buy_sell_indicator,'S',to_char(c.sold_value_date,'YYYY-MM-DD'),'B',to_char(c.bot_value_date,'YYYY-MM-DD')) maturity,
null,
decode (c.buy_sell_indicator,'S',to_char(c.sold_value_date,'YYYY-MM-DD'),'B',to_char(c.bot_value_date,'YYYY-MM-DD')) SETTLEMENT_DATE,
'ISDA',
'1992',
to_char(c.booking_date_time,'YYYY-MM-DD')||'T'||to_char(c.booking_date_time,'HH:mm:ss')||'Z' VALUATION_TIMESTAMP_ID1,
'E',
'N',
'N',
null,
null,
null,
'N',
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
'XXX',
null,
case when substr(to_char(ex_rate),1,1)='.' then '0'||to_char(ex_rate) else to_char(ex_rate) end FW_RATE,
--decode (c.buy_sell_indicator,'S',SOLD_CCY,'B',BOT_CCY)||'/'||decode (c.buy_sell_indicator,'S',BOT_CCY,'B',SOLD_CCY)
case when (c.bot_ccy='EUR' or c.sold_ccy='EUR') then 'EUR' else c.bot_ccy end --NOTIONAL_CURRENCY1,
 ||'/'||
case when (c.bot_ccy='EUR' or c.sold_ccy='EUR') then
                              (case when c.bot_ccy='EUR' then  c.sold_ccy else c.bot_ccy end )
  else c.sold_ccy end  --NOTIONAL_CURRENCY2,

QUOTE_BASIS,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
'N',
'T',
wproces.pr_created_by,
sysdate

---select *
from
(select cm.* , row_number()
OVER (PARTITION BY contract_ref_no order by event_seq_no desc) as ordctr
from FCUBS.Fxtb_contract_master@fcrptprd cm where cm.contract_status='A' and substr(contract_ref_no,4,4) in  ('FXFW', 'FLFW', 'FXF2')
) c

, FCUBS.STTMS_CUSTOMER_CUSTOM@fcrptprd cl
--,FCUBS.FXTM_PRODUCT_DEFINITION prod

,(select r.contract_ref_no,r.bot_lcy_eqvlnt boteq,r.sold_lcy_eqvlnt soldeq
,r.event_seq_no,row_number()
OVER (PARTITION BY r.contract_ref_no ORDER BY r.event_seq_no desc) AS ord
from FCUBS.fxtb_contract_revaluation@fcrptprd r --where contract_ref_no ='017FXFW180650001'
) rev
,FCUBS.CSTM_FUNCTION_USERDEF_FIELDS@fcrptprd f
,FCUBS.sttm_cust_account@fcrptprd acc

where 1=1
and c.ordctr=1
-- prod.product_code
--and product_type='F'
and rev.contract_ref_no(+)=c.contract_ref_no
and rev.ord(+)=1
and c.counterparty=cl.customer_no
and c.booking_date_time=wdata_bancara
and acc.cust_Ac_no(+) = case when sold_ccy='EUR' then sold_ac else bot_ac end
-- '50000070569'
and f.function_id(+)='STDCUSAC'
and f.REC_KEY(+) = branch_code||'~'||case when sold_ccy='EUR' then sold_ac else bot_ac end||'~'
---order by rev.contract_ref_no
;

commit;

update BV_PROCESSES set pr_status=3 where pr_id=pidproces; --finalizat cu succes
commit;

message_log
(pidproces
,1  --info
,'FW_NEWContracts_Bank'
,wdata_bancara
,'End'
,wproces.pr_created_by
,wproces.pr_run_type
,wproces.pr_cont_adhoc);

wmesaj:='OK';
return wmesaj;
--
exception
  when exceptie then
  rollback;

  message_log
  (pidproces
  ,2  --error
  ,'FW_NEWContracts_Bank'
  ,wdata_bancara
  ,wmesaj
  ,wproces.pr_created_by
  ,wproces.pr_run_type
  ,wproces.pr_cont_adhoc);

  begin
    select count(*) into wcnt from bv_run_log a
    where (1=1)
    and a.lg_proces=pidproces
    and a.lg_type=2;
  exception
    when others then null;
  end;

  update bv_processes a set a.pr_errors=wcnt, a.pr_ended=sysdate, a.pr_status=10
  where a.pr_id=pidproces;-- and a.pr_bank_date=pdate;
  commit;
  return wmesaj;

when others then
  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

   message_log
  (pidproces
  ,2  --error
  ,'FW_NEWContracts_Bank'
  ,wdata_bancara
  ,wmesaj
  ,wproces.pr_created_by
  ,wproces.pr_run_type
  ,wproces.pr_cont_adhoc);

  begin
    select count(*) into wcnt from bv_run_log a
    where (1=1)
    and a.lg_proces=pidproces
    and a.lg_type=2;
  exception
    when others then null;
  end;
  update bv_processes a set a.pr_errors=wcnt, a.pr_ended=sysdate, a.pr_status=10
  where a.pr_id=pidproces;-- and a.pr_bank_date=pdate;
  commit;
  return wmesaj;

end FW_NEWCONTRACTS_BANK;

--------------------------------------------------
function FW_NEWContracts_Customer(pidproces in number) return varchar2
is
wmesaj varchar2(4000);

wdata_bancara date;
weffective_date date;

wproces BV_PROCESSES%rowtype;--### Tabel cu toate procesele (toate programele)
exceptie exception;
wcnt number;
wLEI_number number;
begin
  /*begin
  SELECT MAX(today) INTO wdata_bancara FROM FCUBS.sttm_dates;
  exception
  when no_data_found then
  wmesaj:='Banking date not found in sttm_dates!';
  raise exceptie;
  end;*/

--wdata_bancara:=to_date('13/04/2018','dd/mm/yyyy');
--weffective_date:=wdata_bancara;
begin
  select field_num into wLEI_number
  from FCUBS.cstm_function_udf_fields_map
  where function_id = 'STDCUSAC' and field_name = 'LEI_NUMBER';
 exception
 when no_data_found then
  wmesaj:='LEI_NUMBER NOT DEFINED in UDF FIELDS !';
  raise exceptie;
  end;

 begin
   select * into wproces from BV_PROCESSES a
   where a.pr_id=pidproces;
   exception
   when no_data_found then
        wmesaj:='Process does not exist:'||pidproces||'!';
   raise exceptie;
end;

update BV_PROCESSES set pr_started=sysdate,pr_status=2 where pr_id=pidproces;
commit;
wdata_bancara:=wproces.pr_bank_date;
weffective_date:=wproces.pr_bank_date;

  message_log
(pidproces
,1  --info
,'FW_NEWContracts_Customer'
,wdata_bancara
,'Start'
,wproces.pr_created_by
,wproces.pr_run_type
,wproces.pr_cont_adhoc);

execute immediate 'TRUNCATE TABLE STG_FW_CUST';

insert into STG_FW_CUST
( message_ref,
tr_typ,
sequence_no,
id_type_rptg_cpty1,
id_rptg_cpty1,
rptg_cpty_ctr1,
corporate_sector_id1,
nature_rptg_cpty1,
id_type_other_cpty1,
id_other_cpty1,
other_cpty_ctr1,
broker_id_type1,
broker_id1,
id_type_rpt_subm_ent1,
id_rptg_subm_ent1,
clearing_member_id_type1,
clearing_member_id1,
beneficiary_id_type1,
beneficiary_id1,
trading_capacity_id1,
counterparty_side_id1,
commercial_activity_id1,
clearing_threshold_id1,
contract_value_id1,
ccy_value_id1,
valuation_timestamp_id1,
valuation_type_id1,
collateralisation_id1,
collateral_portfolio_id1,
collateral_portfolio_code_id1,
collateral_date_id1,
initial_margin_post_id1,
ccy_initial_margin_post_id1,
variation_margin_post_id1,
ccy_variation_margin_post_id1,
initial_margin_rec_id1,
ccy_initial_margin_rec_id1,
variation_margin_rec_id1,
ccy_variation_margin_rec_id1,
excess_collateral_post_id1,
ccy_excess_collateral_post_id1,
excess_collateral_rec_id1,
ccy_excess_collateral_rec_id1,
id_type_rptg_cpty2,
id_rptg_cpty2,
rptg_cpty_ctr2,
corporate_sector_id2,
nature_rptg_cpty2,
id_type_other_cpty2,
id_other_cpty2,
other_cpty_ctr2,
broker_id_type2,
broker_id2,
id_type_rpt_subm_ent2,
id_rpt_subm_ent2,
clearing_member_id_type2,
clearing_member_id2,
beneficiary_id_type2,
beneficiary_id2,
trading_capacity_id2,
counterparty_side_id2,
commercial_activity_id2,
clearing_threshold_id2,
contract_value_id2,
ccy_value_id2,
valuation_timestamp_id2,
valuation_type_id2,
collateralisation_id2,
collateral_portfolio_id2,
collateral_portfolio_code_id2,
collateral_date_id2,
initial_margin_post_id2,
ccy_initial_margin_post_id2,
variation_margin_post_id2,
ccy_variation_margin_post_id2,
initial_margin_rec_id2,
ccy_initial_margin_rec_id2,
variation_margin_rec_id2,
ccy_variation_margin_rec_id2,
excess_collateral_post_id2,
ccy_excess_collateral_post_id2,
excess_collateral_rec_id2,
ccy_excess_collateral_rec_id2,
delegation,
contract_type,
asset_class,
product_classification_type,
product_classification,
product_id_type,
product_id,
underlying_id_type,
underlying_id,
underlying_country,
notional_currency1,
notional_currency2,
deliverable_currency,
deliverable_currency2,
trade_id,
report_tracking_number,
complex_trade_component_id,
venue,
compression,
price,
price_notation,
price_ccy,
notional_amount,
price_multiplier,
quantity,
upfront_payment,
delivery_type,
execution_timestamp,
effective_date,
modification_date,
maturity_date,
termination_date,
settlement_date,
master_agreement_type,
master_agreement_version,
confirmation_timestamp,
confirmation_means,
clearing_obligation,
cleared,
clearing_timestamp,
ccp_id_type,
ccp_identification,
intragroup,
fixed_rate_leg1,
fixed_rate_leg2,
fixed_rate_day_count1,
fixed_rate_day_count2,
fixed_rate_pay_freq1_time_per,
fixed_rate_pay_freq1_mult,
fixed_rate_pay_freq2_time_per,
fixed_rate_pay_freq2_mult,
float_rate_payfreq1_time_per,
float_rate_payfreq1_mult,
float_rate_payfreq2_time_per,
float_rate_payfreq2_mult,
float_rate_resetfreq1_time_per,
float_rate_resetfreq1_mult,
float_rate_resetfreq2_time_per,
float_rate_resetfreq2_mult,
float_rate_leg1,
float_rate_ref1_time_period,
float_rate_ref1_mult,
float_rate_leg2,
float_rate_ref2_time_period,
float_rate_ref2_mult,
delivery_ccy2,
exchange_rate1,
forward_rate,
quote_basis,
commodity_base,
commodity_details,
delivery_point,
interconnection_point,
load_type,
load_delivery_intervals,
delivery_start_date,
delivery_end_date,
duration,
days_week,
delivery_capacity,
quantity_unit,
price_time_interval_quantities,
option_type,
exercise_style,
strike_price,
strike_price_notation,
underlying_maturity_date,
seniority,
reference_entity,
freq_payment,
calculation_basis,
series,
version,
index_factor,
tranche,
attachment_point,
detachment_point,
action_type,
fwlevel,
created_by,
created_date
)
select
'BOVMDELEGATEFWC'||c.contract_ref_no,
'XT',
'1',
'LEI',
case when PARTY_ID1 is not null then nvl(PARTY_ID1,'NO_LEI')
     else  case when nvl(wLEI_number,1)=1 then nvl(f.FIELD_VAL_1,'NO_LEI')
                when wLEI_number=2 then nvl(f.FIELD_VAL_2,'NO_LEI')
                when wLEI_number=3 then nvl(f.FIELD_VAL_3,'NO_LEI')
                when wLEI_number=4 then nvl(f.FIELD_VAL_4,'NO_LEI')
                when wLEI_number=5 then nvl(f.FIELD_VAL_5,'NO_LEI')
                when wLEI_number=6 then nvl(f.FIELD_VAL_6,'NO_LEI')
                when wLEI_number=7 then nvl(f.FIELD_VAL_7,'NO_LEI')
                when wLEI_number=8 then nvl(f.FIELD_VAL_8,'NO_LEI')
                when wLEI_number=9 then nvl(f.FIELD_VAL_9,'NO_LEI')
                when wLEI_number=10 then nvl(f.FIELD_VAL_10,'NO_LEI')
                 else 'NO_LEI' end
       end ID_RPTG_CPTY1,
'MT',
'F',
'F',
'LEI',
'529900RWC8ZYB066JF16',
'MT',
null,
null,
'LEI',
'5299009CKES2S5E3YG94',
null,
null,
'LEI',
'529900RWC8ZYB066JF16',
'P',
decode(BUY_SELL_INDICATOR,'B','S','S','B'),
null,
null,
nvl(lcy_equivalent,0),
'EUR',
to_char(c.booking_date_time,'YYYY-MM-DD')||'T'||to_char(c.booking_date_time,'HH:mi:ss')||'Z' VALUATION_TIMESTAMP_ID1,
'M',
null,
'N',
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
'N',
'FR',
'CU',
'C',
'JRXXFP',
null,
null,
null,
null,
null,
case when (c.bot_ccy='EUR' or c.sold_ccy='EUR') then 'EUR' else c.bot_ccy end NOTIONAL_CURRENCY1,

case when (c.bot_ccy='EUR' or c.sold_ccy='EUR') then
                              (case when c.bot_ccy='EUR' then  c.sold_ccy else c.bot_ccy end )
  else c.sold_ccy end  NOTIONAL_CURRENCY2,
--decode (c.buy_sell_indicator,'S',c.SOLD_CCY,'B',c.BOT_CCY)  fixccy,
--decode (c.buy_sell_indicator,'S',c.BOT_CCY,'B',c.SOLD_CCY)  varccy,
null,
null,
'RWC8ZYB066BOVFWC'||c.contract_ref_no,
'NA',
null,
'XXXX',
'N',
case when substr(to_char(ex_rate),1,1)='.' then '0'||to_char(ex_rate) else to_char(ex_rate) end PRICE,
'U',
case when (c.bot_ccy='EUR' or c.sold_ccy='EUR') then 'EUR' else c.bot_ccy end price_ccy,
--decode (c.buy_sell_indicator,'B',c.SOLD_AMOUNT,'S',c.BOT_AMOUNT)  notional,

case when (c.bot_ccy='EUR' ) then c.BOT_AMOUNT
     when (c.sold_ccy='EUR') then c.SOLD_AMOUNT
  else c.BOT_AMOUNT end NOTIONAL_AMOUNT,

'1',
'1',
null,
'P',
to_char(c.booking_date_time,'YYYY-MM-DD')||'T'||to_char(c.booking_date_time,'HH:mi:ss')||'Z' VALUATION_TIMESTAMP_ID1,
to_char(c.booking_date_time+2,'YYYY-MM-DD') EFFECTIVE_DATE,
null,
decode (c.buy_sell_indicator,'B',to_char(c.sold_value_date,'YYYY-MM-DD'),'S',to_char(c.bot_value_date,'YYYY-MM-DD')) maturity,
null,
decode (c.buy_sell_indicator,'B',to_char(c.sold_value_date,'YYYY-MM-DD'),'S',to_char(c.bot_value_date,'YYYY-MM-DD')) SETTLEMENT_DATE,
'ISDA',
'1992',
to_char(c.booking_date_time,'YYYY-MM-DD')||'T'||to_char(c.booking_date_time,'HH:mi:ss')||'Z' VALUATION_TIMESTAMP_ID1,
'E',
'N',
'N',
null,
null,
null,
'N',
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
'XXX',
null,
case when substr(to_char(ex_rate),1,1)='.' then '0'||to_char(ex_rate) else to_char(ex_rate) end FORWARD_RATE,
--decode (c.buy_sell_indicator,'S',SOLD_CCY,'B',BOT_CCY)||'/'||decode (c.buy_sell_indicator,'S',BOT_CCY,'B',SOLD_CCY)
case when (c.bot_ccy='EUR' or c.sold_ccy='EUR') then 'EUR' else c.bot_ccy end --NOTIONAL_CURRENCY1,
 ||'/'||
case when (c.bot_ccy='EUR' or c.sold_ccy='EUR') then
                              (case when c.bot_ccy='EUR' then  c.sold_ccy else c.bot_ccy end )
  else c.sold_ccy end  --NOTIONAL_CURRENCY2,

QUOTE_BASIS,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
null,
'N',
'T',
wproces.pr_created_by,
sysdate
---select *
from

(select cm.* , row_number()
OVER (PARTITION BY contract_ref_no order by event_seq_no desc) as ordctr
from FCUBS.Fxtb_contract_master@fcrptprd cm where cm.contract_status='A' and substr(contract_ref_no,4,4) in  ('FXFW', 'FLFW', 'FXF2')
) c
, FCUBS.STTMS_CUSTOMER_CUSTOM@fcrptprd cl
--FCUBS.FXTM_PRODUCT_DEFINITION prod

,(select r.contract_ref_no,r.bot_lcy_eqvlnt boteq,r.sold_lcy_eqvlnt soldeq
,r.event_seq_no,row_number()
OVER (PARTITION BY r.contract_ref_no ORDER BY r.event_seq_no desc) AS ord
from FCUBS.fxtb_contract_revaluation@fcrptprd r --where contract_ref_no ='017FXFW180650001'
) rev
,FCUBS.CSTM_FUNCTION_USERDEF_FIELDS@fcrptprd f
,FCUBS.sttm_cust_account acc
where 1=1
and c.ordctr=1

--and product_type='F'
and rev.contract_ref_no(+)=c.contract_ref_no

and rev.ord(+)=1
and c.counterparty=cl.customer_no
and c.booking_date_time=wdata_bancara
and acc.cust_Ac_no(+) = case when sold_ccy='EUR' then sold_ac else bot_ac end
-- '50000070569'
and f.function_id(+)='STDCUSAC'
and f.REC_KEY(+) = branch_code||'~'||case when sold_ccy='EUR' then sold_ac else bot_ac end||'~'
---order by rev.contract_ref_no
;

commit;

update BV_PROCESSES set pr_status=3 where pr_id=pidproces; --finalizat cu succes
commit;


message_log
(pidproces
,1  --info
,'FW_NEWContracts_Customer'
,wdata_bancara
,'End'
,wproces.pr_created_by
,wproces.pr_run_type
,wproces.pr_cont_adhoc);

wmesaj:='OK';
return wmesaj;
exception
  when exceptie then
  rollback;

  message_log
  (pidproces
  ,2  --error
  ,'FW_NEWContracts_Customer'
  ,wdata_bancara
  ,wmesaj
  ,wproces.pr_created_by
  ,wproces.pr_run_type
  ,wproces.pr_cont_adhoc);

  begin
    select count(*) into wcnt from bv_run_log a
    where (1=1)
    and a.lg_proces=pidproces
    and a.lg_type=2;
  exception
    when others then null;
  end;

  update bv_processes a set a.pr_errors=wcnt, a.pr_ended=sysdate, a.pr_status=10
  where a.pr_id=pidproces;-- and a.pr_bank_date=pdate;
  commit;
  return wmesaj;

when others then
  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
  message_log
  (pidproces
  ,2  --error
  ,'FW_NEWContracts_Customer'
  ,wdata_bancara
  ,wmesaj
  ,wproces.pr_created_by
  ,wproces.pr_run_type
  ,wproces.pr_cont_adhoc);

  begin
    select count(*) into wcnt from bv_run_log a
    where (1=1)
    and a.lg_proces=pidproces
    and a.lg_type=2;
  exception
    when others then null;
  end;

  update bv_processes a set a.pr_errors=wcnt, a.pr_ended=sysdate, a.pr_status=10
  where a.pr_id=pidproces;-- and a.pr_bank_date=pdate;
  commit;

  return wmesaj;

end FW_NEWCONTRACTS_CUSTOMER;

-----------------------------------------
function FW_Contracts_MKtoMK(pidproces in number) return varchar2
is
wmesaj varchar2(4000);

wdata_bancara date;
weffective_date date;
wproces BV_PROCESSES%rowtype;--### Tabel cu toate procesele (toate programele)
wcnt number;
wLEI_number number;
exceptie exception;
begin
  /*begin
  SELECT MAX(today) INTO wdata_bancara FROM FCUBS.sttm_dates;
  exception
  when no_data_found then
  wmesaj:='Banking date not found in sttm_dates!';
  raise exceptie;
  end;*/

--wdata_bancara:=to_date('28/03/2018','dd/mm/yyyy');
--weffective_date:=wdata_bancara;
begin
  select field_num into wLEI_number
  from FCUBS.cstm_function_udf_fields_map
  where function_id = 'STDCUSAC' and field_name = 'LEI_NUMBER';
 exception
 when no_data_found then
  wmesaj:='LEI_NUMBER NOT DEFINED in UDF FIELDS !';
  raise exceptie;
  end;

 begin
   select * into wproces from BV_PROCESSES a
   where a.pr_id=pidproces;
   exception
   when no_data_found then
        wmesaj:='Process does not exist:'||pidproces||'!';
   raise exceptie;
end;

update BV_PROCESSES set pr_started=sysdate,pr_status=2 where pr_id=pidproces;
commit;
wdata_bancara:=wproces.pr_bank_date;
weffective_date:=wproces.pr_bank_date;

message_log
(pidproces
,1  --info
,'FW_Contracts_MKtoMK'
,wdata_bancara
,'Start'
,wproces.pr_created_by
,wproces.pr_run_type
,wproces.pr_cont_adhoc);

execute immediate 'TRUNCATE TABLE STG_FW_market_to_market';

insert into STG_FW_market_to_market
( message_ref,
tr_typ,
sequence_no,
id_type_rptg_cpty1,
id_rptg_cpty1,
id_type_other_cpty1,
id_other_cpty1,
id_type_rpt_subm_ent1,
id_rpt_subm_ent1,
contract_value_id,
ccy_value_id1,
valuation_timestamp_id1,
valuation_type_id1,
id_type_rptg_cpty2,
id_rptg_cpty2,
id_type_other_cpty2,
id_other_cpty2,
id_type_rpt_subn_ent2,
id_rpt_rubm_ent2,
contract_value_id2,
ccy_value_id2,
valuation_timestamp_id2,
valuation_type_id2,
trade_id,
action_type,
fwlevel,
created_by,
created_date,contract
)
select 'BOVMFWC'||c.contract_ref_no,
'VU',
'1',
'LEI',
'529900RWC8ZYB066JF16',
'LEI',
case when PARTY_ID1 is not null then nvl(PARTY_ID1,'NO_LEI')
     else  case when nvl(wLEI_number,1)=1 then nvl(f.FIELD_VAL_1,'NO_LEI')
                when wLEI_number=2 then nvl(f.FIELD_VAL_2,'NO_LEI')
                when wLEI_number=3 then nvl(f.FIELD_VAL_3,'NO_LEI')
                when wLEI_number=4 then nvl(f.FIELD_VAL_4,'NO_LEI')
                when wLEI_number=5 then nvl(f.FIELD_VAL_5,'NO_LEI')
                when wLEI_number=6 then nvl(f.FIELD_VAL_6,'NO_LEI')
                when wLEI_number=7 then nvl(f.FIELD_VAL_7,'NO_LEI')
                when wLEI_number=8 then nvl(f.FIELD_VAL_8,'NO_LEI')
                when wLEI_number=9 then nvl(f.FIELD_VAL_9,'NO_LEI')
                when wLEI_number=10 then nvl(f.FIELD_VAL_10,'NO_LEI')
                 else 'NO_LEI' end
       end ID_OTHER_CPTY1,
'LEI',
'5299009CKES2S5E3YG94',
nvl(rev.soldeq,c.lcy_equivalent),
'EUR',
to_char(wdata_bancara,'YYYY-MM-DD')||'T'||to_char(wdata_bancara,'hh:mi:ss')||'Z' VALUATION_TIMESTAMP_ID1,
--wdata_bancara,
'M',
Null,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
'RWC8ZYB066BOVFWC'||c.contract_ref_no,
'V',
'P',
wproces.pr_created_by,
sysdate,c.contract_ref_no
---select *
from
(select cm.* , row_number()
OVER (PARTITION BY contract_ref_no order by event_seq_no desc) as ordctr
from FCUBS.Fxtb_contract_master@fcrptprd cm --where cm.contract_status='A'
) c
, FCUBS.STTMS_CUSTOMER_CUSTOM@fcrptprd cl,FCUBS.STTMS_CUSTOMER@fcrptprd cli
--,FCUBS.FXTM_PRODUCT_DEFINITION prod

,(select r.contract_ref_no,r.bot_lcy_eqvlnt boteq,r.sold_lcy_eqvlnt soldeq
,r.event_seq_no,row_number()
OVER (PARTITION BY r.contract_ref_no ORDER BY r.event_seq_no desc) AS ord
from FCUBS.fxtb_contract_revaluation@fcrptprd r --where contract_ref_no ='017FXFW180650001'
) rev
,FCUBS.CSTM_FUNCTION_USERDEF_FIELDS@fcrptprd f
,FCUBS.sttm_cust_account@fcrptprd acc

where 1=1

and ordctr=1
and substr(c.contract_ref_no,4,4) in  ('FXFW', 'FLFW', 'FXF2') -- =prod.product_code
--and product_type='F'

and rev.contract_ref_no(+)=c.contract_ref_no

and rev.ord(+)=1
and c.counterparty=cl.customer_no
and cli.customer_category <> 'BANK'
and cli.customer_no=cl.customer_no
and acc.cust_Ac_no(+) = case when sold_ccy='EUR' then sold_ac else bot_ac end
and f.function_id(+)='STDCUSAC'
and f.REC_KEY(+) = branch_code||'~'||case when sold_ccy='EUR' then sold_ac else bot_ac end||'~'
--and c.booking_date_time=wdata_bancara
---order by rev.contract_ref_no
--and PARTY_ID1 is not null
and  c.contract_status='A'
;

commit;

update BV_PROCESSES set pr_status=3 where pr_id=pidproces; --finalizat cu succes
commit;

message_log
(pidproces
,1  --info
,'FW_Contracts_MKtoMK'
,wdata_bancara
,'End'
,wproces.pr_created_by
,wproces.pr_run_type
,wproces.pr_cont_adhoc);

wmesaj:='OK';
return wmesaj;
--
exception
  when exceptie then
  rollback;

  message_log
  (pidproces
  ,2  --error
  ,'FW_Contracts_MKtoMK'
  ,wdata_bancara
  ,wmesaj
  ,wproces.pr_created_by
  ,wproces.pr_run_type
  ,wproces.pr_cont_adhoc);

  begin
    select count(*) into wcnt from bv_run_log a
    where (1=1)
    and a.lg_proces=pidproces
    and a.lg_type=2;
  exception
    when others then null;
  end;

  update bv_processes a set a.pr_errors=wcnt, a.pr_ended=sysdate, a.pr_status=10
  where a.pr_id=pidproces;-- and a.pr_bank_date=pdate;
  commit;

  return wmesaj;

when others then
   rollback;
   wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

   message_log
  (pidproces
  ,2  --error
  ,'FW_Contracts_MKtoMK'
  ,wdata_bancara
  ,wmesaj
  ,wproces.pr_created_by
  ,wproces.pr_run_type
  ,wproces.pr_cont_adhoc);

  begin
    select count(*) into wcnt from bv_run_log a
    where (1=1)
    and a.lg_proces=pidproces
    and a.lg_type=2;
  exception
    when others then null;
  end;

  update bv_processes a set a.pr_errors=wcnt, a.pr_ended=sysdate, a.pr_status=10
  where a.pr_id=pidproces;-- and a.pr_bank_date=pdate;
  commit;

  return wmesaj;

end FW_CONTRACTS_MKtoMK;
---------------------------------------
function FW_NEWContracts_Utilised(pidproces in number) return varchar2
is
wmesaj varchar2(4000);
wdata_bancara date;
weffective_date date;
wproces BV_PROCESSES%rowtype;--### Tabel cu toate procesele (toate programele)
wcnt number;
wLEI_number number;
exceptie exception;
begin
  /*begin
  SELECT MAX(today) INTO wdata_bancara FROM FCUBS.sttm_dates;
  exception
  when no_data_found then
  wmesaj:='Banking date not found in sttm_dates!';
  raise exceptie;
  end;*/

--wdata_bancara:=to_date('28/03/2018','dd/mm/yyyy');---to_date('2019-12-12','yyyy-mm-dd');
--weffective_date:=wdata_bancara;

begin
  select field_num into wLEI_number
  from FCUBS.cstm_function_udf_fields_map
  where function_id = 'STDCUSAC' and field_name = 'LEI_NUMBER';
 exception
 when no_data_found then
  wmesaj:='LEI_NUMBER NOT DEFINED in UDF FIELDS !';
  raise exceptie;
  end;

 begin
   select * into wproces from BV_PROCESSES a
   where a.pr_id=pidproces;
   exception
   when no_data_found then
        wmesaj:='Process does not exist:'||pidproces||'!';
   raise exceptie;
end;

update BV_PROCESSES set pr_started=sysdate,pr_status=2 where pr_id=pidproces;
commit;
wdata_bancara:=wproces.pr_bank_date;
weffective_date:=wproces.pr_bank_date;

message_log
(pidproces
,1  --info
,'FW_NEWContracts_Utilised'
,wdata_bancara
,'Start'
,wproces.pr_created_by
,wproces.pr_run_type
,wproces.pr_cont_adhoc);


execute immediate 'TRUNCATE TABLE STG_FW_newutilised';

insert into STG_FW_newutilised
(message_ref,
tr_typ,
sequence_no,
id_type_rptg_cpty1,
id_rptg_cpty1,
rptg_cpty_ctr1,
corporate_sector_id1,
nature_rptg_cpty1,
id_type_other_cpty1,
id_other_cpty1,
other_cpty_ctr1,
broker_id_type1,
broker_id1,
id_type_rpt_subm_ent1,
id_rpt_subm_ent1,
clearing_member_id_type1,
clearing_member_id1,
beneficiary_id_type1,
beneficiary_id1,
trading_capacity_id1,
counterparty_side_id1,
commercial_activity_id1,
clearing_threshold_id1,
contract_value_id1,
ccy_value_id1,
valuation_timestamp_id1,
valuation_type_id1,
collateralisation_id1,
collateral_portfolio_id1,
collateral_portfolio_doce_id1,
collateral_date_id1,
initial_margin_post_id1,
ccy_initial_margin_post_id1,
variation_margin_post_id1,
ccy_variation_margin_post_id1,
initial_margin_rec_id1,
ccy_initial_margin_rec_id1,
variation_margin_rec_id1,
ccy_variation_margin_rec_id1,
excess_collateral_post_id1,
ccy_excess_collateral_post_id1,
excess_collateral_rec_id1,
ccy_excess_collateral_rec_id1,
id_type_rptg_cpty2,
id_rptg_cpty2,
rptg_cpty_ctr2,
corporate_sector_id2,
nature_rptg_cpty2,
id_type_other_cpty2,
id_other_cpty2,
other_cpty_ctr2,
broker_id_type2,
broker_id2,
id_type_rpt_subm_ent2,
id_rpt_subm_ent2,
clearing_member_id_type2,
clearing_member_id2,
beneficiary_id_type2,
beneficiary_id2,
trading_capacity_id2,
counterparty_side_id2,
commercial_activity_id2,
clearing_threshold_id2,
contract_value_id2,
ccy_value_id2,
valuation_timestmp_id2,
valuation_type_id2,
collateralisation_id2,
collateral_portfolio_id2,
collateral_portfolio_code_id2,
collateral_date_id2,
initial_margin_post_id2,
ccy_initial_margin_post_id2,
variation_margin_post_id2,
ccy_variation_margin_post_id2,
initial_margin_rec_id2,
ccy_initial_margin_rec_id2,
variation_margin_rec_id2,
ccy_variation_margin_rec_id2,
excess_collateral_post_id2,
ccy_excess_collateral_post_id2,
excess_collatera_rec_id2,
ccy_excess_collateral_rec_id2,
delegation,
contract_type,
asset_class,
product_classification_type,
product_classification,
product_id_type,
product_id,
underlying_id_type,
underlying_id,
underlying_country,
notional_currency1,
notional_currency2,
deliverable_currency,
deliverable_currency2,
trade_id,
report_tracking_number,
complex_trade_component_id,
venue,
compression,
price,
price_notation,
price_ccy,
notional_amount,
price_multiplier,
quantity,
upfront_payment,
delivery_type,
execution_timestamp,
effective_date,
modification_date,
maturity_date,
termination_date,
settlement_date,
master_agreement_type,
master_agreement_version,
confirmation_timestamp,
confirmation_means,
clearing_obligation,
cleared,
clearing_timestamp,
ccp_id_type,
ccp_identification,
intragroup,
fixed_rate_leg1,
fixed_rate_leg2,
fixed_rate_day_count1,
fixed_rate_day_count2,
fixed_rate_pay_freq1_time_per,
fixed_rate_pay_freq1_mult,
fixed_rate_pay_freq2_time_per,
fixed_rate_pay_freq2_mult,
float_rate_pay_freq1_time_per,
float_rate_pay_freq1_mult,
float_rate_pay_freq2_time_per,
float_rate_pay_freq2_mult,
float_rate_rst_freq1_time_per,
float_rate_rst_freq1_mult,
float_rate_rst_freq2_time_per,
float_rate_rst_freq2_mult,
float_rate_leg1,
float_rate_ref1_time_period,
float_rate_ref1_mult,
float_rate_leg2,
float_rate_ref2_time_period,
float_rate_ref2_mult,
delivery_ccy2,
exchange_rate1,
forward_rate,
quote_basis,
commodity_base,
commodity_details,
delivery_point,
interconnection_point,
load_type,
load_delivery_intervals,
delivery_start_date,
delivery_end_date,
duration,
days_week,
delivery_capacity,
quantity_unit,
price_time_interval_quantities,
opton_type,
exercise_style,
strike_rpice,
strike_price_notation,
underlying_maturity_date,
seniority,
reference_entity,
freq_payment,
calculation_basis,
series,
version,
index_factor,
tranche,
attachment_point,
detachment_point,
action_type,
fwlevel,
created_by,
created_date)
select 'BOVMFWC'||c.contract_ref_no,
'MX',
'1',
'LEI',
'529900RWC8ZYB066JF16',
'MT',
'F',
'F',
'LEI',
case when PARTY_ID1 is not null then nvl(PARTY_ID1,'NO_LEI')
     else  case when nvl(wLEI_number,1)=1 then nvl(f.FIELD_VAL_1,'NO_LEI')
                when wLEI_number=2 then nvl(f.FIELD_VAL_2,'NO_LEI')
                when wLEI_number=3 then nvl(f.FIELD_VAL_3,'NO_LEI')
                when wLEI_number=4 then nvl(f.FIELD_VAL_4,'NO_LEI')
                when wLEI_number=5 then nvl(f.FIELD_VAL_5,'NO_LEI')
                when wLEI_number=6 then nvl(f.FIELD_VAL_6,'NO_LEI')
                when wLEI_number=7 then nvl(f.FIELD_VAL_7,'NO_LEI')
                when wLEI_number=8 then nvl(f.FIELD_VAL_8,'NO_LEI')
                when wLEI_number=9 then nvl(f.FIELD_VAL_9,'NO_LEI')
                when wLEI_number=10 then nvl(f.FIELD_VAL_10,'NO_LEI')
                 else 'NO_LEI' end
       end ID_OTHER_CPTY1,
'MT',
NULL,
NULL,
'LEI',
'5299009CKES2S5E3YG94',
NULL,
NULL,
'LEI',
case when PARTY_ID1 is not null then nvl(PARTY_ID1,'NO_LEI')
     else  case when nvl(wLEI_number,1)=1 then nvl(f.FIELD_VAL_1,'NO_LEI')
                when wLEI_number=2 then nvl(f.FIELD_VAL_2,'NO_LEI')
                when wLEI_number=3 then nvl(f.FIELD_VAL_3,'NO_LEI')
                when wLEI_number=4 then nvl(f.FIELD_VAL_4,'NO_LEI')
                when wLEI_number=5 then nvl(f.FIELD_VAL_5,'NO_LEI')
                when wLEI_number=6 then nvl(f.FIELD_VAL_6,'NO_LEI')
                when wLEI_number=7 then nvl(f.FIELD_VAL_7,'NO_LEI')
                when wLEI_number=8 then nvl(f.FIELD_VAL_8,'NO_LEI')
                when wLEI_number=9 then nvl(f.FIELD_VAL_9,'NO_LEI')
                when wLEI_number=10 then nvl(f.FIELD_VAL_10,'NO_LEI')
                 else 'NO_LEI' end
       end BENEFICIARY_ID1,
'P',
BUY_SELL_INDICATOR,
'NULL' COMMERCIAL_ACTIVITY_ID1,
'NULL' CLEARING_THRESHOLD_ID1,
NULL CONTRACT_VALUE_ID1,
NULL CCY_VALUE_ID1,
NULL VALUATION_TIMESTAMP_ID1,
NULL VALUATION_TYPE_ID1,
NULL COLLATERALISATION_ID1,
'N' COLLATERAL_PORTFOLIO_ID1,
NULL COLLATERAL_PORTFOLIO_DOCE_ID1,
NULL COLLATERAL_DATE_ID1,
NULL INITIAL_MARGIN_POST_ID1,
NULL CCY_INITIAL_MARGIN_POST_ID1,
NULL VARIATION_MARGIN_POST_ID1,
NULL CCY_VARIATION_MARGIN_POST_ID1,
NULL INITIAL_MARGIN_REC_ID1,
NULL CCY_INITIAL_MARGIN_REC_ID1,
NULL VARIATION_MARGIN_REC_ID1,
NULL CCY_VARIATION_MARGIN_REC_ID1,
NULL EXCESS_COLLATERAL_POST_ID1,
NULL CCY_EXCESS_COLLATERAL_POST_ID1,
NULL EXCESS_COLLATERAL_REC_ID1,
NULL CCY_EXCESS_COLLATERAL_REC_ID1,
NULL ID_TYPE_RPTG_CPTY2,
NULL ID_RPTG_CPTY2,
NULL RPTG_CPTY_CTR2,
NULL CORPORATE_SECTOR_ID2,
NULL NATURE_RPTG_CPTY2,
NULL ID_TYPE_OTHER_CPTY2,
NULL ID_OTHER_CPTY2,
NULL OTHER_CPTY_CTR2,
NULL BROKER_ID_TYPE2,
NULL BROKER_ID2,
NULL ID_TYPE_RPT_SUBM_ENT2,
NULL ID_RPT_SUBM_ENT2,
NULL CLEARING_MEMBER_ID_TYPE2,
NULL CLEARING_MEMBER_ID2,
NULL BENEFICIARY_ID_TYPE2,
NULL BENEFICIARY_ID2,
NULL TRADING_CAPACITY_ID2,
NULL COUNTERPARTY_SIDE_ID2,
NULL COMMERCIAL_ACTIVITY_ID2,
NULL CLEARING_THRESHOLD_ID2,
NULL CONTRACT_VALUE_ID2,
NULL CCY_VALUE_ID2,
NULL VALUATION_TIMESTMP_ID2,
NULL VALUATION_TYPE_ID2,
NULL COLLATERALISATION_ID2,
NULL COLLATERAL_PORTFOLIO_ID2,
NULL COLLATERAL_PORTFOLIO_CODE_ID2,
NULL COLLATERAL_DATE_ID2,
NULL INITIAL_MARGIN_POST_ID2,
NULL CCY_INITIAL_MARGIN_POST_ID2,
NULL VARIATION_MARGIN_POST_ID2,
NULL CCY_VARIATION_MARGIN_POST_ID2,
NULL INITIAL_MARGIN_REC_ID2,
NULL CCY_INITIAL_MARGIN_REC_ID2,
NULL VARIATION_MARGIN_REC_ID2,
NULL CCY_VARIATION_MARGIN_REC_ID2,
NULL EXCESS_COLLATERAL_POST_ID2,
NULL CCY_EXCESS_COLLATERAL_POST_ID2,
NULL EXCESS_COLLATERA_REC_ID2,
NULL CCY_EXCESS_COLLATERAL_REC_ID2,

'N',
'FR',
'CU',
'C',
'JRXXFP',
NULL,
NULL,
'NA',
'NA',
NULL,
case when (p.bot_ccy='EUR' or p.sold_ccy='EUR') then 'EUR' else p.bot_ccy end NOTIONAL_CURRENCY1,

case when (p.bot_ccy='EUR' or p.sold_ccy='EUR') then
                              (case when p.bot_ccy='EUR' then  p.sold_ccy else p.bot_ccy end )
  else p.sold_ccy end  NOTIONAL_CURRENCY2,
NULL,
NULL,
'RWC8ZYB066BOVFWC'||c.contract_ref_no trade_id,
'NA',
NULL,
'XXXX',
'N',
case when substr(to_char(c.ex_rate),1,1)='.' then '0'||to_char(c.ex_rate) else to_char(c.ex_rate) end price,
'U',
case when (c.bot_ccy='EUR' or c.sold_ccy='EUR') then 'EUR' else c.bot_ccy end,

/*case when (c.bot_ccy='EUR' ) then c.BOT_AMOUNT
     when (c.sold_ccy='EUR') then c.SOLD_AMOUNT
  else c.BOT_AMOUNT end NOTIONAL_AMOUNT,*/

  /*case when (c.bot_ccy='EUR' ) then c.BOT_AMOUNT
     when (c.sold_ccy='EUR') then c.SOLD_AMOUNT
  else c.BOT_AMOUNT end NOTIONAL_AMOUNT,*/
 case when (c.bot_ccy='EUR' or c.sold_ccy='EUR') then os_amount/c.ex_rate else os_amount end  NOTIONAL_AMOUNT,
'1',
'1',
NULL,
'P',
to_char(c.booking_date_time,'YYYY-MM-DD')||'T'||to_char(c.booking_date_time,'HH:mm:ss')||'Z' VALUATION_TIMESTAMP_ID1,
to_char(c.booking_date_time+2,'YYYY-MM-DD') EFFECTIVE_DATE,
to_char(p.value_date,'YYYY-MM-DD'),
decode (c.buy_sell_indicator,'S',to_char(c.sold_value_date,'YYYY-MM-DD'),'B',to_char(c.bot_value_date,'YYYY-MM-DD')) SETTLEMENT_DATE,
NULL,
decode (c.buy_sell_indicator,'S',to_char(c.sold_value_date,'YYYY-MM-DD'),'B',to_char(c.bot_value_date,'YYYY-MM-DD')) SETTLEMENT_DATE,
'ISDA',
'1992',
to_char(c.booking_date_time,'YYYY-MM-DD')||'T'||to_char(c.booking_date_time,'HH:mm:ss')||'Z' VALUATION_TIMESTAMP_ID1,
'E',
'N',
'N',
NULL,
NULL,
NULL,
'N',
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
'XXX',
NULL,
case when substr(to_char(c.ex_rate),1,1)='.' then '0'||to_char(c.ex_rate) else to_char(c.ex_rate) end forward_rate,
--decode(c.buy_sell_indicator,'S',c.BOT_CCY,'B',c.SOLD_CCY)||'/'||decode(c.buy_sell_indicator,'S',c.SOLD_CCY,'B',c.BOT_CCY) QUOTE_BASIS,
case when (c.bot_ccy='EUR' or c.sold_ccy='EUR') then 'EUR' else c.bot_ccy end --NOTIONAL_CURRENCY1,
 ||'/'||
case when (c.bot_ccy='EUR' or c.sold_ccy='EUR') then
                              (case when c.bot_ccy='EUR' then  c.sold_ccy else c.bot_ccy end )
  else c.sold_ccy end  --NOTIONAL_CURRENCY2,

QUOTE_BASIS,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
NULL,
'M',
'T',
wproces.pr_created_by,
sysdate
from
(select cm.* , row_number()
OVER (PARTITION BY contract_ref_no order by event_seq_no desc) as ordctr
from FCUBS.Fxtb_contract_master@fcrptprd cm where cm.contract_status='A'
) c
, FCUBS.STTMS_CUSTOMER_CUSTOM@fcrptprd cl

,FCUBS.FXTB_PAYMENT@fcrptprd p
,FCUBS.CSTM_FUNCTION_USERDEF_FIELDS@fcrptprd f
,FCUBS.sttm_cust_account@fcrptprd acc

where 1=1
and ordctr=1
and substr(c.contract_ref_no,4,4) in  ('FXFW', 'FLFW', 'FXF2')--=prod.product_code

and c.counterparty=cl.customer_no
and p.value_date=wdata_bancara
and p.contract_ref_no=c.contract_ref_no
and acc.cust_Ac_no(+) = case when c.sold_ccy='EUR' then c.sold_ac else bot_ac end
and f.function_id(+)='STDCUSAC'
and f.REC_KEY(+) = branch_code||'~'||case when c.sold_ccy='EUR' then c.sold_ac else c.bot_ac end||'~'
;


commit;

update BV_PROCESSES set pr_status=3 where pr_id=pidproces; --finalizat cu succes
commit;

message_log
(pidproces
,1  --info
,'FW_NEWContracts_Utilised'
,wdata_bancara
,'End'
,wproces.pr_created_by
,wproces.pr_run_type
,wproces.pr_cont_adhoc);

wmesaj:='OK';
return wmesaj;
--
exception
  when exceptie then
  rollback;

   message_log
  (pidproces
  ,2  --error
  ,'FW_NEWContracts_Utilised'
  ,wdata_bancara
  ,wmesaj
  ,wproces.pr_created_by
  ,wproces.pr_run_type
  ,wproces.pr_cont_adhoc);

  begin
    select count(*) into wcnt from bv_run_log a
    where (1=1)
    and a.lg_proces=pidproces
    and a.lg_type=2;
  exception
    when others then null;
  end;

  update bv_processes a set a.pr_errors=wcnt, a.pr_ended=sysdate, a.pr_status=10
  where a.pr_id=pidproces;-- and a.pr_bank_date=pdate;
  commit;

  return wmesaj;

when others then
   rollback;
   wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

   message_log
  (pidproces
  ,2  --error
  ,'FW_NEWContracts_Utilised'
  ,wdata_bancara
  ,wmesaj
  ,wproces.pr_created_by
  ,wproces.pr_run_type
  ,wproces.pr_cont_adhoc);

  begin
    select count(*) into wcnt from bv_run_log a
    where (1=1)
    and a.lg_proces=pidproces
    and a.lg_type=2;
  exception
    when others then null;
  end;

  update bv_processes a set a.pr_errors=wcnt, a.pr_ended=sysdate, a.pr_status=10
  where a.pr_id=pidproces;-- and a.pr_bank_date=pdate;
  commit;

  return wmesaj;

end FW_NEWContracts_Utilised;
-----------------------------------
function FW_Collat(pidproces in number) return varchar2
is
wmesaj varchar2(4000);
wdata_bancara date;
weffective_date date;
wproces BV_PROCESSES%rowtype;--### Tabel cu toate procesele (toate programele)
wcnt number;
wLEI_number number;
exceptie exception;
begin
  /*begin
  SELECT MAX(today) INTO wdata_bancara FROM FCUBS.sttm_dates;
  exception
  when no_data_found then
  wmesaj:='Banking date not found in sttm_dates!';
  raise exceptie;
  end;*/

--wdata_bancara:=to_date('03/03/2018','dd/mm/yyyy');
---asa sunt ratele de schimb cu 3 martie 2018
--weffective_date:=wdata_bancara;

begin
  select field_num into wLEI_number
  from FCUBS.cstm_function_udf_fields_map
  where function_id = 'STDCUSAC' and field_name = 'LEI_NUMBER';
 exception
 when no_data_found then
  wmesaj:='LEI_NUMBER NOT DEFINED in UDF FIELDS !';
  raise exceptie;
  end;

 begin
   select * into wproces from BV_PROCESSES a
   where a.pr_id=pidproces;
   exception
   when no_data_found then
        wmesaj:='Process does not exist:'||pidproces||'!';
   raise exceptie;
end;

update BV_PROCESSES set pr_started=sysdate,pr_status=2 where pr_id=pidproces;
commit;
wdata_bancara:=wproces.pr_bank_date;
weffective_date:=wproces.pr_bank_date;

   message_log
  (pidproces
  ,1  --info
  ,'FW_Collat'
  ,wdata_bancara
  ,'Start'
  ,wproces.pr_created_by
  ,wproces.pr_run_type
  ,wproces.pr_cont_adhoc);

execute immediate 'TRUNCATE TABLE STG_FW_Collat';

insert into STG_FW_Collat
(message_ref,
tr_typ,
sequence_no,
id_type_rptg_cpty1,
id_rptg_cpty1,
id_type_other_cpty1,
id_othr_cpty1,
id_type_rpt_subm_ent1,
id_rpt_subm_ent1,
collateral_portfolio_code_id1,
collateral_date_id1,
initial_margin_post_id1,
ccy_initial_margin_post_id1,
variation_margin_post_id1,
ccy_variation_margin_post_id1,
initial_margin_rec_id1,
ccy_initial_margin_rec_id1,
variation_margin_rec_id1,
ccy_variation_margin_rec_id1,
excess_collateral_post_id1,
ccy_excess_collateral_post_id1,
excess_collateral_rec_id1,
ccy_excess_collateral_rec_id1,
id_type_rptg_cpty2,
id_rptg_cpty2,
id_type_other_cpty2,
id_other_cpty2,
id_type_rpt_subn_ent2,
id_rpt_subm_ent2,
collateral_portfolio_code_id2,
collateral_date_id2,
initial_margin_post_id2,
ccy_initial_margin_post_id2,
variation_margin_post_id2,
ccy_variation_margin_post_id2,
initial_margin_rec_id2,
ccy_initial_margin_rec_id2,
variation_margin_rec_id2,
ccy_variation_margin_rec_id2,
excess_collateral_post_id2,
ccy_excess_collateral_post_id2,
excess_collateral_rec_id2,
ccy_excess_collateral_rec_id2,
trade_id,
ACTION_TYPE,
fwLEVEL,
created_by,
created_date,contract
)
select

'BOVMFWCCU'||c.contract_ref_no message_ref,
'CU' tr_typ,
'1' sequence_no,
'LEI' id_type_rptg_cpty1,
'529900RWC8ZYB066JF16' id_rptg_cpty1,
'LEI' id_type_other_cpty1,
case when PARTY_ID1 is not null then nvl(PARTY_ID1,'NO_LEI')
     else  case when nvl(wLEI_number,1)=1 then nvl(f.FIELD_VAL_1,'NO_LEI')
                when wLEI_number=2 then nvl(f.FIELD_VAL_2,'NO_LEI')
                when wLEI_number=3 then nvl(f.FIELD_VAL_3,'NO_LEI')
                when wLEI_number=4 then nvl(f.FIELD_VAL_4,'NO_LEI')
                when wLEI_number=5 then nvl(f.FIELD_VAL_5,'NO_LEI')
                when wLEI_number=6 then nvl(f.FIELD_VAL_6,'NO_LEI')
                when wLEI_number=7 then nvl(f.FIELD_VAL_7,'NO_LEI')
                when wLEI_number=8 then nvl(f.FIELD_VAL_8,'NO_LEI')
                when wLEI_number=9 then nvl(f.FIELD_VAL_9,'NO_LEI')
                when wLEI_number=10 then nvl(f.FIELD_VAL_10,'NO_LEI')
                 else 'NO_LEI' end
       end ID_OTHR_CPTY1,
'LEI' ID_TYPE_RPT_SUBM_ENT1,
'5299009CKES2S5E3YG94' ID_RPT_SUBM_ENT1,
Null COLLATERAL_PORTFOLIO_CODE_ID1,
to_char(c.booking_date_time,'YYYY-MM-DD') COLLATERAL_DATE_ID1,
case when
substr(trim(to_char(nvl(margin_amount,0)/nvl(r.mid_rate,1),'99999999999999999.99')),1,1)='.' then
'0'||trim(to_char(nvl(margin_amount,0)/nvl(r.mid_rate,1),'99999999999999999.99'))
else trim(to_char(nvl(margin_amount,0)/nvl(r.mid_rate,1),'99999999999999999.99')) end  INITIAL_MARGIN_POST_ID1,
'EUR' CCY_INITIAL_MARGIN_POST_ID1,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
Null,
'RWC8ZYB066BOVFWC'||c.contract_ref_no TRADE_ID,
'V',
'P',
wproces.pr_created_by,
sysdate
,c.contract_ref_no

from
(select cm.* , row_number()
OVER (PARTITION BY contract_ref_no order by event_seq_no desc) as ordctr
from FCUBS.Fxtb_contract_master@fcrptprd cm
where substr(contract_ref_no,4,4) in  ('FXFW', 'FLFW', 'FXF2')
--and cm.contract_status='A'
) c
, FCUBS.STTMS_CUSTOMER_CUSTOM@fcrptprd cl,FCUBS.STTMS_CUSTOMER@fcrptprd cli
--,FCUBS.FXTM_PRODUCT_DEFINITION prod
,FCUBS.CSTBS_MARGIN_DETAIL_EE_CU@fcrptprd m
,FCUBS.CYTMS_RATES@fcrptprd r
,FCUBS.CSTM_FUNCTION_USERDEF_FIELDS@fcrptprd f
,FCUBS.sttm_cust_account@fcrptprd acc
where 1=1
and ordctr=1
--=prod.product_code
--and product_type='F'
and c.contract_status='A'
and c.counterparty=cl.customer_no
and c.CONTRACT_REF_NO = m.CONTRACT_REF_NO(+)
and cli.customer_category <>'BANK'
and cli.customer_no=cl.customer_no
--and m.contract_ref_no='021FXFW180605507'
--and PARTY_ID1 is not null
and r.branch_code(+)=substr(c.CONTRACT_REF_NO,1,3)
and r.rate_date(+)=wdata_bancara
and r.rate_type(+)='STANDARD'
and r.ccy2(+)='EUR' and r.ccy1(+)=m.margin_currency
and acc.cust_Ac_no(+) = case when c.sold_ccy='EUR' then c.sold_ac else c.bot_ac end
and f.function_id(+)='STDCUSAC'
and f.REC_KEY(+) = acc.branch_code||'~'||case when c.sold_ccy='EUR' then c.sold_ac else c.bot_ac end||'~'
;


commit;

update BV_PROCESSES set pr_status=3 where pr_id=pidproces; --finalizat cu succes
commit;

message_log
(pidproces
,1  --info
,'FW_Collat'
,wdata_bancara
,'End'
,wproces.pr_created_by
,wproces.pr_run_type
,wproces.pr_cont_adhoc);

wmesaj:='OK';
return wmesaj;
--
exception
  when exceptie then
  rollback;

   message_log
  (pidproces
  ,2  --error
  ,'FW_Collat'
  ,wdata_bancara
  ,wmesaj
  ,wproces.pr_created_by
  ,wproces.pr_run_type
  ,wproces.pr_cont_adhoc);

  begin
    select count(*) into wcnt from bv_run_log a
    where (1=1)
    and a.lg_proces=pidproces
    and a.lg_type=2;
  exception
    when others then null;
  end;

  update bv_processes a set a.pr_errors=wcnt, a.pr_ended=sysdate, a.pr_status=10
  where a.pr_id=pidproces;-- and a.pr_bank_date=pdate;
  commit;

  return wmesaj;

when others then
   rollback;
   wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

   message_log
  (pidproces
  ,2  --error
  ,'FW_Collat'
  ,wdata_bancara
  ,wmesaj
  ,wproces.pr_created_by
  ,wproces.pr_run_type
  ,wproces.pr_cont_adhoc);

  begin
    select count(*) into wcnt from bv_run_log a
    where (1=1)
    and a.lg_proces=pidproces
    and a.lg_type=2;
  exception
    when others then null;
  end;

  update bv_processes a set a.pr_errors=wcnt, a.pr_ended=sysdate, a.pr_status=10
  where a.pr_id=pidproces;-- and a.pr_bank_date=pdate;
  commit;

  return wmesaj;

end FW_Collat;
--------------------------------------------
end FW_CONTRACTS_PKG;

/
