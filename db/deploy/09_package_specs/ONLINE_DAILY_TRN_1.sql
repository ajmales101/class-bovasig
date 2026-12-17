--------------------------------------------------------
--  DDL for Package ONLINE_DAILY_TRN
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE "BOVASIG"."ONLINE_DAILY_TRN" is

/*
Autori:

Marian-Doru Pop
Radu Constantin Olteanu
Victor Radulescu

20240110
CPRD 8257 IB Timeout


modificat 01.08.2024 Doru
CPRD-10950 - Am adaugat clauze la insertul in STG_ACTB_DAILY_ONLINE_LOG si sterg tranzactiile cu delete_stat='D'

*/


function fcc_daily_trn_step1(pidproces in out number, pdate in out date, puser in varchar2, pbranch in varchar2)
RETURN varchar2;

function fcc_daily_trn_step2(pidproces in out number, pdate in out date, puser in varchar2, pbranch in varchar2)
RETURN varchar2;

procedure get_daily_trn_details_online;

end ONLINE_DAILY_TRN;

/
