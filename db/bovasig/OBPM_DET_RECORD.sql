--------------------------------------------------------
--  DDL for Type OBPM_DET_RECORD
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE TYPE "BOVASIG"."OBPM_DET_RECORD" is object (
TXN_REF_NO number
,TXN_ARCH_DT date
, TRANSFER_TYPE varchar2(1)
, TMPL_ID integer
, SCREEN  varchar2(50)
, DB_CR   varchar2(1)
, CL_NAME varchar2(250)
, BRN     varchar2(3)
, AC_NO   varchar2(25)
, TXN_CCY  varchar2(3)
, TXN_AMOUNT number
, EXCH_RATE  number
, AC_CCY     varchar2(3)
, UNSTR_INFO varchar2(4000)
, DETAILS1   varchar2(4000)
, DETAILS2   varchar2(4000)
, DETAILS3   varchar2(4000)
, DETAILS4   varchar2(4000)
, DETAILS5   varchar2(4000)
, DETAILS6   varchar2(4000)
, DETAILS7   varchar2(4000)
);

/
